extends Reference
# HUD files are data, never character .style files or executable mod packages.
const ROOT = "user://YourOnlyHUD/"
const LOCAL = ROOT+"styles/"
const FILE_NAME = "layout.yoh"
var stage_path = ""
var pending = null
var busy = false
var message = ""
var published = 0

func ready():
	return SteamHustle.STARTED and SteamHustle.WORKSHOP_ENABLED and Steam.loggedOn()

func read_file(path,host):
	var f = File.new()
	if f.open(path,File.READ) != OK:
		return null
	var text = f.get_as_text() if f.get_len() <= 270000 else ""
	f.close()
	return host.library.decode(text,host)

func write_file(path,data,host):
	# The old file stays until the new one is complete and readable.
	var f = File.new()
	var part = path+".tmp"
	if f.open(part,File.WRITE) != OK:
		return false
	f.store_string(host.library.encode(data))
	f.close()
	if read_file(part,host) == null or Directory.new().rename(part,path) != OK:
		Directory.new().remove(part)
		return false
	return true

# The copy made for an upload is only needed until the upload ends.
func clean_stage():
	if stage_path == "":
		return
	var d = Directory.new()
	if d.open(stage_path) == OK:
		d.list_dir_begin(true,true)
		var n = d.get_next()
		var files = []
		while n != "":
			if not d.current_is_dir():
				files.append(n)
			n = d.get_next()
		d.list_dir_end()
		for file in files:
			d.remove(stage_path+file)
		Directory.new().remove(stage_path)
	stage_path = ""

func snapshot(host):
	var s = host.settings.duplicate(true)
	s.title = s.title.strip_edges()
	if s.base_hud == 0:
		s.base_hud = 2 if host.bridge.installed() and host.bridge.adapter.enabled else 1
	return s

# Saving a name again updates that style. A copy always gets a new name.
func save_local(host,title,copy=false):
	if title.empty():
		return "Type a style name first."
	var s = snapshot(host)
	var taken = {}
	for row in local_rows(host):
		taken[row.data.title] = row.path
	var name = title
	var path = LOCAL+FileManager._safe_name(name,"style")+".yoh"
	var f = File.new()
	if copy:
		var n = 2
		while taken.has(name) or f.file_exists(path):
			name = title.left(14)+" "+str(n)
			path = LOCAL+FileManager._safe_name(name,"style")+".yoh"
			n += 1
	elif taken.has(name):
		path = taken[name]
	s.title = name
	Directory.new().make_dir_recursive(LOCAL)
	if not write_file(path,s,host):
		return "Could not save the style file."
	return "Saved as "+name+"."

func local_rows(host):
	var rows = []
	var d = Directory.new()
	if d.open(LOCAL) == OK:
		d.list_dir_begin(true,true)
		var n = d.get_next()
		while n != "":
			if not d.current_is_dir() and n.ends_with(".yoh"):
				var s = read_file(LOCAL+n,host)
				if s != null:
					rows.append({"data":s,"path":LOCAL+n,"id":0})
			n = d.get_next()
		d.list_dir_end()
	return rows

func subscribed(host):
	var rows = []
	if not ready():
		return rows
	var ids = Steam.getSubscribedItems()
	if ids == null:
		return rows
	for id in ids:
		var info = Steam.getItemInstallInfo(id)
		if info is Dictionary and info.get("ret",false) and info.get("folder","") != "":
			var row = workshop_row(str(info.folder),id,host)
			if row != null:
				rows.append(row)
	return rows

func workshop_row(folder,id,host):
	var s = read_file(folder.plus_file(FILE_NAME),host)
	if s == null:
		return null
	# Only the names an upload gives its pictures.
	for n in host.library.art_names(s):
		if n!="fill.png" and not (n.begins_with("art") and n.trim_prefix("art").trim_suffix(".png").is_valid_integer()):
			return null
	return {"data":s,"path":folder,"id":int(id)}

func load_row(row,host):
	var s = row.data.duplicate(true)
	if row.id != 0:
		var names = {}
		for n in host.library.art_names(s):
			var img = host.library.read_png(row.path.plus_file(n))
			if img == null:
				return null
			names[n] = host.library.keep_art(img,"workshop_"+str(row.id)+".png")
			if names[n]=="":
				return null
		host.library.rename_art(s,names)
	return s

func prepare(host,img):
	if busy:
		return false
	pending = null
	clean_stage()
	var s = snapshot(host)
	if s.base_hud == 2 and not host.bridge.installed():
		message = "This style needs the GearHUD mod."
		return false
	if s.title.empty() or not s.enabled:
		message = "Type a name and turn on 'enabled' first."
		return false
	var d = Directory.new()
	stage_path = ROOT+"uploads/"+str(OS.get_unix_time())+"_"+str(OS.get_ticks_usec())+"/"
	if d.dir_exists(stage_path) or d.make_dir_recursive(stage_path) != OK:
		message = "Could not make a folder for the upload."
		return false
	# Pictures left on an element that no longer shows them stay behind.
	for part in s.widgets+s.meters:
		if part.shape!=6:
			part.image = ""
			part.under = ""
	var names = {}
	for n in host.library.art_names(s):
		var tex = host.library.texture(n)
		names[n] = "art"+str(names.size()+1)+".png"
		if tex == null or tex.get_data().save_png(stage_path+names[n]) != OK:
			message = "Could not find or open this PNG: "+n
			return false
	host.library.rename_art(s,names)
	if img.save_png(stage_path+"preview.png") != OK or not write_file(stage_path+FILE_NAME,s,host):
		message = "Could not get the style ready to upload."
		return false
	pending = s
	message = "Check the picture, then publish."
	return true

func publish():
	if busy or pending == null or not ready():
		message = "Cannot reach the Workshop. Is Steam online?"
		return
	busy = true
	message = "Starting the upload..."
	Steam.connect("item_created",self,"created",[],CONNECT_ONESHOT)
	Steam.createItem(SteamHustle.APP_ID,Steam.WORKSHOP_FILE_TYPE_COMMUNITY)

func created(result,id,terms):
	if terms:
		SteamWorkshop.open_tos()
	if result != Steam.RESULT_OK or id == 0:
		message = "Steam could not start the upload (error "+str(result)+")."
		busy = false
		clean_stage()
		return
	published = id
	var h = Steam.startItemUpdate(SteamHustle.APP_ID,id)
	var desc = "HUD style for Your Only HUD. Subscribe, then open Customize > Manage Styles > HUD styles."
	if pending.base_hud == 2:
		desc += " Requires GearHUD."
	var path = ProjectSettings.globalize_path(stage_path)
	var ok = Steam.setItemTitle(h,"[HUD] "+pending.title) and Steam.setItemDescription(h,desc)
	ok = ok and Steam.setItemTags(h,["Style"]) and Steam.setItemContent(h,path)
	ok = ok and Steam.setItemPreview(h,path+"preview.png") and Steam.setItemVisibility(h,0)
	if not ok:
		message = "Steam did not accept the title or picture. Item "+str(id)
		busy = false
		clean_stage()
		return
	message = "Uploading..."
	Steam.connect("item_updated",self,"updated",[],CONNECT_ONESHOT)
	Steam.submitItemUpdate(h,"New HUD style")

func updated(result,terms):
	busy = false
	pending = null
	clean_stage()
	if terms:
		SteamWorkshop.open_tos()
	if result == Steam.RESULT_OK:
		message = "Uploaded. Workshop ID "+str(published)
		Steam.activateGameOverlayToWebPage("https://steamcommunity.com/sharedfiles/filedetails/?id="+str(published))
	else:
		message = "Upload failed (error "+str(result)+"). Item "+str(published)
