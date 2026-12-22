extends CanvasLayer
var scroll
var news
var sections
var notice
var dock
var previous_tab = ""
var style_panel
var suspended = false
var inspector
var selected_side = 1
var customization
var style_scroll
var tip
var tip_target
const SliderScene = preload("res://ui/CustomizationScreen/SettingsSlider.tscn")
const PickerScene = preload("res://ui/ColorPicker/CustomColorPicker.tscn")
var host
var before
var profiles
var index
var title
var position_side = 1
var controls = {}
var buttons = {}
var active = "p1"
var syncing = false
var sample = 78
var picker
var window
var portrait_mode = false
var tab = ""
var managing = false
var groups = {}
var meters = {}
const Section = preload("res://ui/CustomizationScreen/CollapsibleSection.gd")
var dummy
var tabs = {}
var tool_pages = {}
var bar_page
var portrait_page
var portrait_controls = {}
var frame_menu
var frame_looks = []
var face_tabs = {}
var sample_frames = preload("res://YourOnlyHUD/Portraits.gd").new()
var dragging = 0
var origin = Vector2.ZERO
var offsets = Vector2.ZERO
var kind_row
var face_editor

func place(node,parent,x,y,w,h):
	parent.add_child(node)
	node.set_anchors_and_margins_preset(Control.PRESET_TOP_LEFT)
	node.rect_position = Vector2(x,y)
	node.rect_size = Vector2(w,h)
	return node

func button(parent,id,txt,x,y,w,toggle=false):
	var b = CheckButton.new() if toggle else Button.new()
	b.text = txt
	b.connect("pressed",self,"action",[id])
	buttons[id] = place(b,parent,x,y,w,14)

func slider(parent,key,txt,y):
	var control = SliderScene.instance()
	control.label_text = txt
	var bounds = host.LIMITS[key]
	control.min_value = bounds[0]
	control.max_value = bounds[1]
	control.default_value = host.defaults()[key]
	control.step = 1
	controls[key] = place(control,parent,6,y,218,25)
	control.connect("value_changed",self,"changed",[key])

func _ready():
	name = "YourOnlyEditor"
	layer = 95
	# UIManager searches every visible ScrollContainer for the deepest
	# hit. The character editor must not catch drags through our canvas.
	var screen = host.main.get_node_or_null("%CustomizationScreen")
	if screen != null and screen.is_visible_in_tree():
		customization = screen
		screen.hide()
	# The same goes for the news list on the main menu behind us.
	news = host.main.get_node_or_null("UILayer/MainMenu/AnnouncementScrollContainer")
	if news!=null and news.visible:
		news.hide()
	else:
		news = null
	before = host.settings.duplicate(true)
	profiles = host.read_presets().profiles
	index = host.selected
	profiles[index] = host.settings
	var root = Control.new()
	add_child(root)
	root.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.connect("gui_input",self,"on_canvas_input",[root])
	dummy = preload("res://YourOnlyHUD/Preview.gd").new()
	root.add_child(dummy)
	dummy.build(self)
	buttons.preview = dummy.edit
	window = place(Control.new(),root,0,0,640,360)
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.theme = preload("res://theme.tres")
	# Copy only the native layout and theme. Character-style signals must
	# never receive a HUD save, upload or edit.
	var bg = screen.get_node("Bg").duplicate(0)
	window.add_child(bg)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	var top = screen.get_node("HBoxContainer").duplicate(0)
	window.add_child(top)
	top.get_node("SavedLabel").text = ""
	var paths = {"characters":"CharacterStyles","hud":"HUDStyles","styles":"ManageStylesButton","save":"SaveButton","upload":"WorkshopButton","workshop":"WorkshopButton2","folder":"OpenFolderButton"}
	for id in paths:
		var b = top.get_node(paths[id])
		buttons[id] = b
		b.disabled = false
		b.hint_tooltip = ""
		b.connect("pressed",self,"action",[id])
	title = top.get_node("StyleName")
	title.max_length = 18
	title.text = ""
	title.connect("text_changed",self,"name_changed")
	title.connect("text_entered",self,"name_entered")
	buttons.discard = screen.get_node("BackButton").duplicate(0)
	window.add_child(buttons.discard)
	buttons.discard.connect("pressed",self,"action",["discard"])
	dock = place(Panel.new(),window,7,26,207,329)
	dock.add_stylebox_override("panel",screen.get_node("Panel").get_stylebox("panel"))
	scroll = place(ScrollContainer.new(),dock,0,0,207,329)
	scroll.scroll_horizontal_enabled = false
	sections = VBoxContainer.new()
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sections.add_constant_override("separation",5)
	scroll.add_child(sections)
	sections.connect("sort_children",self,"pad_sections",[],CONNECT_DEFERRED)
	var row = screen.get_node("Panel/ScrollContainer2/VBoxContainer/ExpandCollapseRow").duplicate(0)
	sections.add_child(row)
	buttons.expand = row.get_node("ExpandAllButton")
	buttons.collapse = row.get_node("CollapseAllButton")
	buttons.flat = row.get_node("FlatViewButton")
	for id in ["expand","collapse","flat"]:
		buttons[id].disabled = false
		buttons[id].connect("pressed",self,"action",[id])
	buttons.flat.set_pressed_no_signal(false)
	# Manage Styles: Character / HUD switch above the list, like the native screen.
	kind_row = host.kind_switch(window,false)
	kind_row.get_node("Character").connect("pressed",self,"action",["manage_characters"])
	style_panel = place(Panel.new(),window,7,44,207,311)
	style_panel.add_stylebox_override("panel",screen.get_node("ListPanel").get_stylebox("panel"))
	style_scroll = place(ScrollContainer.new(),style_panel,0,0,207,311)
	style_scroll.scroll_horizontal_enabled = false
	var ids = ["styles","bars","style","page","items","burst","super","air","cancel","timer","widgets","share"]
	var titles = ["Styles","Health bar","Health effects","Portrait","Name","Burst","Super","Air Options","Free Cancels","Timer","Extra elements","Share and import"]
	for i in range(ids.size()):
		var id = ids[i]
		tabs[id] = titles[i]
		var parent = style_scroll
		if id!="styles":
			var group = Section.new()
			group.section_title = titles[i]
			sections.add_child(group)
			groups[id] = group
			buttons["section_"+id] = group.header
			group.header.connect("pressed",self,"section_pressed",[id],CONNECT_DEFERRED)
			parent = group.content
		var holder = Control.new()
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(holder)
		var page
		if id in ["bars","page"]:
			page = Control.new()
			if id=="bars":
				bar_page = page
			else:
				portrait_page = page
		else:
			var page_type = preload("res://YourOnlyHUD/Styles.gd") if id=="styles" else preload("res://YourOnlyHUD/Tools.gd")
			if id in ["widgets","timer"]:
				page_type = preload("res://YourOnlyHUD/WidgetEditor.gd")
			page = page_type.new()
			tool_pages[id] = page
		place(page,holder,0,0,230,0)
		page.connect("minimum_size_changed",self,"fit_page",[page])
		if tool_pages.has(id):
			if id in ["items","burst","super","air","cancel"]:
				meters[id] = page
				page.kind = "name" if id=="items" else id
				page.setup(self,"items")
			else:
				page.setup(self,id)
		fit_page(page)
	spacer = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sections.add_child(spacer)
	build_portraits()
	slider(bar_page,"width","Width",2)
	slider(bar_page,"height","Height",30)
	button(bar_page,"frame","Visible",6,59,106,true)
	button(bar_page,"bar_color","Bar color",5,79,72)
	button(bar_page,"prediction","Prediction",80,79,76)
	for item in [["size","Size"],["frame","Frame"],["color","Color"]]:
		var b = place(Button.new(),bar_page,6,23,72,15)
		b.text = item[1]
		b.connect("pressed",self,"open_bar_tab",[item[0]])
		bar_tabs[item[0]] = b
	# Everything about the frame is in one place.
	var look = tool_pages.style
	for n in [look.inputs.thickness,look.inputs.hp_gap,look.inputs.frame_size,look.inputs.frame_x,look.inputs.frame_y,look.actions.frame_match,look.actions.frame_tint]:
		n.get_parent().remove_child(n)
		bar_page.add_child(n)
	frame_art = place(preload("res://YourOnlyHUD/ArtMenu.gd").new(),bar_page,5,97,219,16)
	frame_art.setup(self,"Frame","drawn lines")
	frame_art.connect("picked",look,"set_art",["frame_image"])
	frame_note = art_note(bar_page)
	picker = place(PickerScene.instance(),bar_page,6,97,218,144)
	picker.color_spectrum.material = picker.color_spectrum.material.duplicate()
	picker.connect("color_changed",self,"recolor")
	# The list panel's own look keeps the menu text from showing through.
	var plate = place(Panel.new(),window,218,42,414,290)
	plate.add_stylebox_override("panel",screen.get_node("ListPanel").get_stylebox("panel"))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(Label.new(),window,219,338,28,14).text = "slot"
	for i in range(host.COUNT):
		button(window,"slot"+str(i),str(i+1),246+i*27,337,25)
	button(window,"reset","reset slot",355,337,81)
	button(window,"copy","save copy",438,337,74)
	button(bar_page,"native","Use default health bars",6,245,218,true)
	for n in portrait_page.get_children():
		if n.rect_position.x>=230:
			n.rect_position.x -= 230
			n.set_meta("player",2)
		else:
			n.set_meta("player",1)
	button(bar_page,"shape","Draw shape",6,264,218)
	bar_page.rect_min_size.y = 283
	face_editor = place(preload("res://YourOnlyHUD/WidgetEditor.gd").new(),portrait_page,0,74,228,300)
	face_editor.setup(self,"portrait")
	frame_menu = place(OptionButton.new(),portrait_page,5,25,219,16)
	frame_menu.connect("item_selected",self,"frame_change")
	for id in ["size","frame","color","text","effects"]:
		face_tabs[id] = place(Button.new(),portrait_page,5,4,50,15)
		face_tabs[id].text = {"size":"Size","frame":"Frame","color":"Color","text":"Label","effects":"Effects"}[id]
		face_tabs[id].connect("pressed",self,"open_face_tab",[id])
	for n in face_tabs.values()+[frame_menu,face_editor]:
		n.set_meta("player",0)
	portrait_page.rect_min_size.y = 74
	for group in groups.values():
		layout_controls(group.content.get_child(0).get_child(0))
	layout_controls(tool_pages.styles)
	arrange_bar()
	button(window,"enabled","enabled",550,25,76,true)
	button(window,"side1","P1",218,26,44)
	button(window,"side2","P2",264,26,44)
	button(window,"clone","Copy to P2",310,26,92)
	button(window,"undo","undo",410,26,44)
	button(window,"redo","redo",456,26,44)
	buttons.undo.set_meta("hint","Ctrl+Z")
	buttons.redo.set_meta("hint","Ctrl+Y or Ctrl+Shift+Z")
	for k in ["undo","redo"]:
		hint(buttons[k])
		buttons[k].focus_mode = Control.FOCUS_NONE
	button(window,"preview","preview",514,337,67)
	inspector = preload("res://YourOnlyHUD/Inspector.gd").new()
	place(inspector,window,218,26,383,257)
	inspector.setup(self)
	notice = place(Label.new(),window,218,284,405,22)
	notice.autowrap = true
	tip = place(Label.new(),window,0,0,0,0)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_stylebox_override("normal",window.theme.get_stylebox("normal","Button"))
	tip.hide()
	buttons.upload.set_meta("hint","See what will be uploaded before you publish it")
	for k in ["slot0","slot1","slot2","slot3","copy","save","upload"]:
		hint(buttons[k])
	tool_pages.style.actions.trail.set_meta("hint","Shows the HP you just lost in another color")
	hint(tool_pages.style.actions.trail)
	tool_pages.styles.setup_delete(top)
	dummy.toolbar.hide()
	dummy.modulate.a = 0
	prompt = preload("res://YourOnlyHUD/SavePrompt.gd").new()
	add_child(prompt)
	prompt.setup(self)
	sync()
	mark_saved()
	start_history()

# A section's height follows the tab that is open inside it.
func fit_section(page):
	for id in meters:
		if meters[id].designer==page:
			meters[id].rect_min_size.y = 3+page.rect_min_size.y
	if page==face_editor and page.row!=null:
		arrange_portrait()

# Portrait, one tab at a time. Once a frame is drawn, the drawing fills the rest.
var face_tab = "size"
func open_face_tab(id):
	face_tab = id
	if face_editor.row!=null and id!="size":
		face_editor.open_page("size" if id=="frame" else id)
	sync()

func arrange_portrait():
	var row = face_editor.row if host.widgets.find_meter(host.settings.meters,selected_side,"page")!=null else null
	face_tabs.color.visible = row!=null and face_editor.useful.color
	face_tabs.effects.visible = row!=null and face_editor.useful.effects
	face_tabs.text.visible = row!=null and face_editor.useful.text
	if not face_tabs[face_tab].visible:
		face_tab = "frame"
	var count = 0
	for id in face_tabs:
		count += int(face_tabs[id].visible)
	var wide = floor(194.0/count)
	var x = 4
	for id in face_tabs:
		if face_tabs[id].visible:
			face_tabs[id].rect_position = Vector2(x,4)
			face_tabs[id].rect_size.x = wide-2
			face_tabs[id].disabled = id==face_tab
			x += wide
	for n in portrait_page.get_children():
		if n.get_meta("player")>0:
			n.visible = n.get_meta("player")==selected_side and face_tab=="size"
	frame_menu.visible = face_tab=="frame"
	face_editor.visible = row!=null and face_tab!="size"
	face_editor.rect_position.y = 42 if face_tab=="frame" else 23
	var tall = 74 if face_tab=="size" else 44
	if face_editor.visible:
		tall = face_editor.rect_position.y+face_editor.rect_min_size.y
	portrait_page.rect_min_size.y = tall

# Without GearHUD there is no frame to start with, so there is nothing to turn off.
func show_frames():
	var row = host.widgets.find_meter(host.settings.meters,selected_side,"page")
	var mode = host.settings["portrait_frame"+("" if selected_side==1 else "2")]
	frame_looks = [["Default frame",0],["No frame",1]] if host.bridge.active(host.settings) else [["No frame",0]]
	frame_looks += [["Dark panel",2],["Blue panel",3],["Drawn frame",-5],["Ring frame",-3],["PNG frame",-6]]
	var now = mode
	if row!=null:
		now = -row.shape if row.shape in [3,6] else -5
	elif mode==1 and not host.bridge.active(host.settings):
		now = 0
	frame_menu.clear()
	for i in range(frame_looks.size()):
		frame_menu.add_item(frame_looks[i][0])
		if frame_looks[i][1]==now:
			frame_menu.select(i)

func fit_page(page):
	var holder = page.get_parent()
	# Give back what a shorter tab takes away before the list can jump.
	var less = holder.rect_min_size.y-page.rect_min_size.y
	if spacer!=null and less>0 and holder.is_visible_in_tree():
		spacer.rect_min_size.y += less
	holder.rect_min_size.y = page.rect_min_size.y
	page.rect_size.y = page.rect_min_size.y
	page.rect_size.x = 200

# Reserve the native scrollbar gutter. Fit control bounds once, keeping
# the bitmap font and slider input transforms at their original scale.
func layout_controls(page):
	for child in page.get_children():
		if not child is Control:
			continue
		var x = child.rect_position.x
		var right = min(230,x+child.rect_size.x)
		child.rect_position.x = round(x*200/230.0)
		child.rect_size.x = round(right*200/230.0)-child.rect_position.x
		if child.get_class()=="Control" and not child.rect_clip_content and child.filename.empty():
			layout_controls(child)

var bar_tabs = {}
var bar_tab = "size"

func open_bar_tab(id):
	bar_tab = id
	arrange_bar()
	sync()

# Health bar, one tab at a time. Positions are in the narrow section width.
var frame_art
var frame_note

# One line under a PNG list with the size to draw at.
func art_note(parent):
	var note = place(Label.new(),parent,5,0,219,14)
	note.clip_text = true
	note.mouse_filter = Control.MOUSE_FILTER_PASS
	hint(note)
	return note

func art_sizes():
	var s = host.settings
	var size = Vector2(s[host.position_key("width",selected_side)],s[host.position_key("height",selected_side)])
	var look = tool_pages.style
	look.size_note.text = "Best PNG size: %dx%d" % [size.x,size.y]
	look.size_note.set_meta("hint","Make your picture %d pixels wide and %d tall" % [size.x,size.y])
	var fill = host.library.texture(s.image)
	var outer = (size if fill==null else fill.get_size())+Vector2(4,4)
	frame_note.text = "Best PNG size: %dx%d" % [outer.x,outer.y]
	frame_note.set_meta("hint","Make your picture %d pixels wide and %d tall, or bigger" % [outer.x,outer.y])
	var pages = [tool_pages.timer,tool_pages.widgets,face_editor]
	for id in meters:
		pages.append(meters[id].designer)
	for page in pages:
		if page!=null and page.row!=null and page.size_note.is_visible_in_tree():
			page.art_sizes()

func arrange_bar():
	var look = tool_pages.style
	var y = 4
	buttons.shape.rect_position.y = y
	if buttons.shape.visible:
		y += 19
	var x = 5
	for id in bar_tabs:
		bar_tabs[id].rect_position = Vector2(x,y)
		bar_tabs[id].rect_size.x = 62
		bar_tabs[id].disabled = id==bar_tab
		x += 64
	y += 21
	var rows = {
		"size":[[controls.width],[controls.height],[buttons.native]],
		"frame":[[buttons.frame,look.actions.frame_tint],[frame_art],[frame_note],[look.inputs.thickness],[look.inputs.hp_gap],[picker]] if frame_art.current=="" else [[buttons.frame],[frame_art],[frame_note],[look.inputs.frame_size],[look.inputs.frame_x],[look.inputs.frame_y],[look.actions.frame_match]],
		"color":[[buttons.bar_color,buttons.prediction],[picker]]
	}
	for n in [look.actions.frame_tint,look.inputs.thickness,look.inputs.hp_gap,look.inputs.frame_size,look.inputs.frame_x,look.inputs.frame_y,look.actions.frame_match]:
		n.hide()
	picker.visible = bar_tab=="color" or (bar_tab=="frame" and frame_art.current=="")
	for id in rows:
		for row in rows[id]:
			for n in row:
				if n!=picker:
					n.visible = id==bar_tab
				if id==bar_tab:
					n.rect_position.y = y
			if id==bar_tab:
				y += 28 if row[0] in controls.values() or row[0] in look.inputs.values() else (147 if row[0]==picker else (15 if row[0]==frame_note else 19))
	bar_page.rect_min_size.y = y+2

func bar_ink():
	return "edge" if bar_tab=="frame" else active

func focus_section(id):
	if meters.has(id):
		tool_pages.items = meters[id]
		tab = "items"
	else:
		tab = id
	portrait_mode = tab=="page"

# Draw shape has nothing left to do while its shape is open on the right.
func drawing(open):
	var bar = open and tab in ["bars","style"]
	if buttons.shape.visible==bar:
		buttons.shape.visible = not bar
		arrange_bar()
	if buttons.effects_shape.visible==bar:
		buttons.effects_shape.visible = not bar
		tool_pages.style.arrange()

# One section is open at a time, unless "expand all" or "flat view" is used.
var solo = true
var spacer
func open_section(id):
	if solo and not buttons.flat.pressed:
		for other in groups:
			if other!=id and groups[other].is_expanded():
				groups[other].set_expanded(false)
	if not groups[id].is_expanded():
		groups[id].set_expanded(true)

# Leave room below the open section, so its header can sit at the top and the
# list stays still while its tabs change height.
func pad_sections():
	var room = 0
	var id = section()
	if solo and not buttons.flat.pressed and groups.has(id) and groups[id].is_expanded():
		var last = sections.get_child(sections.get_child_count()-2)
		room = max(0,scroll.rect_size.y-(last.rect_position.y+last.rect_size.y-groups[id].rect_position.y)-5)
	if spacer.rect_min_size.y!=room:
		spacer.rect_min_size.y = room

func section_pressed(id):
	if groups[id].is_expanded():
		open_section(id)
		focus_section(id)
		scroll_to_tab()
	elif section()==id:
		focus_section("")
	sync()

func hint(node):
	node.connect("mouse_entered",self,"show_tip",[node])
	node.connect("mouse_exited",self,"hide_tip")

func show_tip(node):
	if not node.has_meta("hint"):
		return
	tip_target = node
	tip.text = " "+node.get_meta("hint")+" "
	tip.rect_size = tip.get_minimum_size()
	var pos = node.rect_global_position
	tip.rect_position = Vector2(clamp(pos.x,3,636-tip.rect_size.x),pos.y-tip.rect_size.y-2 if pos.y>20 else pos.y+17)
	tip.raise()
	tip.show()

func hide_tip():
	tip.hide()
	tip_target = null

func stack_columns(page,dy):
	for child in page.get_children():
		if child is Control:
			if child.rect_position.x >= 230:
				child.rect_position += Vector2(-229,dy)
			elif child.rect_size.x > 225:
				child.rect_size.x = 220
				child.rect_position.y += dy
				child.clip_text = true
		elif child is Node2D and child.position.x >= 230:
			child.position += Vector2(-229,dy)

func scroll_to_tab():
	yield(get_tree(),"idle_frame")
	yield(get_tree(),"idle_frame")
	var id = section()
	if is_inside_tree() and groups.has(id):
		var top = groups[id].rect_position.y
		scroll.scroll_vertical = int(max(0,top))

func build_portraits():
	for side in [1,2]:
		var x = 6 if side == 1 else 236
		var k = "" if side == 1 else "2"
		button(portrait_page,"portrait_visible"+k,"Visible",x,24,106,true)
		var row = 0
		for field in ["portrait_size"]:
			var control = SliderScene.instance()
			control.label_text = "Size (%)"
			control.min_value = host.LIMITS[field][0]
			control.max_value = host.LIMITS[field][1]
			control.default_value = host.defaults()[field]
			control.step = 1
			portrait_controls[field+k] = place(control,portrait_page,x,43+row*28,218,25)
			control.connect("value_changed",self,"changed",[field+k])
			row += 1

func frame_change(i):
	if syncing:
		return
	var id = frame_looks[i][1]
	var row = host.widgets.find_meter(host.settings.meters,selected_side,"page")
	if id<0:
		if row==null:
			action("face_frame")
		face_editor.act(-id)
		return
	host.settings["portrait_frame"+("" if selected_side==1 else "2")] = id
	if row!=null:
		host.settings.meters.erase(row)
	sync()
	if row!=null:
		notice.text = "Your frame was removed. Undo brings it back"

# Like the character screen, uploading needs a name.
func name_changed(_text=""):
	buttons.upload.disabled = title.text.strip_edges().empty() or host.exchange.busy

func name_entered(_text):
	action("save")

# Apply to matches and, when named, keep it in the Manage Styles list.
func save_style():
	var page = tool_pages.styles
	var name = title.text.strip_edges()
	var result = "HUD saved. Type a name to add it to your styles."
	record_change()
	if not name.empty():
		result = host.exchange.save_local(host,name)
		host.settings.title = name
		page.current = ""
	if not host.save_settings(profiles,index):
		notice.text = "Could not save your HUD"
		return false
	before = host.settings.duplicate(true)
	page.refresh()
	sync()
	mark_saved()
	watch_changes()
	notice.text = result
	if not name.empty():
		if not result.begins_with("Saved"):
			return false
		if index==host.COUNT:
			clean_hash = host.settings.hash()
	return true

func changed(v,key):
	if syncing:
		return
	# Resetting a slider that is already there is not an edit.
	if host.settings[host.position_key(key,position_side)]==int(v):
		return
	if not key.begins_with("portrait_"):
		host.settings.native_bars = false
	host.settings[host.position_key(key,position_side)] = int(v)
	request_preview()

func recolor(col):
	if not syncing and tab == "bars":
		host.settings.native_bars = false
		if bar_ink()=="edge":
			host.settings.frame_tint = true
			tool_pages.style.actions.frame_tint.set_pressed_no_signal(true)
		host.settings[bar_ink()] = col
		preview()

func toggle_preview():
	tool_pages.styles.close_ask()
	dummy.chooser.hide()
	window.visible = not window.visible
	dummy.modulate.a = 0 if window.visible else 1
	dummy.toolbar.visible = not window.visible
	dummy.arrange()
	dragging = 0
	if window.visible:
		sync()
		scroll_to_tab()
	else:
		dummy.refresh()
		position_info()

func section():
	if tab=="items" and tool_pages.items.kind!="name":
		return tool_pages.items.kind
	return tab

func return_to_hud(manage = false):
	suspended = false
	hold_back(false)
	managing = manage
	if manage:
		tool_pages.styles.refresh()
	customization.hide()
	window.get_parent().show()
	sync()

func copy_side():
	var s = host.settings
	var other = 3-selected_side
	var a = "" if selected_side==1 else "2"
	var b = "2" if selected_side==1 else ""
	for field in ["width","height","inset","lift","portrait_x","portrait_y","portrait_frame","portrait_size","portrait_visible"]:
		s[field+b] = -s[field+a] if field=="portrait_x" else s[field+a]
	for field in ["p","end","shine"]:
		s[field+str(other)] = s[field+str(selected_side)]
	for kind in host.elements.TYPES:
		for field in ["_visible","_size","_tall","_color","_x","_y","_design","_font","_outline"]:
			if s.has(kind+a+field):
				var v = s[kind+a+field]
				s[kind+b+field] = -v if field=="_x" else v
	for r in s.meters.duplicate():
		if r.source==8:
			continue
		if r.side==other:
			s.meters.erase(r)
		else:
			var clone = r.duplicate()
			clone.x = 640-r.x
			clone.reverse = not r.reverse
			clone.side = other
			s.meters.append(clone)
	sync()
	notice.text = "Copied player settings to P"+str(other)+"."

# Turn the bar on screen into a drawing of the same shape.
func draw_bar():
	var s = host.settings
	if s.shape==3:
		return
	var w = s[host.position_key("width",selected_side)]
	var h = s[host.position_key("height",selected_side)]
	s.mask = preload("res://YourOnlyHUD/ShapeGrid.gd").from_bar(preload("res://YourOnlyHUD/Bar.gd").FILL,w,h,s.shape)
	s.shape = 3
	# The empty part of the game's bar is see-through.
	if s.hp_glass==100 and s.hp_back==host.defaults().hp_back:
		s.hp_glass = 0
	# The game leaves one pixel between the fill and its frame.
	if s.hp_gap==0:
		s.hp_gap = 1

var prompt
var saved_hash = 0
var saved_index = 0
# The working copy as it was loaded from, or saved to, the style library.
var clean_hash = 0

func mark_saved():
	saved_hash = profiles.hash()
	saved_index = index

func unsaved():
	return index!=saved_index or profiles.hash()!=saved_hash

# Loading a style replaces the working copy. True when that would lose edits.
func style_unsaved():
	var s = profiles[host.COUNT]
	if s.hash()==clean_hash:
		return false
	var mine = plain_text(s)
	for row in tool_pages.styles.rows:
		if plain_text(row.data)==mine:
			return false
	return true

func plain_text(s):
	var copy = s.duplicate(true)
	host.bridge.follow_bar(copy,host.defaults())
	copy.erase("title")
	return JSON.print(copy,"",true)

func rename_settings(value):
	record_change()
	var was = unsaved()
	host.settings.title = value
	watch_changes()
	if not was:
		mark_saved()

# Leave the editor, asking first when something is not saved.
func leave(how):
	if unsaved():
		prompt.ask(how)
	else:
		depart(how)

func depart(how):
	var native = customization if how=="native" else null
	finish(false)
	if how=="native":
		if is_instance_valid(native):
			native._on_back_button_pressed()
	elif how=="menu":
		# Match the native "go back": leave customization for the main menu.
		var global = get_node_or_null("/root/Global")
		if global != null and global.has_method("reload"):
			global.reload()

# While Character Styles is open over unsaved HUD edits, its go back asks too.
func hold_back(on):
	if not is_instance_valid(customization):
		return
	var b = customization.get_node("BackButton")
	var ours = b.is_connected("pressed",self,"leave")
	if on and not ours and b.is_connected("pressed",customization,"_on_back_button_pressed"):
		b.disconnect("pressed",customization,"_on_back_button_pressed")
		b.connect("pressed",self,"leave",["native"])
	elif not on and ours:
		b.disconnect("pressed",self,"leave")
		b.connect("pressed",customization,"_on_back_button_pressed")

func action(id):
	if id in ["undo","redo"]:
		step_history(id=="redo")
		return
	if id in ["shape","effects_shape"]:
		focus_section("bars" if id=="shape" else "style")
		draw_bar()
		host.settings.native_bars = false
		sync()
		return
	if id=="link" and can_pair():
		var bit = link_bit()
		if buttons.link.pressed:
			host.settings.links = host.settings.links | bit
			position_action("reflect")
		else:
			host.settings.links = host.settings.links & ~bit
		position_info()
		return
	if id in ["characters","manage_characters"]:
		if is_instance_valid(customization):
			tool_pages.styles.close_ask()
			suspended = true
			window.get_parent().hide()
			customization.show()
			hold_back(true)
			host.character_tab(customization,id=="manage_characters")
		else:
			finish(false)
		return
	if id in ["upload","folder","workshop"]:
		var page = tool_pages.styles
		page.action("prepare" if id=="upload" else id)
		return
	if id in ["side1","side2"]:
		selected_side = 1 if id=="side1" else 2
		position_side = selected_side
		if active!="prediction":
			active = "p"+str(selected_side)
		tool_pages.items.side = selected_side
		sync()
		return
	if id=="face_frame":
		var r = host.widgets.fresh(self,"portrait")
		r.source = 10
		r.side = selected_side
		r.reverse = r.side==2
		face_tab = "frame"
		face_editor.page = "size"
		focus_section("page")
		# A drawn frame takes the place of the one the style has.
		host.settings["portrait_frame"+("" if r.side==1 else "2")] = 1
		host.settings.meters.append(r)
		sync()
		return
	if id=="clone":
		copy_side()
		notice.text = "Copied all of P%d's settings to P%d" % [selected_side,3-selected_side]
		return

	if id in ["styles","hud"]:
		managing = id=="styles"
		if managing:
			tool_pages.styles.refresh()
		sync()
		return
	if id in ["expand","collapse","flat"]:
		if id!="flat":
			solo = id=="collapse"
		for group in groups.values():
			if id=="flat":
				group.set_flat_mode(buttons.flat.pressed)
			else:
				group.set_expanded(id=="expand")
		if id=="collapse" or (groups.has(section()) and not groups[section()].content.visible):
			focus_section("")
		sync()
		return
	if id == "copy":
		tool_pages.styles.action("save_copy")
		return
	if id == "preview":
		toggle_preview()
		return
	if id == "discard":
		leave("menu")
		return
	if id == "save":
		save_style()
		return
	if groups.has(id):
		managing = false
		open_section(id)
		focus_section(id)
		dragging = 0
	elif id.begins_with("portrait_visible"):
		host.settings[id] = buttons[id].pressed
	elif id == "reset":
		var label = host.settings.title
		var base_id = host.settings.base_hud
		host.settings = host.defaults()
		if index == host.COUNT:
			host.settings.base_hud = base_id
			host.settings.native_bars = base_id>0
		host.settings.title = label
		profiles[index] = host.settings
		sample = 78
		dummy.samples = {}
	elif id.begins_with("slot"):
		index = int(id.substr(4))
		host.settings = profiles[index]
		title.text = ""
		tool_pages.styles.current = ""
		sync()
		start_history()
		return
	elif id in ["left","right"]:
		position_side = 1 if id == "left" else 2
		selected_side = position_side
	elif id == "native":
		host.settings.native_bars = buttons.native.pressed
	elif id == "mirror":
		var s = host.settings
		if s.mirror:
			s.width2 = s.width
			s.height2 = s.height
			s.inset2 = s.inset
			s.lift2 = s.lift
		elif position_side == 2:
			s.width = s.width2
			s.height = s.height2
			s.inset = s.inset2
			s.lift = s.lift2
		s.mirror = buttons.mirror.pressed
		position_info()
	elif id in ["enabled","frame"]:
		if id != "enabled":
			host.settings.native_bars = false
		host.settings[id] = buttons[id].pressed
	else:
		active = "p"+str(selected_side) if id=="bar_color" else id
	sync()

func sync():
	syncing = true
	host.bridge.follow_bar(host.settings,host.defaults())
	hide_tip()
	buttons.copy.set_meta("hint","Saves this as a new style and keeps the old one")
	buttons.save.set_meta("hint","Uses this HUD in matches. Type a name to add it to your styles too")
	style_panel.visible = managing
	kind_row.visible = managing
	tool_pages.styles.remove.visible = managing
	if not managing:
		tool_pages.styles.close_ask()
	dock.visible = not managing
	buttons.styles.disabled = managing
	buttons.hud.disabled = not managing
	buttons.expand.disabled = buttons.flat.pressed
	buttons.collapse.disabled = buttons.flat.pressed
	buttons.side1.disabled = selected_side==1
	buttons.side2.disabled = selected_side==2
	buttons.clone.text = "Copy to P"+str(3-selected_side)
	tool_pages.items.side = selected_side
	for page in meters.values():
		page.side = selected_side
	var face_row = host.widgets.find_meter(host.settings.meters,selected_side,"page")
	show_frames()
	face_editor.row = face_row
	if face_row!=null:
		face_editor.sync()
	arrange_portrait()
	buttons.clone.disabled = tab in ["timer","widgets"]
	
	tool_pages.styles.sync()
	# Some Health bar controls belong to the Health effects page.
	if groups.bars.content.visible and not groups.style.content.visible:
		tool_pages.style.sync()
	for id in groups:
		if groups[id].content.visible and (meters.has(id) or tool_pages.has(id)):
			var page = meters[id] if meters.has(id) else tool_pages[id]
			page.sync()
	dummy.arrange()
	notice.text = ""
	if previous_tab != section():
		if not tab in ["","bars","style"]:
			inspector.set_sample(65)
		previous_tab = section()
		scroll_to_tab()
	for field in portrait_controls:
		portrait_controls[field].set_value(host.settings[field])
	for field in ["portrait_visible","portrait_visible2"]:
		buttons[field].set_pressed_no_signal(host.settings[field])
	name_changed()
	for i in range(host.COUNT):
		var slot = buttons["slot"+str(i)]
		slot.disabled = i == index
		slot.set_meta("hint",profiles[i].title)
	buttons.mirror.set_pressed_no_signal(host.settings.mirror)
	for k in controls:
		controls[k].set_value(host.settings[host.position_key(k,position_side)])
	for k in ["enabled","frame"]:
		buttons[k].set_pressed_no_signal(host.settings[k])
	buttons.prediction.disabled = active=="prediction"
	buttons.bar_color.disabled = active!="prediction"
	picker.set_color(host.settings[bar_ink()])
	syncing = false
	preview()

var pending = false
var sizing = {}
# Changes as {from, to, view}. A drag, a held arrow key, a typed text or a whole
# visit to Advanced is one step.
var past = []
var ahead = []
var known = {}
var known_hash = 0

func watch_changes():
	known = host.settings.duplicate(true)
	known_hash = known.hash()

func start_history():
	past.clear()
	ahead.clear()
	watch_changes()

func typing():
	var focus = window.get_focus_owner()
	return focus is LineEdit or focus is TextEdit

func settled():
	return not dragging and not arrows_held() and not typing() and not inspector.grid.full and not Input.is_mouse_button_pressed(BUTTON_LEFT)

func record_change():
	if host.settings.hash()==known_hash:
		return
	var from = known
	watch_changes()
	past.append({"from":from,"to":known,"view":[selected_side,tab if tab!="items" or tool_pages.items.kind=="name" else section(),tool_pages.widgets.index]})
	if past.size()>64:
		past.pop_front()
	ahead.clear()

func step_history(forward):
	record_change()
	var source = ahead if forward else past
	if source.empty():
		return
	var step = source.pop_back()
	(past if forward else ahead).append(step)
	# Keep the same dictionary. The slots and settings pages refer to it.
	var state = step["to" if forward else "from"].duplicate(true)
	for k in state:
		if k!="title":
			host.settings[k] = state[k]
	selected_side = step.view[0]
	position_side = selected_side
	if active in ["p1","p2"]:
		active = "p"+str(selected_side)
	focus_section(step.view[1])
	if groups.has(section()):
		open_section(section())
	tool_pages.widgets.index = step.view[2]
	host.elements.dirty = true
	sync()
	position_info()
	watch_changes()

func arrows_held():
	for key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		if Input.is_key_pressed(key):
			return true
	return false

func request_preview():
	pending = true

func _process(_delta):
	if suspended:
		if not is_instance_valid(customization) or not customization.is_visible_in_tree():
			customization = null
			finish(false)
		return
	if tip_target != null and not tip_target.is_visible_in_tree():
		hide_tip()
	if pending:
		preview()
	if dummy.toolbar.is_visible_in_tree():
		dummy.selection.refresh_marks()
	else:
		dummy.selection.hide()
	if settled():
		record_change()
	buttons.undo.visible = not managing
	buttons.redo.visible = not managing
	buttons.undo.disabled = past.empty()
	buttons.redo.disabled = ahead.empty()

func preview():
	pending = false
	host.elements.editing = ""
	buttons.native.set_pressed_no_signal(host.settings.native_bars)
	dummy.show_gauge()
	if tab in ["","bars","style"]:
		inspector.set_sample(sample)
	host.refresh()
	dummy.refresh()
	if window.visible:
		inspector.refresh()
	slant_switches()
	art_sizes()

# Slant fill does nothing on a shape without a slant, so its switch is gray there.
func slant_switches():
	var s = host.settings
	slant_switch(tool_pages.style.actions.hp_follow,s.mask,s[host.position_key("width",selected_side)],s[host.position_key("height",selected_side)])
	var pages = [tool_pages.timer,tool_pages.widgets,face_editor]
	for id in meters:
		pages.append(meters[id].designer)
	for page in pages:
		if page!=null and page.row!=null and page.is_visible_in_tree():
			slant_switch(page.controls.follow,page.row.mask,page.row.width,page.row.height)

func slant_switch(switch,mask,w,h):
	if not switch.is_visible_in_tree():
		return
	var key = str([mask,w,h])
	if switch.has_meta("shape") and switch.get_meta("shape")==key:
		return
	switch.set_meta("shape",key)
	switch.disabled = not preload("res://YourOnlyHUD/Paint.gd").leans(preload("res://YourOnlyHUD/ShapeGrid.gd").runs(mask,w,h),w,h)

func _exit_tree():
	if is_instance_valid(news):
		news.show()

func finish(save):
	if save and not host.save_settings(profiles,index):
		notice.text = "Could not save your HUD"
		return
	hold_back(false)
	if not save:
		host.settings = before
		host.refresh()
	host.elements.editing = ""
	host.elements.dirty = true
	if is_instance_valid(customization):
		customization.show()
	host.editor = null
	queue_free()

# Capture the target once. Repainting the controls must never change it mid-drag.
func current_hit():
	if tab in ["","style","bars"]:
		return ["bars",selected_side,null]
	if tab=="widgets":
		return ["widgets",1,tool_pages.widgets.index]
	if tab=="items":
		return ["items",selected_side,tool_pages.items.kind]
	return [tab,selected_side,null] if tab in ["timer","page"] else []

func hit_box(hit):
	if hit.empty():
		return Rect2()
	var side = hit[1]
	var d = dummy
	var pos = d.board.rect_global_position
	var s = host.settings
	if hit[0]=="bars":
		var slot = d.slots[side]
		var n = slot.bar
		if n.visible:
			var h = s[host.position_key("height",side)]
			var w = s[host.position_key("width",side)]
			return Rect2(n.get_global_transform_with_canvas().origin+Vector2(-w if side==2 else 0,-floor(h/2.0)),Vector2(w,h))
		if slot.gear:
			return Rect2(pos+Vector2(58 if side==1 else 348,18),Vector2(234,11))
		return d.get_node("%%P%dHealthBar" % side).get_global_rect()
	if hit[0]=="page" and d.portraits.centers.has(side):
		var size = d.portraits.sizes[side]
		return Rect2(d.portraits.centers[side]-size/2,size)
	var index_value = -1
	if hit[0]=="widgets" and hit[2]<s.widgets.size():
		index_value = hit[2]
	if hit[0] in ["items","timer"]:
		var kind = "timer" if hit[0]=="timer" else hit[2]
		var row = host.widgets.find_meter(s.meters,1 if kind=="timer" else side,kind)
		if row!=null:
			index_value = s.widgets.size()+s.meters.find(row)
		elif kind!="timer":
			return d.elements.boxes.get(kind+("2" if side==2 else ""),Rect2())
	if index_value>=0 and index_value<d.widgets.nodes.size():
		return d.widgets.nodes[index_value].bounds
	return Rect2()

func target(point):
	var i = dummy.widgets.hit(point)
	if i>=host.settings.widgets.size():
		var row = host.settings.meters[i-host.settings.widgets.size()]
		if row.source==8:
			return ["timer",1,null]
		if row.source==10:
			return ["page",row.side,null]
		return ["items",row.side,host.widgets.KINDS[row.source]]
	if i>=0:
		return ["widgets",host.settings.widgets[i].side,i]
	var face = dummy.portraits.hit(point)
	if face:
		return ["page",face,null]
	var kinds = ["super","burst","air","cancel","name"]
	if tab=="items":
		kinds.push_front(tool_pages.items.kind)
	var on_bar = 0
	for side in [1,2]:
		if hit_box(["bars",side,null]).has_point(point):
			on_bar = side
	if on_bar and tab=="bars":
		return ["bars",on_bar,null]
	for kind in kinds:
		var side = dummy.elements.hit(point,kind)
		if side:
			return ["items",side,kind]
	if on_bar:
		return ["bars",on_bar,null]
	return []

func bar_at(point):
	var result = target(point)
	return result[1] if not result.empty() else 0

# Position edits share one binding for dragging, keyboard and reset.
# Offsets are relative for stock elements and absolute for widget rows.
func placement(side):
	var s = host.settings
	var suffix = "" if side==1 else "2"
	var row = null
	match tab:
		"bars","style","":
			# GearHUD's own bar sits slightly off ours.
			var rest = Vector2.ZERO
			if host.bridge.active(s):
				var gear = host.bridge.bar_look()
				rest = Vector2(gear.inset,gear.lift)
			return [s,host.position_key("inset",side),host.position_key("lift",side),rest,host.LIMITS.inset,host.LIMITS.lift]
		"page":
			return [s,"portrait_x"+suffix,"portrait_y"+suffix,Vector2.ZERO,host.LIMITS.portrait_x,host.LIMITS.portrait_y]
		"items":
			var kind = tool_pages.items.kind
			row = host.widgets.find_meter(s.meters,side,kind)
			if row==null:
				return [s,kind+suffix+"_x",kind+suffix+"_y",Vector2.ZERO,[-320,320],[-300,300]]
		"timer":
			row = host.widgets.find_meter(s.meters,1,"timer")
		"widgets":
			var i = tool_pages.widgets.index
			if i<s.widgets.size():
				row = s.widgets[i]
	if row==null:
		return []
	var home = Vector2(425,108+tool_pages.widgets.index%6*23) if tab=="widgets" else host.widgets.meter_home(row.source,side,dummy.gear!=null and dummy.gear.visible)
	if tab=="timer":
		home.y = host.widgets.timer_y(row,home.y)
	return [row,"x","y",home,host.widgets.LIMITS.x,host.widgets.LIMITS.y]

func coordinates(binding):
	return Vector2(binding[0][binding[1]],binding[0][binding[2]])

func link_bit():
	if tab=="page":
		return 1
	if tab=="items":
		return 2 << host.elements.TYPES.find(tool_pages.items.kind)
	return 0

func can_pair():
	if link_bit()==0:
		return false
	return (placement(1)[1]=="x")==(placement(2)[1]=="x")

func position_info():
	var b = placement(selected_side)
	var bars = tab in ["bars","style",""]
	buttons.link.visible = can_pair()
	buttons.link.set_pressed_no_signal((host.settings.links & link_bit())!=0)
	buttons.mirror.visible = bars
	buttons.mirror.set_pressed_no_signal(host.settings.mirror)
	buttons.reflect.visible = tab=="widgets" and not b.empty()
	dummy.show_gauge()
	buttons.home.disabled = b.empty()
	var label = "Select an element"
	if not b.empty():
		var pos = coordinates(b)
		label = "P%d %s" % [selected_side,"Health" if bars else tabs[section()]]
		if tab=="timer":
			label = "Timer"
		if tab=="widgets":
			label = "Widget "+str(tool_pages.widgets.index+1)
		if bars and selected_side==2:
			pos.x = 0-pos.x
		label += "  "+str(pos)+"  "+size_text()
	dummy.msg.text = label+"  |  Edges: resize  Ctrl+Z: undo"

func set_coords(b,pos,propagate=true):
	var x = int(clamp(round(pos.x),b[4][0],b[4][1]))
	var y = int(clamp(round(pos.y),b[5][0],b[5][1]))
	if coordinates(b)==Vector2(x,y):
		return
	b[0][b[1]] = x
	b[0][b[2]] = y
	if b[1].begins_with("inset"):
		host.settings.native_bars = false
	if propagate and (host.settings.links & link_bit())!=0 and can_pair():
		set_coords(placement(3-selected_side),Vector2(640-x if b[1]=="x" else -x,y),false)
	request_preview()
	position_info()

func position_action(id):
	var b = placement(selected_side)
	if b.empty():
		return
	if id=="home":
		set_coords(b,b[3])
	elif id=="reflect":
		var pos = coordinates(b)
		pos.x = (640 if b[1]=="x" else 0)-pos.x
		set_coords(b if tab=="widgets" else placement(3-selected_side),pos,false)

func begin_drag(point):
	var hit = target(point)
	if hit.empty():
		return
	origin = point
	selected_side = hit[1]
	position_side = selected_side
	active = "p"+str(selected_side)
	focus_section(hit[0])
	if tab=="items":
		focus_section("items" if hit[2]=="name" else hit[2])
	elif tab=="widgets":
		tool_pages.widgets.index = hit[2]
	managing = false
	open_section(section())
	sync()
	position_info()
	var b = placement(selected_side)
	if b.empty():
		return
	dragging = selected_side
	offsets = coordinates(b)

# Which values the box edges change. "one" keeps the proportions of text,
# icons, portraits and rings.
func size_rule():
	var hit = current_hit()
	if hit.empty():
		return {}
	var s = host.settings
	var side = hit[1]
	var suffix = "2" if side==2 else ""
	var row = null
	match hit[0]:
		"bars":
			return {"o":s,"w":host.position_key("width",side),"h":host.position_key("height",side),"lw":host.LIMITS.width,"lh":host.LIMITS.height}
		"page":
			return {"o":s,"one":"portrait_size"+suffix,"lw":host.LIMITS.portrait_size}
		"items":
			row = host.widgets.find_meter(s.meters,side,hit[2])
			if row==null:
				var k = hit[2]+suffix
				if hit[2] in ["burst","super"]:
					return {"o":s,"w":k+"_size","h":k+"_tall","lw":[50,200],"lh":[50,200],"scale":true}
				return {"o":s,"one":k+"_size","lw":[50,200]}
		"timer":
			row = host.widgets.find_meter(s.meters,1,"timer")
		"widgets":
			if hit[2]<s.widgets.size():
				row = s.widgets[hit[2]]
	if row==null:
		return {}
	var limits = host.widgets.LIMITS
	if row.shape==3:
		return {"o":row,"one":"width","lw":[limits.width[0],120]}
	if row.shape==4:
		return {"o":row,"one":"text_size","lw":limits.text_size}
	return {"o":row,"w":"width","h":"height","lw":limits.width,"lh":limits.height}

# The edge or corner of the green box under the pointer, as a direction.
func handle_at(point):
	var box = hit_box(current_hit())
	if box.size.x<=0 or box.size.y<=0:
		return Vector2.ZERO
	box = box.grow(2)
	if not box.grow(2).has_point(point) or size_rule().empty():
		return Vector2.ZERO
	var out = Vector2.ZERO
	for i in range(2):
		var inner = 2 if box.size[i]>=16 else 1
		if point[i]<box.position[i]+inner:
			out[i] = -1
		elif point[i]>=box.end[i]-inner:
			out[i] = 1
	return out

func begin_size(point,edge):
	var rule = size_rule()
	origin = point
	sizing = {"rule":rule,"edge":edge,"box":hit_box(current_hit())}
	if rule.has("one"):
		sizing.from = Vector2.ONE*rule.o[rule.one]
	else:
		sizing.from = Vector2(rule.o[rule.w],rule.o[rule.h])
		if sizing.from.y==0:
			sizing.from.y = sizing.from.x
	position_side = selected_side
	dragging = selected_side

func move_size(event):
	var rule = sizing.rule
	var edge = sizing.edge
	var from = sizing.from
	var pull = (event.position-origin)*edge
	# Percentages follow the pointer in proportion to the box.
	var length = from
	if rule.has("one") or rule.has("scale"):
		# Hit boxes carry padding around the art, except around portraits.
		var pad = 0 if tab=="page" else (8 if rule.o.has("source") else 4)
		length = sizing.box.size-Vector2(pad,pad)
		length = Vector2(max(4,length.x),max(4,length.y))
	var grow = (length+pull)/length
	if rule.has("one") or (event.shift and edge.x!=0 and edge.y!=0):
		var both = max(grow.x,grow.y) if edge.x!=0 and edge.y!=0 else (grow.x if edge.x!=0 else grow.y)
		grow = Vector2.ONE*both
	var o = rule.o
	var next = {}
	if rule.has("one"):
		next[rule.one] = int(clamp(round(from.x*grow.x),rule.lw[0],rule.lw[1]))
		if rule.one=="text_size":
			next[rule.one] = host.widgets.even_size(o.font,next[rule.one])
	else:
		next[rule.w] = int(clamp(round(from.x*grow.x),rule.lw[0],rule.lw[1]))
		next[rule.h] = int(clamp(round(from.y*grow.y),rule.lh[0],rule.lh[1]))
	var same = true
	for k in next:
		if o[k]!=next[k] and not (o[k]==0 and next[k]==from.y):
			same = false
	if same:
		return
	if o.has("native_bars") and tab in ["","bars","style"]:
		o.native_bars = false
	var pair = linked_size()
	var rows = []
	for one in [o,pair]:
		if one!=null and one.has("source") and one.has("mask"):
			rows.append([one,host.widgets.label_y(one)])
	for k in next:
		o[k] = next[k]
		if pair!=null:
			pair[k if pair!=o else (k.replace("2","") if selected_side==2 else other_key(k))] = next[k]
	for one in rows:
		host.widgets.follow_label(one[0],one[1])
	preview()
	# Hold the opposite edge in place.
	var b = placement(selected_side)
	var now = hit_box(current_hit())
	var shift = Vector2.ZERO
	for i in range(2):
		if edge[i]>0:
			shift[i] = round(sizing.box.position[i]-now.position[i])
		elif edge[i]<0:
			shift[i] = round(sizing.box.end[i]-now.end[i])
	if not b.empty() and shift!=Vector2.ZERO:
		if b[1].begins_with("inset") and selected_side==2:
			shift.x = -shift.x
		set_coords(b,coordinates(b)+shift)
		preview()
	position_info()

func other_key(k):
	return k+"2" if k.begins_with("portrait") else k.replace("_","2_")

# Linked sides resize together when both are the same kind of element.
func linked_size():
	if (host.settings.links & link_bit())==0 or not can_pair():
		return null
	if tab=="items":
		var row = host.widgets.find_meter(host.settings.meters,3-selected_side,tool_pages.items.kind)
		if row!=null:
			return row
	return host.settings

func size_text():
	var rule = size_rule()
	if rule.empty():
		return ""
	if rule.has("one"):
		return str(rule.o[rule.one])+("%" if rule.one.find("_size")>0 and rule.one!="text_size" else "")
	var tall = rule.o[rule.h]
	var wide = rule.o[rule.w]
	var unit = "%" if rule.has("scale") else ""
	return str(wide)+unit+" x "+str(tall if tall>0 else wide)+unit

func move_drag(event):
	if not sizing.empty():
		move_size(event)
		return
	var delta = event.position-origin
	if tab=="bars" and dragging==2:
		delta.x = -delta.x
	var grid = 4 if event.shift else 1
	set_coords(placement(dragging),(offsets+delta).snapped(Vector2.ONE*grid))

func nudge(event):
	if event.control:
		if event.scancode in [KEY_Z,KEY_Y]:
			get_tree().set_input_as_handled()
			step_history(event.shift or event.scancode==KEY_Y)
		return
	var directions = {KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}
	if not directions.has(event.scancode):
		return
	var b = placement(selected_side)
	if b.empty():
		return
	get_tree().set_input_as_handled()
	var step = directions[event.scancode]
	if b[1].begins_with("inset") and selected_side==2:
		step.x = -step.x
	set_coords(b,coordinates(b)+step*(4 if event.shift else 1))

func _input(event):
	if suspended or prompt.visible:
		return
	if window.visible and event is InputEventMouseButton and event.pressed and typing():
		var focus = window.get_focus_owner()
		if not focus.get_global_rect().has_point(event.position):
			focus.release_focus()
	if window.visible and event is InputEventKey and event.pressed and event.control and event.scancode in [KEY_Z,KEY_Y] and not managing and settled():
		get_tree().set_input_as_handled()
		step_history(event.shift or event.scancode==KEY_Y)
		return
	if event is InputEventKey and event.pressed and not dragging and dummy.toolbar.is_visible_in_tree() and not dummy.chooser.visible:
		nudge(event)
		return
	# Several native sections may be open. Target the inspector without
	# rebuilding the layout or moving a slider during pointer capture.
	if dock.is_visible_in_tree() and not inspector.grid.full and event is InputEventMouseButton and event.button_index==BUTTON_LEFT and event.pressed and scroll.get_global_rect().has_point(event.position):
		for id in groups:
			var content = groups[id].content
			if content.is_visible_in_tree() and content.get_global_rect().has_point(event.position) and id!=section():
				focus_section(id)
				previous_tab = id
				buttons.clone.disabled = tab in ["timer","widgets"]
				preview()
				break
	# A tab change or a moving Control can break GUI mouse capture. Once
	# started on the canvas, track pointer coordinates until button-up.
	if not dragging:
		return
	if event is InputEventMouseMotion and event.button_mask & BUTTON_MASK_LEFT:
		move_drag(event)
	elif event is InputEventMouseButton and event.button_index == BUTTON_LEFT:
		if not event.pressed:
			move_drag(event)
		dragging = 0
		sizing = {}

func on_canvas_input(event,root):
	if window.visible or suspended:
		return
	if event is InputEventMouseButton and event.button_index==BUTTON_LEFT:
		if event.pressed:
			var edge = handle_at(event.position)
			if edge!=Vector2.ZERO:
				begin_size(event.position,edge)
			else:
				begin_drag(event.position)
		root.accept_event()
	elif event is InputEventMouseMotion:
		var edge = sizing.edge if not sizing.empty() else (Vector2.ZERO if dragging else handle_at(event.position))
		if edge!=Vector2.ZERO:
			root.mouse_default_cursor_shape = Control.CURSOR_VSIZE if edge.x==0 else (Control.CURSOR_HSIZE if edge.y==0 else (Control.CURSOR_FDIAGSIZE if edge.x==edge.y else Control.CURSOR_BDIAGSIZE))
			return
		root.mouse_default_cursor_shape = Control.CURSOR_MOVE if dragging or bar_at(event.position) else Control.CURSOR_ARROW

func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_FOCUS_OUT:
		dragging = 0
		sizing = {}
