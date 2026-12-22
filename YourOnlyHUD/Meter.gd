extends Node2D
# One renderer for sample and live fighter data. All positions are HUD pixels.
const AIR = preload("res://ui/HUD/air_movement.png")
const CANCEL = preload("res://ui/HUD/feint.png")
var kind
var side
var design
var font
var width
var value = -1.0
var capacity = 0
var caption = ""
var keep = Vector2.ONE

func setup(id,player,look,label_font,w):
	kind = id
	side = player
	design = look
	font = label_font
	width = w
	z_index = 1

func relax(z):
	var next = Vector2.ONE*min(z.x,z.y)/z
	if next!=keep:
		keep = next
		update()

func read(f,key,fallback):
	var v = f.get(key)
	return fallback if v == null else v

func set_state(f,sample):
	var next = 0.0
	var count = 1
	var title = ""
	if kind in ["burst","super"]:
		if kind == "burst":
			visible = sample.burst_enabled if sample != null else read(f,"burst_enabled",true)
			var ready = sample.burst_ready if sample != null else read(f,"bursts_available",0)>0
			title = "BURST!!" if ready else ""
			next = sample.burst if sample != null else read(f,"burst_meter",0)/float(max(1,read(f,"MAX_BURST_METER",1)))
			if ready:
				next = 1.0
		else:
			var level = sample.level if sample != null else read(f,"supers_available",0)
			title = "LEVEL "+str(level)
			next = sample.super if sample != null else read(f,"super_meter",0)/float(max(1,read(f,"MAX_SUPER_METER",1)))
	elif kind == "air":
		title = "Air Options"
		if sample == null and read(f,"use_air_option_bar",false):
			count = -1
			next = read(f,"air_option_bar",0)/float(max(1,read(f,"air_option_bar_max",1)))
		else:
			count = sample.air_max if sample != null else read(f,"num_air_movements",0)
			next = sample.air if sample != null else read(f,"air_movements_left",0)
	else:
		title = "Free Cancels"
		count = sample.cancels_max if sample != null else read(f,"num_feints",0)
		next = sample.cancels if sample != null else read(f,"feints",0)
	if count >= 0 and kind in ["air","cancel"]:
		count = max(count,next)
	if next != value or count != capacity or title != caption:
		value = next
		capacity = count
		caption = title
		update()

func plate(x,y,w,h,skew,tone):
	draw_colored_polygon(PoolVector2Array([Vector2(x+skew,y),Vector2(x+w+skew,y),Vector2(x+w,y+h),Vector2(x,y+h)]),tone)

func gauge(y,ratio,sections,tone):
	var skew = 3 if design == 1 else 0
	draw_set_transform(Vector2.ZERO,0,Vector2(1 if side == 1 else -1,1))
	var start = -floor(width/2)-floor(skew/2)
	plate(start-1,y-1,width+2,10,skew,Color("4d5d68"))
	plate(start,y,width,8,skew,Color("0b0c10"))
	var fill = round(width*clamp(ratio,0.0,1.0))
	if fill > 0:
		plate(start,y,fill,8,skew,tone)
		plate(start+skew*0.75,y,fill,2,skew*0.25,tone.lightened(0.4))
	for j in range(1,sections):
		plate(start+round(width*j/float(sections)),y,2,8,skew,Color("101720"))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _draw():
	if font == null:
		return
	var charges = kind in ["air","cancel"]
	var ink = Color("64dcff") if kind == "air" else Color("ffd415")
	if not charges:
		gauge(-4,value,4 if design == 2 else 1,Color("1d8df5") if kind == "burst" else Color("d240b6"))
	elif design == 2 or capacity < 0:
		gauge(3,value/float(max(1,capacity)),int(clamp(capacity,1,6)),ink)
	else:
		var icon = AIR if kind == "air" else CANCEL
		var total = int(max(value,capacity))
		if total > 4:
			draw_texture(icon,Vector2(-16,1))
			draw_string(font,Vector2(-2,11),"x"+str(int(value)))
		else:
			for j in range(total):
				var x = round((j-(total-1)*0.5)*13)*(1 if side == 1 else -1)
				draw_texture(icon,Vector2(x,7)-(icon.get_size()/2).ceil(),Color.white if j<value else Color("475363"))
	if caption != "":
		var at = Vector2(-floor(font.get_string_size(caption).x/2),-3 if charges else 4)
		draw_set_transform(Vector2.ZERO,0,keep)
		draw_string(font,at,caption)
