extends Reference
const TYPES = ["name","burst","super","air","cancel"]
const LABELS = ["Names","Burst","Super","Air Options","Free Cancels"]
const FONTS = [preload("res://ui/PixeloidSans.ttf"),preload("res://ui/PixeloidSans-Bold.ttf"),preload("res://ui/monobit.ttf"),preload("res://assets/NotoSansUI_Regular.ttf")]
var meters = []
var saved = {}
var labels = {}
var wrappers = []
var boxes = {}
var fonts = {}
var dirty = true
var active = []
var notices = []
var editing = ""

func defaults(data):
	for kind in TYPES:
		for suffix in ["","2"]:
			var key = kind+suffix
			data[key+"_visible"] = true
			data[key+"_size"] = 100
			data[key+"_x"] = 0
			data[key+"_y"] = 0
			data[key+"_color"] = Color.white
			if kind != "name":
				data[key+"_design"] = 0
			if kind in ["burst","super"]:
				data[key+"_tall"] = 0
			if kind == "name":
				data[key+"_font"] = 0
				data[key+"_outline"] = 0
	return data

# Burst and Super can stretch. A height of 0 follows the width, as in older styles.
func stretch(s,k):
	var wide = s[k+"_size"]
	var tall = s.get(k+"_tall",0)
	return Vector2(wide,tall if tall>0 else wide)/100.0

func bound(s,k):
	for row in s.meters:
		if row.source<=4 and TYPES[row.source]+("2" if row.side==2 else "")==k:
			return true
	return false

func custom(s,k):
	return bound(s,k) or s.get(k+"_design",0) != 0 or not s[k+"_visible"] or s[k+"_size"] != 100 or s.get(k+"_tall",0) != 0 or s[k+"_x"] != 0 or s[k+"_y"] != 0 or s[k+"_color"] != Color.white or (k.begins_with("name") and (s[k+"_font"] != 0 or s[k+"_outline"] != 0))

func font_for(s,k):
	var token = str(s[k+"_font"])+"_"+str(s[k+"_outline"])
	if not fonts.has(token):
		var f = DynamicFont.new()
		f.font_data = FONTS[s[k+"_font"]]
		f.size = 10 if s[k+"_font"] != 2 else 14
		f.outline_size = s[k+"_outline"]
		f.outline_color = Color.black
		fonts[token] = f
	return fonts[token]

func remember(n):
	saved[n] = true

func hide(n):
	if is_instance_valid(n):
		remember(n)
		VisualServer.canvas_item_set_visible(n.get_canvas_item(),false)

func clear():
	for n in notices:
		if is_instance_valid(n) and n.is_connected("draw",self,"move_notice"):
			n.disconnect("draw",self,"move_notice")
	notices.clear()
	for n in saved:
		if is_instance_valid(n):
			var rid = n.get_canvas_item()
			VisualServer.canvas_item_set_transform(rid,n.get_transform())
			VisualServer.canvas_item_set_modulate(rid,n.modulate)
			VisualServer.canvas_item_set_self_modulate(rid,n.self_modulate)
			VisualServer.canvas_item_set_visible(rid,n.visible)
	for wrapper in wrappers:
		if is_instance_valid(wrapper):
			wrapper.hide()
			wrapper.queue_free()
	wrappers.clear()
	meters.clear()
	labels.clear()
	saved.clear()
	boxes.clear()

	active.clear()
	dirty = true

func build(main,gear,s,slots):
	clear()
	for r in s.meters:
		if r.source==8:
			active.append({"node":main.get_node_or_null("%Timer"),"key":""})
			if r.notice!=0:
				for label in ["%NeutralLabel","%AdvantageLabel","%BlockAdvantageLabel"]:
					var n = main.get_node_or_null(label)
					active.append({"node":n,"key":"notice","shift":r.notice})
					# The game redraws these every frame, which resets their place.
					if n!=null:
						n.connect("draw",self,"move_notice",[n,r.notice])
						notices.append(n)
			if is_instance_valid(gear):
				for part in ["Clock","Ticks","Seconds"]:
					active.append({"node":gear.get_node_or_null(part),"key":""})
	for side in [1,2]:
		var suffix = "" if side == 1 else "2"
		var use_gear = is_instance_valid(gear) and gear.visible and gear.get_node("P%d" % side).visible
		var group = gear.get_node("P%d" % side) if use_gear else null
		var split = use_gear and (custom(s,"air"+suffix) or custom(s,"cancel"+suffix))
		if split:
			for part in ["Icons","AirPlate","CancelPlate","AirEdge","CancelEdge","AirAccent","CancelAccent","OptionsFrame"]:
				active.append({"node":group.get_node_or_null(part),"key":""})
		for kind in TYPES:
			var k = kind+suffix
			var charge = kind in ["air","cancel"]
			var replace = bound(s,k) or s.get(k+"_design",0) > 0 or (split and charge)
			var passive = not custom(s,k) and not replace
			if editing != "all" and kind != editing and passive:
				continue
			var n
			var companion = null
			match kind:
				"name":
					n = gear.get_node("Name%d" % side) if use_gear else main.get_node_or_null("%%P%dUsername" % side)
				"burst":
					n = group.get_node("Burst") if use_gear else main.get_node_or_null("%%P%dBurstMeter" % side)
					if use_gear:
						companion = gear.get_node("BurstText%d" % side)
				"super":
					n = group.get_node("Super") if use_gear else main.get_node_or_null("%%P%dSuperMeter" % side)
					if use_gear:
						companion = gear.get_node("Level%d" % side)
					else:
						var upper = main.get_node_or_null("%%ActiveP%dSuperMeter" % side)
						if upper != null and upper.is_visible_in_tree():
							n = upper
							companion = main.get_node_or_null("%%ActiveP%dNumSupers" % side)
				"air":
					n = main.get_node_or_null("%%P%dAirMovementLabel" % side)
				"cancel":
					var feint = main.get_node_or_null("%%P%dFeintDisplay" % side)
					if feint != null:
						n = feint.get_parent()
						companion = feint
			if n == null:
				continue
			if replace:
				active.append({"node":n,"key":""})
				if companion != null:
					active.append({"node":companion,"key":""})
				if s[k+"_visible"] and not bound(s,k):
					var meter = preload("res://YourOnlyHUD/Meter.gd").new()
					var parent = gear if use_gear else n.get_parent()
					if use_gear and charge:
						meter.z_index = 1
					parent.add_child(meter)
					wrappers.append(meter)
					var w = (52 if kind == "air" else 64) if charge else (n.rect_size.x-4 if n is Control else n.size.x)
					var font = gear.get_node("Ticks").get_font("font") if use_gear else n.get_font("font")
					meter.setup(kind,side,max(1,s[k+"_design"]),font,w)
					meters.append({"item":meter,"node":n,"key":k,"group":group})
				continue
			if passive:
				active.append({"node":n,"key":k,"passive":true})
				continue
			if kind == "name" or kind == "cancel":
				# A separate label keeps game fonts, player colors and layout intact.
				var l = Label.new()
				l.mouse_filter = Control.MOUSE_FILTER_IGNORE
				l.align = n.align
				l.valign = Label.VALIGN_CENTER
				l.add_font_override("font",font_for(s,k) if kind == "name" else n.get_font("font"))
				l.add_color_override("font_color",s[k+"_color"])
				# Stay outside the clipped Username label and the top-row layout.
				var wrapper = Node2D.new()
				if use_gear:
					wrapper.z_index = 1
				n.get_parent().add_child(wrapper)
				wrappers.append(wrapper)
				wrapper.add_child(l)
				labels[n] = l
				if kind == "cancel":
					var charges = Control.new()
					if companion.get_script() != null:
						charges.set_script(companion.get_script())
						charges.player_id = side
					else:
						for icon in companion.get_children():
							charges.add_child(icon.duplicate(0))
					charges.mouse_filter = Control.MOUSE_FILTER_IGNORE
					wrapper.add_child(charges)

			active.append({"node":n,"key":k,"extra":companion})
	dirty = false

func move_notice(n,shift):
	pose(n,Vector2.ZERO,Vector2(0,shift),1.0,n.modulate)

func pose(n,pivot,shift,zoom,tint):
	remember(n)
	var tr = n.get_transform()
	var parent = n.get_global_transform_with_canvas()*tr.affine_inverse()
	var origin = parent.affine_inverse().xform(pivot)
	var off = parent.basis_xform_inv(shift)
	var z = zoom if zoom is Vector2 else Vector2.ONE*zoom
	var scaled = Transform2D(Vector2(z.x,0),Vector2(0,z.y),origin*(Vector2.ONE-z)+off)
	VisualServer.canvas_item_set_transform(n.get_canvas_item(),scaled*tr)
	VisualServer.canvas_item_set_modulate(n.get_canvas_item(),tint)

# Text and numbers on a stretched bar keep their proportions.
func relax(n,z):
	var keep = Vector2.ONE*min(z.x,z.y)/z
	for child in n.get_children():
		if child is Control:
			remember(child)
			var tr = child.get_transform()
			var c = tr.xform(child.rect_size/2)
			VisualServer.canvas_item_set_transform(child.get_canvas_item(),Transform2D(Vector2(keep.x,0),Vector2(0,keep.y),c*(Vector2.ONE-keep))*tr)

var layout = -1

func update(main,gear,s,slots,state=null):
	var current = 0
	for side in [1,2]:
		var upper = main.get_node_or_null("%%ActiveP%dSuperMeter" % side)
		if is_instance_valid(gear) and gear.visible and gear.get_node("P%d" % side).visible:
			current += side
		elif upper != null and upper.is_visible_in_tree():
			current += 4*side
	if current != layout:
		dirty = true
		layout = current
	if dirty:
		build(main,gear,s,slots)
	boxes.clear()
	for entry in meters:
		var item = entry.item
		var anchor = entry.node
		if not is_instance_valid(item) or not is_instance_valid(anchor):
			continue
		var key = entry.key
		var charge = item.kind in ["air","cancel"]
		var pivot = (anchor.rect_size if anchor is Control else anchor.size)/2
		if charge:
			pivot.y += 7
		elif anchor is Control:
			pivot.y = 4 if item.kind == "burst" else 6
		var point = anchor.get_global_transform_with_canvas().xform(pivot)
		if charge and entry.group != null:
			point = entry.group.get_global_transform_with_canvas().xform(Vector2(101 if item.kind == "air" else 163,43))
		point += Vector2(s[key+"_x"],s[key+"_y"])
		item.position = item.get_parent().get_global_transform_with_canvas().affine_inverse().xform(point.round())
		item.scale = stretch(s,key)
		item.relax(item.scale)
		item.modulate = s[key+"_color"]
		if state != null:
			item.set_state(null,state[item.side])
		else:
			item.set_state(main.get_node("%HudLayer").game.get_player(item.side),null)
		var area = Vector2(item.width,26 if charge else 12)*item.scale
		boxes[key] = Rect2(point-area/2,area).grow(2)
	for row in active:
		var n = row.node
		var k = row.key
		if not is_instance_valid(n):
			continue
		if k == "":
			hide(n)
			continue
		if k == "notice":
			# Text drawn under the clock makes room for a taller timer.
			move_notice(n,row.shift)
			continue
		var other = row.get("extra")
		var enabled = s[k+"_visible"]
		var zoom = s[k+"_size"]/100.0
		var full = stretch(s,k)
		var offset = Vector2(s[k+"_x"],s[k+"_y"])
		var tint = s[k+"_color"]
		var size = n.rect_size if n is Control else n.size
		var center = n.get_global_transform_with_canvas().xform(size/2)
		if k.begins_with("air") or k.begins_with("cancel"):
			size.y += 16
			center.y += 8
		if enabled and n.is_visible_in_tree():
			boxes[k] = Rect2(center+offset-size*full*0.5,size*full).grow(2)
		if row.get("passive",false):
			continue
		if labels.has(n):
			var l = labels[n]
			remember(n)
			VisualServer.canvas_item_set_self_modulate(n.get_canvas_item(),Color.transparent)
			var wrapper = l.get_parent()
			wrapper.visible = enabled and n.is_visible_in_tree()
			if l.text != n.text:
				l.text = n.text
			l.rect_size = n.rect_size
			l.rect_position = Vector2.ZERO
			var pivot = n.rect_size/2
			if k.begins_with("name"):
				pivot.x = 0 if k == "name" else n.rect_size.x
				if k == "name2":
					l.rect_position.x = n.rect_size.x-l.rect_size.x
			else:
				hide(other)
				var charges = wrapper.get_child(1)
				charges.rect_position = other.rect_position
				charges.rect_size = other.rect_size
				if "fighter" in other:
					charges.fighter = other.fighter
				charges.modulate = tint
				other = null
			wrapper.transform = n.get_transform()*Transform2D(Vector2(zoom,0),Vector2(0,zoom),pivot*(1.0-zoom)+offset)
		elif enabled:
			pose(n,center,offset,full,tint)
			if full.x!=full.y:
				relax(n,full)
		else:
			hide(n)
		if is_instance_valid(other):
			if enabled:
				if full.x!=full.y and other is Control:
					var spot = other.get_global_transform_with_canvas().xform(other.rect_size/2)
					pose(other,spot,(spot-center)*(full-Vector2.ONE)+offset,min(full.x,full.y),tint)
				else:
					pose(other,center,offset,zoom,tint)
			else:
				hide(other)

func hit(point,kind):
	for side in [1,2]:
		var k = kind + ("" if side == 1 else "2")
		if boxes.has(k) and boxes[k].has_point(point):
			return side
	return 0
