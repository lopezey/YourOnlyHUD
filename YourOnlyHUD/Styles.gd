extends Control
var ui
var host
var exchange
var buttons = {}
var list
var rows = []
var status
var remove
var ask
var doomed = null
var current = ""
var review
var preview
var confirm_text
var last_message = ""
var capturing = false

func place(node,parent,x,y,w,h):
	return ui.place(node,parent,x,y,w,h)

func text(parent,caption,x,y,w):
	var l = Label.new()
	l.text = caption
	l.clip_text = true
	return place(l,parent,x,y,w,15)

func button(parent,id,caption,x,y,w,toggle=false):
	var b = CheckButton.new() if toggle else Button.new()
	b.text = caption
	buttons[id] = place(b,parent,x,y,w,16)
	b.connect("pressed",self,"action",[id])

func setup(editor,_id):
	ui = editor
	host = ui.host
	exchange = host.exchange
	list = place(VBoxContainer.new(),self,0,0,230,0)
	review = place(Panel.new(),ui.window,90,87,460,220)
	confirm_text = text(review,"",8,6,443)
	preview = place(TextureRect.new(),review,8,23,444,118)
	preview.expand = true
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	text(review,"Everyone will see this picture and get your HUD with its PNGs.",8,147,445)
	text(review,"Only publish art you are allowed to share.",8,164,445)
	button(review,"back","Back",8,192,210)
	button(review,"publish","Publish publicly",237,192,214)
	review.hide()
	refresh()

# Takes the place of the character list's file manager in the top bar.
func setup_delete(top):
	var spot = top.get_node("FileManagerButton")
	remove = Button.new()
	remove.text = "delete"
	remove.connect("pressed",self,"ask_delete")
	top.add_child_below_node(spot,remove)
	top.remove_child(spot)
	spot.queue_free()
	ui.hint(remove)
	ask = preload("res://YourOnlyHUD/Ask.gd").new()
	ui.add_child(ask)
	ask.build("Delete style","delete")
	ask.connect("confirmed",self,"delete_confirmed")

func is_current(row):
	return row.data.title == host.settings.title and (current == "" or current == row.path)

# The saved style on screen. The built-in ones and Workshop styles are not files
# of the player's to delete, and two styles of one name need a click to tell apart.
func deletable():
	var found = null
	for row in rows:
		if is_current(row):
			if found != null:
				return null
			found = row
	if found == null or found.get("builtin",false) or found.id != 0:
		return null
	return found

func ask_delete():
	doomed = deletable()
	if doomed != null:
		ask.open("Delete \""+doomed.data.title+"\"?\nThis cannot be undone.")

func delete_confirmed():
	var row = doomed
	doomed = null
	if row == null:
		return
	if Directory.new().remove(row.path) != OK:
		ui.notice.text = "Could not delete "+row.data.title+"."
		return
	refresh()
	ui.notice.text = "Deleted "+row.data.title+"."

func close_ask():
	if ask != null:
		ask.hide()

func refresh():
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	rows = []
	for mode in [1,2]:
		if mode == 2 and not host.bridge.installed():
			continue
		var preset = host.defaults()
		preset.title = "Default" if mode == 1 else "GearHUD"
		preset.base_hud = mode
		preset.native_bars = true
		rows.append({"data":preset,"id":0,"path":preset.title,"builtin":true})
	var items = []
	for row in exchange.local_rows(host)+exchange.subscribed(host):
		var path = row.path if row.id == 0 else row.path.plus_file(exchange.FILE_NAME)
		items.append({"name":row.data.title,"path":path,"row":row})
	for item in FileManager.sort_items(items,FileManager.SortMode.DATE,false):
		rows.append(item.row)
	var screen = host.main.get_node("%CustomizationScreen")
	for row in rows:
		var caption = row.data.title
		if not row.get("builtin",false) and caption in ["Default","GearHUD"]:
			caption += " (copy)"
		var line = HBoxContainer.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.button = screen.generateButton(caption)
		row.button.connect("pressed",self,"select",[row])
		line.add_child(row.button)
		list.add_child(line)
	rect_min_size.y = list.get_combined_minimum_size().y
	mark_current()

# Green marks the style loaded in the editor, like the character list.
func mark_current():
	for row in rows:
		row.button.add_color_override("font_color",Color("55ff55") if is_current(row) else Color.white)
	if remove != null:
		remove.disabled = deletable() == null
		remove.set_meta("hint","Select one of your saved styles to delete it" if remove.disabled else "Delete the selected style")

func select(row,asked=false):
	if row.data.base_hud == 2 and not host.bridge.installed():
		ui.notice.text = "This style needs the GearHUD mod."
		return
	if not asked and ui.style_unsaved():
		ui.prompt.ask("style",row)
		return
	var s = exchange.load_row(row,host)
	if s == null:
		ui.notice.text = "Could not open this style's picture."
		return
	current = row.path
	ui.title.text = "" if row.get("builtin",false) else s.title
	load_style(s)
	ui.notice.text = "Loaded "+s.title+". Save to use it in matches."

func load_style(s):
	ui.index = host.COUNT
	ui.profiles[ui.index] = s
	host.settings = s
	ui.dummy.samples = {}
	ui.sync()
	ui.clean_hash = s.hash()
	ui.start_history()

func sync():
	buttons.publish.disabled = not exchange.ready()
	mark_current()
	if review.visible:
		review.hide()

func _process(_delta):
	if exchange.message != last_message:
		last_message = exchange.message
		ui.notice.text = last_message
		ui.name_changed()

func action(id):
	match id:
		"save_copy":
			var title = ui.title.text.strip_edges()
			ui.notice.text = exchange.save_local(host,title,true)
			refresh()
		"folder":
			Directory.new().make_dir_recursive(exchange.LOCAL)
			OS.shell_open(ProjectSettings.globalize_path(exchange.LOCAL))
			if exchange.local_rows(host).empty():
				ui.notice.text = "No saved HUD styles yet. Type a name and click save"
		"workshop":
			Steam.activateGameOverlayToWebPage("https://steamcommunity.com/workshop/browse/?appid=2212330&searchtext=%5BHUD%5D")
		"prepare":
			prepare_preview()
		"back":
			review.hide()
			exchange.pending = null
			exchange.clean_stage()
		"publish":
			if review.visible and exchange.pending != null and exchange.ready():
				review.hide()
				exchange.publish()

func prepare_preview():
	if capturing or exchange.busy:
		return
	capturing = true
	close_ask()
	ui.rename_settings(ui.title.text.strip_edges())
	ui.window.hide()
	ui.dummy.modulate.a = 1
	ui.dummy.toolbar.hide()
	ui.dummy.arrange()
	yield(get_tree(),"idle_frame")
	yield(VisualServer,"frame_post_draw")
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	ui.window.show()
	ui.dummy.modulate.a = 0
	ui.dummy.toolbar.hide()
	ui.dummy.arrange()
	capturing = false
	img = img.get_rect(Rect2(ui.dummy.board.rect_position,Vector2(640,320)))
	if exchange.prepare(host,img):
		var tex = ImageTexture.new()
		tex.create_from_image(img,0)
		preview.texture = tex
		confirm_text.text = "New public Workshop item: [HUD] "+exchange.pending.title
		buttons.publish.disabled = not exchange.ready()
		review.raise()
		review.show()
	else:
		ui.notice.text = exchange.message
