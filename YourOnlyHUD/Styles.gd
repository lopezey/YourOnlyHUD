extends Control
var ui
var host
var exchange
var buttons = {}
var list
var rows = []
var status
var files
var file_button
var file_row
var ask
var ask_action = ""
var current = ""
var off = {}
var sort = FileManager.SortMode.DATE
var inverted = false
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
	text(review,"Public upload includes this image, settings and any chosen PNG.",8,147,445)
	text(review,"Check names and only publish content you can share.",8,164,445)
	button(review,"back","Back",8,192,210)
	button(review,"publish","Publish publicly",237,192,214)
	review.hide()
	refresh()

# The same window the character list uses, pointed at the HUD styles folder.
func setup_files(top,screen):
	file_button = top.get_node("FileManagerButton")
	file_button.set_pressed_no_signal(false)
	file_button.connect("toggled",self,"show_files")
	file_row = screen.get_node("FMRow").duplicate(0)
	ui.window.add_child(file_row)
	file_row.hide()
	file_row.get_node("Sorter").text = FileManager.sort_label(sort)
	file_row.get_node("Sorter").connect("pressed",self,"next_sort")
	file_row.get_node("SortInvert").set_pressed_no_signal(false)
	file_row.get_node("SortInvert").connect("toggled",self,"invert")
	file_row.get_node("AllOnButton").connect("pressed",self,"all_styles",[true])
	file_row.get_node("AllOffButton").connect("pressed",self,"all_styles",[false])
	files = preload("res://filemanager/FileManagerInterface.tscn").instance()
	files.connect("get_data_requested",self,"list_data")
	files.connect("apply_data_requested",self,"apply_list")
	files.connect("get_listed_requested",self,"listed_paths")
	files.connect("folder_updated",self,"files_changed")
	files.connect("file_deleted",self,"files_changed")
	add_child(files)
	var box = files.get_node("%Window")
	box.margin_left = 150
	box.margin_right = 290
	files.get_node("%Close").hide()
	# Ask before the shared window's delete buttons remove any style.
	for item in [["DeleteFile","_on_delete_file_pressed"],["DeleteListed","_on_delete_listed_pressed"],["DeleteFolder","_on_delete_folder_pressed"]]:
		var b = files.get_node("%"+item[0])
		b.disconnect("pressed",files,item[1])
		b.connect("pressed",self,"ask_delete",[item[1]])
	ask = ConfirmationDialog.new()
	ask.theme = preload("res://theme.tres")
	ask.window_title = "Delete style"
	ask.popup_exclusive = true
	ask.get_ok().text = "Delete"
	files.add_child(ask)
	ask.connect("confirmed",self,"delete_confirmed")
	files.setup("YourOnlyHUD/styles",PoolStringArray([".yoh",".ymhpack"]),false)

func show_files(on):
	if on:
		files._on_open_pressed()
	else:
		files._on_close_pressed()
	file_button.set_pressed_no_signal(on)
	file_row.visible = on
	for row in rows:
		if row.has("toggle"):
			row.toggle.visible = on

func ask_delete(method):
	var target = ""
	if method == "_on_delete_file_pressed":
		for row in rows:
			if row.has("toggle") and row.path == files.cur_item_path:
				target = '"'+row.data.title+'"'
		if target == "":
			files.printer.text = "Select a saved style first."
			return
	else:
		var count = 0
		if method == "_on_delete_folder_pressed":
			count = FileManager.scan_directory_for_files(files.dir_path,files.ext_names,true).size()
			target = "every file in the HUD styles folder ("+str(count)+")"
		else:
			for data in files.loaded_lists:
				if data.get("list_name","") == files.cur_list_name:
					var result = {}
					listed_paths(data,result)
					count = result.paths.size()
			target = str(count)+(" style" if count == 1 else " styles")+" turned on in this list"
		if count == 0:
			files.printer.text = "No styles to delete."
			return
	ask_action = method
	ask.dialog_text = "Delete "+target+"?\nThis cannot be undone."
	ask.popup_centered(Vector2(230,70))
	ask.get_cancel().grab_focus()

func delete_confirmed():
	files.call(ask_action)

func close_files():
	if ask != null:
		ask.hide()
	if files != null and file_button.pressed:
		show_files(false)

func next_sort():
	sort = FileManager.next_sort_mode(sort)
	file_row.get_node("Sorter").text = FileManager.sort_label(sort)
	refresh()

func invert(on):
	inverted = on
	refresh()

func file_key(row):
	return row.path.get_file().get_basename()

func toggle_style(on,row):
	if on:
		off.erase(file_key(row))
	else:
		off[file_key(row)] = true
	files.persist_selected_list()

func all_styles(on):
	off.clear()
	for row in rows:
		if row.has("toggle") and not on:
			off[file_key(row)] = true
	refresh()
	files.persist_selected_list()

func list_data(_use_default,result):
	var data = {"active":[],"inactive":[]}
	for row in rows:
		if row.has("toggle"):
			data["inactive" if off.has(file_key(row)) else "active"].append(file_key(row))
	result["data"] = data

func apply_list(data):
	off.clear()
	for key in data.get("inactive",[]):
		off[key] = true
	refresh()

func listed_paths(data,result):
	var paths = PoolStringArray()
	for row in rows:
		if row.has("toggle") and file_key(row) in data.get("active",[]):
			paths.append(row.path)
	result["paths"] = paths

func files_changed(_path):
	refresh()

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
		items.append({"name":row.data.title,"path":path,"active":not off.has(file_key(row)),"row":row})
	for item in FileManager.sort_items(items,sort,inverted):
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
		if row.id == 0 and not row.get("builtin",false):
			row.toggle = screen.generateButton("",false,1)
			row.toggle.set_pressed_no_signal(not off.has(file_key(row)))
			row.toggle.visible = file_button != null and file_button.pressed
			row.toggle.connect("toggled",self,"toggle_style",[row])
			line.add_child(row.toggle)
		list.add_child(line)
	rect_min_size.y = list.get_combined_minimum_size().y
	mark_current()

# Green marks the style loaded in the editor, like the character list.
func mark_current():
	for row in rows:
		var on = row.data.title == host.settings.title and (current == "" or current == row.path)
		row.button.add_color_override("font_color",Color("55ff55") if on else Color.white)

func select(row,asked=false):
	if row.data.base_hud == 2 and not host.bridge.installed():
		ui.notice.text = "This style needs GearHUD installed and loaded."
		return
	if not asked and ui.style_unsaved():
		ui.prompt.ask("style",row)
		return
	var s = exchange.load_row(row,host)
	if s == null:
		ui.notice.text = "Could not read the style image."
		return
	current = row.path
	files.cur_item_path = row.path if row.has("toggle") else ""
	ui.title.text = "" if row.get("builtin",false) else s.title
	load_style(s)
	ui.notice.text = "Loaded "+s.title+". Save to use it in matches."

func load_style(s):
	ui.index = host.COUNT
	ui.profiles[ui.index] = s
	host.settings = s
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
		"workshop":
			Steam.activateGameOverlayToWebPage("https://steamcommunity.com/workshop/browse/?appid=2212330&searchtext=%5BHUD%5D")
		"prepare":
			prepare_preview()
		"back":
			review.hide()
			exchange.pending = null
		"publish":
			if review.visible and exchange.pending != null and exchange.ready():
				review.hide()
				exchange.publish()

func prepare_preview():
	if capturing or exchange.busy:
		return
	capturing = true
	close_files()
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
