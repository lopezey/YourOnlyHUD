extends Control
var ui
var grid
var header
var stage
var slider
var small
var large
var zoom = 2
var art
var hp
var widget
var face
var name_label
var meter
var plain
var last = ""
var backdrop
var label_field
var hide_text
var labeled = null
var relabeled = false
var wordy = false
var order = 0
# Where the preview sits in the stage, and how large it may get there.
var middle = Vector2(191,29)
var room = Vector2(365,52)

func setup(editor):
	ui = editor
	# Only the controls inside take clicks. The P1, P2 and Copy row sits behind.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop = ui.place(ColorRect.new(),self,-218,-26,640,360)
	backdrop.color = Color("101116")
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.hide()
	header = Label.new()
	header.align = Label.ALIGN_CENTER
	ui.place(header,self,0,27,382,17)
	stage = ui.place(Control.new(),self,0,45,382,153)
	stage.rect_clip_content = true
	art = Node2D.new()
	stage.add_child(art)
	art.position = Vector2(191,76)
	hp = preload("res://YourOnlyHUD/Bar.gd").new()
	art.add_child(hp)
	widget = preload("res://YourOnlyHUD/Widget.gd").new()
	widget.library = ui.host.library
	art.add_child(widget)
	face = ui.place(TextureRect.new(),art,-16,-16,32,32)
	face.expand = true
	face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	name_label = ui.place(Label.new(),art,-90,-8,180,16)
	name_label.align = Label.ALIGN_CENTER
	name_label.valign = Label.VALIGN_CENTER
	meter = preload("res://YourOnlyHUD/Meter.gd").new()
	art.add_child(meter)
	grid = ui.place(preload("res://YourOnlyHUD/ShapeGrid.gd").new(),self,4,104,310,80)
	grid.setup(ui)
	slider = ui.SliderScene.instance()
	slider.label_text = "Preview value (%)"
	slider.default_value = 65
	slider.step = 1
	ui.place(slider,self,4,204,192,25)
	slider.connect("value_changed",self,"change")
	label_field = ui.place(LineEdit.new(),self,0,0,108,15)
	label_field.max_length = 20
	label_field.placeholder_text = "No label"
	label_field.connect("text_changed",self,"relabel")
	label_field.connect("text_entered",self,"leave_label")
	hide_text = ui.place(CheckButton.new(),self,279,212,99,14)
	hide_text.text = "Hide text"
	hide_text.focus_mode = Control.FOCUS_NONE
	hide_text.set_meta("hint","Hides text here so you can see the shape. Your HUD keeps it")
	hide_text.connect("pressed",self,"refresh")
	ui.hint(hide_text)
	label_field.hide()
	hide_text.hide()
	small = ui.place(Button.new(),self,202,211,34,16)
	large = ui.place(Button.new(),self,239,211,34,16)
	small.text = "1x"
	large.text = "2x"
	small.connect("pressed",self,"resize",[1])
	large.connect("pressed",self,"resize",[2])

# In Advanced the preview shares the whole window with the canvas. Wide shapes
# get it above the canvas, tall ones beside it, whichever leaves more zoom.
func arrange(full):
	# The game scrolls any list under the pointer when the mouse is dragged, even
	# a covered one, and that would take the mouse away from the canvas.
	ui.scroll.visible = not full
	if full!=backdrop.visible:
		backdrop.visible = full
		if full:
			order = get_index()
			raise()
		else:
			get_parent().move_child(self,order)
	var above = grid.best_level(Vector2(624,190))>=grid.best_level(Vector2(424,302))
	var boxes = [Rect2(218,53,382,17),Rect2(218,71,382,153),Rect2(222,230,192,25),Rect2(420,237,34,16),Rect2(457,237,34,16)]
	if full and above:
		boxes = [Rect2(8,8,200,17),Rect2(8,32,624,84),Rect2(224,4,192,25),Rect2(538,10,45,16),Rect2(587,10,45,16)]
		grid.rect_position = Vector2(8,120)-rect_position
		grid.rect_size = Vector2(624,190)
	elif full:
		boxes = [Rect2(8,8,192,17),Rect2(8,28,192,192),Rect2(8,226,192,25),Rect2(8,257,45,16),Rect2(57,257,45,16)]
		grid.rect_position = Vector2(208,8)-rect_position
		grid.rect_size = Vector2(424,302)
	var parts = [header,stage,slider,small,large]
	for i in range(5):
		parts[i].rect_position = boxes[i].position-rect_position
		parts[i].rect_size = boxes[i].size
	label_field.rect_position = (Vector2(424,2) if above else Vector2(8,280))-rect_position
	hide_text.rect_position = (Vector2(497,238) if not full else (Vector2(424,17) if above else Vector2(8,297)))-rect_position
	hide_text.rect_size.x = 108 if full else 99
	header.align = Label.ALIGN_LEFT if full and above else Label.ALIGN_CENTER
	middle = stage.rect_size/2 if full else Vector2(191,29)
	room = stage.rect_size-Vector2(24,20) if full else Vector2(365,52)

# Whole steps keep the pixels even in the large view.
func fitted(size):
	var out = min(zoom,min(room.x/size.x,room.y/size.y))
	return Vector2.ONE*(floor(out) if grid.full and out>1 else out)

func relabel(value):
	if labeled!=null:
		ui.host.widgets.set_label(labeled,value)
		relabeled = true
		ui.request_preview()

func leave_label(_value):
	label_field.release_focus()

# The label of the element being drawn. The health bar has none.
func show_label(row):
	labeled = row if grid.full and row!=null and row.has("label") else null
	label_field.visible = labeled!=null
	widget.quiet = hide_text.pressed
	if labeled!=null and not label_field.has_focus():
		label_field.text = ui.host.widgets.label_text(labeled)
	if not grid.full and relabeled:
		relabeled = false
		ui.call_deferred("sync")

func set_sample(value):
	slider.set_block_signals(true)
	slider.set_value(value)
	slider.set_block_signals(false)

func change(value):
	if ui.managing or ui.tab in ["","bars","style"]:
		ui.sample = value
		if hp.visible:
			# Keep the previous HP for damage trails and healing flashes.
			show_hp(value/100.0)
			return
	refresh()

func show_hp(state):
	# Leave a visible recent hit at rest, even with extra decay disabled.
	var lost = 0.12
	if hit>0:
		lost = 0.3 if hit>HIT_FADE else 0.0
	hp.values(state,min(1.0,state+lost),max(0,state-0.08) if ui.active=="prediction" else -1)

# A sample hit, so a change to the damage trail can be seen.
const HIT_FADE = 1.0
var hit = 0.0
func play_hit():
	hit = HIT_FADE+0.4
	set_process(true)

func _process(delta):
	if hit<=0 or not hp.is_visible_in_tree():
		hit = 0.0
		set_process(false)
		return
	var time = ui.host.settings.decay/1000.0
	var before = hit
	# The second part lasts as long as the trail, then the bar rests again.
	hit -= delta if hit>HIT_FADE else delta/(time+0.5)
	if (before>HIT_FADE)!=(hit>HIT_FADE) or hit<=0:
		hit = max(0.0,hit)
		if hit==0:
			ui.request_preview()
		else:
			show_hp(slider.value/100.0)

func resize(amount):
	zoom = amount
	refresh()

func refresh():
	wordy = false
	show_element()
	hide_text.visible = wordy

# The room an element needs with its label, and how far its middle is off.
func reach(row,size):
	var top = -size.y/2.0
	var end = size.y/2.0
	if row.source<9 and not row.label==" ":
		top = min(top,row.text_y-row.text_size*0.4-2)
		end = max(end,row.text_y+row.text_size*0.4+2)
	return [Vector2(size.x,end-top),-round((top+end)/2)]

func show_element():
	var side = ui.selected_side
	var tab = "bars" if ui.tab=="" or ui.managing else ui.tab
	var s = ui.host.settings
	var gear = ui.dummy.gear
	var use_gear = gear!=null and gear.visible
	var key = "" if side==1 else "2"
	var kind = ui.tool_pages.items.kind
	var state = slider.value/100.0
	var row
	var custom = null
	# With the Health bar or Health effects section open, show the bar its
	# controls edit, even while the style's own bars are in use.
	# The one exception is an edited bar that is switched off in favor of the
	# style's. The style's bar is then the one to show.
	var editing_bar = ui.tab in ["bars","style"] and not ui.managing
	if editing_bar and s.native_bars:
		editing_bar = ui.host.bridge.shows_style(s,ui.host.defaults())
	if tab in ["bars","style"] and s.shape==3 and (editing_bar or not s.native_bars):
		custom = s
	elif tab in ["widgets","timer","items","page"]:
		var entry
		if tab=="page":
			entry = ui.host.widgets.find_meter(s.meters,side,"page")
		else:
			entry = ui.host.widgets.find_meter(s.meters,side,kind) if tab=="items" else ui.tool_pages[tab].row
		if entry!=null and entry.shape==5:
			custom = entry
	grid.bind(custom)
	# A tall picture stops above the shape buttons.
	if not grid.full:
		stage.rect_size.y = 153 if custom==null else 57
	ui.drawing(custom!=null)
	show_label(custom)
	art.position = middle if custom!=null else Vector2(191,76)
	var title = "Health bar" if ui.managing else ui.tabs.get(ui.section(),"Health bar")
	for child in art.get_children():
		child.hide()
	# Set once: hiding it, even for a moment, drops a drag in progress.
	# A portrait frame and a decoration have no value, unless the frame pulses with HP.
	var entry = ui.host.widgets.find_meter(s.meters,side,"page") if tab=="page" else (ui.tool_pages.widgets.row if tab=="widgets" else null)
	slider.visible = tab in ["items","widgets","bars","style","timer","page"] and (tab!="items" or kind!="name") and (tab!="page" or (entry!=null and entry.pulse>0)) and (tab!="widgets" or entry==null or entry.source!=9)
	small.visible = tab in ["page","items","widgets","bars","style"]
	large.visible = small.visible
	small.disabled = zoom==1
	large.disabled = zoom==2
	art.scale = Vector2.ONE*zoom
	header.text = "P%d   %s" % [side,title] if small.visible else "Choose a HUD element on the left"
	if tab=="timer":
		row = ui.tool_pages.timer.row
		header.text = "Timer"
		small.show()
		large.show()
		if row==null:
			name_label.text = str(int(round(state*3600)))
			name_label.add_font_override("font",get_font("font"))
			name_label.add_color_override("font_color",Color.white)
			name_label.show()
			return
	elif tab=="widgets":
		row = ui.tool_pages.widgets.row
		if row==null:
			header.text = "Add an element to preview it here"
			slider.hide()
			return
	elif tab=="items":
		row = ui.host.widgets.find_meter(s.meters,side,kind)
	if row!=null:
		var origin = ui.host.widgets.extra_name(row.source) if tab=="widgets" else ui.host.widgets.SOURCES[row.source]
		header.text = "Timer" if tab=="timer" else "P%d   %s" % [row.side,origin]
		widget.render(row,null,{row.side:{"hp":state,"burst":state,"super":state,"air":1,"air_max":2,"cancels":1,"cancels_max":2,"level":max(2,row.pulse_level) if row.pulse>0 else 2}},null,ui.host.widgets.SOURCES[row.source],state)
		wordy = widget.wordy
		widget.z_index = 0
		widget.position = Vector2.ZERO
		widget.show()
		if row.shape==3:
			art.scale = Vector2.ONE*min(zoom,144.0/min(120,row.width))
		else:
			var wide = row.width+(66 if row.icons and row.source==2 else 0)
			var need = reach(row,Vector2(wide,row.height))
			if row.shape==5:
				widget.position.y = need[1]
			art.scale = fitted(need[0]) if row.shape==5 else Vector2.ONE*min(zoom,min(365.0/wide,(145.0 if row.shape==6 else 365.0)/row.height))
		return
	if tab=="page":
		var original = ui.dummy.get_node("%%P%dPortrait" % side)
		face.texture = original.texture
		face.material = original.material
		face.flip_h = original.flip_h
		face.rect_pivot_offset = Vector2(16,16)
		face.rect_scale = Vector2.ONE*s["portrait_size"+key]/100.0
		ui.sample_frames.frame_for(face,s["portrait_frame"+key])
		face.visible = s["portrait_visible"+key]
		var backing = ui.host.widgets.find_meter(s.meters,side,"page")
		if backing!=null:
			widget.render(backing,null,{side:{"hp":state}},null,"")
			wordy = widget.wordy
			# Behind the portrait, but never behind this panel.
			widget.z_index = 0
			widget.position = Vector2.ZERO
			widget.show()
			art.scale = fitted(Vector2(1,backing.height) if not grid.full else Vector2(backing.width,backing.height)) if backing.shape==5 else Vector2.ONE*zoom
		if not face.visible:
			header.text += "  (hidden)"
		return
	if tab=="items" and not s[kind+key+"_visible"]:
		header.text += "  (hidden)"
		return
	if tab=="items" and kind=="name":
		name_label.text = ui.dummy.names[side]
		name_label.add_font_override("font",ui.host.elements.font_for(s,"name"+key))
		name_label.add_color_override("font_color",s["name"+key+"_color"])
		art.scale *= s["name"+key+"_size"]/100.0
		name_label.show()
		return
	if tab in ["bars","style"] and s.native_bars:
		header.text += "  (default bars in use)"
	if tab in ["bars","style"] and (editing_bar or not s.native_bars):
		var width = s[ui.host.position_key("width",side)]
		hp.configure(s,side,ui.host.library.texture(s.image),ui.host.library.texture(s.frame_image))
		hp.scale.x = 1 if side==1 else -1
		hp.position.x = -hp.scale.x*width/2
		art.scale = fitted(Vector2(width,s[ui.host.position_key("height",side)])) if grid.full else Vector2.ONE*min(zoom,365.0/width)
		show_hp(state)
		hp.show()
		return
	if not tab in ["items","bars","style"]:
		return
	var id = "Health" if tab!="items" else kind.capitalize()
	var design = s.get(kind+key+"_design",0) if tab=="items" else 0
	if tab=="items":
		art.scale *= ui.host.elements.stretch(s,kind+key)
	if design>0 or id in ["Air","Cancel"]:
		var width = (170 if use_gear else 96) if kind=="super" else 90
		if kind in ["air","cancel"]:
			width = 60
		meter.setup(kind,side,max(1,design),get_font("font"),width)
		meter.relax(art.scale)
		meter.modulate = s[kind+key+"_color"]
		meter.set_state(null,{"burst_enabled":true,"burst_ready":state==1,"burst":state,"super":state,"level":2,"air":round(state*2),"air_max":2,"cancels":round(state*2),"cancels_max":2})
		meter.update()
		meter.show()
		return
	var token = str(use_gear)+id+str(side)
	if token!=last:
		if plain!=null:
			plain.queue_free()
		last = token
		if use_gear:
			plain = gear.get_node("P%d/" % side+id).duplicate(4)
			art.add_child(plain)
			plain.scale.x = 1 if side==1 else -1
			plain.position = Vector2(-plain.size.x*plain.scale.x/2,-plain.size.y/2)
		else:
			var path = "P%dHealthBar" % side
			if id=="Burst":
				path = "P%dBurstMeter" % side
			if id=="Super":
				path = "ActiveP%dSuperMeter" % side
			plain = ui.dummy.get_node("%"+path).duplicate(0)
			art.add_child(plain)
			plain.rect_position = -plain.rect_size/2
	plain.show()
	plain.modulate = s[kind+key+"_color"] if tab=="items" else Color.white
	if use_gear:
		plain.show_values(state)
		art.scale *= min(1.0,365.0/plain.size.x/art.scale.x)
	else:
		plain.ratio = state
		art.scale *= min(1.0,365.0/plain.rect_size.x/art.scale.x)
		if id=="Burst" and plain.get_child_count()>0:
			plain.get_child(0).visible = state==1
