extends Node2D
const FILL = preload("res://ui/healthbar3.png")
const TRAIL = preload("res://ui/healthbar4.png")
const FRAME = preload("res://ui/healthbar2.png")
var hp = 1.0
var side
var stack = Node2D.new()
var layers = []
var color_shader = Shader.new()
var opts
var last = -1.0
# With a trail time set, the lost HP is held while the game holds it, for the
# length of a combo. Then it drains to the current HP in that time.
var after = 0.0
var fading = false
var fade_size = 0.0
var heal = 0.0
var damage_value = 0.0
var spans = []
var extent
const Paint = preload("res://YourOnlyHUD/Paint.gd")
var art = {}
var custom_image
# The player's own frame, drawn behind the fill in place of the frame lines.
var frame_art
var glow_amount = 0.0
var wave = -1.0
var mask_key = ""

func _init():
	add_child(stack)
	# Shape and recolor the game's textures, preserving alpha and shading.
	color_shader.code = """
shader_type canvas_item;
uniform vec4 tint : hint_color;
uniform vec4 end_tint : hint_color;
uniform float skew = 0.0;
uniform float cut = 0.0;
uniform float glow = 0.0;
uniform bool original = false;
uniform bool solid = false;
void vertex(){VERTEX.x += (0.5-UV.y)*skew;}
void fragment(){
	vec4 p=texture(TEXTURE,UV);
	if (min(UV.x,1.0-UV.x)<cut*abs(UV.y*2.0-1.0)){ discard; }
	vec3 ink=original ? p.rgb : mix(tint.rgb,end_tint.rgb,UV.x)*max(p.r,max(p.g,p.b));
	if (solid){ ink=tint.rgb; }
	COLOR=vec4(mix(ink,vec3(1.0),glow),p.a);
}
"""
	for tex in [TRAIL,FILL,FILL,FRAME,FRAME,FRAME]:
		var progress = TextureProgress.new()
		progress.texture_progress = tex
		progress.rect_size = FILL.get_size()
		progress.fill_mode = TextureProgress.FILL_RIGHT_TO_LEFT
		progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
		progress.max_value = 1.0
		progress.step = 0.0
		progress.value = 1.0
		progress.material = ShaderMaterial.new()
		progress.material.shader = color_shader
		stack.add_child(progress)
		layers.append(progress)
	set_process(false)

# The game's artwork cannot take a thick or spaced frame, a highlight or a
# background. The same bar is drawn instead, and its shape settings stay as is.
var traced_key = ""
var traced = ""

func beyond_art(s,under):
	if s.shape==3:
		return false
	if s.frame and under==null and (s.thickness>1 or s.hp_gap>1):
		return true
	return s.hp_light>0 or s.low_tint or s.pulse_tint or s.pulse_frame or (s.hp_glass>0 and not clear_back(s))

# The empty part is see-through until its color or opacity is changed.
static func clear_back(s):
	return s.shape!=3 and s.hp_glass==100 and s.hp_back==Color("10171e")

func outlined(settings,w,h):
	var copy = settings.duplicate()
	var token = str([w,h,settings.shape])
	if token!=traced_key:
		traced = preload("res://YourOnlyHUD/ShapeGrid.gd").from_bar(FILL,w,h,settings.shape)
		traced_key = token
	copy.mask = traced
	copy.shape = 3
	copy.hp_gap = max(1,settings.hp_gap)
	if clear_back(settings):
		copy.hp_glass = 0
	return copy

func configure(settings,player,image=null,under=null):
	opts = settings
	frame_art = under
	side = player
	var suffix = "2" if side == 2 and not opts.mirror else ""
	if beyond_art(settings,under):
		opts = outlined(settings,opts["width"+suffix],opts["height"+suffix])
	stack.scale = Vector2(float(opts["width"+suffix])/FILL.get_width(),float(opts["height"+suffix])/FILL.get_height())
	stack.position.y = -floor(opts["height"+suffix]/2.0)
	var key = str(side)
	var fill = opts["p"+key]
	stack.visible = opts.shape!=3
	extent = Vector2(opts["width"+suffix],opts["height"+suffix])
	custom_image = image
	if not stack.visible:
		var token = str([extent,opts.mask,opts.hp_follow,opts.hp_gap,opts.thickness])
		if token!=mask_key:
			spans = preload("res://YourOnlyHUD/ShapeGrid.gd").runs(opts.mask,extent.x,extent.y)
			art = Paint.build(spans,extent.x,extent.y,opts.hp_follow,opts.hp_gap,opts.thickness,Paint)
			mask_key = token
		glow_amount = 0.0
	wave = -1.0
	update()
	for i in range(layers.size()):
		var part = layers[i]
		var tex = image if i == 2 and image != null else FILL
		if i == 2:
			part.texture_progress = tex
			part.rect_size = tex.get_size()
			part.rect_scale = FILL.get_size()/tex.get_size()
		var mat = part.material
		mat.set_shader_param("skew",tex.get_width()*0.035 if opts.shape == 1 else 0.0)
		mat.set_shader_param("cut",0.028 if opts.shape == 2 else 0.0)
		mat.set_shader_param("solid",i == 0)
		mat.set_shader_param("original", (i >= 3 and not opts.frame_tint) or (i == 2 and image != null))
		var tint = opts.edge if i >= 3 else (fill if i == 2 else opts.prediction)
		if i == 0:
			tint = opts.trail_color
		mat.set_shader_param("tint",tint)
		mat.set_shader_param("end_tint",opts["end"+key] if i == 2 and opts.gradient else tint)
		if i >= 3:
			var pad = Vector2.ONE*(i-3)/stack.scale
			part.rect_position = -pad
			part.rect_scale = Vector2.ONE+pad*2.0/FILL.get_size()
			part.visible = opts.frame and i-3 < opts.thickness and under==null
	layers[0].visible = opts.trail
	last = -1.0
	heal = 0.0
	after = 0.0
	fading = false
	layers[2].material.set_shader_param("glow",0.0)
	set_process(false)

func values(amount,damage,prediction):
	if not stack.visible and (amount!=hp or damage!=damage_value or prediction!=last_prediction):
		update()
	last_prediction = prediction
	var held = damage_value
	hp = amount
	damage_value = damage
	if last >= 0 and hp > last and opts.healing:
		heal = 0.4
	if opts.decay > 0:
		if damage > hp and ((not fading and damage >= held) or damage > held or hp != last):
			fading = false
			after = max(after,damage) if after > hp else damage
		elif not fading and max(after,last) > hp:
			fading = true
			after = max(after,last)
			fade_size = after-hp
		if after <= hp:
			after = 0.0
	last = hp
	layers[0].value = trail_level()
	layers[1].value = hp
	layers[2].value = min(hp,prediction) if prediction >= 0 else hp
	if (fading and after > 0) or heal > 0 or (opts.pulse and hp > 0 and hp <= opts.threshold/100.0):
		set_process(true)

func trail_level():
	if opts.decay == 0:
		return damage_value
	return after if after > hp else (hp if fading else damage_value)

func _process(delta):
	if fading and after > 0:
		after -= delta*fade_size*1000.0/opts.decay
		if after <= hp:
			after = 0.0
		if not stack.visible:
			update()
	layers[0].value = trail_level()
	heal = max(0.0,heal-delta)
	var pulse = opts.pulse and hp > 0 and hp <= opts.threshold/100.0
	var glow = (0.18+0.16*sin(OS.get_ticks_msec()*0.008)) if pulse else 0.0
	wave = round((0.5+0.5*sin(OS.get_ticks_msec()*0.006))*8)/8.0 if pulse else -1.0
	# A chosen pulse color replaces the plain brightening.
	if opts.shape==3 and (opts.pulse_tint or opts.pulse_frame):
		glow = 0.0
	glow_amount = max(glow,heal)
	if not stack.visible:
		update()
	layers[2].material.set_shader_param("glow",glow_amount)
	set_process((fading and after > 0) or heal > 0 or pulse)

var last_prediction = -1.0

func _draw():
	if opts==null:
		return
	var origin = Vector2(0,-floor(extent.y/2))
	if frame_art!=null and opts.frame:
		var size = frame_art.get_size()
		if custom_image!=null:
			size = (size*extent/custom_image.get_size()).round()
		if opts.frame_size!=100:
			size = (size*opts.frame_size/100.0).round()
			size = Vector2(max(1,size.x),max(1,size.y))
		draw_texture_rect(frame_art,Rect2(origin+((extent-size)/2).floor()+Vector2(opts.frame_x,opts.frame_y),size),false)
	if stack.visible:
		return
	for rect in art.back:
		draw_rect(Rect2(origin+rect.position,rect.size),Color(opts.hp_back.r,opts.hp_back.g,opts.hp_back.b,opts.hp_glass/100.0))
	if opts.frame and frame_art==null:
		var frame_tone = opts.edge if opts.frame_tint else Color("4d5d68")
		if wave>=0 and opts.pulse_frame:
			frame_tone = frame_tone.linear_interpolate(opts.frame_glow,0.3+0.7*wave)
		for rect in art.ring:
			draw_rect(Rect2(origin+rect.position,rect.size),frame_tone)
	var key = str(side)
	var tint = opts["p"+key]
	var end = opts["end"+key] if opts.gradient else tint
	var shine = opts["shine"+key]
	if opts.low_tint and hp<=opts.threshold/100.0:
		tint = opts.low_color
		end = tint
		shine = tint.lightened(0.3)
	if wave>=0 and opts.pulse_tint:
		tint = tint.linear_interpolate(opts.pulse_color,wave)
		end = end.linear_interpolate(opts.pulse_color,wave)
		shine = tint.lightened(0.3)
	if opts.trail:
		paint_value(origin,trail_level(),opts.trail_color,opts.trail_color,null)
	if last_prediction>=0:
		paint_value(origin,hp,opts.prediction,opts.prediction,null)
	var shown = min(hp,last_prediction) if last_prediction>=0 else hp
	paint_value(origin,shown,tint.lightened(glow_amount),end.lightened(glow_amount),custom_image)
	if opts.hp_light>0:
		var top = 1 if extent.y>4 else 0
		paint_value(origin,shown,shine.lightened(glow_amount),shine.lightened(glow_amount),null,top,top+opts.hp_light)

# Health drains toward the outside, so the filled part ends at the inner edge.
func paint_value(origin,value,a,b,image,y0=0,y1=1000):
	for part in Paint.slices(spans,art.fit,1.0-value,1,y0,y1):
		var rect = Rect2(origin+part.position,part.size)
		if image!=null:
			var scale_uv = image.get_size()/extent
			draw_texture_rect_region(image,rect,Rect2(part.position*scale_uv,part.size*scale_uv))
		elif a==b:
			draw_rect(rect,a)
		else:
			var p = rect.position
			var q = rect.end
			var c = a.linear_interpolate(b,p.x/extent.x)
			var d = a.linear_interpolate(b,q.x/extent.x)
			draw_polygon(PoolVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),PoolColorArray([c,d,d,c]))
