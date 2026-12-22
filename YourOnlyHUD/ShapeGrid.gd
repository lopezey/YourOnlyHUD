extends Control
# Saved shapes keep their source dimensions. Resizing samples the source
# without rewriting it until the next stroke. Old saves use 24x10 hex.
const HEX = "0123456789abcdef"
const START = "03ffff0fffff3fffff7ffffffffffffffffffffffefffffcfffff0ffffc0"
const LEVELS = [1,2,3,4,5,6,8,10,12,16,20,24]
const BRUSH_MAX = 16
# Tools and keys follow Aseprite's defaults.
enum {PENCIL,ERASER,BUCKET,LINE,BOX,SOLID_BOX,OVAL,SOLID_OVAL,MOVE,HAND}
const TOOLS = ["Pencil","Eraser","Bucket","Line","Box","Solid box","Oval","Solid oval","Move","Hand"]
const TOOL_KEYS = ["B","E","G","L","U","U again","Shift+U","Shift+U again","V","H"]
const ZOOM_KEYS = {KEY_1:1,KEY_2:2,KEY_3:4,KEY_4:8,KEY_5:16,KEY_6:24}
const HELP = ["""B   Pencil
E   Eraser
G   Bucket
L   Line
U   Box, again for solid
Shift+U   Oval, again for solid
V   Move
H   Hand

+ and -   Brush size
1 to 6   Zoom
Ctrl+0   Fit
Shift+H   Flip sideways
Shift+V   Flip upside down""","""Left click   Draw
Shift   Line from last point
Ctrl+Shift   Snap that line
Ctrl+drag   Move the drawing
Space+drag   Pan
Wheel   Zoom
Ctrl+wheel   Brush size
Shift+wheel   Scroll sideways

Ctrl+Z   Undo
Ctrl+Y   Redo
F   Fill all
Delete   Clear all
Esc   Done"""]
const HELP_END = "Box and Oval: hold Shift for equal sides, Ctrl to draw from the center.\nLine: hold Shift to snap."
var ui
var simple
var presets
var simple_tab
var pixels_tab
var pixel_controls = []
var easy = true
var data
var history = []
var stroke = 0
var last = Vector2(-1,-1)
var undo
var hint
var size_label
var zoom_out
var zoom_in
var dimensions = Vector2.ZERO
var flipped = false
var level = 0
var origin = Vector2.ZERO
var pointer = Vector2(-1,-1)
var pan_start
var line = false
var shift_down = false
var ctrl_down = false
var tool_id = PENCIL
var form = PENCIL
var tool_menu
var redo
var future = []
var anchor = Vector2(-1,-1)
var lifted = []
var lifted_to = Vector2.ZERO
var help
var help_button
var brush = 1
var brush_label
var brush_less
var brush_more
var full = false
var done
var column = []
var pixels = PoolByteArray()
var current = ""

static func pack_pixels(bits,w,h):
	return "%dx%d:" % [w,h]+Marshalls.raw_to_base64(bits)

static func unpack_pixels(mask):
	if not mask is String or mask.length()>6210:
		return null
	if mask.length()==60 and mask.find(":")==-1:
		var old = PoolByteArray()
		for i in range(0,60,2):
			var a = HEX.find(mask[i])
			var b = HEX.find(mask[i+1])
			if a<0 or b<0:
				return null
			old.append((a<<4)|b)
		return [24,10,old]
	var colon = mask.find(":")
	if colon<3 or colon>7:
		return null
	var dims = mask.left(colon).split("x")
	if dims.size()!=2 or not dims[0].is_valid_integer() or not dims[1].is_valid_integer():
		return null
	var w = int(dims[0])
	var h = int(dims[1])
	if w<1 or w>310 or h<1 or h>120:
		return null
	var encoded = mask.substr(colon+1)
	var count = int((w*h+7)/8)
	if encoded.length()!=4*int((count+2)/3):
		return null
	var bits = Marshalls.base64_to_raw(encoded)
	if bits.size()!=count or pack_pixels(bits,w,h)!=mask:
		return null
	return [w,h,bits]

# A drawing that matches the game's health bar, including the old slanted and
# pointed looks, so drawing starts from the bar that was already showing.
static func from_bar(tex,w,h,look):
	var art = tex.get_data()
	var bits = PoolByteArray()
	bits.resize(int((w*h+7)/8))
	for i in range(bits.size()):
		bits[i] = 0
	art.lock()
	for y in range(h):
		var v = (y+0.5)/h
		for x in range(w):
			var u = (x+0.5)/w
			if look==1:
				u -= (0.5-v)*0.035
			if u<0 or u>=1 or (look==2 and min(u,1-u)<0.028*abs(v*2-1)):
				continue
			if art.get_pixel(int(u*art.get_width()),int(v*art.get_height())).a>0.5:
				var i = y*w+x
				bits[i>>3] |= 128 >> (i%8)
	art.unlock()
	return pack_pixels(bits,w,h)

# A plain bar whose top leans this many pixels toward its full end.
static func slab(w,h,lean=0):
	var bits = PoolByteArray()
	bits.resize(int((w*h+7)/8))
	for i in range(bits.size()):
		bits[i] = 0
	for y in range(h):
		var shift = int(floor((h-y-0.5)*(lean+1)/h))
		for x in range(shift,w-lean+shift):
			var i = y*w+x
			bits[i>>3] |= 128 >> (i%8)
	return pack_pixels(bits,w,h)

static func valid(mask):
	return unpack_pixels(mask)!=null

# Convert runs instead of interpolating cells. Rounded boundaries match
# the original renderer even for odd widths and downscaled legacy shapes.
static func runs(mask,w,h):
	var src = unpack_pixels(mask)
	var out = []
	if src==null:
		return out
	var sw = src[0]
	var sh = src[1]
	var bits = src[2]
	for y in range(sh):
		var top = round(y*h/float(sh))
		var bottom = round((y+1)*h/float(sh))
		if bottom<=top:
			continue
		var start = -1
		var offset = y*sw
		for x in range(sw+1):
			var i = offset+x
			if x<sw and (bits[i>>3] & (128 >> (i%8)))!=0:
				if start<0:
					start = x
			elif start>=0:
				var left = round(start*w/float(sw))
				var right = round(x*w/float(sw))
				if right>left:
					out.append(Rect2(left,top,right-left,bottom-top))
				start = -1
	return out

static func raster(mask,w,h):
	var src = unpack_pixels(mask)
	if src!=null and src[0]==w and src[1]==h:
		return src[2]
	var result = PoolByteArray()
	result.resize(int((w*h+7)/8))
	for j in range(result.size()):
		result[j] = 0
	for span in runs(mask,w,h):
		for y in range(span.position.y,span.end.y):
			for x in range(span.position.x,span.end.x):
				var i = y*w+x
				result[i>>3] |= 128 >> (i%8)
	return result

func setup(editor):
	ui = editor
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	for i in range(4):
		var b = ui.place(Button.new(),self,312+(i%2)*32,int(i/2)*16,30,15)
		b.text = ["Fill","Clear","Undo","Redo"][i]
		b.connect("pressed",self,"command",[i])
		if i==2:
			undo = b
		elif i==3:
			redo = b
	zoom_out = ui.place(Button.new(),self,312,32,30,15)
	zoom_in = ui.place(Button.new(),self,344,32,30,15)
	zoom_out.text = "-"
	zoom_in.text = "+"
	zoom_out.connect("pressed",self,"zoom_step",[-1])
	zoom_in.connect("pressed",self,"zoom_step",[1])
	var fit = ui.place(Button.new(),self,312,48,62,15)
	fit.text = "Fit"
	fit.connect("pressed",self,"fit_view")
	tool_menu = ui.place(OptionButton.new(),self,312,64,62,16)
	tool_menu.clip_text = true
	for i in range(TOOLS.size()):
		tool_menu.add_item(TOOLS[i])
	tool_menu.connect("item_selected",self,"set_tool")
	help_button = ui.place(Button.new(),self,0,0,40,15)
	help_button.text = "Keys"
	help_button.connect("pressed",self,"toggle_help")
	done = ui.place(Button.new(),self,0,0,60,18)
	done.text = "Done"
	done.connect("pressed",self,"set_mode",[true])
	brush_less = ui.place(Button.new(),self,305,114,16,15)
	brush_less.text = "-"
	brush_less.connect("pressed",self,"set_brush",[-1])
	brush_label = ui.place(Label.new(),self,321,114,37,15)
	brush_label.align = Label.ALIGN_CENTER
	brush_label.valign = Label.VALIGN_CENTER
	brush_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brush_more = ui.place(Button.new(),self,358,114,16,15)
	brush_more.text = "+"
	brush_more.connect("pressed",self,"set_brush",[1])
	column = [tool_menu,get_child(0),get_child(1),undo,redo,zoom_out,zoom_in,fit,brush_less,brush_label,brush_more,help_button,done]
	size_label = ui.place(Label.new(),self,0,81,140,14)
	hint = ui.place(Label.new(),self,141,81,235,14)
	hint.align = Label.ALIGN_RIGHT
	hint.clip_text = true
	for label in [size_label,hint]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pixel_controls = get_children()
	simple = ui.place(preload("res://YourOnlyHUD/SimpleShape.gd").new(),self,0,0,374,95)
	simple.setup(self)
	presets = ui.place(preload("res://YourOnlyHUD/ShapePresets.gd").new(),self,0,131,374,17)
	presets.setup(self)
	simple_tab = ui.place(Button.new(),self,0,-77,74,16)
	pixels_tab = ui.place(Button.new(),self,300,-77,74,16)
	simple_tab.text = "Simple"
	pixels_tab.text = "Advanced"
	simple_tab.connect("pressed",self,"set_mode",[true])
	pixels_tab.connect("pressed",self,"set_mode",[false])
	connect("mouse_exited",self,"leave")
	set_brush(0)
	hide()

func set_brush(change):
	brush = int(clamp(brush+change,1,BRUSH_MAX))
	brush_label.text = "Size %d" % brush
	brush_less.disabled = brush==1
	brush_more.disabled = brush==BRUSH_MAX
	update()

func zoom_step(change):
	zoom_at(change,rect_size/2)

# Advanced covers the whole editor: the finished look, the canvas and the tools.
func arrange():
	ui.inspector.arrange(full)
	if not full:
		rect_position = Vector2(4,104)
		rect_size = Vector2(310,80)
		return
	# Everything below is placed from the left edge of the canvas.
	var base = Vector2(8,332)-rect_position-ui.inspector.rect_position
	var x = 0
	var widths = [88,34,38,38,38,20,20,32,20,48,20,40,60]
	for i in range(column.size()):
		if i in [1,5,8,11]:
			x += 8
		if i==column.size()-1:
			x = 624-widths[i]
		column[i].rect_position = base+Vector2(x,0)
		column[i].rect_size = Vector2(widths[i],18)
		x += widths[i]+4
	size_label.rect_position = base+Vector2(0,-18)
	hint.rect_position = base+Vector2(224,-18)
	hint.rect_size.x = 400

# The largest zoom that shows the whole drawing in this much room.
func best_level(room):
	var out = 0
	while out+1<LEVELS.size() and dimensions.x*LEVELS[out+1]<=room.x and dimensions.y*LEVELS[out+1]<=room.y:
		out += 1
	return out

func set_mode(on):
	var moved = full==on
	easy = on
	full = not on
	stroke = 0
	line = false
	simple.visible = easy
	simple_tab.disabled = easy
	pixels_tab.disabled = not easy
	for control in pixel_controls:
		control.visible = not easy
	for n in [simple_tab,pixels_tab,presets]:
		n.visible = easy
	if help!=null:
		toggle_help()
	if moved:
		pixels_tab.release_focus()
		done.release_focus()
		arrange()
		fit_view()
		if data!=null:
			ui.request_preview()
	set_tool(tool_id)
	if easy and data!=null:
		if simple.current!=data.mask or simple.reversed!=flipped:
			simple.begin()
		else:
			simple.refresh()
	update()

func bind(row):
	if row==null:
		data = null
		if full:
			set_mode(true)
		current = ""
		history.clear()
		future.clear()
		stroke = 0
		line = false
		hide()
		return
	var fresh = data==null or data!=row or not visible
	var hp = row.has("native_bars")
	var side = ui.selected_side
	var w = row[ui.host.position_key("width",side)] if hp else row.width
	var h = row[ui.host.position_key("height",side)] if hp else row.height
	var reverse = side==2 if hp else row.reverse
	var changed = fresh or dimensions!=Vector2(w,h) or flipped!=reverse
	data = row
	show()
	if fresh:
		history.clear()
		future.clear()
	if changed or current!=data.mask:
		dimensions = Vector2(w,h)
		flipped = reverse
		current = data.mask
		pixels = raster(current,w,h)
		if changed:
			if full:
				arrange()
			fit_view()
		update()
	undo.disabled = history.empty()
	redo.disabled = future.empty()
	if fresh:
		simple.current = ""
		set_mode(easy)
	elif easy:
		if simple.current!=data.mask:
			simple.begin()
		else:
			if simple.reversed!=flipped:
				simple.reversed = flipped
				simple.set_values(-simple.slope.value,simple.depth.value)
			simple.refresh()

func leave():
	if line:
		return
	pointer = Vector2(-1,-1)
	if visible:
		describe()
		update()

func fit_view():
	stroke = 0
	line = false
	last = Vector2(-1,-1)
	level = best_level(rect_size)
	origin = Vector2.ZERO
	constrain()

func zoom_at(delta,point):
	var next = int(clamp(level+delta,0,LEVELS.size()-1))
	origin = point-(point-origin)*LEVELS[next]/LEVELS[level]
	level = next
	constrain()

func constrain():
	pointer = Vector2(-1,-1)
	var free = rect_size-dimensions*LEVELS[level]
	for i in range(2):
		origin[i] = floor(free[i]/2) if free[i]>=0 else round(clamp(origin[i],free[i],0))
	zoom_out.disabled = level==0
	zoom_in.disabled = level==LEVELS.size()-1
	describe()
	update()

func cell_at(point):
	return ((point-origin)/LEVELS[level]).floor()

func index_of(cell):
	var x = dimensions.x-1-cell.x if flipped else cell.x
	return int(cell.y*dimensions.x+x)

func describe():
	size_label.text = "%dx%d   %dx" % [dimensions.x,dimensions.y,LEVELS[level]]
	var on = Rect2(Vector2.ZERO,dimensions).has_point(pointer)
	if on or line:
		size_label.text += "   %d,%d" % [pointer.x,pointer.y]
		hint.text = [
			"Shift: line   Ctrl+wheel: brush size","Shift: line   Ctrl+wheel: brush size",
			"Click an area to fill it","Drag a line   Shift: snap",
			"Shift: square   Ctrl: from center","Shift: square   Ctrl: from center",
			"Shift: circle   Ctrl: from center","Shift: circle   Ctrl: from center",
			"Drag to move the drawing","Drag to pan"][tool_id]
		if line:
			hint.text = "Release to "+("draw" if adding() else "erase")
		elif shift_down and tool_id<=ERASER:
			hint.text = "Click: line from last point   Ctrl: snap" if last.x>=0 else "Shift-drag to make a line"
	else:
		hint.text = "B: pencil   E: eraser   Wheel: zoom"+"   Middle drag: pan   Esc: done"

func remember():
	history.append(data.mask)
	if history.size()>32:
		history.pop_front()
	undo.disabled = false
	future.clear()
	redo.disabled = true

func commit():
	current = pack_pixels(pixels,dimensions.x,dimensions.y)
	data.mask = current
	if data.has("native_bars"):
		data.native_bars = false
	update()
	ui.request_preview()

func command(id):
	last = Vector2(-1,-1)
	if id==2:
		if not history.empty():
			future.append(data.mask)
			data.mask = history.pop_back()
			bind(data)
			ui.request_preview()
	elif id==3:
		if not future.empty():
			history.append(data.mask)
			data.mask = future.pop_back()
			bind(data)
			ui.request_preview()
	else:
		remember()
		for i in range(pixels.size()):
			pixels[i] = 255 if id==0 else 0
		commit()

# Pixels of a straight line, stepping evenly along its whole length.
func line_cells(from,to):
	var d = to-from
	var long = 0 if abs(d.x)>=abs(d.y) else 1
	var count = abs(d[long])+1
	var out = []
	for n in range(count):
		var p = from
		p[long] += n*sign(d[long])
		p[1-long] += floor((n+0.5)*(abs(d[1-long])+1)/count)*sign(d[1-long])
		out.append(p)
	return out

# Snap to level, upright or a slant whose steps all have the same length.
func line_end(from,to):
	var snap = shift_down if form==LINE else ctrl_down
	if not snap:
		return to
	var d = to-from
	var long = 0 if abs(d.x)>=abs(d.y) else 1
	var a = abs(d[long])+1
	var b = abs(d[1-long])+1
	var p = from
	if a==1:
		return to
	if a/b>6:
		p[long] = to[long]
		return p
	var run = 1
	for k in [2,3,4]:
		if abs(atan2(b,a)-atan2(1,k))<abs(atan2(b,a)-atan2(1,run)):
			run = k
	var rise = max(1,round(a/run))
	while rise>=1:
		p = from
		p[long] += (rise*run-1)*sign(d[long])
		p[1-long] += (rise-1)*sign(d[1-long])
		if Rect2(Vector2.ZERO,dimensions).has_point(p):
			return p
		rise -= 1
	return to

# Only the eraser takes pixels away.
func adding():
	return tool_id!=ERASER

# Everything the current drag would change if released now.
func planned():
	var to = inside(pointer)
	if form in [PENCIL,LINE]:
		return stamp(line_cells(anchor,line_end(anchor,to)))
	var d = pointer-anchor
	if shift_down:
		var side = max(abs(d.x),abs(d.y))
		d = Vector2(side*(1 if d.x>=0 else -1),side*(1 if d.y>=0 else -1))
	var from = anchor-d if ctrl_down else anchor
	var end = anchor+d
	var low = Vector2(min(from.x,end.x),min(from.y,end.y))
	var size = (end-from).abs()+Vector2.ONE
	var cells = []
	var filled = form in [SOLID_BOX,SOLID_OVAL]
	var ends = []
	for y in range(size.y):
		var cut = 0
		if form in [OVAL,SOLID_OVAL]:
			var t = (y+0.5)*2/size.y-1
			cut = min(floor((size.x-1)/2),round(size.x/2*(1-sqrt(max(0,1-t*t)))))
		ends.append(cut)
	for y in range(size.y):
		var left = ends[y]
		var right = size.x-1-left
		# An outline also covers the step up to the next row.
		var reach = left
		if y==0 or y==size.y-1:
			reach = right
		else:
			reach = max(left,max(ends[y-1],ends[y+1])-1)
		for x in range(left,right+1):
			if filled or x<=reach or x>=size.x-1-reach:
				cells.append(low+Vector2(x,y))
	return on_canvas(cells) if filled else stamp(cells)

func on_canvas(cells):
	var area = Rect2(Vector2.ZERO,dimensions)
	var out = {}
	for cell in cells:
		if area.has_point(cell):
			out[cell] = true
	return out

func lit(cell):
	var i = index_of(cell)
	return (pixels[i>>3] & (128 >> (i%8)))!=0

func lit_cells():
	var out = []
	for y in range(dimensions.y):
		for x in range(dimensions.x):
			if lit(Vector2(x,y)):
				out.append(Vector2(x,y))
	return out

# Replace the drawing with these cells. Anything off the edge is dropped.
func redraw(cells):
	for i in range(pixels.size()):
		pixels[i] = 0
	for cell in on_canvas(cells):
		var i = index_of(cell)
		pixels[i>>3] |= 128 >> (i%8)

func flip(upright):
	remember()
	last = Vector2(-1,-1)
	var out = []
	for cell in lit_cells():
		out.append(Vector2(cell.x,dimensions.y-1-cell.y) if upright else Vector2(dimensions.x-1-cell.x,cell.y))
	redraw(out)
	commit()

func pour(cell):
	var was = lit(cell)
	if was==adding():
		return
	remember()
	var area = Rect2(Vector2.ZERO,dimensions)
	var queue = [cell]
	mark(cell)
	while not queue.empty():
		var here = queue.pop_back()
		for step in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var next = here+step
			if area.has_point(next) and lit(next)==was:
				mark(next)
				queue.append(next)
	commit()

func lift():
	form = MOVE
	anchor = pointer
	lifted = lit_cells()
	lifted_to = Vector2.ZERO
	remember()

func carry():
	var by = pointer-anchor
	if by==lifted_to:
		return
	lifted_to = by
	var out = []
	for cell in lifted:
		out.append(cell+by)
	redraw(out)
	commit()

func set_tool(id):
	tool_id = id
	form = id
	tool_menu.select(id)
	tool_menu.release_focus()
	var shape = {MOVE:Control.CURSOR_MOVE,HAND:Control.CURSOR_DRAG}.get(id,Control.CURSOR_CROSS)
	mouse_default_cursor_shape = Control.CURSOR_ARROW if easy else shape
	describe()
	update()

func toggle_help():
	if help!=null:
		help.queue_free()
		help = null
		return
	help = ui.place(Panel.new(),get_parent(),130-218,28-26,380,262)
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(3):
		var words = ui.place(Label.new(),help,12 if i!=1 else 196,8 if i<2 else 226,360 if i==2 else 176,30)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.text = HELP_END if i==2 else HELP[i]

# Runs before buttons see the key, so Space never presses a focused one.
func _input(event):
	if easy or data==null or ui.suspended or not event is InputEventKey or not is_visible_in_tree():
		return
	var focus = get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var key = event.scancode
	if key==KEY_SPACE:
		get_tree().set_input_as_handled()
		return
	if not event.pressed or stroke!=0 or event.alt:
		return
	var used = true
	if event.control:
		match key:
			KEY_Z:
				command(3 if event.shift else 2)
			KEY_Y:
				command(3)
			KEY_0:
				fit_view()
			_:
				used = false
	elif event.shift and key in [KEY_H,KEY_V]:
		flip(key==KEY_V)
	elif key==KEY_U:
		var plain = OVAL if event.shift else BOX
		set_tool(plain+1 if tool_id==plain else plain)
	elif key in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]:
		set_brush(1)
	elif key in [KEY_MINUS,KEY_KP_SUBTRACT]:
		set_brush(-1)
	elif event.shift:
		used = false
	elif ZOOM_KEYS.has(key):
		zoom_at(LEVELS.find(ZOOM_KEYS[key])-level,rect_size/2)
	else:
		match key:
			KEY_B:
				set_tool(PENCIL)
			KEY_E:
				set_tool(ERASER)
			KEY_G:
				set_tool(BUCKET)
			KEY_L:
				set_tool(LINE)
			KEY_V:
				set_tool(MOVE)
			KEY_H:
				set_tool(HAND)
			KEY_F:
				command(0)
			KEY_DELETE,KEY_BACKSPACE:
				command(1)
			_:
				used = false
	if used:
		get_tree().set_input_as_handled()

func inside(cell):
	return Vector2(clamp(cell.x,0,dimensions.x-1),clamp(cell.y,0,dimensions.y-1))

func finish_line():
	line = false
	remember()
	for cell in planned():
		mark(cell)
	last = line_end(anchor,inside(pointer)) if form in [PENCIL,LINE] else inside(pointer)
	stroke = 0
	form = tool_id
	describe()
	commit()

# Every pixel the brush covers along these cells, once each.
func stamp(cells):
	var tip = []
	var middle = (brush-1)/2.0
	for y in range(brush):
		for x in range(brush):
			if brush<4 or Vector2(x-middle,y-middle).length()<=brush/2.0:
				tip.append(Vector2(x-floor(middle),y-floor(middle)))
	var area = Rect2(Vector2.ZERO,dimensions)
	var out = {}
	for cell in cells:
		for part in tip:
			if area.has_point(cell+part):
				out[cell+part] = true
	return out

func mark(cell):
	var i = index_of(cell)
	var bit = 128 >> (i%8)
	var old = pixels[i>>3]
	pixels[i>>3] = (old | bit) if adding() else (old & ~bit)
	return pixels[i>>3]!=old

# Shift and Ctrl can go down or up without the mouse moving.
func _process(_delta):
	var a = Input.is_key_pressed(KEY_SHIFT)
	var b = Input.is_key_pressed(KEY_CONTROL)
	if visible and not easy and (shift_down!=a or ctrl_down!=b):
		shift_down = a
		ctrl_down = b
		describe()
		update()

func paint(cell):
	var steps = max(1,int(max(abs(cell.x-last.x),abs(cell.y-last.y))))
	var dirty = false
	var cells = []
	for n in range(steps+1):
		cells.append(last.linear_interpolate(cell,float(n)/steps).round())
	for part in stamp(cells):
		if mark(part):
			dirty = true
	last = cell
	if dirty:
		commit()

func _gui_input(event):
	if easy or not event is InputEventMouse:
		return
	pointer = cell_at(event.position)
	describe()
	update()
	if event is InputEventMouseButton:
		var key = event.button_index
		if key in [BUTTON_WHEEL_UP,BUTTON_WHEEL_DOWN]:
			if event.pressed and event.control:
				set_brush(1 if key==BUTTON_WHEEL_UP else -1)
			elif event.pressed and event.shift:
				origin.x += 24 if key==BUTTON_WHEEL_UP else -24
				constrain()
				pointer = cell_at(event.position)
				describe()
			elif event.pressed:
				zoom_at(1 if key==BUTTON_WHEEL_UP else -1,event.position)
				pointer = cell_at(event.position)
				describe()
			accept_event()
			return
		if not key in [BUTTON_LEFT,BUTTON_MIDDLE]:
			return
		# Clicking the canvas ends typing, so the shortcuts work again.
		var focus = get_focus_owner()
		if event.pressed and focus!=null:
			focus.release_focus()
		if not event.pressed:
			if line and key==stroke:
				finish_line()
			elif not line:
				stroke = 0
				form = tool_id
		elif line or stroke!=0:
			pass
		elif key==BUTTON_MIDDLE or (key==BUTTON_LEFT and (tool_id==HAND or Input.is_key_pressed(KEY_SPACE))):
			stroke = BUTTON_MIDDLE
			pan_start = event.position-origin
		elif Rect2(Vector2.ZERO,dimensions).has_point(pointer):
			stroke = key
			if tool_id==HAND:
				stroke = 0
			elif tool_id==MOVE or (event.control and not event.shift):
				lift()
			elif tool_id==BUCKET:
				pour(pointer)
			elif event.shift or tool_id>=LINE:
				# Nothing changes until the button is released.
				line = true
				form = PENCIL if tool_id<=ERASER else tool_id
				anchor = pointer if last.x<0 or form!=PENCIL else last
			else:
				remember()
				last = pointer
				paint(pointer)
		accept_event()
	elif event is InputEventMouseMotion and stroke!=0:
		if stroke==BUTTON_MIDDLE and event.button_mask & (BUTTON_MASK_MIDDLE|BUTTON_MASK_LEFT):
			origin = event.position-pan_start
			constrain()
			pointer = cell_at(event.position)
			describe()
		elif stroke!=BUTTON_MIDDLE and event.button_mask & (1 << (stroke-1)):
			if form==MOVE:
				carry()
			elif not line and tool_id<=ERASER:
				paint(inside(pointer))
		else:
			stroke = 0
			line = false
			form = tool_id

func _draw():
	if easy or data==null:
		return
	var z = LEVELS[level]
	var area = Rect2(Vector2.ZERO,rect_size)
	var canvas = area.clip(Rect2(origin,dimensions*z))
	draw_rect(area,Color("08090b"))
	draw_rect(canvas,Color("272931"))
	var start = ((canvas.position-origin)/z).floor()
	var end = ((canvas.end-origin)/z).ceil()
	var tone = Color("64d26b")
	for y in range(start.y,end.y):
		var x0 = -1
		for x in range(start.x,int(end.x)+1):
			var i = index_of(Vector2(x,y))
			if x<end.x and (pixels[i>>3] & (128 >> (i%8)))!=0:
				if x0<0:
					x0 = x
			elif x0>=0:
				draw_rect(area.clip(Rect2(origin+Vector2(x0,y)*z,Vector2((x-x0)*z,z))),tone)
				x0 = -1
	if z>=4:
		for x in range(int(start.x)+1,end.x):
			draw_rect(Rect2(origin.x+x*z,canvas.position.y,1,canvas.size.y),Color.black)
		for y in range(int(start.y)+1,end.y):
			draw_rect(Rect2(canvas.position.x,origin.y+y*z,canvas.size.x,1),Color.black)
	var on = Rect2(Vector2.ZERO,dimensions).has_point(pointer)
	var ready = shift_down and on and last.x>=0 and stroke==0 and tool_id<=ERASER
	if ready:
		form = PENCIL
		anchor = last
	if line or ready:
		# White before clicking, bright green while drawing, red while erasing.
		var shade = Color(1,1,1,0.75)
		if line:
			shade = Color("d2ff5a") if adding() else Color("ff4848")
		for cell in planned():
			var box = area.clip(Rect2(origin+cell*z,Vector2.ONE*z))
			if box.size.x>0 and box.size.y>0:
				draw_rect(box,shade)
	elif on and tool_id<MOVE:
		for cell in ([pointer] if tool_id in [BUCKET,SOLID_BOX,SOLID_OVAL] else stamp([pointer])):
			var box = area.clip(Rect2(origin+cell*z,Vector2.ONE*z))
			if box.size.x>0 and box.size.y>0:
				draw_rect(box,Color(1,1,1,0.6))
