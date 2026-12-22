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
