extends Node2D

@export var span := Vector2i(2, 1)
@export var requires_guards_defeated := false
var locked := true


func _ready() -> void:
	StoryService.story_changed.connect(_refresh)
	_refresh(0)


func _refresh(_revision: int) -> void:
	locked = not StoryService.is_requirement_met("silph_under_occupation", "collect_key")
	if requires_guards_defeated:
		locked = locked or not StoryService.is_requirement_met("silph_showdown", "clear_guards")
	z_index = floori(position.y) if locked else 0
	queue_redraw()


func blocks_world_position(point: Vector2) -> bool:
	if not locked or not Rect2(-Vector2.ONE * 16, Vector2(span * 32)).has_point(to_local(point)):
		return false
	# A save from before the guards were posted can start inside the office.
	# Let the player approach the guards from behind or leave the empty room.
	if requires_guards_defeated:
		var world := GameState.get_world()
		if world and world.player and world.player.get_feet_position().y < global_position.y:
			return false
	return true


func _draw() -> void:
	var half := maxi(span.x, span.y) * 16
	draw_set_transform(Vector2(span - Vector2i.ONE) * 16, PI / 2 if span.y > 1 else 0.0)
	var frame := Color("233749")
	if locked:
		draw_rect(Rect2(-half, -15, half * 2, 30), frame)
		for x in range(-half + 4, half, 8):
			draw_rect(Rect2(x, -13, 7, 26), Color("7397ae"))
			draw_rect(Rect2(x, -13, 2, 24), Color("c6e4ed"))
		draw_rect(Rect2(-half, -5, half * 2, 10), frame)
		draw_rect(Rect2(-5, -2, 10, 4), Color("ff5948"))
	for x in [-half, half - 4]:
		draw_rect(Rect2(x, -16, 4, 32), frame)
		draw_rect(Rect2(x + 1, -6, 2, 12), Color("ff5948") if locked else Color("58f5ab"))
