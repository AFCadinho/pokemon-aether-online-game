extends RefCounted
## Android keeps the antialiased line geometry on the rendering server.
## The parent supplies local positions and opacity, just like its editor draw.
var _items: Array[RID] = []

func prepare(parent: Node2D, size: Vector2, count: int, width: float) -> bool:
	if not parent.is_visible_in_tree():
		return false
	var bounds := Rect2(-size * 0.5, size).grow(12.0)
	if not parent.get_viewport_rect().intersects(parent.get_global_transform_with_canvas() * bounds):
		return false
	while _items.size() > count:
		RenderingServer.free_rid(_items.pop_back())
	while _items.size() < count:
		var item := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(item, parent.get_canvas_item())
		RenderingServer.canvas_item_add_polyline(item,
			PackedVector2Array([Vector2(-4, -6), Vector2(2, 0), Vector2(-4, 6)]),
			PackedColorArray([Color.WHITE]), width, true)
		_items.append(item)
	return true

func place(index: int, forward: Vector2, across: Vector2, center: Vector2, color: Color) -> void:
	var item := _items[index]
	RenderingServer.canvas_item_set_transform(item, Transform2D(forward, across, center))
	RenderingServer.canvas_item_set_self_modulate(item, color)

func clear() -> void:
	for item in _items:
		RenderingServer.free_rid(item)
	_items.clear()
