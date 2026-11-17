extends "res://scripts/world/map_metadata.gd"


func get_safe_restored_player_position(world_position: Vector2) -> Vector2:
	# Older clients snapped positions to the empty Collision layer's origin.
	if world_position == $Tiles/Collision.global_position:
		return $Spawns/DefaultSpawn.global_position
	return world_position
