extends Control
# A question in the game's own window, like its "Lock settings" and replay
# questions. It covers the screen, so nothing behind it can be clicked.
signal confirmed
signal other
const WINDOW = preload("res://ui/Window/Window.tscn")
var panel
var words
var field
var ok
var cancel
var third

func build(title,yes,no=""):
	hide()
	theme = preload("res://theme.tres")
	set_anchors_and_margins_preset(Control.PRESET_WIDE)
	var shade = ColorRect.new()
	shade.color = Color(0,0,0,0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	panel = WINDOW.instance()
	panel.static_ = true
	add_child(panel)
	panel.hint_tooltip = ""
	panel.get_node("VBoxContainer/TitleBar/Title").text = title
	var box = VBoxContainer.new()
	box.add_constant_override("separation",6)
	panel.get_node("VBoxContainer/Contents").add_child(box)
	words = Label.new()
	words.align = Label.ALIGN_CENTER
	words.valign = Label.VALIGN_CENTER
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(words)
	field = LineEdit.new()
	field.max_length = 18
	field.placeholder_text = "style name"
	field.connect("text_changed",self,"typed")
	field.connect("text_entered",self,"entered")
	field.hide()
	box.add_child(field)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGN_CENTER
	row.add_constant_override("separation",6)
	box.add_child(row)
	cancel = button(row,"cancel","hide")
	if not no.empty():
		third = button(row,no,"decline")
	ok = button(row,yes,"accept")

func button(row,label,method):
	var b = Button.new()
	b.text = label
	b.rect_min_size = Vector2(80,20)
	b.connect("pressed",self,method)
	row.add_child(b)
	return b

func open(message):
	words.text = message
	show()
	raise()
	panel.rect_min_size = Vector2(270,96 if field.visible else 80)
	panel.rect_size = panel.rect_min_size
	panel.rect_position = ((rect_size-panel.rect_size)/2).floor()
	if field.visible:
		typed(field.text)
		field.grab_focus()
	else:
		ok.disabled = false
		cancel.grab_focus()

func typed(value):
	ok.disabled = value.strip_edges().empty()

func entered(_value):
	if not ok.disabled:
		accept()

func accept():
	hide()
	emit_signal("confirmed")

func decline():
	hide()
	emit_signal("other")
