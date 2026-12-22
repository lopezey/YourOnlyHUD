extends Reference
# Menu order for extra elements. Rows store the SOURCES index, never the place
# in this list. The last six repeat something the HUD already shows.
const EXTRAS = [9,6,7,5,0,1,2,3,4,8]
# An empty label shows the element's own name, as older styles expect. A single
# space is a label the user cleared.
func label_text(row):
	if row.label.empty() and (row.source<8 or (row.source==8 and not row.number)):
		return SOURCES[row.source]
	return "" if row.label==" " else row.label

func set_label(row,value):
	row.label = " " if value.empty() else value

# Where a label clears the bar it names: above it, or below for Super, which has
# Burst over it, and for a thin timer. Burst's is short and only shows on a full bar, like the game's.
func label_y(row):
	if row.shape in [3,4] or row.source in [1,9,10] or (row.source==8 and row.height>=row.text_size*2):
		return 0
	var edge = int(floor(row.height/2.0))+(row.gap+row.border if row.shape==5 else 0)+int(round(row.text_size*0.4))+3
	# Icons share their plate with the name.
	if row.icons and row.source in [3,4]:
		edge = min(14,edge)
	return int(clamp(edge if row.source in [2,8] else -edge,LIMITS.text_y[0],LIMITS.text_y[1]))

# A thin timer goes over its digits, which stay where the game has them.
func timer_y(row,y):
	return 28-row.text_y if row.text_y!=0 and row.text_y==label_y(row) else y

# Keeps a label clear after a change, unless someone put it elsewhere.
func follow_label(row,before):
	if row.text_y==before:
		row.text_y = label_y(row)

# Pixel fonts are only even at whole steps of the size they were drawn at.
func text_step(font):
	return 16 if font==3 else (1 if font==4 else 9)

func even_size(font,size):
	var by = text_step(font)
	return int(clamp(round(size/float(by)),1,floor(LIMITS.text_size[1]/by))*by) if by>1 else int(size)

func extra_name(source):
	return SOURCES[source]+(" (copy)" if EXTRAS.find(source)>3 else "")

const SOURCES = ["Health","Burst","Super","Air options","Free cancels","Super level","Combo hits","Combo damage","Round time","Decoration","Portrait"]
const LIMIT = 12
const LIMITS = {"x":[0,640],"y":[0,320],"width":[16,310],"height":[4,120],"segments":[1,24],"side":[1,2],"shape":[0,6],"source":[0,10],"cap":[1,99999],"light":[0,8],"gap":[0,4],"border":[0,4],"glass":[0,100],"center":[0,100],"font":[0,4],"text_size":[6,48],"text_x":[-160,160],"text_y":[-60,60],"unit":[0,2],"notice":[-40,120],"notch":[0,99],"pulse":[0,3],"pulse_hp":[5,80],"pulse_level":[1,9],"under_size":[10,400],"under_x":[-200,200],"under_y":[-200,200]}
const Grid = preload("res://YourOnlyHUD/ShapeGrid.gd")
const TEMPLATE = {"mask":Grid.START,"x":320,"y":116,"width":118,"height":12,"segments":4,"side":1,"shape":0,"source":0,"cap":10,"label":"","color":"61deff","back":"172131","number":true,"reverse":false,"light":0,"shine":"ffffff","gap":0,"border":0,"edge":"4d5d68","glass":100,"follow":true,"icons":false,"ready":false,"live":false,"alt":"ff8a1c","behind":false,"center":0,"font":0,"text_size":9,"text_x":0,"text_y":0,"text":"ffffff","unit":0,"notice":0,"notch":0,"pulse":0,"pulse_hp":25,"pulse_level":1,"glow":"ffd415","image":"","under":"","under_size":100,"under_x":0,"under_y":0}
# Rows saved before these existed get the defaults.
const ADDED = ["mask","light","shine","gap","border","edge","glass","follow","icons","ready","live","alt","behind","center","font","text_size","text_x","text_y","text","unit","notice","notch","pulse","pulse_hp","pulse_level","glow","image","under","under_size","under_x","under_y"]
var nodes = []
var library

const KINDS = ["","burst","super","air","cancel","","","","timer","","page"]
func meter_home(source,side,gear):
	if source==8:
		return Vector2(320,27 if gear else 21)
	var x = [0,245,159 if gear else 249,101,163][source]
	return Vector2(x if side==1 else 640-x,[0,37,261 if gear else 50,50,50][source])

# A new drawing: what the style shows for it, or else a straight shape.
func fresh(ui,kind):
	var row = TEMPLATE.duplicate()
	row.shape = 5
	if kind=="timer":
		row.width = 36
		row.height = 4
	elif kind=="portrait":
		row.width = 44
		row.height = 44
		row.color = "394350"
		row.number = false
	var look = ui.host.bridge.piece_look(kind)
	for key in look:
		row[key] = look[key]
	if look.empty():
		row.mask = Grid.slab(row.width,row.height)
	return row

func find_meter(rows,side,kind):
	for row in rows:
		if row.side==side and row.source==KINDS.find(kind):
			return row
	return null

func valid(rows,bound=false):
	var keys = []
	if not rows is Array or rows.size()>LIMIT:
		return false
	for row in rows:
		if row is Dictionary:
			for key in ADDED:
				if not row.has(key):
					row[key] = TEMPLATE[key] if key!="follow" else false
		if not row is Dictionary or row.size()!=TEMPLATE.size():
			return false
		for key in TEMPLATE:
			if not row.has(key):
				return false
			var v = row[key]
			if LIMITS.has(key):
				if not typeof(v) in [TYPE_INT,TYPE_REAL] or is_nan(v) or is_inf(v) or v!=floor(v) or v<LIMITS[key][0] or v>LIMITS[key][1]:
					return false
				row[key] = int(v)
			elif typeof(v)!=typeof(TEMPLATE[key]):
				return false
			elif key=="mask":
				if not Grid.valid(v):
					return false
			elif key in ["image","under"]:
				if v!="" and not preload("res://YourOnlyHUD/Presets.gd").valid_name(v):
					return false
			elif key == "label":
				if v.length()>20 or "\n" in v or "\r" in v:
					return false
			elif v is String and (v.length()!=6 or not v.is_valid_html_color()):
				return false
		row.text_size = even_size(row.font,row.text_size)
		if bound:
			var key = row.side*10+row.source
			if not row.source in [1,2,3,4,8,10] or (row.source==8 and row.side!=1) or key in keys:
				return false
			keys.append(key)
		elif row.source==10:
			return false
	return true

func clear():
	for n in nodes:
		if is_instance_valid(n):
			n.hide()
			n.queue_free()
	nodes.clear()

# Goes up when settings change. Until then a match has no need to read them again.
var version = 0

func refresh(parent,rows,game,state=null,meters=[],faces={},own={},fade={}):
	if not meters.empty():
		rows = rows+meters
	if nodes.size()!=rows.size() or (nodes.size()>0 and (not is_instance_valid(nodes[0]) or nodes[0].get_parent()!=parent)):
		clear()
		for row in rows:
			var n = preload("res://YourOnlyHUD/Widget.gd").new()
			n.library = library
			parent.add_child(n)
			nodes.append(n)
	for i in range(rows.size()):
		var row = rows[i]
		var f = null if state != null else game.get_player(row.side)
		if state == null and not is_instance_valid(f):
			nodes[i].hide()
			continue
		# The round timer belongs to both players.
		if own.get(row.side,false) and row.source!=8:
			nodes[i].hide()
			continue
		nodes[i].show()
		var clear = fade.get(0 if row.source==8 else row.side,1.0)
		if nodes[i].modulate.a!=clear:
			nodes[i].modulate.a = clear
		nodes[i].version = version if state==null else -1
		nodes[i].render(row,f,state,game,SOURCES[row.source])
		# A portrait frame has no position of its own. It follows the portrait.
		if row.source==10:
			nodes[i].visible = faces.has(row.side)
			if faces.has(row.side):
				nodes[i].place(parent.get_global_transform_with_canvas().affine_inverse().xform(faces[row.side]).round())

func hit(point):
	for front in [true,false]:
		for i in range(nodes.size()-1,-1,-1):
			if (nodes[i].z_index>0)==front and nodes[i].visible and nodes[i].bounds.has_point(point):
				return i
	return -1
