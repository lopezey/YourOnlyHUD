extends Control
const SLIDER = preload("res://ui/CustomizationScreen/SettingsSlider.tscn")
const PICKER = preload("res://ui/ColorPicker/CustomColorPicker.tscn")
const NAMES = ["Names","Burst","Super","Air Options","Free Cancels"]
const INKS = ["end","shine","trail_color","hp_back","low_color","pulse_color","frame_glow"]
const KINDS = ["name","burst","super","air","cancel"]
var editor
var tab
var s
var kind = "name"
var side = 1
var key = "name"
var ink = "end"

# The end and light colors belong to the player picked above the preview.
func ink_field():
	return ink+str(editor.selected_side) if ink in ["end","shine"] else ink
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
var fill_art
var size_note
var designer
var fmenu
var code
var art_note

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
	if fmenu.visible:
		fmenu.rect_position.y = y
	else:
		y -= 19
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
	fill_art.visible = page=="fill"
	if fill_art.visible:
		fill_art.rect_position = Vector2(5,y)
		y += 19
		size_note.rect_position = Vector2(5,y)
		y += 15
	size_note.visible = fill_art.visible
	for id in PAGES:
		var on = id==page
		for field in PAGES[id][0]:
			inputs[field].visible = on
			if on:
				inputs[field].rect_position.y = y
				y += 28
		var column = 0
		for k in PAGES[id][1]:
			# Only a drawn bar can lean its fill edge.
			actions[k].visible = on and (k!="hp_follow" or s.shape==3)
			if actions[k].visible:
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
	if column>0:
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
		slider("frame_size","Frame size (%)",23,[10,400],100)
		slider("frame_x","Frame X",23,[-200,200],0)
		slider("frame_y","Frame Y",23,[-200,200],0)
		button("frame_match","Match bar width",6,23,218)
		actions.frame_match.set_meta("hint","Makes the frame as wide as the health bar and centers it")
		editor.hint(actions.frame_match)
		slider("hp_light","Highlight height",79,[0,8],0)
		slider("hp_glass","Empty part opacity (%)",107,[0,100],100)
		slider("decay","Damage trail time (ms)",135,[0,3000],0)
		var knob = inputs.decay.get_node("%HSlider")
		knob.set_meta("hint","How long lost HP takes to drain after a combo. 0 is the game's speed")
		editor.hint(knob)
		slider("threshold","Low HP starts at (%)",163,[5,80],25)
		button("gradient","Gradient",6,195,108,true)
		button("frame_tint","Custom color",116,195,108,true)
		button("trail","Trail",6,176,108,true)
		button("pulse","Low HP pulse",6,214,108,true)
		button("healing","Heal flash",116,214,108,true)
		button("hp_follow","Slant fill",6,233,108,true)
		actions.hp_follow.set_meta("hint","Tilts the edge of the fill to match a slanted shape")
		editor.hint(actions.hp_follow)
		button("low_tint","Low HP color",116,233,108,true)
		button("pulse_tint","Pulse fill",6,252,108,true)
		button("pulse_frame","Pulse frame",116,252,108,true)
		button("reset","Reset effects",6,271,218)
		fill_art = place(preload("res://YourOnlyHUD/ArtMenu.gd").new(),5,44,219,16)
		fill_art.setup(editor,"Fill","color")
		fill_art.connect("picked",self,"set_art",["image"])
		size_note = editor.art_note(self)
		for item in [["fill","Fill"],["effects","Effects"],["color","Color"]]:
			tabs[item[0]] = place(Button.new(),6,23,72,15)
			tabs[item[0]].text = item[1]
			tabs[item[0]].connect("pressed",self,"open_page",[item[0]])
		button("end","End color",6,290,70)
		actions.end.set_meta("hint","The color the gradient fades to")
		button("shine","Light",80,290,70)
		actions.shine.set_meta("hint","The bright line along the top of the bar")
		for k in ["end","shine"]:
			editor.hint(actions[k])
		button("trail_color","Trail",154,290,70)
		button("hp_back","Empty",154,308,70)
		button("low_color","Low HP",6,326,70)
		button("pulse_color","Pulse fill",80,326,70)
		button("frame_glow","Pulse frame",154,326,70)
		picker()
		wheel.rect_position = Vector2(6,345)
		rect_min_size.y = 489
	else:
		text("Share this HUD as a code",6,3,219)
		code = place(LineEdit.new(),6,22,218,17)
		code.placeholder_text = "Paste a HUD code here"
		code.max_length = 262144
		button("export","Copy HUD code",6,44,218)
		button("import","Load code into this slot",6,62,218)
		text("Then click save to keep it.",6,79,218)
		art_note = text("Anyone you share with gets your PNGs.",6,94,218)
		status = text("",6,112,218)
		status.autowrap = true
		status.rect_size.y = 40
		rect_min_size.y = 156

# The frame picture at the width of the bar, centered on it.
func match_frame():
	var tex = editor.host.library.texture(s.frame_image)
	if tex==null:
		return
	var wide = float(s[editor.host.position_key("width",editor.selected_side)])
	var size = tex.get_size().x
	var fill = editor.host.library.texture(s.image)
	if fill!=null:
		size *= wide/fill.get_size().x
	s.frame_size = int(clamp(round(wide*100/size),10,400))
	s.frame_x = 0
	s.frame_y = 0
	s.native_bars = false
	editor.sync()
	editor.request_preview()

# A PNG for the health bar's fill or frame.
func set_art(value,field):
	s[field] = value
	s.native_bars = false
	if field=="frame_image" and value!="":
		s.frame = true
	# Take the size the fill was drawn at, when the bar can have it.
	var tex = editor.host.library.texture(value)
	if field=="image" and tex!=null:
		var most = editor.host.LIMITS
		var size = tex.get_size()
		if size.x>=most.width[0] and size.x<=most.width[1] and size.y>=most.height[0] and size.y<=most.height[1]:
			for k in ["","2"]:
				s["width"+k] = int(size.x)
				s["height"+k] = int(size.y)
	editor.sync()
	editor.request_preview()

# Reset goes back to what a drawn bar starts with, not to a dark background.
func bar_defaults():
	inputs.hp_glass.default_value = 0
	inputs.hp_gap.default_value = 1
	# The game's bar always has a gap of one pixel.
	inputs.hp_gap.min_value = 0 if s.shape==3 else 1
	inputs.hp_gap.slider.min_value = inputs.hp_gap.min_value

# What a slider shows. Until they are changed, the game's bar has a gap of one
# pixel and a see-through background.
func shown(field):
	if s.shape!=3 and field=="hp_gap":
		return max(1,s.hp_gap)
	if field=="hp_glass" and preload("res://YourOnlyHUD/Bar.gd").clear_back(s):
		return 0
	return s[field]

# Pulse options do nothing until the low HP pulse itself is on.
func start_pulse(id):
	if id.begins_with("pulse_"):
		s.pulse = true
		actions.pulse.set_pressed_no_signal(true)

func choose(i,id):
	if syncing:
		return
	match id:
		"font": s[key+"_font"] = i
	sync()
	editor.request_preview()

func color(v):
	if syncing or not is_visible_in_tree():
		return
	if tab == "style":
		s.native_bars = false
	s[ink_field()] = v
	if tab == "style":
		if ink=="hp_back" and s.hp_glass==0:
			s.hp_glass = 100
		if ink=="shine" and s.hp_light==0:
			s.hp_light = 2
		syncing = true
		inputs.hp_glass.set_value(shown("hp_glass"))
		inputs.hp_light.set_value(s.hp_light)
		syncing = false
		var needs = {"trail_color":"trail","end":"gradient","low_color":"low_tint","pulse_color":"pulse_tint","frame_glow":"pulse_frame"}.get(ink)
		if needs!=null:
			s[needs] = true
			actions[needs].set_pressed_no_signal(true)
			start_pulse(needs)
	editor.request_preview()

func adjust(v,field):
	if syncing:
		return
	# Resetting a slider that is already there is not an edit.
	var now = s[key+field] if tab=="items" else shown(field)
	if int(v)==(s[key+"_size"] if field=="_tall" and now==0 else now):
		return
	if tab=="style":
		s.native_bars = false
		if field=="hp_glass" and v==100 and s.shape!=3:
			# Full opacity with the default color is how an untouched bar is saved.
			v = 99
	# Width and Height move on their own once either one is used.
	if field=="_size" and s.has(key+"_tall") and s[key+"_tall"]==0:
		s[key+"_tall"] = s[key+"_size"]
	s[key+field if tab=="items" else field] = int(v)
	if field=="decay":
		if v>0:
			s.trail = true
			actions.trail.set_pressed_no_signal(true)
		editor.inspector.play_hit()
	editor.request_preview()

func act(id):
	if id=="frame_match":
		match_frame()
		return
	if tab == "items":
		if id == "build":
			editor.focus_section(kind)
			var r = editor.host.widgets.TEMPLATE.duplicate()
			r.side = side
			r.source = KINDS.find(kind)
			# The words the game shows: none for Super, and Burst's once it is ready.
			r.label = {1:"BURST!!",2:" "}.get(r.source,NAMES[r.source])
			r.number = false
			r.ready = r.source==1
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
				for field in plates:
					r[field] = plates[field]
			elif r.source>2:
				r.y = int(clamp(editor.host.widgets.meter_home(r.source,side,false).y+s[key+"_y"],0,320))
			r.reverse = side==2
			# GearHUD has room for the level beside its bar.
			r.icons = r.icons or (r.source==2 and gear and look==0)
			if r.text_y==0:
				r.text_y = editor.host.widgets.label_y(r)
			s[key+"_visible"] = true
			s.meters.append(r)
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
		if not id in INKS and id!="reset":
			s.native_bars = false
		if id in INKS:
			ink = id
		elif id == "reset":
			var initial = editor.host.defaults()
			for field in ["trail","trail_color","gradient","end1","end2","pulse","threshold","healing","decay","hp_light","hp_glass","hp_follow","hp_back","shine1","shine2","low_tint","low_color","pulse_tint","pulse_frame","pulse_color","frame_glow"]:
				var value = 0 if field=="hp_glass" and s.shape==3 else initial[field]
				if s[field]!=value:
					s[field] = value
					s.native_bars = false
		else:
			s[id] = actions[id].pressed
			if s[id]:
				start_pulse(id)
	else:
		match id:
			"export":
				code.text = editor.host.library.pack(s)
				OS.clipboard = code.text
				status.text = "Code copied. Paste it anywhere to share."
				if not "\"art\":" in code.text and not editor.host.library.art_names(s).empty():
					status.text = "Copied without your PNGs. They are too big or missing, so send those files too."
			"import":
				if code.text.strip_edges().empty():
					status.text = "Paste a HUD code in the box first."
					sync()
					return
				var imported = editor.host.library.unpack(code.text.strip_edges(),editor.host)
				if imported == null:
					status.text = "That code is broken or from a newer version. Nothing changed."
					sync()
					return
				editor.profiles[editor.index] = imported
				editor.host.settings = imported
				status.text = "Loaded into slot "+str(editor.index+1)+". Click save to keep it."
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
		label.text = "Color"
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
		bar_defaults()
		fill_art.show_name(s.image)
		editor.frame_art.show_name(s.frame_image)
		editor.arrange_bar()
		arrange()
		for id in INKS:
			actions[id].disabled = id == ink
		for id in ["trail","pulse","healing","gradient","frame_tint","hp_follow","low_tint","pulse_tint","pulse_frame"]:
			actions[id].set_pressed_no_signal(s[id])
		for field in inputs:
			inputs[field].set_value(shown(field))
	else:
		art_note.visible = not editor.host.library.art_names(s).empty()
		var y = 112 if art_note.visible else 94
		status.rect_position.y = y
		rect_min_size.y = y if status.text.empty() else y+44
	if wheel != null:
		wheel.set_color(s[ink_field()])
	syncing = false
