extends Reference

# Transform the existing canvas items only. Changing a Control's layout or
# visibility would reflow the top row and trigger other HUDs' fallback art.
const FRAME = ["PortraitRing","PortraitHole","PortraitThorn1","PortraitThorn2","PortraitThorn3"]
var depth = {}
var frames = {}

func behind(item,z):
	if is_instance_valid(item) and not depth.has(item):
		depth[item] = item.z_index if item is Node2D else 0
		VisualServer.canvas_item_set_z_index(item.get_canvas_item(),z)

var applied = {}
const THEME = preload("res://theme.tres")

func frame_for(node,mode):
	if mode < 2:
		if frames.has(node):
			var old = frames[node]
			if is_instance_valid(old):
				old.hide()
				old.queue_free()
			frames.erase(node)
		return
	if not frames.has(node) or not is_instance_valid(frames[node]):
		var panel = Panel.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.show_behind_parent = true
		node.add_child(panel)
		panel.rect_position = Vector2(-2,-2)
		frames[node] = panel
	var panel = frames[node]
	if panel.rect_size != node.rect_size+Vector2(4,4):
		panel.rect_size = node.rect_size+Vector2(4,4)
	if not panel.has_meta("mode") or panel.get_meta("mode") != mode:
		panel.add_stylebox_override("panel",THEME.get_stylebox("normal","Button" if mode == 2 else "ChallengeButton"))
		panel.set_meta("mode",mode)

var centers = {}
var sizes = {}

func restore(item):
	if is_instance_valid(item):
		VisualServer.canvas_item_set_transform(item.get_canvas_item(),item.get_transform())
		if applied[item]:
			VisualServer.canvas_item_set_visible(item.get_canvas_item(),item.visible)
	applied.erase(item)

func clear():
	for item in depth:
		if is_instance_valid(item):
			VisualServer.canvas_item_set_z_index(item.get_canvas_item(),depth[item])
	depth.clear()
	for n in frames.keys():
		frame_for(n,0)
	for item in applied.keys():
		restore(item)
	centers.clear()

func transform_item(item,center,offset,factor,show_art,seen):
	if not is_instance_valid(item):
		return
	var rid = item.get_canvas_item()
	var local = item.get_transform()
	var pivot = local.xform(center)
	var scaled = Transform2D(Vector2(factor,0),Vector2(0,factor),pivot*(1.0-factor)+offset)
	VisualServer.canvas_item_set_transform(rid,scaled*local)
	if not show_art or applied.get(item,false):
		VisualServer.canvas_item_set_visible(rid,show_art and item.is_visible_in_tree())
	applied[item] = not show_art
	seen[item] = true

func update(main,gear,s,own={}):
	var seen = {}
	var used = {}
	centers.clear()
	for side in [1,2]:
		var node = main.get_node_or_null("%%P%dPortrait" % side)
		if node == null:
			continue
		if own.get(side,false):
			if depth.has(node):
				VisualServer.canvas_item_set_z_index(node.get_canvas_item(),depth[node])
				depth.erase(node)
			continue
		# GearHUD draws before the stock portraits and raises its labels.
		# Undo the vanilla depth override on a style switch, per fighter.
		var group = gear.get_node_or_null("P%d" % side) if is_instance_valid(gear) and gear.visible else null
		if group != null and group.is_visible_in_tree():
			if depth.has(node):
				VisualServer.canvas_item_set_z_index(node.get_canvas_item(),depth[node])
				depth.erase(node)
		else:
			behind(node,-1)
		var k = "" if side == 1 else "2"
		var factor = s["portrait_size"+k]/100.0
		var offset = Vector2(s["portrait_x"+k],s["portrait_y"+k])
		var shown = s["portrait_visible"+k]
		var mode = s["portrait_frame"+k]
		if shown and mode >= 2:
			frame_for(node,mode)
			used[node] = true
		var center = node.rect_size/2
		if shown and node.is_visible_in_tree():
			centers[side] = node.get_global_transform_with_canvas().xform(center)+offset
			sizes[side] = node.rect_size*factor
		var custom = not shown or factor != 1.0 or offset != Vector2.ZERO
		if custom:
			transform_item(node,center,offset,factor,shown,seen)
		if group == null or not group.is_visible_in_tree():
			continue
		# GearHUD mirrors the entire right-side parent.
		for part in FRAME:
			behind(group.get_node_or_null(part),-2)
		var shift = Vector2(-offset.x if side == 2 else offset.x,offset.y)
		if custom or mode != 0:
			for part in FRAME:
				transform_item(group.get_node_or_null(part),Vector2(52,34),shift,factor,shown and mode == 0,seen)
		if not node.visible or node.modulate.a == 0 or node.self_modulate.a == 0:
			for child in group.get_children():
				if child is TextureRect and child.visible and child.texture == node.texture:
					if shown and mode >= 2:
						frame_for(child,mode)
						used[child] = true
					if shown:
						centers[side] = child.get_global_transform_with_canvas().xform(child.rect_size/2)+offset
						sizes[side] = child.rect_size*factor
					if custom:
						transform_item(child,child.rect_size/2,shift,factor,shown,seen)
	for n in frames.keys():
		if not used.has(n):
			frame_for(n,0)
	for item in applied.keys():
		if not seen.has(item):
			restore(item)

func hit(point):
	for side in centers:
		var size = sizes[side]
		if Rect2(centers[side]-size/2,size).grow(2).has_point(point):
			return side
	return 0
