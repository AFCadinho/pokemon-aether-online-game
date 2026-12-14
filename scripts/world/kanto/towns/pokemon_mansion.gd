extends "res://scripts/world/map_metadata.gd"

signal gates_changed(moon_open: bool, animate: bool)

const MansionGate := preload("res://scripts/world/interactables/mansion_gate.gd")
const MansionStatue := preload("res://scripts/world/interactables/mansion_statue.gd")


func _ready() -> void:
	super._ready()
	gates_changed.emit(GameState.mansion_moon_open, false)


func prepare_player_arrival(spawn_name: String) -> void:
	# The map instance changes on every staircase and gallery drop.
	if spawn_name == "FromCinnabarIsland":
		GameState.mansion_moon_open = false
	gates_changed.emit(GameState.mansion_moon_open, false)


func toggle_statue() -> void:
	GameState.mansion_moon_open = not GameState.mansion_moon_open
	gates_changed.emit(GameState.mansion_moon_open, true)


func get_safe_restored_player_position(world_position: Vector2) -> Vector2:
	# A fresh session may have a different gate open at the saved position.
	for device in $Entities/Interactables.get_children():
		if device is MansionGate and device.blocks_world_position(world_position):
			GameState.mansion_moon_open = device.moon_gate
			gates_changed.emit(GameState.mansion_moon_open, false)
			break
		if device is MansionStatue and device.blocks_world_position(world_position):
			return _beside_statue(world_position)
	return world_position


func _beside_statue(world_position: Vector2) -> Vector2:
	# A save from before the statues were installed.
	for direction: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		var neighbor := world_position + direction * 32
		var cell := collision.local_to_map(collision.to_local(neighbor))
		if collision.get_cell_source_id(cell) == -1 and not is_position_blocked_by_character(neighbor):
			return neighbor
	return $Spawns.get_child(0).global_position
