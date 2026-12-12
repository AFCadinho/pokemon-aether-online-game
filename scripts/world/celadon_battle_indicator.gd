extends "res://scripts/world/aether_clash_battle_indicator.gd"

signal exhibition_spectate_requested(round_id: String)

var round_id := ""


func _ready() -> void:
	super._ready()
	add_to_group("world_battle_spectate_indicators")
	configure_round("")


func configure_round(value: String) -> void:
	round_id = value
	clickable = not value.is_empty()
	visible = clickable
	_apply_clickability()


func request_spectate(_source: String) -> bool:
	if not clickable or not is_visible_in_tree():
		return false
	exhibition_spectate_requested.emit(round_id)
	return true


func try_spectate_at_screen_position(screen_position: Vector2, source: String) -> bool:
	var world_position := get_canvas_transform().affine_inverse() * screen_position
	return contains_world_point(world_position) and request_spectate(source)


func _unhandled_input(event: InputEvent) -> void:
	var screen_position: Vector2
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		screen_position = event.position
	elif event is InputEventScreenTouch and event.pressed:
		screen_position = event.position
	else:
		return
	if try_spectate_at_screen_position(screen_position, "indicator_unhandled"):
		get_viewport().set_input_as_handled()
