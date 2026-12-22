extends Node2D
var spans = []
var bounds
var cfg
var ratio
var caption
var font = preload("res://theme.tres").get_font("font","Label")
var ink
var back
const Paint = preload("res://YourOnlyHUD/Paint.gd")
const AIR = preload("res://ui/HUD/air_movement.png")
const CANCEL = preload("res://ui/HUD/feint.png")
const TEXT_FONTS = [preload("res://ui/PixeloidSans.ttf"),preload("res://ui/PixeloidSans-Bold.ttf"),preload("res://ui/monobit.ttf"),preload("res://assets/NotoSansUI_Regular.ttf")]
var art = {}
var stamp = 0
# The settings version last drawn, or -1 to read the settings every time.
var version = -1
var known = -1
var settings_hash = 0
var held = 0
var slots = 0
var level = 0
var second = ""
# Set by the editor to keep text off the shape being drawn.
var quiet = false
# Whether there is text to keep off it.
var wordy = false
var charges = false
var alert = false
var type
var pulsing = false
var wave = 0.0
# The player's own pictures: the fill, or the whole piece, and what is behind it.
var library
var pics = [null,null]

func field(f,k,default_value=0):
	var v = f.get(k)
	return default_value if v == null else v

func render(row,f,state,game,title,test=-1.0):
	z_index = -3 if row.behind or row.source==10 else 2
	var sample = state[row.side] if state != null else null
	var amount = 0.0
	var full = 1.0
	match row.source:
		0:
			amount = sample.hp if sample!=null else f.get_visual_hp()/float(max(1,field(f,"MAX_HEALTH",1)))
		1:
			amount = sample.burst if sample!=null else (1.0 if field(f,"bursts_available")>0 else field(f,"burst_meter")/float(max(1,field(f,"MAX_BURST_METER",1))))
		2:
			amount = sample.super if sample!=null else field(f,"super_meter")/float(max(1,field(f,"MAX_SUPER_METER",1)))
		3:
			if sample==null and field(f,"use_air_option_bar",false):
				amount = field(f,"air_option_bar")
				full = field(f,"air_option_bar_max")
			else:
				amount = sample.air if sample!=null else field(f,"air_movements_left")
				full = sample.air_max if sample!=null else field(f,"num_air_movements")
		4:
			amount = sample.cancels if sample!=null else field(f,"feints")
			full = sample.cancels_max if sample!=null else field(f,"num_feints")
		5,6,7:
			var tried = sample.get("extra",{}).get(row.source) if sample!=null else null
			if tried!=null:
				amount = round(tried*row.cap/100.0)
			else:
				amount = [2,6,1200][row.source-5] if sample!=null else field(f,["supers_available","visible_combo_count","combo_damage"][row.source-5])
			if row.source==7 and sample==null:
				amount *= 10
			full = row.cap
		8:
			amount = state.get("ticks",3600) if sample!=null else max(0,game.get_ticks_left())
			full = 3600 if sample!=null else max(1,amount+game.current_tick)
		9,10:
			amount = 1.0
	# Robot has a flight meter here instead of a count, so it reads as a percentage.
	var flight = sample==null and row.source==3 and field(f,"use_air_option_bar",false)
	charges = row.icons and row.source in [3,4] and not flight
	level = 0
	if row.source==2:
		level = int(clamp(sample.get("level",2) if sample!=null else field(f,"supers_available"),0,9))
	if test>=0 and row.source<9:
		amount = test*full
	var fill = clamp(amount/float(max(1,full)),0.0,1.0)
	held = int(round(amount))
	slots = int(max(full,amount))
	alert = row.live and ((row.source==0 and fill<=0.3) or (row.source==1 and fill>=1) or (row.source==2 and level>0) or (row.source==8 and amount<=600))
	pulsing = false
	if row.pulse>0:
		match row.source:
			0,10:
				var life = fill if row.source==0 else (sample.get("hp",1.0) if sample!=null else f.get_visual_hp()/float(max(1,field(f,"MAX_HEALTH",1))))
				pulsing = life>0 and life<=row.pulse_hp/100.0
			1:
				pulsing = fill>=1
			2:
				pulsing = level>=row.pulse_level
			8:
				pulsing = amount<=600
			9:
				pulsing = true
	set_process(pulsing)
	var text = title if row.label.empty() else row.label
	if row.source>8:
		text = row.label
	if row.label==" ":
		text = ""
	if row.source==8 and row.label.empty() and row.number:
		text = ""
	second = ""
	if row.source==1 and row.ready and fill<1:
		text = ""
	elif row.source==8 and row.number and row.unit>0:
		text += ("" if text.empty() else " ")+str(int(ceil(amount/60.0)))
		if row.unit==2:
			second = str(int(amount))
	elif row.number and row.source<9 and not (charges or (row.icons and row.source==2)):
		text += ("" if text.empty() else " ")+(str(round(fill*100))+"%" if row.source<3 or flight else str(int(amount)))
	wordy = row.shape!=4 and text+second!=""
	if quiet and row.shape!=4:
		text = ""
		second = ""
	if version<0 or version!=known:
		known = version
		settings_hash = row.hash()
	var key = [settings_hash,fill,text,second,held,slots,level,alert,charges,pulsing,library.stamp if library!=null else 0].hash()
	if cfg!=null and stamp==key:
		return
	stamp = key
	var shaped = [row.shape,row.mask,row.width,row.height,row.follow,row.gap,row.border]
	if row.shape==5 and (art.empty() or str(art.key)!=str(shaped)):
		spans = preload("res://YourOnlyHUD/ShapeGrid.gd").runs(row.mask,row.width,row.height)
		art = Paint.build(spans,row.width,row.height,row.follow,row.gap,row.border,Paint)
		art.key = shaped
	pics = [null,null]
	if row.shape==6 and library!=null:
		pics = [library.texture(row.image),library.texture(row.under)]
	cfg = row.duplicate()
	position = Vector2(row.x,row.y)
	ink = Color(row.alt if alert and row.source!=8 else row.color)
	back = Color(row.back)
	ratio = fill
	type = text_font(row)
	caption = text
	var size = Vector2(row.width,row.height)
	if row.shape==3:
		size = Vector2.ONE*min(row.width,120)
	if row.shape==4:
		size = type.get_string_size(text)
	bounds = Rect2(get_global_transform_with_canvas().origin-(size/2).floor(),size).grow(4)
	update()

# Eight steps keep the pulse chunky and avoid redrawing every frame.
func _process(_delta):
	var next = round((0.5+0.5*sin(OS.get_ticks_msec()*0.006))*8)/8.0
	if next!=wave:
		wave = next
		update()

# A divider that cuts through the frame, in the direction of the fill.
func draw_notch(origin):
	var f = art.fit
	var reach = cfg.gap+cfg.border
	for y in range(-reach,cfg.height+reach):
		var x = round(f.lo+(f.hi-f.lo)*cfg.notch/100.0+Paint.lean(f,y))
		if y>=-cfg.gap and y<cfg.height+cfg.gap:
			draw_rect(Rect2(origin+Vector2(x-1,y),Vector2(3,1)),back)
		draw_rect(Rect2(origin+Vector2(x,y),Vector2.ONE),Color(cfg.edge))

func place(at):
	position = at
	bounds = Rect2(get_global_transform_with_canvas().origin-(bounds.size/2).floor(),bounds.size)

var made = {}
func text_font(row):
	if row.font==0 and row.text_size==9:
		return font
	var key = row.font*100+row.text_size
	if not made.has(key):
		var next = DynamicFont.new()
		next.font_data = TEXT_FONTS[max(0,row.font-1)]
		next.size = row.text_size
		if row.font==0:
			# The game's font has an outline, one of its pixels wide.
			next.outline_size = int(row.text_size/9)
			next.outline_color = Color.black
		made = {key:next}
	return made[key]

func fill_rects(list,origin,tone):
	for rect in list:
		draw_rect(Rect2(origin+rect.position,rect.size),tone)

# The player's own PNGs, in their own colors. The frame keeps its size next to
# the fill, so both can be drawn at the scale they were made for.
func draw_pictures(glow):
	var tint = ink if alert and cfg.source!=8 else Color.white
	if pulsing and cfg.pulse!=2:
		tint = tint.linear_interpolate(glow,wave)
	var size = Vector2(cfg.width,cfg.height)
	var whole = cfg.source>=8
	var fill = null if charges else pics[0]
	if pics[1]!=null and not whole:
		var behind = size if fill==null else (pics[1].get_size()*size/fill.get_size()).round()
		if cfg.under_size!=100:
			behind = (behind*cfg.under_size/100.0).round()
			behind = Vector2(max(1,behind.x),max(1,behind.y))
		draw_texture_rect(pics[1],Rect2(-(behind/2).floor()+Vector2(cfg.under_x,cfg.under_y),behind),false,Color.white.linear_interpolate(glow,wave) if pulsing and cfg.pulse>1 else Color.white)
	if fill==null:
		return
	var area = Rect2(-(size/2).floor(),size)
	if whole:
		draw_texture_rect(fill,area,false,tint)
		return
	if pics[1]==null:
		draw_texture_rect(fill,area,false,Color(0.25,0.25,0.25))
	var shown = round(size.x*ratio)
	if shown>0:
		area.size.x = shown
		draw_texture_rect_region(fill,area,Rect2(0,0,fill.get_width()*shown/size.x,fill.get_height()),tint)

func draw_charges():
	var icon = AIR if cfg.source==3 else CANCEL
	var step = 13
	if pics[0]!=null:
		icon = pics[0]
		step = icon.get_width()+1
	var spent = Color("475363")
	if slots>4:
		draw_texture(icon,Vector2(-2-step,-floor(icon.get_height()/2)),Color.white if held>0 else spent)
		draw_string(font,Vector2(0,4),"x"+str(held))
		return
	for i in range(slots):
		var x = round((i-(slots-1)*0.5)*step)*(-1 if cfg.reverse else 1)
		draw_texture(icon,Vector2(x,0)-(icon.get_size()/2).ceil(),Color.white if i<held else spent)

func plate(x,y,w,h,skew,tone):
	if w>0:
		draw_colored_polygon(PoolVector2Array([Vector2(x+skew,y),Vector2(x+w+skew,y),Vector2(x+w,y+h),Vector2(x,y+h)]),tone)

func _draw():
	if cfg==null:
		return
	var glow = Color(cfg.glow)
	var fill_tone = ink.linear_interpolate(glow,wave) if pulsing and cfg.pulse!=2 else ink
	var edge_tone = Color(cfg.edge).linear_interpolate(glow,0.3+0.7*wave) if pulsing and cfg.pulse>1 else Color(cfg.edge)
	var w = cfg.width
	var h = cfg.height
	# Without its picture yet, a frame or decoration is a plain box.
	var count = 1 if cfg.shape==6 and cfg.source>8 else cfg.segments
	var direction = -1 if cfg.reverse else 1
	draw_set_transform(Vector2.ZERO,0,Vector2(direction,1))
	if cfg.shape==3:
		var radius = min(w,120)*0.5
		var thickness = min(radius,h)
		draw_arc(Vector2.ZERO,radius-thickness/2,-PI/2,1.5*PI,64,back,thickness)
		if ratio>0:
			draw_arc(Vector2.ZERO,radius-thickness/2,-PI/2,TAU*ratio-PI/2,64,fill_tone,thickness)
	elif cfg.shape==2:
		var dx = w/float(count)
		for i in range(count):
			draw_circle(Vector2((i+0.5)*dx-w/2,0),max(1,min(h,dx-2)/2),fill_tone if i<round(count*ratio) else back)
	elif cfg.shape==5:
		var origin = Vector2(-floor(w/2),-floor(h/2))
		var glass = Color(back.r,back.g,back.b,cfg.glass/100.0)
		var solid = cfg.source>8 or cfg.center>0
		fill_rects(art.back,origin,glass)
		fill_rects(art.ring,origin,edge_tone)
		if charges and cfg.light>0:
			# Icons leave the plate unfilled, so the highlight is its bottom edge.
			var low = 0
			for span in spans:
				low = max(low,span.end.y)
			fill_rects(Paint.slices(spans,art.fit,0,1,low-cfg.light,low),origin,Color(cfg.shine))
			if cfg.light>1:
				fill_rects(Paint.slices(spans,art.fit,0,1,low-1,low),origin,Color(cfg.edge))
		if not charges:
			var amount = 1.0 if solid else ratio
			fill_rects(Paint.slices(spans,art.fit,0,amount),origin,fill_tone)
			if cfg.light>0:
				var top = 1 if h>4 else 0
				fill_rects(Paint.slices(spans,art.fit,0,amount,top,top+cfg.light),origin,fill_tone.lightened(0.3) if alert or (pulsing and cfg.pulse!=2) else Color(cfg.shine))
			if not solid:
				for i in range(1,count):
					fill_rects(Paint.slices(spans,art.fit,i/float(count),0,0,1000,1),origin,back)
				if cfg.notch>0:
					draw_notch(origin)
		if cfg.center>0:
			draw_circle(Vector2.ZERO,min(w,h)*cfg.center/200.0,back)
	elif cfg.shape==6 and (pics[0]!=null or pics[1]!=null):
		draw_pictures(glow)
	elif cfg.shape!=4:
		var skew = min(h*0.45,w/4) if cfg.shape==1 else 0
		var left = -floor((w+skew)/2)
		var top = -floor(h/2)
		plate(left-1,top-1,w+2,h+2,skew,back.lightened(0.25))
		plate(left,top,w,h,skew,back)
		plate(left,top,round(w*ratio),h,skew,fill_tone)
		for i in range(1,count):
			plate(left+round(w*i/float(count)),top,1,h,skew,back)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if charges:
		draw_charges()
	elif cfg.icons and cfg.source==2:
		var tex = load("res://ui/SuperLevels/super_level%d.png" % (level+1))
		draw_texture(tex,Vector2(direction*(ceil(w/2.0)+15),0)-(tex.get_size()/2).floor())
	var tone = fill_tone if cfg.shape==4 else Color(cfg.text)
	if alert and cfg.source==8:
		tone = Color(cfg.alt)
	var pos = Vector2(cfg.text_x-floor(type.get_string_size(caption).x/2),cfg.text_y+round(cfg.text_size*0.4))
	draw_string(type,pos+Vector2.ONE*(max(1,int(cfg.text_size/9)) if cfg.font==0 else 1),caption,Color.black)
	draw_string(type,pos,caption,tone)
	if second!="":
		pos = Vector2(cfg.text_x-floor(font.get_string_size(second).x/2),pos.y+11)
		draw_string(font,pos+Vector2.ONE,second,Color.black)
		draw_string(font,pos,second,Color(cfg.text).darkened(0.35))
