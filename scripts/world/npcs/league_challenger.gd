extends DialogueNPC


func is_gate_open() -> bool:
	return not story_visibility_active


func blocks_world_position(point: Vector2) -> bool:
	if is_gate_open():
		return false
	var feet := get_feet_position()
	# Both paths are six tiles wide. The challenger stands just left of center.
	var lane := Rect2(feet - Vector2(80, 16), Vector2(192, 32))
	if not lane.has_point(point):
		return false
	var world: Node = GameState.get_world()
	if world and world.player and world.player.get_feet_position().y < feet.y:
		# Older saves can be north of the challenger. Keep the way back open.
		return super.blocks_world_position(point)
	return true


func on_route_gate_blocked(_player: Node2D) -> void:
	if is_gate_open() or is_interacting or GameState.is_overworld_input_locked():
		return
	# Keep the battle a deliberate interaction, including after a loss.
	GameState.lock_overworld_input()
	var lines: Array[String] = await DialogueMetadataService.get_lines(npc_id + "_blocked")
	if not lines.is_empty() and not is_gate_open():
		await show_dialogue(lines, display_name)
	GameState.unlock_overworld_input()
