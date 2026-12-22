extends Control
var ui
var index = 0
var busy = false
var menu
var source
var look
var looks = []
var portrait = false
var fill_art
var frame_art
var size_note
var match_button
var title
var controls = {}
var picker
var ink = "color"
var add
var duplicate_button
var details
var row
var timer = false
var bound = false
var reset
var flow = []
var toggles = []
var inks = {}
var tabs = {}
# Which tabs have something to show for this element.
var useful = {"size":true}
var page = "size"
const TABS = {"size":"Size","color":"Color","text":"Label","effects":"Effects"}
const PAGE = {"width":"size","height":"size","segments":"size","notch":"size","under_size":"size","under_x":"size","under_y":"size","border":"size","gap":"size","center":"size","cap":"size","reverse":"size","follow":"size","behind":"size",
	"light":"color","glass":"color","number":"text","unit":"text","icons":"text","font":"text","text_size":"text","text_x":"text","text_y":"text","notice":"text",
	"ready":"effects","live":"effects","pulse":"effects","pulse_hp":"effects","pulse_level":"effects"}
const SOLID = [9,10]
# The game font is Pixeloid, so stored value 1 looks the same and is not listed.
const FONTS = [0,2,3,4]
const COLORS = {"color":"Fill","back":"Empty","shine":"Highlight","edge":"Frame","alt":"State","text":"Text","glow":"Pulse"}

func button(parent,label,x,y,w,id,toggle=false):
	var n = CheckButton.new() if toggle else Button.new()
	n.text = label
	ui.place(n,parent,x,y,w,16)
	n.connect("pressed",self,"act",[id])
	return n

func options(parent,values,x,y,w,k):
	var n = OptionButton.new()
	for value in values:
		n.add_item(value)
	ui.place(n,parent,x,y,w,16)
	n.connect("item_selected",self,"change",[k])
	return n

func setup(editor,_id):
	ui = editor
	timer = _id=="timer"
	portrait = _id=="portrait"
	bound = timer or portrait or _id=="bound"
	menu = options(self,[],5,2,219,"select")
	add = button(self,"Add",5,21,64,"add")
	duplicate_button = button(self,"Duplicate",71,21,85,"duplicate")
	reset = button(self,"Delete",158,21,66,"delete")
	details = ui.place(Control.new(),self,0,41,228,558)
	var kinds = []
	for id in ui.host.widgets.EXTRAS:
		kinds.append(ui.host.widgets.extra_name(id))
	source = options(details,kinds,5,0,139,"source")
	options(details,["P1","P2"],147,0,77,"side").name = "Player"
	look = options(details,[],5,19,219,"look")
	fill_art = ui.place(preload("res://YourOnlyHUD/ArtMenu.gd").new(),details,5,59,219,16)
	fill_art.setup(ui,"Fill","none")
	fill_art.connect("picked",self,"set_art",["image"])
	frame_art = ui.place(preload("res://YourOnlyHUD/ArtMenu.gd").new(),details,5,78,219,16)
	frame_art.setup(ui,"Frame","none",false)
	frame_art.connect("picked",self,"set_art",["under"])
	size_note = ui.art_note(details)
	match_button = button(details,"Match fill width",5,78,219,"match")
	match_button.set_meta("hint","Makes the frame as wide as the fill and centers it")
	ui.hint(match_button)
	for id in TABS:
		tabs[id] = button(details,TABS[id],5,38,50,"")
		tabs[id].disconnect("pressed",self,"act")
		tabs[id].connect("pressed",self,"open_page",[id])
	title = ui.place(LineEdit.new(),details,5,57,219,16)
	title.max_length = 20
	title.placeholder_text = "No label"
	title.connect("text_changed",self,"change",["label"])
	for item in [["number","Value"],["reverse","Reverse"],["follow","Slant fill"],["icons","Icons"],["ready","Only when ready"],["live","State color"],["behind","Behind HUD"]]:
		controls[item[0]] = button(details,item[1],5,57,106,item[0],true)
		toggles.append(item[0])
	for item in [["follow","Tilts the edge of the fill to match a slanted shape"],["behind","Puts this behind the rest of the HUD"],["live","Uses another color when HP is low, a meter is ready or time is short"]]:
		controls[item[0]].set_meta("hint",item[1])
		ui.hint(controls[item[0]])
	controls.unit = options(details,["Ticks","Seconds","Seconds and ticks"],5,57,219,"unit")
	controls.pulse = options(details,["No pulse","Pulse fill","Pulse frame","Pulse fill and frame"],5,57,219,"pulse")
	for item in [["under_size","Frame size (%)"],["under_x","Frame X"],["under_y","Frame Y"],["width","Width"],["height","Height"],["segments","Segments"],["notch","Notch position (%)"],["pulse_hp","Pulse at HP (%)"],["pulse_level","Pulse at level"],["cap","Bar is full at"],["center","Center circle size (%)"],["light","Highlight height"],["border","Frame thickness"],["gap","Frame gap"],["glass","Empty part opacity (%)"],["text_size","Text size"],["text_x","Text X"],["text_y","Text Y"],["notice","Neutral text Y"]]:
		var k = item[0]
		var slider = preload("res://ui/CustomizationScreen/SettingsSlider.tscn").instance()
		slider.label_text = item[1]
		slider.min_value = ui.host.widgets.LIMITS[k][0]
		slider.max_value = ui.host.widgets.LIMITS[k][1]
		slider.default_value = ui.host.widgets.TEMPLATE[k]
		slider.step = 1
		controls[k] = ui.place(slider,details,5,76,219,25)
		slider.connect("value_changed",self,"change",[k])
		flow.append(k)
	var knob = controls.notice.get_node("%HSlider")
	knob.set_meta("hint","Moves the game's NEUTRAL text. Click preview below to see it")
	ui.hint(knob)
	controls.font = options(details,["Pixeloid","Pixeloid Bold","Monobit","Noto Sans"],5,76,219,"font")
	for k in COLORS:
		inks[k] = button(details,COLORS[k],5,76,71,k)
	picker = ui.place(preload("res://ui/ColorPicker/CustomColorPicker.tscn").instance(),details,5,95,219,145)
	picker.color_spectrum.material = picker.color_spectrum.material.duplicate()
	picker.connect("color_changed",self,"change",["picker"])
	if bound:
		for n in [menu,add,duplicate_button,source,details.get_node("Player")]:
			n.hide()
		reset.text = "Draw shape"
		reset.visible = timer
		reset.rect_position = Vector2(5,0)
		reset.rect_size.x = 219
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reset.raise()
		details.rect_position.y = 1

# What the element is drawn as. One that replaces a piece of the HUD can also
# go back to the original.
func show_looks():
	looks = [["Drawn shape",5],["PNG",6],["Pips",2],["Ring",3],["Text only",4]]
	if row.shape<2:
		looks.push_front(["Plain bar" if row.shape==0 else "Slanted bar",row.shape])
	if bound:
		looks.push_front(["Default look",-1])
	look.clear()
	for i in range(looks.size()):
		look.add_item(looks[i][0])
		if looks[i][1]==row.shape:
			look.select(i)

func pick_look(i):
	var id = looks[i][1]
	if id>=0:
		act(id)
		return
	act("delete")
	ui.notice.text = "Back to the default look. Undo brings yours back"

# Whether there is anything written on it.
func worded():
	return ui.host.widgets.label_text(row).strip_edges()!="" or (row.number and row.source<9 and not (row.icons and row.source in [2,3,4]))

# Moves the preview to a value where a change shows, such as a full Burst.
func show_state():
	var at = {0:min(25,row.pulse_hp),1:100,8:10,10:row.pulse_hp}.get(row.source)
	if at!=null:
		ui.inspector.set_sample(at)

func open_page(id):
	page = id
	if row!=null and id=="text" and row.source==1 and row.ready:
		show_state()
		ui.request_preview()
	if row!=null:
		fit(layout())

# Every change of height goes through here, so the section around it follows and
# the next one never covers the last rows.
func fit(tall):
	rect_min_size.y = tall
	ui.fit_section(self)

# Start at the size the picture was drawn, so its pixels stay even.
func set_art(value,key):
	if row==null:
		return
	row[key] = value
	var tex = ui.host.library.texture(value)
	var sizes = key=="image" if row.image!="" and not icon_art() else key=="under"
	var before = ui.host.widgets.label_y(row)
	if tex!=null and sizes:
		var most = ui.host.widgets.LIMITS
		var size = tex.get_size()
		var scale = max(1,max(ceil(most.width[0]/size.x),ceil(most.height[0]/size.y)))
		scale = min(scale,min(most.width[1]/size.x,most.height[1]/size.y))
		row.width = int(clamp(round(size.x*scale),most.width[0],most.width[1]))
		row.height = int(clamp(round(size.y*scale),most.height[0],most.height[1]))
		ui.host.widgets.follow_label(row,before)
	sync()
	ui.request_preview()

# The frame picture at the width of the fill, centered on it.
func match_frame():
	var fill = ui.host.library.texture(row.image)
	var back = ui.host.library.texture(row.under)
	if fill==null or back==null:
		return
	row.under_size = int(clamp(round(fill.get_size().x*100/back.get_size().x),10,400))
	row.under_x = 0
	row.under_y = 0
	ui.sync()
	ui.request_preview()

# The sizes to draw at, so every pixel stays even at the element's size now.
func art_sizes():
	var size = Vector2(row.width,row.height)
	var tip = "Sizes are in pixels, width first"
	if row.source>=8:
		# Nothing here fixes the size until there is a picture to match.
		size_note.text = "Best PNG size: %dx%d" % [size.x,size.y] if row.image!="" else "Any PNG size works, try "+{8:"48x16",10:"44x44"}.get(row.source,"32x32")
	elif icon_art():
		var icon = preload("res://YourOnlyHUD/Widget.gd").AIR if row.source==3 else preload("res://YourOnlyHUD/Widget.gd").CANCEL
		size_note.text = "Best size: icon %dx%d, frame %dx%d" % [icon.get_width(),icon.get_height(),size.x,size.y]
	else:
		var fill = ui.host.library.texture(row.image)
		var back = ui.host.library.texture(row.under)
		# A frame on its own gives the element its size.
		var inner = size-Vector2(4,4) if fill==null and back!=null else size
		var outer = (fill.get_size() if fill!=null else inner)+Vector2(4,4)
		size_note.text = "Best size: fill %dx%d, frame %dx%d" % [max(1,inner.x),max(1,inner.y),outer.x,outer.y]
	size_note.set_meta("hint",tip)

# Air Options and Free Cancels can use a picture for each charge.
func icon_art():
	return row.icons and row.source in [3,4]

func place_toggles(show,y):
	# Longer names on the Effects tab get a row each.
	var across = 1 if page=="effects" else 2
	var column = 0
	for k in toggles:
		controls[k].visible = show[k]
		if show[k]:
			controls[k].rect_position = Vector2(4+column*97,y)
			controls[k].rect_size.x = 190 if across==1 else 93
			column += 1
			if column==across:
				column = 0
				y += 19
	return y+19 if column>0 else y

func place_flow(show,y):
	for k in flow:
		controls[k].visible = show[k]
		if show[k]:
			controls[k].rect_position.y = y
			y += 28
	return y

# Show only what applies to this element, one tab at a time without gaps.
func layout():
	var drawn = row.shape==5
	var solid = row.source in SOLID
	var own = row.shape==6
	# Nothing drains in these, so there are no divisions or empty part to set.
	var whole = solid or (drawn and row.center>0)
	var words = worded()
	var show = {
		"number":not solid,"reverse":(row.shape!=4 or row.icons) and not (solid and row.shape in [2,3]),"follow":drawn and not solid,
		"icons":row.source in [2,3,4],"ready":row.source==1,"live":row.source in [0,1,2,8],
		"behind":row.source!=10,"unit":row.source==8 and row.number,"width":row.shape!=4,"height":row.shape!=4,
		"segments":(not whole or row.shape==2) and not row.shape in [3,4,6],"cap":row.source in [5,6,7],"center":drawn and (solid or row.source==8),
		"light":drawn,"border":drawn,"gap":drawn,"glass":drawn and (not whole or row.gap>0),"text_size":words,"text_x":words,"text_y":words,"notice":timer
	}
	show.notch = drawn and not whole
	for k in ["under_size","under_x","under_y"]:
		show[k] = own and row.source<8 and row.under!=""
	# Free Cancels as icons have no fill. Air Options can still get one, as some
	# characters have an air bar in place of charges.
	var iconic = row.icons and row.source==4 and row.shape in [5,6]
	if iconic:
		for k in ["segments","notch","follow","number"]:
			show[k] = false
	show.pulse = row.source in [0,1,2,8,9,10]
	# Text alone with nothing written has nothing to color.
	var blank = row.shape==4 and not words
	if blank:
		show.live = false
		show.pulse = false
	show.pulse_hp = row.pulse>0 and row.source in [0,10]
	show.pulse_level = row.pulse>0 and row.source==2
	controls.icons.text = "Level art" if row.source==2 else "Icons"
	inks.alt.text = {0:"Low HP",1:"Ready",2:"Has level",8:"Last 10s"}.get(row.source,"State")
	inks.back.text = "Empty" if not solid else ("Center" if row.center>0 else "Gap")
	controls.reverse.text = "Flip" if solid else "Reverse"
	var empty = row.shape!=4 and (not solid or row.shape<2 or (drawn and row.center+row.gap>0))
	var visible_ink = {"color":not own and not iconic and not blank,"back":not own and empty,"shine":drawn,"edge":drawn,"alt":show.live,"text":row.shape!=4 and words,"glow":show.pulse}
	show.font = words
	# Only drawings and pictures with a frame have a frame to pulse.
	var framed = drawn or (own and row.source<8 and row.under!="")
	for i in [2,3]:
		controls.pulse.set_item_disabled(i,not framed)
	useful.effects = show.ready or show.live or show.pulse
	useful.color = visible_ink.values().has(true)
	# Frames have no use for a label. One from an older style can be edited.
	useful.text = not portrait or words
	if not useful[page]:
		page = "size"
	# The Portrait section has its own tabs and look menu above.
	var top = -19 if portrait else (21 if bound else 38)
	look.visible = not portrait
	look.rect_position.y = 2 if bound else 19
	var x = 4
	for id in tabs:
		tabs[id].visible = useful[id] and not portrait
		tabs[id].rect_position = Vector2(x,top)
		tabs[id].rect_size.x = 46
		tabs[id].disabled = id==page
		x += 48
	for k in show:
		show[k] = show[k] and PAGE[k]==page
	var y = top+21
	title.visible = page=="text"
	if title.visible:
		title.rect_position.y = y
		y += 19
	fill_art.visible = own and page=="size"
	frame_art.visible = fill_art.visible and row.source<8
	if fill_art.visible:
		fill_art.caption = "Picture" if row.source>=8 else ("Icon" if icon_art() else "Fill")
		fill_art.none = "game icon" if icon_art() else "none"
		fill_art.show_name(row.image)
		frame_art.show_name(row.under)
		fill_art.rect_position.y = y
		frame_art.rect_position.y = y+19
		y += 38 if frame_art.visible else 19
		size_note.rect_position.y = y
		y += 15
	size_note.visible = fill_art.visible
	match_button.visible = page=="size" and show.under_size and row.image!="" and not icon_art()
	if match_button.visible:
		match_button.rect_position.y = y
		y += 19
	if page=="size":
		y = place_flow(show,y)
	y = place_toggles(show,y)
	for k in ["unit","pulse","font"]:
		controls[k].visible = show[k]
		if show[k]:
			controls[k].rect_position.y = y
			y += 19
	if not visible_ink[ink]:
		for k in ["color","back","text","glow","alt"]:
			if visible_ink[k]:
				ink = k
				break
	var column = 0
	for k in inks:
		inks[k].visible = visible_ink[k] and page=="color"
		inks[k].disabled = ink==k
		if inks[k].visible:
			inks[k].rect_position = Vector2(4+column*64,y)
			inks[k].rect_size.x = 62
			column += 1
			if column==3:
				column = 0
				y += 18
	if column>0:
		y += 18
	picker.visible = page=="color"
	if picker.visible:
		picker.rect_position.y = y
		y += 148
	if page!="size":
		y = place_flow(show,y)
	return y+4+details.rect_position.y

# Each display uses its size differently. Name the sliders for what they do and
# stop them where the display stops changing.
func limits():
	var was = busy
	busy = true
	var full = ui.host.widgets.LIMITS
	var names = {2:["Width","Pip size"],3:["Ring size","Ring thickness"]}.get(row.shape,["Width","Height"])
	var most = {2:max(full.height[0]+1,floor(row.width/float(row.segments))-2),3:max(full.height[0]+1,floor(min(row.width,120)/2.0))}.get(row.shape,full.height[1])
	span("width",names[0],120 if row.shape==3 else full.width[1])
	span("height",names[1],most)
	place_label()
	size_steps()
	busy = was

# The size slider only stops where the font looks even.
func size_steps():
	var by = ui.host.widgets.text_step(row.font)
	var most = ui.host.widgets.LIMITS.text_size
	var c = controls.text_size
	c.step = by
	c.min_value = by if by>1 else most[0]
	c.max_value = floor(most[1]/by)*by
	c.default_value = max(by,9)
	c.slider.step = by
	c.slider.min_value = c.min_value
	c.slider.max_value = c.max_value
	c.set_value(row.text_size)

# Reset puts the label back where it clears the bar.
func place_label():
	controls.text_y.default_value = ui.host.widgets.label_y(row)
	controls.text_y.set_value(row.text_y)

func span(k,title,most):
	controls[k].set_label_text(title)
	controls[k].max_value = most
	controls[k].slider.max_value = most
	controls[k].set_value(row[k])

func sync():
	busy = true
	if timer:
		row = ui.host.widgets.find_meter(ui.host.settings.meters,1,"timer")
		reset.visible = row==null
		details.visible = row!=null
		if row==null:
			fit(18)
			busy = false
			return
	var rows = [row] if bound else ui.host.settings.widgets
	menu.clear()
	for i in range(rows.size()):
		var r = rows[i]
		menu.add_item(str(i+1)+"   P"+str(r.side)+"   "+(ui.host.widgets.extra_name(r.source) if r.label.strip_edges().empty() else r.label))
	add.disabled = rows.size()>=ui.host.widgets.LIMIT
	duplicate_button.disabled = add.disabled or rows.empty()
	reset.disabled = rows.empty()
	details.visible = not rows.empty()
	var tall = 44
	row = null
	if details.visible:
		index = int(clamp(index,0,rows.size()-1))
		row = rows[index]
		menu.select(index)
		if row.source in ui.host.widgets.EXTRAS:
			source.select(ui.host.widgets.EXTRAS.find(row.source))
		show_looks()
		details.get_node("Player").select(row.side-1)
		title.text = ui.host.widgets.label_text(row)
		for k in controls:
			if controls[k] is OptionButton:
				controls[k].select(max(0,FONTS.find(row[k])) if k=="font" else row[k])
			elif controls[k] is CheckButton:
				controls[k].set_pressed_no_signal(row[k])
			else:
				controls[k].set_value(row[k])
		limits()
		tall = layout()
		picker.set_color(Color(row[ink]))
	else:
		menu.add_item("Nothing added yet")
	fit(tall)
	busy = false

func act(id):
	if typeof(id)==TYPE_STRING and id=="match":
		match_frame()
		return
	var rows = ui.host.settings.widgets
	if timer and row==null and id=="delete":
		var r = ui.host.widgets.fresh(ui,"timer")
		var home = ui.host.widgets.meter_home(8,1,r.unit>0)
		r.source = 8
		r.x = int(home.x)
		if r.text_y==0:
			r.text_y = ui.host.widgets.label_y(r)
		r.y = int(ui.host.widgets.timer_y(r,home.y))
		ui.focus_section("timer")
		ui.host.settings.meters.append(r)
		ui.sync()
		return
	if typeof(id)==TYPE_STRING and id in ["add","duplicate"] and not add.disabled:
		var r = ui.host.widgets.fresh(ui,"widgets") if id=="add" else row.duplicate()
		if id=="add":
			r.side = ui.selected_side
			r.source = 9
			ui.focus_section("widgets")
		r.x = 425 if id=="add" else r.x
		r.y = 108+rows.size()%6*23 if id=="add" else min(315,r.y+22)
		index = rows.size()
		rows.append(r)
	elif row!=null:
		var before = ui.host.widgets.label_y(row)
		if typeof(id)==TYPE_INT:
			ui.focus_section("timer" if timer else (ui.host.widgets.KINDS[row.source] if bound else "widgets"))
			# Nothing drawn yet: a plain or slanted bar becomes a drawing of itself.
			if id==5 and row.shape!=5 and row.mask==ui.host.widgets.TEMPLATE.mask:
				var skew = int(min(row.height*0.45,row.width/4.0)) if row.shape==1 else 0
				row.mask = preload("res://YourOnlyHUD/ShapeGrid.gd").slab(row.width,row.height,skew)
			row.shape = id
			# One pip shows nothing but full or empty.
			if id==2 and row.segments==1 and not row.source in SOLID:
				row.segments = 5
			ui.host.widgets.follow_label(row,before)
			ui.sync()
			return
		if id=="delete":
			if bound:
				ui.host.settings.meters.erase(row)
				ui.sync()
				return
			rows.remove(index)
		elif id in toggles:
			row[id] = controls[id].pressed
			if id=="live" and row.live:
				show_state()
			ui.host.widgets.follow_label(row,before)
			if id=="icons":
				# Icons sit in the middle, so the name moves above them.
				if icon_art() and row.text_y==0:
					row.text_y = -11
				sync()
		else:
			ink = id
			if (ink=="alt" and row.live) or (ink=="glow" and row.pulse>0):
				show_state()
	sync()
	ui.preview()

func change(v,key):
	if busy or row==null:
		return
	var before = ui.host.widgets.label_y(row)
	if key=="font":
		v = FONTS[v]
	if key=="source":
		v = ui.host.widgets.EXTRAS[v]
	if key=="look":
		pick_look(v)
		return
	if key=="select":
		index = v
		sync()
	elif key=="picker":
		row[ink] = v.to_html(false)
		if ink=="alt" and not row.live:
			row.live = true
			controls.live.set_pressed_no_signal(true)
			show_state()
		elif ink=="glow" and row.pulse==0:
			row.pulse = 1
			show_state()
			call_deferred("sync")
		elif ink=="shine" and row.light==0:
			row.light = 2
			controls.light.set_value(2)
		elif ink=="edge" and row.border==0:
			row.border = 1
			controls.border.set_value(1)
	elif key=="label":
		ui.host.widgets.set_label(row,v)
		fit(layout())
	else:
		if key=="font":
			# The same number of steps in the new font.
			var steps = max(1,round(row.text_size/float(16 if row.font==3 else 9)))
			row.text_size = ui.host.widgets.even_size(v,steps*(16 if v==3 else 9))
		row[key] = int(v)+1 if key=="side" else int(v)
	if key in ["side","source","label"]:
		menu.set_item_text(index,str(index+1)+"   P"+str(row.side)+"   "+(ui.host.widgets.extra_name(row.source) if row.label.strip_edges().empty() else row.label))
	if key=="pulse" and row.pulse>1 and row.shape==5 and row.border==0:
		row.border = 1
	if key in ["pulse","pulse_hp"] and row.pulse>0:
		show_state()
	if key in ["source","unit","pulse"]:
		sync()
	if key in ["source","height","gap","border","text_size","font","picker","pulse"]:
		ui.host.widgets.follow_label(row,before)
		busy = true
		place_label()
		busy = false
	if key in ["width","segments","font"]:
		limits()
	elif key in ["gap","center"]:
		fit(layout())
	ui.request_preview()
