extends Node2D
var ui
var hover = []
var selected = []
var hover_rect = Rect2()
var selected_rect = Rect2()

func setup(editor):
	ui = editor
	z_index = 4
	hide()

func refresh_marks():
	show()
	var point = get_viewport().get_mouse_position()
	var d = ui.dummy
	var blocked = d.chooser.visible or d.toolbar.get_global_rect().has_point(point) or not d.board.get_global_rect().has_point(point)
	hover = [] if ui.dragging or blocked or ui.handle_at(point)!=Vector2.ZERO else ui.target(point)
	selected = ui.current_hit()
	var hovered = ui.hit_box(hover)
	var picked = ui.hit_box(selected)
	if hovered!=hover_rect or picked!=selected_rect:
		hover_rect = hovered
		selected_rect = picked
		update()

func outline(box,tone,pad):
	if box.size.x<=0 or box.size.y<=0:
		return
	var r = Rect2((box.position-global_position).round(),box.size.round()).grow(pad)
	draw_rect(r.grow(1),Color.black,false)
	draw_rect(r,tone,false)
	var c = tone
	c.a = 0.11
	draw_rect(r,c)

func _draw():
	outline(selected_rect,Color("66ff81"),2)
	if hover_rect!=selected_rect:
		outline(hover_rect,Color("5ceaff"),1)
	if selected_rect.size.x>0:
		var rect = Rect2((selected_rect.position-global_position).round(),selected_rect.size.round()).grow(2)
		for corner in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y)]:
			draw_rect(Rect2(corner-Vector2.ONE,Vector2(3,3)),Color("66ff81"))
