extends Node
const Bar = preload("res://YourOnlyHUD/Bar.gd")
const Editor = preload("res://YourOnlyHUD/Editor.gd")
const PATH = "user://your_only_hud.cfg"
const LIMITS = {"width":[100,240],"height":[8,28],"inset":[-70,420],"lift":[-25,290],"portrait_size":[25,300],"portrait_x":[-320,320],"portrait_y":[-40,300]}
const COUNT = 4
var bridge = preload("res://YourOnlyHUD/Gear.gd").new()
var exchange = preload("res://YourOnlyHUD/Exchange.gd").new()
var widgets = preload("res://YourOnlyHUD/Widgets.gd").new()
var elements = preload("res://YourOnlyHUD/Elements.gd").new()
var library = preload("res://YourOnlyHUD/Presets.gd").new()
var selected = 0
var portraits = preload("res://YourOnlyHUD/Portraits.gd").new()
var settings
var preview_names = {1:"Ninja",2:"Cowboy"}
var editor
var slots = {}
var main

func _init(_loader = ModLoader):
	pass

func defaults():
	var data = {"enabled":true,"p1":Color("ac9cff"),"p2":Color("ff7676"),"prediction":Color("ef3232"),"frame":true,"trail":true,"trail_color":Color("c44141"),"width":228,"height":19,"inset":0,"lift":0,"inset2":0,"lift2":0,"mirror":true}
	for k in ["","2"]:
		data["portrait_frame"+k] = 0
		data["portrait_size"+k] = 100
		data["portrait_visible"+k] = true
		data["portrait_x"+k] = 0
		data["portrait_y"+k] = 0
	data.merge({"gradient":false,"end1":Color("ffe277"),"end2":Color("ff934a"),"shape":0,"thickness":1,"edge":Color.white,"frame_tint":false,"pulse":false,"threshold":25,"healing":false,"decay":0,"image":"","frame_image":"","frame_size":100,"frame_x":0,"frame_y":0})
	data.merge({"pulse_tint":false,"pulse_frame":false,"pulse_color":Color("ff6e1c"),"frame_glow":Color("ff3848")})
	data.merge({"hp_light":0,"hp_gap":0,"hp_glass":100,"hp_follow":true,"hp_back":Color("10171e"),"shine1":Color("d8d0ff"),"shine2":Color("ffc4c4"),"low_tint":false,"low_color":Color("ff8a1c")})
	data.width2 = data.width
	data.height2 = data.height
	data.mask = preload("res://YourOnlyHUD/ShapeGrid.gd").START
	data.links = 0
	data.widgets = []
	data.meters = []
	return bridge.defaults(elements.defaults(data))

func bounds(key):
	if key == "base_hud":
		return [0,2]
	if key in ["end1","end2","shine1","shine2"]:
		return null
	var field = key.replace("2","")
	if LIMITS.has(field):
		return LIMITS[field]
	if field == "frame_size":
		return [10,400]
	if field in ["frame_x","frame_y"]:
		return [-200,200]
	if field.ends_with("_tall"):
		return [0,200]
	if field.ends_with("_size"):
		return [50,200]
	if field.ends_with("_x"):
		return [-320,320]
	if field.ends_with("_y"):
		return [-300,300]
	if field == "portrait_frame":
		return [0,3]
	if field.ends_with("_design"):
		return [0,2]
	if field.ends_with("_font"):
		return [0,3]
	if field.ends_with("_outline"):
		return [0,3]
	return {"links":[0,63],"shape":[0,3],"thickness":[1,3],"threshold":[5,80],"decay":[0,3000],"hp_light":[0,8],"hp_gap":[0,4],"hp_glass":[0,100]}.get(field)

func position_key(key, side):
	if side == 2 and not settings.mirror and key in ["inset","lift","width","height"]:
		return key + "2"
	return key

func read_presets():
	var cfg = ConfigFile.new()
	cfg.load(PATH)
	var profiles = []
	for index in range(COUNT+1):
		# The original single layout becomes the first preset.
		var section = "bars" if index == 0 else "bars" + str(index + 1)
		var data = defaults()
		for key in data:
			var v = cfg.get_value(section,key,data[key])
			if typeof(v) != typeof(data[key]):
				continue
			if key=="mask" and not preload("res://YourOnlyHUD/ShapeGrid.gd").valid(v):
				continue
			if key in ["widgets","meters"]:
				if widgets.valid(v,key=="meters"):
					data[key] = v
				continue
			var limit = bounds(key)
			data[key] = int(clamp(v,limit[0],limit[1])) if limit != null else v
		for field in ["width","height"]:
			if not cfg.has_section_key(section,field+"2"):
				data[field+"2"] = data[field]
		# Bars saved before slanted fills keep their straight fill edge.
		if cfg.has_section(section) and not cfg.has_section_key(section,"hp_follow"):
			data.hp_follow = false
		var title = cfg.get_value(section,"title","Preset " + str(index + 1))
		data.title = title.left(18) if title is String else "Preset " + str(index + 1)
		profiles.append(data)
	if not cfg.has_section("bars"):
		profiles[COUNT].base_hud = 1
		profiles[COUNT].native_bars = true
		profiles[COUNT].title = "Default"
	var current = cfg.get_value("editor","selected",COUNT)
	if typeof(current) != TYPE_INT or current < 0 or current > COUNT:
		current = 0
	return {"profiles":profiles,"selected":current}

func read_settings():
	var saved = read_presets()
	return saved.profiles[saved.selected]

func _ready():
	pause_mode = PAUSE_MODE_PROCESS
	process_priority = 200
	var saved = read_presets()
	selected = saved.selected
	settings = saved.profiles[selected]
	widgets.library = library

func save_settings(profiles,index):
	var cfg = ConfigFile.new()
	for i in range(COUNT+1):
		var section = "bars" if i == 0 else "bars" + str(i + 1)
		for key in profiles[i]:
			cfg.set_value(section,key,profiles[i][key])
	cfg.set_value("editor","selected",index)
	# The old settings stay until the new ones are written.
	if cfg.save(PATH+".tmp") != OK or Directory.new().rename(PATH+".tmp",PATH) != OK:
		return false
	selected = index
	return true

func refresh():
	bridge.apply(settings)
	elements.dirty = true
	widgets.version += 1
	for side in slots:
		var slot = slots[side]
		if is_instance_valid(slot.bar):
			slot.bar.configure(settings,side,library.texture(settings.image),library.texture(settings.frame_image))

func install_menu():
	var screen = main.get_node_or_null("%CustomizationScreen")
	if screen == null:
		return
	var row = screen.get_node_or_null("HBoxContainer")
	if row == null or row.has_node("HUDStyles"):
		return
	var current = Button.new()
	current.name = "CharacterStyles"
	current.text = "Character Styles"
	current.disabled = true
	row.add_child(current)
	row.move_child(current,0)
	var b = Button.new()
	b.name = "HUDStyles"
	b.text = "HUD Styles"
	b.connect("pressed",self,"open_editor")
	row.add_child(b)
	row.move_child(b,1)
	# Keep native character management and HUD management in their own contexts.
	var manage = row.get_node("ManageStylesButton")
	manage.toggle_mode = false
	manage.connect("pressed",self,"character_tab",[screen,true])
	current.connect("pressed",self,"character_tab",[screen,false])
	install_kind_switch(screen)

# Manage Styles gets a Character / HUD switch above the style list, so either
# library can be browsed without leaving the manage view.
func install_kind_switch(screen):
	var panel = screen.get_node_or_null("ListPanel")
	if panel == null or screen.has_node("ManageKind"):
		return
	var kind = kind_switch(screen,true)
	kind.get_node("HUD").connect("pressed",self,"open_editor",[true])
	panel.rect_position.y = 45
	panel.rect_size.y = 310
	var list_scroll = panel.get_node_or_null("ListScrollContainer")
	if list_scroll != null:
		list_scroll.rect_size.y = 310
	kind.hide()

func kind_switch(parent,character):
	var kind = HBoxContainer.new()
	kind.name = "ManageKind"
	parent.add_child(kind)
	kind.set_anchors_and_margins_preset(Control.PRESET_TOP_LEFT)
	kind.rect_position = Vector2(7,27)
	kind.rect_size = Vector2(207,15)
	kind.add_constant_override("separation",2)
	for id in ["Character","HUD"]:
		var b = Button.new()
		b.name = id
		b.text = id + " styles"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = (id == "Character") == character
		kind.add_child(b)
	return kind

func character_tab(screen,manage):
	var row = screen.get_node("HBoxContainer")
	row.get_node("CharacterStyles").disabled = not manage
	row.get_node("ManageStylesButton").disabled = manage
	screen._on_manage_styles_pressed(manage)
	if screen.has_node("ManageKind"):
		screen.get_node("ManageKind").visible = manage

func open_editor(manage = false):
	var screen = main.get_node("%CustomizationScreen")
	if screen.get_node("HBoxContainer/ManageStylesButton").disabled:
		character_tab(screen,false)
	if is_instance_valid(editor) and editor.suspended:
		editor.return_to_hud(manage)
		return
	if not is_instance_valid(editor) and is_instance_valid(main):
		editor = Editor.new()
		editor.host = self
		editor.managing = manage
		add_child(editor)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE and is_instance_valid(editor) and not editor.suspended:
		get_tree().set_input_as_handled()
		var ask = editor.tool_pages.styles.ask
		if editor.prompt.visible:
			editor.prompt.hide()
		elif ask != null and ask.visible:
			ask.hide()
		elif editor.inspector.grid.full:
			editor.inspector.grid.set_mode(true)
		elif not editor.window.visible:
			editor.toggle_preview()
		else:
			editor.leave("close")

# Too faint to see, but not quite zero. If it changed, somebody else hid or
# showed the part since then and it is no longer ours to restore.
const UNSEEN = Color(1,1,1,0.0005)

func release(side):
	elements.dirty = true
	if not slots.has(side):
		return
	var slot = slots[side]
	for item in slot.hidden:
		if is_instance_valid(item[0]) and item[0].self_modulate.is_equal_approx(UNSEEN) and item[0].self_modulate.a > 0:
			item[0].self_modulate = item[1]
	if is_instance_valid(slot.bar):
		slot.bar.hide()
		slot.bar.queue_free()
	slots.erase(side)

# What the game's own health bars look like before any fighter touches them.
var stock = {}
# Sides where the fighter brings its own HUD. Ours stays off there.
var own = {1:false,2:false}

func learn_stock():
	stock.clear()
	own = {1:false,2:false}
	for side in [1,2]:
		var bar = main.get_node_or_null("%%P%dHealthBar" % side) if is_instance_valid(main) else null
		if bar == null:
			continue
		stock[side] = {"looks":[bar.texture_over],"parts":bar.get_children(),"left":[],"burst":true}
	last_seen = {}
	match_id = 0

# Some fighters never take down what they put on the health bar. What was there
# before a match belongs to an earlier fighter, so it says nothing about this one.
var last_seen = {}
var match_id = 0

func note_leftovers():
	var id = main.game.get_instance_id() if is_instance_valid(main.game) else 0
	# During a match a look now and then is enough.
	if id == match_id and Engine.get_idle_frames()%10 != 0:
		return
	if id != match_id and last_seen.size() == 2 and last_seen[1].changed != last_seen[2].changed:
		var who = last_seen[1 if last_seen[1].changed else 2].key
		if who != "":
			bringers[who] = true
	for side in stock:
		var bar = main.get_node_or_null("%%P%dHealthBar" % side)
		var burst = main.get_node_or_null("%%P%dBurstMeter" % side)
		if bar == null:
			continue
		if id != match_id and last_seen.has(side):
			var left = []
			for part in last_seen[side].parts:
				if is_instance_valid(part) and not part in stock[side].parts and not part.is_queued_for_deletion() and part.name.find("YourOnlyHealth") < 0:
					left.append(part)
			stock[side].burst = last_seen[side].burst
			if not last_seen[side].over in stock[side].looks:
				stock[side].looks.append(last_seen[side].over)
			if str(left) != str(stock[side].left):
				release(side)
				stock[side].left = left
		last_seen[side] = {"parts":bar.get_children(),"over":bar.texture_over,"burst":burst == null or burst.visible,"key":fighter_key(side),"changed":changed_hud(side)}
	match_id = id

# Fighters already seen with their own HUD. The second time around their
# changes can look like leftovers, so they are remembered by file. If both sides
# changed there is no telling who did it, so nobody is remembered.
var bringers = {}

func fighter_key(side):
	var f = main.game.get_player(side) if is_instance_valid(main.game) else null
	if not is_instance_valid(f):
		return ""
	return f.filename+"|"+(f.get_script().resource_path if f.get_script() != null else "")

func has_own_hud(side):
	return bringers.has(fighter_key(side)) or changed_hud(side)

func changed_hud(side):
	if not stock.has(side):
		return false
	var bar = main.get_node_or_null("%%P%dHealthBar" % side)
	if bar == null:
		return false
	if not bar.texture_over in stock[side].looks:
		return true
	var ours = slots[side].bar if slots.has(side) else null
	for part in bar.get_children():
		if part != ours and part is CanvasItem and part.visible and not part.is_queued_for_deletion() and part.name.find("YourOnlyHealth") < 0 and not part in stock[side].parts and not part in stock[side].left:
			return true
	var burst = main.get_node_or_null("%%P%dBurstMeter" % side)
	return burst != null and not burst.visible and stock[side].burst

# Some supers slide the game's HUD off the screen. Extra meters fade with it.
func shown_part(path):
	var n = main.get_node_or_null(path)
	return clamp(1.0+(n.rect_position.y+4)/40.0,0,1) if n != null else 1.0

func attach(target, side, gear):
	var bar = Bar.new()
	bar.name = "YourOnlyHealth"
	bar.configure(settings,side,library.texture(settings.image),library.texture(settings.frame_image))
	var slot = {"target":target,"bar":bar,"hidden":[],"gear":gear}
	var parts = [target]
	if not gear:
		slot.trail = main.get_node_or_null("%%P%dHealthBarTrail" % side)
		slot.ghost = main.get_node_or_null("%%P%dGhostHealthBar" % side)
		parts += [slot.trail,slot.ghost,main.get_node_or_null("%%P%dGhostHealthBarTrail" % side)]
		if side == 2:
			bar.scale.x = -1
		if stock.has(side):
			for part in stock[side].left:
				if is_instance_valid(part) and part is CanvasItem:
					parts.append(part)
	for part in parts:
		if is_instance_valid(part):
			slot.hidden.append([part,part.self_modulate])
			part.self_modulate = UNSEEN
	target.add_child(bar)
	target.move_child(bar,0)
	slots[side] = slot

func _process(_delta):
	var scene = get_node_or_null("/root/Main")
	if scene != main:
		bridge.clear()
		portraits.clear()
		if not elements.dirty or not elements.saved.empty():
			elements.clear()
		for side in [1,2]:
			release(side)
		main = scene
		learn_stock()
		bridge.find_nodes(main)
		bridge.apply(settings)
		if is_instance_valid(main):
			install_menu()
		if is_instance_valid(editor):
			editor.finish(false)
	if not is_instance_valid(main):
		return
	if not bridge.installed() and main.has_node("HudLayer/HudLayer/GearHud"):
		bridge.find_nodes(main)
		bridge.apply(settings)
	note_leftovers()
	var layer = main.get_node_or_null("%HudLayer")
	if not settings.enabled or layer == null or not is_instance_valid(layer.game):
		widgets.clear()
		portraits.clear()
		if not elements.dirty or not elements.saved.empty():
			elements.clear()
		if not slots.empty():
			for side in [1,2]:
				release(side)
		return
	var gear = layer.get_node_or_null("HudLayer/GearHud")
	for side in [1,2]:
		var theirs = has_own_hud(side)
		if theirs != own[side]:
			own[side] = theirs
			elements.dirty = true
	portraits.update(main,gear,settings,own)
	for side in [1,2]:
		if own[side]:
			if slots.has(side):
				release(side)
			continue
		if settings.native_bars:
			if slots.has(side):
				release(side)
			continue
		var target = gear.get_node_or_null("P%d/Health" % side) if is_instance_valid(gear) and gear.visible else null
		var use_gear = target != null and target.get_parent().visible and target.has_method("show_values")
		if not use_gear:
			target = main.get_node_or_null("%%P%dHealthBar" % side)
		if not is_instance_valid(target):
			release(side)
			continue
		if not slots.has(side) or slots[side].target != target:
			release(side)
			attach(target,side,use_gear)
		var slot = slots[side]
		var width = target.size.x if use_gear else 228
		var dx = round((width-settings[position_key("width",side)])*0.5)+settings[position_key("inset",side)]
		var dy = 4 if use_gear else 9
		slot.bar.position = Vector2(dx if use_gear or side == 1 else target.rect_size.x-dx,dy+settings[position_key("lift",side)])
		if use_gear:
			slot.bar.values(target._value,target._lost,target._predicted)
		else:
			var lost = slot.trail.ratio if is_instance_valid(slot.trail) else target.ratio
			var pred = slot.ghost.ratio if is_instance_valid(slot.ghost) and slot.ghost.visible else -1.0
			slot.bar.values(target.ratio,lost,pred)

	elements.update(main,gear,settings,slots,null,own)
	widgets.refresh(layer.get_node("HudLayer"),settings.widgets,layer.game,null,settings.meters,portraits.centers,own,{1:shown_part("%P1HealthBar"),2:shown_part("%P2HealthBar"),0:shown_part("%Timer")})

func _exit_tree():
	widgets.clear()
	bridge.clear()
	elements.clear()
	portraits.clear()
	for side in [1,2]:
		release(side)

