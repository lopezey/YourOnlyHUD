extends Control
const SLIDER = preload("res://ui/CustomizationScreen/SettingsSlider.tscn")
const PICKER = preload("res://ui/ColorPicker/CustomColorPicker.tscn")
const NAMES = ["Names","Burst","Super","Air Options","Free Cancels"]
const INKS = ["end1","end2","trail_color","shine1","shine2","hp_back","low_color","pulse_color","frame_glow"]
const KINDS = ["name","burst","super","air","cancel"]
var editor
var tab
var s
var kind = "name"
var side = 1
var key = "name"
var ink = "end1"
var syncing = false
var inputs = {}
var actions = {}
var wheel
var tabs = {}
var page = "fill"
const PAGES = {
	"fill":[["hp_light","hp_glass"],["hp_follow"]],
	"effects":[["decay","threshold"],["trail","healing","low_tint","pulse","pulse_tint","pulse_frame"]],
	"color":[[],["gradient"]]
}
var label
var status
var names = []
var image_list
var designer
var fmenu
var code

func place(node,x,y,w,h):
	return editor.place(node,self,x,y,w,h)

func text(value,x,y,w):
	var node = Label.new()
	node.text = value
	return place(node,x,y,w,14)

func button(id,title,x,y,w,check=false):
	var n = CheckButton.new() if check else Button.new()
	n.text = title
	actions[id] = place(n,x,y,w,15)
	n.connect("pressed",self,"act",[id])

# Name, Burst, Super, Air and Free Cancels before a shape is drawn.
func stack():
	var y = 3
	if actions.build.visible:
		y = 22
	actions.visible.rect_position.y = y
	y += 18
	for field in ["_size","_tall","_outline"]:
		if inputs[field].visible:
			inputs[field].rect_position.y = y
			y += 28
	for n in [actions[0],actions[1],actions[2],fmenu]:
		n.rect_position.y = y
	label.rect_position.y = y+19
	wheel.rect_position.y = y+36
	actions.reset.rect_position.y = y+181
	rect_min_size.y = y+199

func open_page(id):
	page = id
	arrange()

# Health effects, one tab at a time. Positions are in the narrow section width.
func arrange():
	var y = 23 if editor.buttons.effects_shape.visible else 4
	var x = 5
	for id in tabs:
		tabs[id].rect_position = Vector2(x,y)
		tabs[id].rect_size.x = 62
		tabs[id].disabled = id==page
		x += 64
	y += 21
	for id in PAGES:
		var on = id==page
		for field in PAGES[id][0]:
			inputs[field].visible = on
			if on:
				inputs[field].rect_position.y = y
				y += 28
		var column = 0
		for k in PAGES[id][1]:
			actions[k].visible = on
			if on:
				actions[k].rect_position = Vector2(5+column*97,y)
				actions[k].rect_size.x = 93
				column += 1
				if column==2:
					column = 0
					y += 19
		if column==1:
			y += 19
	var column = 0
	for k in INKS:
		actions[k].visible = page=="color"
		if page=="color":
			actions[k].rect_position = Vector2(5+column*64,y)
			actions[k].rect_size.x = 62
			column += 1
			if column==3:
				column = 0
				y += 18
	wheel.visible = page=="color"
	if page=="color":
		wheel.rect_position.y = y+1
		y += 147
	actions.reset.rect_position.y = y+2
	rect_min_size.y = y+21

func menu(items,x,y,w,id):
	var n = OptionButton.new()
	for item in items:
		n.add_item(item)
	n.connect("item_selected",self,"choose",[id])
	return place(n,x,y,w,15)

func slider(field,title,y,bounds,initial):
	var n = SLIDER.instance()
	n.label_text = title
	n.min_value = bounds[0]
	n.max_value = bounds[1]
	n.default_value = initial
	n.step = 1
	inputs[field] = place(n,6,y,218,25)
	n.connect("value_changed",self,"adjust",[field])

func picker():
	wheel = place(PICKER.instance(),235,53,220,140)
	wheel.color_spectrum.material = wheel.color_spectrum.material.duplicate()
	wheel.connect("color_changed",self,"color")

func setup(owner_editor,id):
	editor = owner_editor
	tab = id
	s = editor.host.settings
	if tab == "items":
		for i in range(5):
			button(KINDS[i],NAMES[i],6+(i%3)*73,2+int(i/3)*17,72)
		button("one","P1",6,2,71)
		button("two","P2",80,2,71)
		button("visible","Visible",6,24,218,true)
		slider("_size","Size (%)",42,[50,200],100)
		slider("_tall","Height (%)",70,[50,200],100)
		slider("_outline","Outline",70,[0,3],0)
		fmenu = menu(["Pixeloid","Pixeloid Bold","Monobit","Noto Sans"],6,98,218,"font")
		for i in range(3):
			button(i,"",6+i*73,70,72)
		label = text("",6,117,218)
		picker()
		wheel.rect_position = Vector2(6,134)
		button("reset","Reset appearance",6,278,218)
		button("build","Draw shape",6,3,218)
		designer = editor.place(preload("res://YourOnlyHUD/WidgetEditor.gd").new(),self,0,3,228,337)
		designer.setup(editor,"bound")
		designer.hide()
	elif tab == "style":
		editor.button(self,"effects_shape","Draw shape",6,4,218)
		slider("thickness","Frame thickness",23,[1,3],1)
		slider("hp_gap","Frame gap",51,[0,4],0)
		slider("hp_light","Highlight height",79,[0,8],0)
		slider("hp_glass","Background opacity (%)",107,[0,100],100)
		slider("decay","Damage trail (ms)",135,[0,3000],0)
		slider("threshold","Low HP (%)",163,[5,80],25)
		button("gradient","Gradient",6,195,108,true)
		button("frame_tint","Custom color",116,195,108,true)
		button("trail","Trail",6,176,108,true)
		button("pulse","Low HP pulse",6,214,108,true)
		button("healing","Heal flash",116,214,108,true)
		button("hp_follow","Slant fill",6,233,108,true)
		button("low_tint","Low HP color",116,233,108,true)
		button("pulse_tint","Pulse fill",6,252,108,true)
		button("pulse_frame","Pulse frame",116,252,108,true)
		button("reset","Reset effects",6,271,218)
		for item in [["fill","Fill"],["effects","Effects"],["color","Color"]]:
			tabs[item[0]] = place(Button.new(),6,23,72,15)
			tabs[item[0]].text = item[1]
			tabs[item[0]].connect("pressed",self,"open_page",[item[0]])
		button("end1","P1 end",6,290,70)
		button("end2","P2 end",80,290,70)
		button("trail_color","Trail",154,290,70)
		button("shine1","P1 light",6,308,70)
		button("shine2","P2 light",80,308,70)
		button("hp_back","Empty",154,308,70)
		button("low_color","Low HP",6,326,70)
		button("pulse_color","Pulse fill",80,326,70)
		button("frame_glow","Pulse frame",154,326,70)
		picker()
		wheel.rect_position = Vector2(6,345)
		rect_min_size.y = 489
	else:
		text("Share the active preset",6,3,219)
		code = place(LineEdit.new(),6,22,218,17)
		code.placeholder_text = "Paste a Your Only HUD preset code here"
		code.max_length = 262144
		button("export","Copy preset code",6,44,218)
		button("import","Import into this slot",6,62,218)
		text("Save to keep imported settings.",6,79,218)
		text("Custom health fill (.png)",6,94,449)
		image_list = menu([],6,114,218,"image")
		button("reload","Refresh files",6,133,218)
		button("folder","Open texture folder",6,151,218)
		button("normal","Use game artwork",6,169,218)
		text("PNG up to 2048 x 2048 and 4 MB.",6,190,218)
		text("Share PNGs separately with codes.",6,207,218)
		status = text("",6,225,218)
		status.autowrap = true
		status.rect_size.y = 40
		rect_min_size.y = 270
		reload()

func reload():
	names = editor.host.library.files()
	image_list.clear()
	image_list.add_item("Game artwork")
	for file in names:
		image_list.add_item(file)

# These work on drawn bars. Keep the shape that was showing when none is drawn yet.
func need_shape(field):
	if (field.begins_with("hp_") or field in ["shine1","shine2","low_tint","low_color","pulse_tint","pulse_frame","pulse_color","frame_glow"]) and s.shape!=3:
		editor.draw_bar()
		if field!="hp_gap":
			syncing = true
			inputs.hp_gap.set_value(s.hp_gap)
			syncing = false
		if field!="hp_glass":
			syncing = true
			inputs.hp_glass.set_value(s.hp_glass)
			syncing = false

# Pulse options do nothing until the low HP pulse itself is on.
func start_pulse(id):
	if id.begins_with("pulse_"):
		s.pulse = true
		actions.pulse.set_pressed_no_signal(true)

func choose(i,id):
	if syncing:
		return
	match id:
		"design": s[key+"_design"] = i
		"font": s[key+"_font"] = i
		"image":
			var n = "" if i == 0 else names[i-1]
			if i != 0 and editor.host.library.texture(n) == null:
				status.text = "Unable to read this PNG. Check the file size and dimensions."
			else:
				s.image = n
				s.native_bars = false
				status.text = ""
	sync()
	editor.request_preview()

func color(v):
	if syncing or not is_visible_in_tree():
		return
	if tab == "style":
		s.native_bars = false
	s[ink] = v
	if tab == "style":
		need_shape(ink)
		if ink=="hp_back" and s.hp_glass==0:
			s.hp_glass = 100
			inputs.hp_glass.set_value(100)
		var needs = {"trail_color":"trail","end1":"gradient","end2":"gradient","low_color":"low_tint","pulse_color":"pulse_tint","frame_glow":"pulse_frame"}.get(ink)
		if needs!=null:
			s[needs] = true
			actions[needs].set_pressed_no_signal(true)
			start_pulse(needs)
	editor.request_preview()

func adjust(v,field):
	if syncing:
		return
	if tab=="style":
		s.native_bars = false
		need_shape(field)
	# Width and Height move on their own once either one is used.
	if field=="_size" and s.has(key+"_tall") and s[key+"_tall"]==0:
		s[key+"_tall"] = s[key+"_size"]
	s[key+field if tab=="items" else field] = int(v)
	editor.request_preview()

func act(id):
	if tab == "items":
		if id == "build":
			editor.focus_section(kind)
			var r = editor.host.widgets.TEMPLATE.duplicate()
			r.side = side
			r.source = KINDS.find(kind)
			r.label = NAMES[r.source].to_upper()
			var gear = editor.host.bridge.installed() and editor.host.bridge.adapter.enabled
			var home = editor.host.widgets.meter_home(r.source,side,gear)
			r.x = home.x+s[key+"_x"]
			r.y = home.y+s[key+"_y"]
			r.x = int(clamp(r.x,0,640))
			r.y = int(clamp(r.y,0,320))
			r.width = [0,90,146 if gear else 96,52,62][r.source]
			r.height = 12
			r.shape = 5
			r.color = ["","3296ff","ff426c","61deff","ffda2b"][r.source]
			r.segments = [1,2,6,2,2][r.source]
			# Start with the lean of the bar this replaces.
			var look = s.get(key+"_design",0)
			var leaning = (gear and look==0) or (look==1 and r.source<3)
			if r.source<3:
				# Super and Burst keep their color, frame and thickness as well.
				var plain = look==0 and not gear
				r.color = "1d8df5" if r.source==1 else "d240b6"
				r.shine = Color(r.color).lightened(0.4).to_html(false)
				r.light = 0 if plain and r.source==1 else 2
				r.back = "0b0c10"
				r.border = 1
				r.gap = 1 if plain else 0
				r.height = 8
				r.segments = 4 if look==2 else 1
				if plain:
					r.width = 94
					r.height = 4 if r.source==1 else 7
					r.notch = 78 if r.source==1 else 0
				elif gear and look==0:
					r.gap = 1
					r.glass = 48
					r.width = 91 if r.source==1 else 170
					r.shine = "55b8ff" if r.source==1 else "ff7a81"
					r.notch = 75 if r.source==1 else 0
					r.segments = 1 if r.source==1 else 4
					# Super turns red while a level is ready.
					r.live = r.source==2
					r.alt = "e0245e"
			var plates = editor.host.bridge.piece_look(kind) if r.source>2 and look==0 else {}
			var lean = 0
			if leaning:
				lean = 3 if r.height==8 else 4
			# A stretched bar is drawn at the size it has on screen.
			var full = editor.host.elements.stretch(s,key)
			if full!=Vector2.ONE and r.source<3:
				var bounds = editor.host.widgets.LIMITS
				r.width = int(clamp(round(r.width*full.x),bounds.width[0],bounds.width[1]))
				r.height = int(clamp(round(r.height*full.y),bounds.height[0],bounds.height[1]))
				lean = int(round(lean*full.x))
				r.light = int(min(8,round(r.light*full.y)))
			r.mask = preload("res://YourOnlyHUD/ShapeGrid.gd").slab(r.width,r.height,lean)
			if not plates.empty():
				r.label = NAMES[r.source]
				for field in plates:
					r[field] = plates[field]
			elif r.source>2:
				r.y = int(clamp(editor.host.widgets.meter_home(r.source,side,false).y+s[key+"_y"],0,320))
			r.reverse = side==2
			r.number = r.source<3
			s[key+"_visible"] = true
			s.meters.append(r)
		elif typeof(id)==TYPE_INT:
			editor.focus_section(kind)
			s[key+"_design"] = id
		elif id in KINDS:
			kind = id
		elif id in ["one","two"]:
			side = 1 if id == "one" else 2
			editor.selected_side = side
		elif id == "visible":
			s[key+"_visible"] = actions.visible.pressed
		elif id == "reset":
			var initial = editor.host.defaults()
			for field in initial:
				if field.begins_with(key+"_") and not field in [key+"_x",key+"_y"]:
					s[field] = initial[field]
	elif tab == "style":
		if not id in INKS:
			s.native_bars = false
		if id in INKS:
			ink = id
		elif id == "reset":
			var initial = editor.host.defaults()
			for field in ["trail","trail_color","gradient","end1","end2","pulse","threshold","healing","decay","hp_light","hp_glass","hp_follow","hp_back","shine1","shine2","low_tint","low_color","pulse_tint","pulse_frame","pulse_color","frame_glow"]:
				s[field] = initial[field]
		else:
			need_shape(id)
			s[id] = actions[id].pressed
			if s[id]:
				start_pulse(id)
	else:
		match id:
			"folder":
				OS.shell_open(ProjectSettings.globalize_path(editor.host.library.FOLDER))
			"reload":
				editor.host.library.cached.clear()
				reload()
				status.text = "Folder refreshed."
			"normal":
				s.image = ""
				status.text = "Game artwork restored."
			"export":
				code.text = editor.host.library.encode(s)
				OS.clipboard = code.text
				status.text = "Copied the active preset."
			"import":
				var imported = editor.host.library.decode(code.text.strip_edges(),editor.host)
				if imported == null:
					status.text = "Invalid preset. No changes made."
					return
				editor.profiles[editor.index] = imported
				editor.host.settings = imported
				status.text = "Imported into slot "+str(editor.index+1)+". Save to keep it."
	editor.sync()

func sync():
	syncing = true
	s = editor.host.settings
	if tab == "items":
		key = kind + ("2" if side == 2 else "")
		ink = key+"_color"
		var row = editor.host.widgets.find_meter(s.meters,side,kind)
		designer.visible = row!=null
		for n in get_children():
			if n!=designer:
				n.visible = row==null
		for id in KINDS+["one","two"]:
			actions[id].hide()
		actions.build.visible = row==null and kind!="name"
		rect_min_size.y = 337
		for id in KINDS:
			actions[id].disabled = kind == id
		actions.one.disabled = side == 1
		actions.two.disabled = side == 2
		if row!=null:
			designer.row = row
			designer.sync()
			rect_min_size.y = 3+designer.rect_min_size.y
			syncing = false
			return
		actions.visible.set_pressed_no_signal(s[key+"_visible"])
		label.text = "P"+str(side)+"  /  "+NAMES[KINDS.find(kind)]+" color"
		var looks = ["Default","Slanted","Segmented"] if kind in ["burst","super"] else ["Default","Icon strip","Charge gauge"]
		for i in range(3):
			actions[i].visible = kind!="name"
			actions[i].text = looks[i]
			actions[i].disabled = kind!="name" and i==s[key+"_design"]
		fmenu.visible = kind == "name"
		inputs._outline.visible = kind == "name"
		inputs._tall.visible = kind in ["burst","super"]
		stack()
		inputs._size.set_label_text("Width (%)" if inputs._tall.visible else "Size (%)")
		if kind == "name":
			fmenu.select(s[key+"_font"])
		for field in inputs:
			if s.has(key+field):
				inputs[field].set_value(s[key+"_size"] if field=="_tall" and s[key+field]==0 else s[key+field])
	elif tab == "style":
		arrange()
		for id in INKS:
			actions[id].disabled = id == ink
		for id in ["trail","pulse","healing","gradient","frame_tint","hp_follow","low_tint","pulse_tint","pulse_frame"]:
			actions[id].set_pressed_no_signal(s[id])
		for field in inputs:
			inputs[field].set_value(s[field])
	else:
		image_list.select(names.find(s.image)+1)
		if s.image != "" and editor.host.library.texture(s.image) == null:
			status.text = "Missing PNG. Using game artwork until the file is available."
	if wheel != null:
		wheel.set_color(s[ink])
	syncing = false
