extends DialogueNPC


func blocks_world_position(point: Vector2) -> bool:
	# The challenge area covers the approach. Hold the full five-tile passage
	# even while the encounter is loading or after an interrupted challenge.
	if not story_visibility_active:
		return false
	var feet := get_feet_position()
	var world: Node = GameState.get_world()
	if world and world.player and world.player.get_feet_position().y > feet.y:
		# Let a player saved south of the old trigger walk back to the entrance.
		return super.blocks_world_position(point)
	return Rect2(feet - Vector2(80, 16), Vector2(160, 32)).has_point(point)
