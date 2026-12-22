extends "res://YourOnlyHUD/Ask.gd"
# Asks before unsaved HUD edits are thrown away.
var ui
var how = ""
var row

func setup(editor):
	ui = editor
	build("Unsaved changes","save","don't save")
	connect("confirmed",self,"save")
	connect("other",self,"drop")

func ask(where,style=null):
	how = where
	row = style
	field.visible = how=="style"
	if how=="style":
		field.text = ui.title.text.strip_edges()
		var name = ui.profiles[ui.host.COUNT].title
		if field.text.empty() and not name in ["Default","GearHUD"]:
			field.text = name
		open("Loading another style replaces your edits.\nSave them as a style first?")
	else:
		open("Save your HUD changes before leaving?")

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

func drop():
	if how=="style":
		ui.tool_pages.styles.select(row,true)
	else:
		ui.depart(how)
