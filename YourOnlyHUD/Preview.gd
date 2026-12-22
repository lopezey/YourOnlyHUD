extends Control
# A display-only scene. Only the selected fighters are instantiated, off-tree,
# to read their textures. Never start a game or run a fighter's state machine.
var editor
var host
var board
var gear
var edit
var selection
var toolbar
var picks = {}
var chooser
var search
var results
var choosing = 1
var names = {}
var sprites = {}
var widgets = preload("res://YourOnlyHUD/Widgets.gd").new()
var portraits = preload("res://YourOnlyHUD/Portraits.gd").new()
var elements = preload("res://YourOnlyHUD/Elements.gd").new()
var slots = {}
var native = []
var roster = []
var msg
var counts = {}
var hp = 78
var slider
# The slider shows and sets the value of the selected element, for both players.
# What has not been touched here keeps the sample the preview starts with.
const GAUGES = {"hp":"HP","burst":"Burst","super":"Super","air":"Air","cancel":"Cancels","level":"Level","combo":"Combo","damage":"Damage","timer":"Time"}
const SOURCES = ["hp","burst","super","air","cancel","level","combo","damage","timer"]
var samples = {}
var gauge_name

var preview_bar = preload("res://YourOnlyHUD/Bar.gd")
var css

func put(n,x,y,w,h,parent=null):
	if parent == null:
		parent = board
	parent.add_child(n)
	n.set_anchors_and_margins_preset(Control.PRESET_TOP_LEFT)
	n.rect_position = Vector2(x,y)
	n.rect_size = Vector2(w,h)
	if not parent == toolbar:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n

func register(n,id):
	n.name = id
	n.owner = self
	n.unique_name_in_owner = true

func text(caption,x,y,w,parent=null):
	var l = Label.new()
	l.text = caption
	l.align = Label.ALIGN_CENTER
	return put(l,x,y,w,14,parent)

func copy_item(id,x,y,w,h):
	var src = host.main.get_node("%"+id)
	var n = src.duplicate(0)
	for child in n.get_children():
		child.free()
	n.visible = true
	n.modulate = Color.white
	n.self_modulate = Color.white
	n.rect_min_size = Vector2.ZERO
	put(n,x,y,w,h)
	register(n,id)
	native.append(n)
	return n

func build(ui):
	editor = ui
	host = ui.host
	theme = preload("res://theme.tres")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_margins_preset(Control.PRESET_WIDE)
	var background = PanelContainer.new()
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	VisualServer.canvas_item_set_z_index(background.get_canvas_item(),-12)
	background.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	board = Control.new()
	VisualServer.canvas_item_set_z_index(board.get_canvas_item(),-6)
	add_child(board)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.rect_position = ((get_viewport_rect().size-Vector2(640,360))/2).floor()
	board.rect_size = Vector2(640,360)
	toolbar = put(Panel.new(),0,326,640,34)
	toolbar.mouse_filter = Control.MOUSE_FILTER_STOP
	css = host.main.get_node_or_null("%CharacterSelect")
	for id in Global.name_paths:
		roster.append(id)
	if css != null and "name_to_index" in css:
		for id in css.name_to_index:
			if not roster.has(id):
				roster.append(id)
	var floor_line = HSeparator.new()
	put(floor_line,0,207,640,3)
	var clock = text("3600",300,23,40)
	var notice = text("NEUTRAL",295,32,50)
	native.append(notice)
	register(notice,"NeutralLabel")
	native.append(clock)
	register(clock,"Timer")
	for side in [1,2]:
		var x = 6 if side == 1 else 162
		text("P"+str(side),x,2,23,toolbar)
		var pick = put(Button.new(),x+24,2,125,16,toolbar)
		pick.clip_text = true
		pick.connect("pressed",self,"show_choices",[side])
		picks[side] = pick
		var sprite = Sprite.new()
		board.add_child(sprite)
		sprite.flip_h = side == 2
		sprites[side] = sprite
		var tag = "P%d" % side
		var left = side == 1
		var bar = copy_item(tag+"HealthBar",71 if left else 341,19,228 if left else 229,19)
		bar.max_value = 100
		var label = copy_item(tag+"Username",62 if left else 343,6,235,11)
		label.text = ""
		label.add_color_override("font_color",Color.white)
		var bx = 199 if left else 341
		var burst = copy_item(tag+"BurstMeter",bx,36,100,16)
		burst.ratio = 1.0
		var ready = host.main.get_node("%"+tag+"BurstMeter/ReadyLabel").duplicate(0)
		put(ready,33,-2,34,11,burst)
		ready.visible = true
		ready.text = "BURST!!"
		var meter = copy_item("Active"+tag+"SuperMeter",bx,43,100,20)
		meter.ratio = 0.65
		meter.texture_progress = preload("res://ui/super_ready_small.tres")
		var level = host.main.get_node("%Active"+tag+"SuperMeter").get_child(0).duplicate(0)
		put(level,67 if left else 15,5,21,6,meter)
		var number = copy_item("Active"+tag+"NumSupers",283 if left else 333,37,24,23)
		number.material = null
		number.texture = preload("res://ui/SuperLevels/super_level3.png")
		var air = copy_item(tag+"AirMovementLabel",73 if left else 515,31,52,11)
		air.text = "Air Options"
		var cancels = put(Label.new(),131 if left else 441,33,68,11)
		cancels.text = "Free Cancels"
		native.append(cancels)
		var feint = put(Control.new(),3,9,62,16,cancels)
		register(feint,tag+"FeintDisplay")
		counts[side] = {"air":1,"cancel":2}
		var face = TextureRect.new()
		face.expand = true
		face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		face.flip_h = not left
		put(face,37 if left else 571,19,32,32)
		register(face,tag+"Portrait")
		var custom = preview_bar.new()
		board.add_child(custom)
		board.move_child(custom,0)
		custom.scale.x = 1 if left else -1
		slots[side] = {"bar":custom,"gear":false}
	if host.bridge.installed():
		var packed = load("res://GearHUD/hud/Hud.tscn")
		if packed != null:
			gear = packed.instance()
			board.add_child(gear)
			board.move_child(gear,0)
			gear.hide()
	chooser = put(Panel.new(),5,-207,210,205,toolbar)
	chooser.hide()
	search = put(LineEdit.new(),3,3,178,17,chooser)
	search.mouse_filter = Control.MOUSE_FILTER_STOP
	search.placeholder_text = "Search fighters"
	search.connect("text_changed",self,"filter_roster")
	var close = put(Button.new(),184,3,23,17,chooser)
	close.mouse_filter = Control.MOUSE_FILTER_STOP
	close.text = "X"
	close.connect("pressed",chooser,"hide")
	results = put(ItemList.new(),3,23,204,179,chooser)
	results.mouse_filter = Control.MOUSE_FILTER_STOP
	results.connect("item_selected",self,"pick_row")
	selection = preload("res://YourOnlyHUD/Selection.gd").new()
	board.add_child(selection)
	selection.setup(editor)
	msg = text("",4,18,340,toolbar)
	editor.button(toolbar,"link","Mirror",346,19,74,true)
	editor.buttons.link.focus_mode = Control.FOCUS_NONE
	editor.button(toolbar,"mirror","Mirror",346,19,74,true)
	for item in [["home","Reset position",527,107],["reflect","Flip position",424,101]]:
		var control = put(Button.new(),item[2],19,item[3],14,toolbar)
		control.text = item[1]
		control.connect("pressed",editor,"position_action",[item[0]])
		editor.buttons[item[0]] = control
	for id in ["home","reflect","mirror"]:
		editor.buttons[id].focus_mode = Control.FOCUS_NONE
	gauge_name = text("HP",312,3,42,toolbar)
	slider = put(HSlider.new(),356,3,158,14,toolbar)
	slider.value = hp
	slider.connect("value_changed",self,"change_value")
	edit = put(Button.new(),527,2,107,16,toolbar)
	edit.text = "Edit HUD"
	edit.connect("pressed",editor,"toggle_preview")
	for side in [1,2]:
		var i = roster.find(host.preview_names[side])
		choose(i if i >= 0 else min(side-1,roster.size()-1),side)
	toolbar.raise()
	chooser.raise()
	# Native controls in the stage never intercept pointer drags.
	for child in board.get_children():
		if child != toolbar:
			ignore_input(child)
	toolbar.show()
	arrange()

func arrange():
	for side in sprites:
		if editor.window != null and not editor.window.visible:
			sprites[side].position.x = 194 if side==1 else 446
		elif editor.tab=="styles":
			sprites[side].position.x = 526 if side==1 else 603
		else:
			sprites[side].position.x = 340 if side==1 else 535

func ignore_input(node):
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		ignore_input(child)

func caption(id):
	return css.getCharName(id) if css != null and css.has_method("getCharName") else id

func show_choices(side):
	choosing = side
	chooser.rect_position.x = 6 if side == 1 else 162
	search.text = ""
	filter_roster("")
	chooser.show()
	search.grab_focus()

func filter_roster(query):
	results.clear()
	for i in range(roster.size()):
		var title = caption(roster[i])
		if query.empty() or title.findn(query) >= 0:
			results.add_item(title)
			results.set_item_metadata(results.get_item_count()-1,i)

func pick_row(row):
	var i = results.get_item_metadata(row)
	chooser.hide()
	choose(i,choosing)

func choose(i,side):
	if i < 0:
		return
	var id = roster[i]
	if not Global.name_paths.has(id) and css != null and css.name_to_index.has(id):
		if css.currentlyLoading or not css.loads_settled():
			msg.text = "Characters are still loading."
			return
		# The synchronous loader leaves finalization to its caller. Release
		# its busy flag without invoking CSS selection or network callbacks.
		var old = [css.curFighter,css.curModFolder,css.curBttName,css.loadingText]
		css.loadListChar(css.name_to_index[id])
		css.loadingLabel_stop()
		css.currentlyLoading = false
		css.curFighter = old[0]
		css.curModFolder = old[1]
		css.curBttName = old[2]
		css.loadingText = old[3]
	if not Global.name_paths.has(id):
		msg.text = "Unable to load "+id
		return
	var scene = load(Global.name_paths[id])
	if not scene is PackedScene:
		msg.text = "Could not preview "+caption(id)
		return
	var actor = scene.instance()
	if actor == null:
		return
	var face = get_node("%%P%dPortrait" % side)
	face.texture = actor.get("character_portrait")
	for kind in ["air","cancel"]:
		var value = actor.get("num_air_movements" if kind == "air" else "num_feints")
		var count = int(clamp(value,0,10)) if value != null else counts[side][kind]
		counts[side][kind] = count
		var most = count
		if kind == "air":
			counts[side].max_air = count
			if count > 1 and actor.get("lose_one_air_option_in_neutral"):
				count -= 1
				counts[side].air = count
		var holder = get_node("%%P%dAirMovementLabel" % side) if kind == "air" else get_node("%%P%dFeintDisplay" % side)
		for child in holder.get_children():
			child.free()
		for j in range(most):
			var dx = (41-j*14 if kind == "air" else j*14)
			if side == 2:
				dx = int(holder.rect_size.x)-dx-12
			var icon = put(TextureRect.new(),dx,12 if kind == "air" else 2,12,12,holder)
			icon.texture = preload("res://ui/HUD/air_movement.png") if kind == "air" else preload("res://ui/HUD/feint.png")
	var color = Color("aca2ff") if side == 1 else Color("ff7a81")
	face.material = ShaderMaterial.new()
	face.material.shader = preload("res://characters/BaseChar.gdshader")
	face.material.set_shader_param("color",color)
	face.material.set_shader_param("extra_replace_color_1",actor.get("extra_color_1"))
	face.material.set_shader_param("extra_replace_color_2",actor.get("extra_color_2"))
	for param in ["use_outline","use_extra_color_1","use_extra_color_2"]:
		face.material.set_shader_param(param,false)
	var source = actor.get_node_or_null("Flip/Sprite")
	var art = null
	if source is AnimatedSprite and source.frames != null:
		var frames = source.frames
		var anims = frames.get_animation_names()
		if not anims.empty():
			var anim = "Wait" if frames.has_animation("Wait") else anims[0]
			if frames.get_frame_count(anim) > 0:
				art = frames.get_frame(anim,0)
	if art == null:
		art = actor.get("character_portrait2")
	if art == null:
		art = face.texture
	var sprite = sprites[side]
	sprite.texture = art
	sprite.material = face.material
	if art != null:
		var factor = min(1.0,115.0/max(art.get_width(),art.get_height()))
		sprite.scale = Vector2.ONE*factor
		var bottom = art.get_height()/2.0 + 16
		var pixels = art.get_data()
		if pixels != null and pixels.is_compressed():
			pixels.decompress()
		if pixels != null and not pixels.empty() and not pixels.is_compressed() and pixels.get_width()*pixels.get_height() <= 512*512:
			pixels.lock()
			var found = false
			for y in range(pixels.get_height()-1,-1,-1):
				for x in range(pixels.get_width()):
					if pixels.get_pixel(x,y).a > 0.4:
						bottom = (y+1)*float(art.get_height())/pixels.get_height()
						found = true
						break
				if found:
					break
			pixels.unlock()
		sprite.position = Vector2(194 if side == 1 else 446,208-round((bottom-art.get_height()/2.0)*factor))
	actor.free()
	names[side] = caption(id)
	host.preview_names[side] = id
	picks[side].text = names[side]+"  >"
	get_node("%%P%dUsername" % side).text = names[side]
	msg.text = "Drag a HUD element to move it. Hold Shift to snap."
	if editor.inspector!=null:
		arrange()
		editor.preview()
		if toolbar.visible:
			editor.position_info()

func gauge():
	if editor.managing:
		return "hp"
	var id = ""
	match editor.tab:
		"items":
			id = editor.tool_pages.items.kind
		"timer":
			id = "timer"
		"widgets":
			var i = editor.tool_pages.widgets.index
			var rows = host.settings.widgets
			if i<rows.size() and rows[i].source<SOURCES.size():
				id = SOURCES[rows[i].source]
	return id if GAUGES.has(id) else "hp"

func reading(id):
	if id=="hp":
		return editor.sample
	if samples.has(id):
		return samples[id]
	var mine = counts[editor.selected_side]
	match id:
		"super":
			return 65
		"air":
			return round(100.0*mine.air/max(1,mine.max_air))
		"combo":
			return 60
	return 100

func show_gauge():
	var id = gauge()
	gauge_name.text = GAUGES[id]
	slider.set_block_signals(true)
	slider.value = reading(id)
	slider.set_block_signals(false)

func change_value(value):
	var id = gauge()
	if id=="hp":
		change_hp(value)
		return
	samples[id] = value
	editor.request_preview()

# A charge count at the slider's position, or the usual one.
func charges(id,usual,most):
	return int(round(samples[id]*most/100.0)) if samples.has(id) else usual

func change_hp(value):
	hp = value
	editor.sample = value
	editor.request_preview()

func refresh():
	if not names.has(1) or not names.has(2):
		return
	# Release overrides before hiding their parent. Otherwise the renderer
	# remembers the hidden state when switching back to a stock style.
	elements.clear()
	var s = host.settings
	var use_gear = gear != null and host.bridge.adapter.enabled
	var custom = s.enabled and not s.native_bars
	for n in native:
		n.visible = not use_gear
	var ticks = int(round(samples.get("timer",100)*36))
	get_node("%Timer").text = str(ticks)
	var burst = samples.get("burst",100)/100.0
	var super_ratio = samples.get("super",65)/100.0
	var state = {"ticks":ticks,"watching":false,"floor_y":284.0}
	for side in [1,2]:
		var left = side == 1
		var face = get_node("%%P%dPortrait" % side)
		face.rect_position = Vector2(37 if left else 571,19)
		var bar = get_node("%%P%dHealthBar" % side)
		bar.visible = not use_gear and not custom
		bar.value = editor.sample
		var hp_ratio = editor.sample/100.0
		var air = charges("air",counts[side].air,counts[side].max_air)
		var cancels = charges("cancel",counts[side].cancel,counts[side].cancel)
		var meter = get_node("%%P%dBurstMeter" % side)
		meter.ratio = burst
		meter.get_child(0).visible = burst>=1
		get_node("%%ActiveP%dSuperMeter" % side).ratio = super_ratio
		var icons = get_node("%%P%dAirMovementLabel" % side).get_children()
		for i in range(icons.size()):
			icons[i].visible = i<air
		icons = get_node("%%P%dFeintDisplay" % side).get_children()
		for i in range(icons.size()):
			icons[i].visible = i<cancels
		state[side] = {"hp":hp_ratio,"trail":hp_ratio,"predicted":-1.0,"panel_top":274.0,"armor":0,"burst_ready":burst>=1,"burst_enabled":true,"burst":burst,"level":2,"super":super_ratio,"cancels":cancels,"cancels_max":counts[side].cancel,"air":air,"air_max":counts[side].max_air,"air_bar":-1.0,"hp_text":"","name":names[side],"name_color":null,"combo":0,"combo_damage":0,"extra":{5:samples.get("level"),6:samples.get("combo"),7:samples.get("damage")}}
		var item = slots[side].bar
		slots[side].gear = use_gear
		item.visible = custom
		var w = s[host.position_key("width",side)]
		var dx = (58 if use_gear else 71)+round(((234 if use_gear else 228)-w)/2.0)+s[host.position_key("inset",side)]
		var x = dx if left else (640 if use_gear else 641)-dx
		item.position = Vector2(x,(22 if use_gear else 28)+s[host.position_key("lift",side)])
		item.configure(s,side,host.library.texture(s.image),host.library.texture(s.frame_image))
		item.values(hp_ratio,min(1.0,hp_ratio+0.12),-1)
		if gear != null:
			gear.get_node("P%d/Health" % side).visible = not custom
	if gear != null:
		gear.visible = use_gear
		if use_gear:
			gear.show_state(state,true,0.0)
	if use_gear:
		for side in [1,2]:
			var suffix = "" if side == 1 else "2"
			if elements.custom(s,"air"+suffix) or elements.custom(s,"cancel"+suffix):
				get_node("%%P%dAirMovementLabel" % side).show()
				get_node("%%P%dFeintDisplay" % side).get_parent().show()
	elements.dirty = true
	elements.editing = "all"
	if s.enabled:
		portraits.update(self,gear,s)
		elements.update(self,gear,s,slots,state)
		for side in [1,2]:
			var suffix = "" if side == 1 else "2"
			if use_gear:
				for kind in ["air","cancel"]:
					var k = kind+suffix
					if s[k+"_visible"] and not elements.boxes.has(k):
						var center = gear.get_node("P%d" % side).get_global_transform_with_canvas().xform(Vector2(101 if kind=="air" else 163,43))
						elements.boxes[k] = Rect2(center-Vector2(28,13),Vector2(56,26))
			else:
				for kind in ["super","burst"]:
					var k = kind+suffix
					if elements.boxes.has(k) and s[k+"_design"]==0:
						var rect = elements.boxes[k]
						rect.position.y -= 1
						rect.size.y = 14*elements.stretch(s,k).y
						elements.boxes[k] = rect
			var key = "name"+suffix
			if elements.boxes.has(key):
				var rect = elements.boxes[key]
				var w = min(rect.size.x,8+names[side].length()*7*s[key+"_size"]/100.0)
				if side==2:
					rect.position.x += rect.size.x-w
				rect.size.x = w
				elements.boxes[key] = rect
		widgets.library = host.library
		widgets.refresh(board,s.widgets,null,state,s.meters,portraits.centers)
	else:
		portraits.clear()
		widgets.clear()
		elements.clear()
