extends Reference
const FOLDER = "user://YourOnlyHUD/textures/"
const PREFIX = "YOH1:"
const MOST = 262144
# Changes when files are read again, so drawn elements know to redraw.
var stamp = 0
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

static func valid_name(n):
	return n.length() <= 128 and n == n.get_file() and n.find(":") < 0 and n.get_extension().to_lower() == "png"

func texture(n):
	if n == "" or not valid_name(n):
		return null
	if cached.has(n):
		return cached[n]
	# Missing files are remembered too, or every frame would look for them.
	var tex = read_png(FOLDER+n)
	if cached.size() >= 64:
		cached.clear()
	cached[n] = tex
	return tex

func forget():
	cached.clear()
	stamp += 1

# Every PNG a style uses.
func art_names(s):
	var out = []
	var all = [s.image,s.frame_image]
	for row in s.widgets+s.meters:
		if row.shape==6:
			all += [row.image,row.under]
	for n in all:
		if n!="" and not n in out:
			out.append(n)
	return out

func rename_art(s,names):
	for k in ["image","frame_image"]:
		s[k] = names.get(s[k],s[k])
	for row in s.widgets+s.meters:
		for k in ["image","under"]:
			row[k] = names.get(row[k],row[k])

# Keep a picture that came with a style. The same picture is only stored once.
func keep_art(tex,wanted):
	var bytes = tex.get_data().save_png_to_buffer()
	var ctx = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(bytes)
	var name = wanted.get_basename().left(60)+"_"+ctx.finish().hex_encode().left(8)+".png"
	var f = File.new()
	if not f.file_exists(FOLDER+name):
		Directory.new().make_dir_recursive(FOLDER)
		if f.open(FOLDER+name,File.WRITE)!=OK:
			return ""
		f.store_buffer(bytes)
		f.close()
		cached.erase(name)
		stamp += 1
	return name

# A code to share, with its pictures inside when they fit.
func pack(s):
	var art = {}
	for n in art_names(s):
		var tex = texture(n)
		if tex!=null:
			art[n] = Marshalls.raw_to_base64(tex.get_data().save_png_to_buffer())
	var plain = encode(s)
	if art.empty():
		return plain
	var full = plain.substr(0,plain.length()-1)+",\"art\":"+JSON.print(art)+"}"
	return full if full.length()<=MOST else plain

func unpack(text,host):
	var s = decode(text,host)
	if s==null:
		return null
	var art = JSON.parse(text.substr(PREFIX.length())).result.get("art")
	if not art is Dictionary:
		return s
	var names = {}
	for n in art_names(s):
		if not art.get(n) is String:
			continue
		var tex = from_bytes(Marshalls.base64_to_raw(art[n]))
		var mine = texture(n)
		if tex==null or (mine!=null and mine.get_data().get_data()==tex.get_data().get_data()):
			continue
		var kept = keep_art(tex,n)
		if kept!="":
			names[n] = kept
	rename_art(s,names)
	return s

func read_png(path):
	var f = File.new()
	if f.open(path,File.READ) != OK:
		return null
	var bytes = f.get_buffer(f.get_len()) if f.get_len()<=4194304 else PoolByteArray()
	f.close()
	return from_bytes(bytes)

# Check the size in the header before unpacking anything.
func from_bytes(bytes):
	if bytes.size()<24 or bytes.size()>4194304 or bytes.subarray(0,7).hex_encode()!="89504e470d0a1a0a":
		return null
	for at in [16,20]:
		var length = bytes[at]*16777216+bytes[at+1]*65536+bytes[at+2]*256+bytes[at+3]
		if length<1 or length>2048:
			return null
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
	# Left out while unused, so earlier versions of the mod can open the code.
	for key in ["widgets","meters"]:
		var rows = []
		for row in out[key]:
			row = row.duplicate()
			if row.under_size==100 and row.under_x==0 and row.under_y==0:
				for field in ["under_size","under_x","under_y"]:
					row.erase(field)
			rows.append(row)
		out[key] = rows
	return PREFIX + JSON.print(out)

# Real codes are only a few levels deep. Thousands of levels would crash the game's reader.
static func too_deep(text):
	if text.count("[")+text.count("{") <= 16:
		return false
	var level = 0
	var quoted = false
	var skip = false
	for c in text.to_utf8():
		if skip:
			skip = false
		elif quoted:
			skip = c==92
			quoted = c!=34
		elif c==34:
			quoted = true
		elif c==91 or c==123:
			level += 1
			if level>16:
				return true
		elif c==93 or c==125:
			level -= 1
	return false

func decode(text,host):
	if text.length() > MOST or not text.begins_with(PREFIX) or too_deep(text):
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
			if k in ["pulse_tint","pulse_frame","pulse_color","frame_glow","hp_light","hp_gap","hp_glass","hp_follow","hp_back","shine1","shine2","low_tint","low_color","base_hud","native_bars","widgets","meters","links","mask","trail_color","frame_image","frame_size","frame_x","frame_y"] or k.ends_with("_design") or k.ends_with("_tall"):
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
