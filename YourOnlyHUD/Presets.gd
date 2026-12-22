extends Reference
const FOLDER = "user://YourOnlyHUD/textures/"
const PREFIX = "YOH1:"
var cached = {}

func files():
	var d = Directory.new()
	d.make_dir_recursive(FOLDER)
	var names = []
	if d.open(FOLDER) == OK:
		d.list_dir_begin(true,true)
		var n = d.get_next()
		while n != "":
			if not d.current_is_dir() and valid_name(n):
				names.append(n)
			n = d.get_next()
		d.list_dir_end()
	names.sort()
	return names

func valid_name(n):
	return n.length() <= 128 and n == n.get_file() and n.find(":") < 0 and n.get_extension().to_lower() == "png"

func texture(n):
	if n == "" or not valid_name(n):
		return null
	if cached.has(n):
		return cached[n]
	var tex = read_png(FOLDER+n)
	if tex != null:
		if cached.size() >= 8:
			cached.clear()
		cached[n] = tex
	return tex

func read_png(path):
	var f = File.new()
	if f.open(path,File.READ) != OK:
		return null
	f.endian_swap = true
	var valid = f.get_len() >= 24 and f.get_len() <= 4194304 and f.get_32() == 0x89504e47 and f.get_32() == 0x0d0a1a0a
	f.seek(16)
	if not valid or f.get_32() > 2048 or f.get_32() > 2048:
		f.close()
		return null
	f.seek(0)
	var bytes = f.get_buffer(f.get_len())
	f.close()
	var img = Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return null
	var tex = ImageTexture.new()
	tex.create_from_image(img,0)
	return tex

func encode(settings):
	var out = settings.duplicate()
	for key in out:
		if out[key] is Color:
			out[key] = out[key].to_html(false)
	return PREFIX + JSON.print(out)

func decode(text,host):
	if text.length() > 262144 or not text.begins_with(PREFIX):
		return null
	var result = JSON.parse(text.substr(PREFIX.length()))
	if result.error != OK or typeof(result.result) != TYPE_DICTIONARY:
		return null
	var src = result.result
	var s = host.defaults()
	s.title = "Imported"
	# Styles from before slanted fills keep their straight fill edge.
	s.hp_follow = src.has("hp_follow")
	for k in s:
		if not src.has(k):
			if k in ["pulse_tint","pulse_frame","pulse_color","frame_glow","hp_light","hp_gap","hp_glass","hp_follow","hp_back","shine1","shine2","low_tint","low_color","base_hud","native_bars","widgets","meters","links","mask","trail_color"] or k.begins_with("gear_") or k.ends_with("_design") or k.ends_with("_tall"):
				continue
			return null
		var v = src[k]
		match typeof(s[k]):
			TYPE_ARRAY:
				if not host.widgets.valid(v,k=="meters"):
					return null
				s[k] = v
			TYPE_COLOR:
				if typeof(v) != TYPE_STRING or v.length() != 6 or not v.is_valid_html_color():
					return null
				s[k] = Color(v)
			TYPE_INT:
				if not typeof(v) in [TYPE_INT,TYPE_REAL] or is_nan(v) or is_inf(v) or v != floor(v):
					return null
				var bounds = host.bounds(k)
				if bounds == null or v < bounds[0] or v > bounds[1]:
					return null
				s[k] = int(v)
			TYPE_BOOL:
				if typeof(v) != TYPE_BOOL:
					return null
				s[k] = v
			TYPE_STRING:
				if typeof(v) != TYPE_STRING:
					return null
				if k=="mask":
					if not preload("res://YourOnlyHUD/ShapeGrid.gd").valid(v):
						return null
					s[k] = v
				elif k == "title":
					s[k] = v.replace("\n"," ").replace("\r"," ").left(18)
				elif v == "" or valid_name(v):
					s[k] = v
				else:
					return null
	return s
