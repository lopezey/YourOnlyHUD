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
	var f = File.new()
	if f.open(path,File.WRITE) != OK:
		return false
	f.store_string(host.library.encode(data))
	f.close()
	return read_file(path,host) != null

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
		return "Could not write style."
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
	if s == null or not s.image in ["","fill.png"]:
		return null
	return {"data":s,"path":folder,"id":int(id)}

func load_row(row,host):
	var s = row.data.duplicate(true)
	if row.id != 0 and s.image != "":
		var img = host.library.read_png(row.path.plus_file("fill.png"))
		if img == null:
			return null
		var name = "workshop_"+str(row.id)+"_"+str(OS.get_ticks_usec())+".png"
		var d = Directory.new()
		d.make_dir_recursive(host.library.FOLDER)
		if img.get_data().save_png(host.library.FOLDER+name) != OK:
			return null
		s.image = name
	return s

func prepare(host,img):
	if busy:
		return false
	pending = null
	var s = snapshot(host)
	if s.title.empty() or not s.enabled or (s.base_hud == 2 and not host.bridge.installed()):
		message = "Choose an available style, enable it and give it a name."
		return false
	var d = Directory.new()
	stage_path = ROOT+"uploads/"+str(OS.get_unix_time())+"_"+str(OS.get_ticks_usec())+"/"
	if d.dir_exists(stage_path) or d.make_dir_recursive(stage_path) != OK:
		message = "Could not create upload folder."
		return false
	if s.image != "":
		var tex = host.library.texture(s.image)
		if tex == null or tex.get_data().save_png(stage_path+"fill.png") != OK:
			message = "Missing or unreadable PNG."
			return false
		s.image = "fill.png"
	if img.save_png(stage_path+"preview.png") != OK or not write_file(stage_path+FILE_NAME,s,host):
		message = "Could not prepare style."
		return false
	pending = s
	message = "Review the preview before publishing."
	return true

func publish():
	if busy or pending == null or not ready():
		message = "Steam Workshop is unavailable."
		return
	busy = true
	message = "Creating Workshop item..."
	Steam.connect("item_created",self,"created",[],CONNECT_ONESHOT)
	Steam.createItem(SteamHustle.APP_ID,Steam.WORKSHOP_FILE_TYPE_COMMUNITY)

func created(result,id,terms):
	if terms:
		SteamWorkshop.open_tos()
	if result != Steam.RESULT_OK or id == 0:
		message = "Workshop creation failed ("+str(result)+")."
		busy = false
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
		message = "Workshop rejected the item details. ID "+str(id)
		busy = false
		return
	message = "Uploading..."
	Steam.connect("item_updated",self,"updated",[],CONNECT_ONESHOT)
	Steam.submitItemUpdate(h,"New HUD style")

func updated(result,terms):
	busy = false
	pending = null
	if terms:
		SteamWorkshop.open_tos()
	if result == Steam.RESULT_OK:
		message = "Uploaded. Workshop ID "+str(published)
		Steam.activateGameOverlayToWebPage("https://steamcommunity.com/sharedfiles/filedetails/?id="+str(published))
	else:
		message = "Upload failed ("+str(result)+"). Item "+str(published)
