@tool
extends TrainerNPC


func supports_trainer_rematches() -> bool:
	return false


func _can_auto_challenge() -> bool:
	return story_visibility_active and visible and super._can_auto_challenge()


# The dojo has an open aisle on both sides of each trainer.
func _apply_vision_area_configuration() -> void:
	super._apply_vision_area_configuration()
	if vision_collision_shape == null or vision_collision_shape.disabled:
		return
	var shape := RectangleShape2D.new()
	shape.size = Vector2((2 * sight_range_tiles + 1) * TILE_SIZE, TILE_SIZE)
	vision_collision_shape.shape = shape
	vision_collision_shape.position = Vector2.ZERO


func _is_body_in_sight_range(body: Node2D) -> bool:
	var offset := _to_tile(_get_body_target_feet_position(body)) - _to_tile(get_feet_position())
	return offset.y == 0 and offset.x != 0 and absi(offset.x) <= sight_range_tiles


func walk_to_player(body: Node2D) -> void:
	facing_direction = Vector2.LEFT if _get_body_target_feet_position(body).x < get_feet_position().x else Vector2.RIGHT
	await super.walk_to_player(body)


# Hold the northbound step even if a sprint or a late progress response
# beats the Area2D signal. Retreat to the entrance remains possible.
func guards_world_position(world_position: Vector2) -> bool:
	if not story_visibility_active or not visible:
		return false
	if trainer_progress_loaded and trainer_progress_state != STATE_FIRST_ENCOUNTER:
		return false
	var row := _to_tile(get_feet_position()).y
	if _to_tile(world_position).y != row - 1:
		return false
	var player := _get_player_for_sorting()
	return player != null and _to_tile(_get_body_feet_position(player)).y == row


func on_route_gate_blocked(player: Node2D) -> void:
	await _try_trigger_vision(player)
