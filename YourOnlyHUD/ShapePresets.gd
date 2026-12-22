extends Control
# Local library. Styles only carry a copy of the applied mask.
const PATH = "user://your_only_hud_shapes.json"
var grid
var field
var menu
var save_button
var apply_button
var remove_button
var masks = {}
var pending = ""
var until = 0

func setup(owner_grid):
	grid = owner_grid
	var ui = grid.ui
	field = ui.place(LineEdit.new(),self,0,0,100,17)
	field.placeholder_text = "Shape name"
	field.max_length = 18
	save_button = action("Save shape",102,65,"save_shape")
	menu = ui.place(OptionButton.new(),self,173,0,103,17)
	menu.clip_text = true
	menu.connect("item_selected",self,"select_shape")
	apply_button = action("Apply",278,43,"apply_shape")
	remove_button = action("Delete",323,51,"remove_shape")
	reload()

func action(label,x,w,method):
	var b = grid.ui.place(Button.new(),self,x,0,w,17)
	b.text = label
	b.connect("pressed",self,method)
	return b

func reload():
	var file = File.new()
	if file.file_exists(PATH):
		var result = null
		if file.open(PATH,File.READ)==OK:
			result = JSON.parse(file.get_as_text()).result
			file.close()
		if not result is Dictionary:
			save_button.disabled = true
			field.placeholder_text = "Cannot open"
			return
		masks = result
	rebuild()

func rebuild(selected=""):
	pending = ""
	menu.clear()
	var names = masks.keys()
	names.sort()
	for key in names:
		if grid.valid(masks[key]):
			menu.add_item(key)
			if key==selected:
				menu.select(menu.get_item_count()-1)
	var empty = menu.get_item_count()==0
	if empty:
		menu.add_item("My shapes")
	menu.disabled = empty
	apply_button.disabled = empty
	remove_button.disabled = empty

func select_shape(_index):
	pending = ""
	grid.ui.notice.text = ""

func confirm_change(verb,key):
	var now = OS.get_ticks_msec()
	if pending==verb+key and now<until:
		pending = ""
		return true
	pending = verb+key
	until = now+4000
	grid.ui.notice.text = verb+" '"+key+"'? Click again to confirm."
	return false

func store(next,selected,message):
	var file = File.new()
	if file.open(PATH+".tmp",File.WRITE)==OK:
		file.store_string(JSON.print(next))
		file.close()
		if Directory.new().rename(PATH+".tmp",PATH)==OK:
			masks = next
			rebuild(selected)
			grid.ui.notice.text = message
			return
	grid.ui.notice.text = "Could not save your shapes."

func save_shape():
	var key = field.text.strip_edges()
	if key.empty():
		grid.ui.notice.text = "Type a shape name first."
		field.grab_focus()
		return
	if masks.has(key) and not confirm_change("Replace",key):
		return
	var next = masks.duplicate()
	next[key] = grid.data.mask
	store(next,key,"Saved shape '"+key+"'.")

func remove_shape():
	var key = menu.get_item_text(menu.selected)
	if not confirm_change("Delete",key):
		return
	var next = masks.duplicate()
	next.erase(key)
	store(next,"","Deleted shape '"+key+"'.")

func apply_shape():
	pending = ""
	var key = menu.get_item_text(menu.selected)
	var mask = masks[key]
	if mask==grid.data.mask:
		return
	grid.remember()
	grid.last = Vector2(-1,-1)
	grid.data.mask = mask
	grid.bind(grid.data)
	grid.ui.request_preview()
	grid.ui.notice.text = "Applied '"+key+"'. Undo brings the old one back."
