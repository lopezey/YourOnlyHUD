extends Control
# Picks one of the player's own PNGs, with a button to the folder they go in.
signal picked(name)
var host
var ui
var menu
var caption = "Fill"
var none = "none"
var names = []
var current = ""

func setup(editor,title,empty,folder=true):
	ui = editor
	host = ui.host
	caption = title
	none = empty
	menu = ui.place(OptionButton.new(),self,0,0,141 if folder else 219,16)
	menu.clip_text = true
	menu.connect("item_selected",self,"choose")
	# New and edited files show up each time the list opens.
	menu.get_popup().connect("about_to_show",self,"reload")
	if folder:
		var b = ui.place(Button.new(),self,143,0,76,16)
		b.text = "PNG folder"
		b.set_meta("hint","Put your PNG files here")
		b.connect("pressed",self,"open_folder")
		ui.hint(b)

func open_folder():
	Directory.new().make_dir_recursive(host.library.FOLDER)
	OS.shell_open(ProjectSettings.globalize_path(host.library.FOLDER))

func reload():
	host.library.forget()
	show_name(current)
	ui.request_preview()

func show_name(value):
	current = value
	names = host.library.files()
	menu.clear()
	menu.add_item(caption+": "+none)
	for file in names:
		menu.add_item(caption+": "+file.get_basename())
	if current!="" and not current in names:
		names.append(current)
		menu.add_item(caption+": "+current.get_basename()+" (missing)")
	menu.select(names.find(current)+1)

func choose(i):
	var value = "" if i==0 else names[i-1]
	if value!="" and host.library.texture(value)==null:
		ui.notice.text = "Cannot open that PNG. The limit is 2048x2048 and 4 MB."
		show_name(current)
		return
	current = value
	emit_signal("picked",value)
