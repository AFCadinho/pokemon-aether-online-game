extends Node2D

const Seal := preload("res://scripts/world/interactables/mansion_seal.gd")
const TILE := 32

@export var span := Vector2i(3, 1)
@export var moon_gate := false

var closed := false
var extension := 0.0
var slide: Tween


func _ready() -> void:
	get_node("../../..").gates_changed.connect(_refresh)


func blocks_world_position(world_position: Vector2) -> bool:
	return closed and Rect2(-Vector2.ONE * 16, Vector2(span * TILE)).has_point(to_local(world_position))


func _refresh(moon_open: bool, animate: bool) -> void:
	closed = moon_gate != moon_open
	if slide:
		slide.kill()
	var target := 1.0 if closed else 0.0
	if animate:
		slide = create_tween()
		slide.tween_method(_set_extension, extension, target, 0.32).set_trans(Tween.TRANS_SINE)
	else:
		_set_extension(target)


func _set_extension(value: float) -> void:
	extension = value
	z_index = floori(position.y) if extension > 0 else 0
	queue_redraw()


func _draw() -> void:
	var length := maxi(span.x, span.y) * TILE
	var center := Vector2((span - Vector2i.ONE) * TILE) / 2.0
	# Draw the two sliding halves along the local X axis.
	draw_set_transform(center, PI / 2.0 if span.y > 1 else 0.0)
	var half := length * 0.5
	var ink := Color("382a31")
	var trim := Color("b88655")
	var highlight := Color("f1ce86")
	draw_rect(Rect2(-half, -1, length, 2), Color("30222c66"))
	var width := roundi((half - 6) * extension)
	for side in [-1, 1]:
		var edge: float = side * (half - 6)
		var left: float = edge if side < 0 else edge - width
		if width > 0:
			draw_rect(Rect2(left, -14, width, 28), ink)
			for offset in range(2, width - 3, 8):
				draw_rect(Rect2(left + offset, -12, 5, 24), Color("715053"))
				draw_rect(Rect2(left + offset, -12, 2, 24), Color("aa7b62"))
			for rail in [-12, 6]:
				draw_rect(Rect2(left, rail, width, 5), trim)
				draw_rect(Rect2(left, rail, width, 1), highlight)
		var post: float = edge - 6 if side < 0 else edge
		draw_rect(Rect2(post, -16, 6, 32), ink)
		draw_rect(Rect2(post + 1, -14, 4, 28), trim)
		for end in [-13, 9]:
			draw_rect(Rect2(post + 1, end, 4, 4), highlight)
	draw_set_transform(Vector2.ZERO)
	var axis := Vector2.DOWN if span.y > 1 else Vector2.RIGHT
	Seal.draw(self, center - axis * roundf((half - 4) * (1.0 - extension)), moon_gate)
