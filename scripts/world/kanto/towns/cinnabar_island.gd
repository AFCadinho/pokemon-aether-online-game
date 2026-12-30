extends "res://scripts/world/kanto/coastal_water_map.gd"


func get_safe_restored_player_position(world_position: Vector2) -> Vector2:
	# The previous island was taller and its streets no longer line up.
	var ground_cell := ground_layer.local_to_map(ground_layer.to_local(world_position))
	var cell := collision.local_to_map(collision.to_local(world_position))
	if ground_layer.get_cell_source_id(ground_cell) == -1 \
			or collision.get_cell_source_id(cell) != -1 \
			or is_position_blocked_by_character(world_position):
		return $Spawns/FromPokecenter.global_position
	return world_position
