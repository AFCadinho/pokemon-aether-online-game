extends "res://scripts/world/map_metadata.gd"

@export var door_half_width := 16.0
var current_floor := ""
var _ride: Tween
var _ride_owner := StringName("elevator_ride_%s" % get_instance_id())


func configure_elevator_instance(instance_map_id: String) -> void:
	var area := map_id.get_slice(":", 0)
	var panel := $Entities/Interactables/Panel
	var parts := instance_map_id.split(":")
	current_floor = ""
	if (parts.size() == 3 and parts[0] == area and parts[1].is_valid_int()
			and int(parts[1]) > 0 and parts[2].to_upper() in panel.destination_floors):
		map_id = instance_map_id
		current_floor = parts[2]
	panel.current_floor = current_floor.to_upper()
	for floor: String in panel.destination_floors:
		var shape := get_node("Exits/To" + floor + "/CollisionShape2D") as CollisionShape2D
		shape.set_deferred("disabled", floor != panel.current_floor)
	_refresh_exit_hints()


func _refresh_exit_hints() -> void:
	var panel := $Entities/Interactables/Panel
	for floor: String in panel.destination_floors:
		get_node("Exits/To" + floor + "/DoorTransitionHint").visible = floor == panel.current_floor and not $Doors.visible


func play_departure() -> void:
	GameState.acquire_overworld_input_lock(_ride_owner)
	$Doors.show()
	_refresh_exit_hints()
	_ride = create_tween()
	_ride.tween_property($Doors/Left, "position:x", 0.0, 0.18)
	_ride.parallel().tween_property($Doors/Right, "position:x", 0.0, 0.18)
	for offset in [2.0, -2.0, 2.0, -2.0, 0.0]:
		_ride.tween_property($Visual, "position:y", offset, 0.08)
	await _ride.finished


func finish_ride() -> void:
	if _ride != null and _ride.is_valid():
		_ride.kill()
	$Visual.position = Vector2.ZERO
	$Doors/Left.position.x = -door_half_width
	$Doors/Right.position.x = door_half_width
	$Doors.hide()
	_refresh_exit_hints()
	GameState.release_overworld_input_lock(_ride_owner)


func handoff_departure_input() -> void:
	# MapExit acquires World's teleport lock synchronously on the next call.
	GameState.release_overworld_input_lock(_ride_owner)


func _exit_tree() -> void:
	if _ride != null and _ride.is_valid():
		_ride.kill()
	GameState.release_overworld_input_lock(_ride_owner)
