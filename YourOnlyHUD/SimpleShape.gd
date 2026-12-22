extends Control
# The easy controls write the same pixel mask as the drawing tools.
const NAMES = ["Straight","Slanted","Cut corners","Rounded","Pointed","Notched","Circle","Spiked"]
var grid
var buttons = []
var slope
var depth
var revert
var status
var original = ""
var current = ""
var choice = -1
var busy = false
var previous_field = ""
var reversed = false

func setup(owner_grid):
	grid = owner_grid
	var ui = grid.ui
	for i in range(NAMES.size()):
		var b = ui.place(Button.new(),self,(i%4)*94,int(i/4)*18,92,16)
		b.text = NAMES[i]
		b.connect("pressed",self,"choose",[i])
		buttons.append(b)
	slope = slider("Slant (%)",0,-100)
	depth = slider("Corner depth (%)",190,0)
	status = ui.place(Label.new(),self,0,73,234,16)
	status.clip_text = true
	revert = ui.place(Button.new(),self,237,73,137,16)
	revert.text = "Restore original"
	revert.connect("pressed",self,"restore")

func slider(title,x,low):
	var control = grid.ui.SliderScene.instance()
	control.label_text = title
	control.min_value = low
	control.max_value = 100
	control.default_value = 0
	control.step = 1
	grid.ui.place(control,self,x,40,184,25)
	control.connect("value_changed",self,"adjust",[title])
	return control

func begin():
	original = grid.data.mask
	current = original
	reversed = grid.flipped
	choice = -1
	set_values(0,0)
	refresh()

func set_values(a,b):
	busy = true
	slope.set_value(a)
	depth.set_value(b)
	busy = false
	previous_field = ""

func refresh():
	for i in range(buttons.size()):
		buttons[i].add_color_override("font_color",Color("64d26b") if choice==i else Color.white)
	revert.disabled = grid.data.mask==original
	# A circle has neither, and they would replace a shape drawn by hand.
	var plain = grid.data.mask==grid.slab(int(grid.dimensions.x),int(grid.dimensions.y))
	slope.visible = choice!=6 and (choice>=0 or plain)
	depth.visible = slope.visible
	status.text = "%dx%d   " % [grid.dimensions.x,grid.dimensions.y]
	status.text += "Pick a shape, or draw in Advanced" if choice<0 else "Click Advanced to edit pixels"

func choose(id):
	choice = id
	set_values(35 if id==1 else 0,[0,0,50,100,90,65,0,35][id])
	generate(true)

func adjust(_value,field):
	if busy or not visible or grid.data==null:
		return
	if choice<3:
		choice = 2 if depth.value>0 else (1 if slope.value!=0 else 0)
	var new_step = previous_field!=field or not Input.is_mouse_button_pressed(BUTTON_LEFT)
	generate(new_step)
	previous_field = field

func restore():
	if grid.data.mask==original:
		return
	grid.remember()
	grid.data.mask = original
	grid.bind(grid.data)
	begin()
	grid.ui.request_preview()

func generate(save_step):
	var w = int(grid.dimensions.x)
	var h = int(grid.dimensions.y)
	var lean = even_lean(slope.value/100.0,w,h)
	var radius = min((w-abs(lean)-1)*0.5,h*0.5)*depth.value/100.0
	var bits = PoolByteArray()
	bits.resize(int((w*h+7)/8))
	for i in range(bits.size()):
		bits[i] = 0
	if choice>5:
		bits = draw_round(bits,w,h)
	for y in range(h if choice<6 else 0):
		var t = float(y)/(h-1)
		var dist = min(y,h-1-y)
		var inset = max(0,radius-dist)
		match choice:
			3:
				var v = max(0,radius-dist-0.5)
				inset = radius-sqrt(max(0,radius*radius-v*v))
			4:
				inset = radius*abs(2*t-1)
			5:
				inset = radius*(1-abs(2*t-1))
		# Equal steps: every column of the slant covers the same number of rows.
		var shift = sign(lean)*floor((h-y-0.5)*(abs(lean)+1)/h)
		var trim = min(round(inset),floor((w-abs(lean)-1)/2))
		var left = int(trim+shift-min(0,lean))
		var right = int(w-trim+shift-max(0,lean))
		if grid.flipped:
			var old_left = left
			left = w-right
			right = w-old_left
		for x in range(left,right):
			var i = y*w+x
			bits[i>>3] |= 128 >> (i%8)
	if save_step and grid.pack_pixels(bits,w,h)!=grid.data.mask:
		grid.remember()
	grid.pixels = bits
	grid.commit()
	current = grid.data.mask
	grid.last = Vector2(-1,-1)
	refresh()

# Steep slants look ragged unless their steps repeat evenly, so those settle on
# the nearest clean angle. 100% is an exact diagonal.
func even_lean(share,w,h):
	var wanted = abs(share)*(h-1)
	if wanted>h*0.4:
		var best = h
		for part in [2/3.0,0.5]:
			if abs(h*part-1-wanted)<abs(best-1-wanted):
				best = round(h*part)
		wanted = best-1
	return sign(share)*min(round(wanted),w-1)

# Spikes reach the edges of the box. Corner depth sets their length and slant
# turns them.
func draw_round(bits,w,h):
	# Byte arrays are passed by value, so hand the result back.
	var spiked = choice==7
	var half = Vector2(w,h)/2.0
	var share = 1.0-0.85*depth.value/100.0
	var radius = min(half.x,half.y)*share
	for y in range(h):
		for x in range(w):
			var p = Vector2(x+0.5,y+0.5)-half
			if (p.length()<=radius) if spiked else ((p/half).length()<=1):
				bits[index(x,y,w)>>3] |= 128 >> (index(x,y,w)%8)
	if not spiked:
		return bits
	# Thorns keep the same base width and stretch to the edges of the box.
	for i in range(8):
		var turn = (i+slope.value/100.0)*TAU/8
		var tip = half*Vector2(cos(turn),sin(turn))
		var out = tip.normalized()
		var wide = out.tangent()*radius*0.3
		var root = out*radius*0.9
		var thorn = PoolVector2Array([root+wide,tip,root-wide])
		var low = Vector2(min(tip.x,min(thorn[0].x,thorn[2].x)),min(tip.y,min(thorn[0].y,thorn[2].y)))+half
		var high = Vector2(max(tip.x,max(thorn[0].x,thorn[2].x)),max(tip.y,max(thorn[0].y,thorn[2].y)))+half
		for y in range(max(0,floor(low.y)),min(h,ceil(high.y))):
			for x in range(max(0,floor(low.x)),min(w,ceil(high.x))):
				if Geometry.is_point_in_polygon(Vector2(x+0.5,y+0.5)-half,thorn):
					bits[index(x,y,w)>>3] |= 128 >> (index(x,y,w)%8)
	return bits

func index(x,y,w):
	return y*w+(w-1-x if grid.flipped else x)
