extends Reference
# 0 follows installed mods, 1 selects vanilla, 2 requests GearHUD.
# Older styles carry these. They still load, but no longer change GearHUD.
const FLAGS = ["round_start","counter","ko","super","burst","parry","cancel","whiff","advantage","last_moves","restore_fighter_hud","character_select"]
const CHOICES = ["combo_style","combo_scale","popup_style","character_select_style"]
const VALUES = [["Classic combos","Strive combos"],["Always scale","Scale in replays","No scaling"],["Outlined callouts","Compact bands"],["Strive select","GGXX wheel","Xrd Rev 2"]]
var adapter
var original_enabled = true
var last_mode = -1

func defaults(s):
	s.base_hud = 0
	s.native_bars = false
	s.gear_override = false
	for key in FLAGS:
		s["gear_"+key] = key != "restore_fighter_hud"
	for key in CHOICES:
		s["gear_"+key] = 1 if key == "combo_style" else 0
	s.gear_counter_flash = 100
	return s

const BAR_FIELDS = ["width","height","inset","lift","width2","height2","inset2","lift2","shape","mask","p1","p2","prediction","frame","trail","trail_color","gradient","end1","end2","thickness","edge","frame_tint","pulse","threshold","healing","decay","image","hp_light","hp_gap","hp_glass","hp_follow","hp_back","shine1","shine2","low_tint","low_color","pulse_tint","pulse_frame","pulse_color","frame_glow"]

func active(s):
	return installed() and (s.base_hud==2 or (s.base_hud==0 and adapter.enabled))

# GearHUD's own health bar, written as settings for our bar.
func bar_look():
	var look = {"shape":3,"mask":preload("res://YourOnlyHUD/ShapeGrid.gd").slab(237,10,3)}
	for k in ["","2"]:
		look["width"+k] = 237
		look["height"+k] = 10
		look["inset"+k] = 2
		look["lift"+k] = 1
	look.p1 = Color("ffd415")
	look.p2 = Color("ffd415")
	look.shine1 = Color("fff23a")
	look.shine2 = Color("fff23a")
	look.trail_color = Color("c4182a")
	look.hp_light = 2
	look.hp_gap = 1
	look.hp_glass = 48
	look.hp_back = Color("0b0c10")
	look.low_tint = true
	look.threshold = 30
	look.pulse = true
	look.pulse_tint = true
	look.pulse_frame = true
	return look

# What GearHUD draws for the pieces that are polygons, so Draw shape can start
# from them. They are read from GearHUD itself, as player 1 sees them.
const PIECES = {
	"timer":["Hud","Clock/",["ThornL1","ThornL2","ThornR1","ThornR2","ThornDown","Ring"],Vector2(320,27),"Face"],
	"portrait":["Side","",["PortraitThorn1","PortraitThorn2","PortraitThorn3","PortraitRing"],Vector2(52,34),"PortraitHole"],
	"air":["Side","",["AirPlate","AirEdge"],Vector2(101,50),"AirAccent"],
	"cancel":["Side","",["CancelPlate","CancelEdge"],Vector2(163,50),"CancelAccent"]
}

# Settings for a drawn element that match GearHUD's, or none without it.
func piece_look(kind):
	if not installed() or not adapter.enabled or not PIECES.has(kind):
		return {}
	var piece = PIECES[kind]
	var path = "res://GearHUD/hud/%s.tscn" % piece[0]
	if not ResourceLoader.exists(path):
		return {}
	var scene = load(path).instance()
	var parts = []
	for part in piece[2]+[piece[4]]:
		var node = scene.get_node_or_null(piece[1]+part)
		if not node is Polygon2D or node.polygon.size()<3:
			scene.free()
			return {}
		parts.append([node.polygon,node.color])
	scene.free()
	var inner = parts.pop_back()
	var edges = extent(parts)
	var center = piece[3]
	# The drawing is centered on the element, so its box reaches equally far.
	var w = reach(center.x-edges.position.x,edges.end.x-center.x)
	var h = reach(center.y-edges.position.y,edges.end.y-center.y)
	if w>310 or h>120:
		return {}
	var look = {"width":w,"height":h,"shape":5,"mask":trace(parts,w,h,center-Vector2(floor(w/2),floor(h/2)))}
	if kind in ["air","cancel"]:
		look.back = parts[0][1].to_html(false)
		look.color = inner[1].to_html(false)
		look.shine = look.color
		look.light = 2
		look.edge = parts[1][1].to_html(false)
		look.icons = true
		look.text = "f4f1e8"
		look.text_y = -14
	else:
		look.color = parts[-1][1].to_html(false)
		look.back = inner[1].to_html(false)
		look.center = int(round(extent([inner]).size.x*100.0/min(w,h)))
	if kind=="timer":
		look.font = 2
		look.text_size = 27
		look.text_y = -6
		look.text_x = 1
		look.text = "f4f1e8"
		look.unit = 2
		look.live = true
		look.alt = "ff4a38"
	elif kind=="portrait":
		look.pulse = 1
		look.pulse_hp = 25
		look.glow = "c4182a"
	return look

func reach(before,after):
	before = int(ceil(before))
	after = int(ceil(after))
	return 2*before if before>=after else 2*after-1

func extent(parts):
	var box = Rect2(parts[0][0][0],Vector2.ZERO)
	for part in parts:
		for point in part[0]:
			box = box.expand(point)
	return box

# The pixels these polygons cover, by the same rule the screen uses.
func trace(parts,w,h,origin):
	var bits = PoolByteArray()
	bits.resize(int((w*h+7)/8))
	for i in range(bits.size()):
		bits[i] = 0
	for part in parts:
		var box = extent([part])
		box.position -= origin
		for y in range(max(0,floor(box.position.y)),min(h,ceil(box.end.y))):
			for x in range(max(0,floor(box.position.x)),min(w,ceil(box.end.x))):
				if Geometry.is_point_in_polygon(origin+Vector2(x+0.501,y+0.501),part[0]):
					bits[(y*w+x)>>3] |= 128 >> ((y*w+x)%8)
	return preload("res://YourOnlyHUD/ShapeGrid.gd").pack_pixels(bits,w,h)

func same_bar(s,other):
	for k in BAR_FIELDS:
		var a = s[k]
		var b = other[k]
		if (a.to_html()!=b.to_html()) if a is Color else (a!=b):
			return false
	return true

# While the style's bar is in use and nobody has changed ours, ours follows it.
# The first edit then carries on from the bar that was showing.
func follow_bar(s,plain):
	if not s.native_bars or not active(s) or not same_bar(s,plain):
		return
	var look = bar_look()
	for k in look:
		s[k] = look[k]

# Whether our bar settings draw the same bar as the style.
func shows_style(s,plain):
	if active(s):
		var look = bar_look()
		for k in look:
			plain[k] = look[k]
	return same_bar(s,plain)

func find_nodes(main):
	if not is_instance_valid(main):
		return
	for n in main.get_children():
		if n.get_script() == null:
			continue
		if n.get_script().resource_path == "res://GearHUD/Adapter.gd" and n.has_method("set_enabled"):
			adapter = n
			original_enabled = n.enabled

func installed():
	return is_instance_valid(adapter)

# GearHUD reads its own settings from the game's Mod Options.
func apply(s):
	if not installed():
		return
	var mode = s.base_hud if s.enabled else 0
	if mode != last_mode:
		adapter.set_enabled(original_enabled if mode == 0 else mode == 2)
		last_mode = mode

func clear():
	if installed() and adapter.is_inside_tree() and last_mode > 0:
		adapter.set_enabled(original_enabled)
	adapter = null
	last_mode = -1
