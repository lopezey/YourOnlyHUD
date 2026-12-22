extends ConfirmationDialog
# Asks before unsaved HUD edits are thrown away.
var ui
var how = ""
var row
var words
var field

func setup(editor):
	ui = editor
	theme = preload("res://theme.tres")
	window_title = "Unsaved changes"
	popup_exclusive = true
	get_ok().text = "Save"
	add_button("Don't save",true,"drop")
	var box = VBoxContainer.new()
	add_child(box)
	words = Label.new()
	words.align = Label.ALIGN_CENTER
	box.add_child(words)
	field = LineEdit.new()
	field.max_length = 18
	field.placeholder_text = "style name"
	field.connect("text_changed",self,"typed")
	box.add_child(field)
	connect("confirmed",self,"save")
	connect("custom_action",self,"drop")

func typed(value):
	get_ok().disabled = value.strip_edges().empty()

func ask(where,style=null):
	how = where
	row = style
	field.visible = how=="style"
	get_ok().disabled = false
	if how=="style":
		words.text = "Loading another style replaces your edits.\nSave them as a style first?"
		field.text = ui.title.text.strip_edges()
		var name = ui.profiles[ui.host.COUNT].title
		if field.text.empty() and not name in ["Default","GearHUD"]:
			field.text = name
		typed(field.text)
	else:
		words.text = "Save your HUD changes before leaving?"
	popup_centered(Vector2(250,84 if how=="style" else 66))
	if how=="style":
		field.grab_focus()
	else:
		get_cancel().grab_focus()

func save():
	if how!="style":
		if ui.save_style():
			ui.depart(how)
		return
	# Save the working copy, which may not be the slot being edited.
	var host = ui.host
	var current = host.settings
	host.settings = ui.profiles[host.COUNT]
	var result = host.exchange.save_local(host,field.text.strip_edges())
	host.settings = current
	if not result.begins_with("Saved"):
		ui.notice.text = result
		return
	var path = row.path
	ui.tool_pages.styles.refresh()
	# Saving may have rewritten the style that is about to load.
	for fresh in ui.tool_pages.styles.rows:
		if fresh.path==path:
			row = fresh
	ui.tool_pages.styles.select(row,true)

func drop(_action):
	hide()
	if how=="style":
		ui.tool_pages.styles.select(row,true)
	else:
		ui.depart(how)
