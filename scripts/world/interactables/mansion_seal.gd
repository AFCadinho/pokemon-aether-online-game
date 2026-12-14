extends RefCounted

# A round sun with four rays and a crescent stay distinct without colour.
static func draw(canvas: CanvasItem, at: Vector2, moon: bool) -> void:
	var rim := Color("78cee5") if moon else Color("edb451")
	var light := Color("cefbff") if moon else Color("fff7a4")
	var inset := Color("233858") if moon else Color("723925")
	canvas.draw_rect(Rect2(at - Vector2(8, 8), Vector2(16, 16)), Color("362731"))
	canvas.draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), rim)
	canvas.draw_rect(Rect2(at - Vector2(6, 6), Vector2(12, 12)), inset)
	if moon:
		canvas.draw_circle(at, 5, light)
		canvas.draw_circle(at + Vector2(2, -2), 4, inset)
	else:
		canvas.draw_circle(at, 3, light)
		for direction: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			canvas.draw_rect(Rect2(at + direction * 5 - Vector2.ONE, Vector2(2, 2)), light)
