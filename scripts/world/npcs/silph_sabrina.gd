extends DialogueNPC

const Encounter := preload("res://scripts/world/story/silph_bond.gd")
var encounter: Control
var battle_data := {}


func _ready() -> void:
	npc_sprite_frames = FollowerSpriteService._build_sprite_frames(
		preload("res://assets/npcs/Ultimate Gen 4 Overworlds Pack/All Official Overworlds/NPC_152_Gym_Leader_Sabrina.png"),
		"Sabrina"
	)
	super._ready()


func _find_story_hook() -> Node:
	for step in ["guard", "strike"]:
		if StoryService.is_requirement_met("silph_bond", step, "active"):
			return get_node(step.capitalize())
	return super._find_story_hook()


func _run_story_or_legacy_interaction(body: Node2D, trigger: String) -> Dictionary:
	if StoryService.is_requirement_met("silph_bond"):
		var response: Dictionary = await DialogueMetadataService.get_dialogue("kanto_silph_co_11f_bond_after")
		if response.get("success", false):
			await show_dialogue(_get_string_array(response.metadata.lines), response.metadata.speakerName)
		return {"success": true, "handled": true}
	var guard := _find_story_hook() == $Guard
	var result := await super._run_story_or_legacy_interaction(body, trigger)
	# The second command is only offered after the server commits Wide Guard.
	if guard and result.get("success", false) and StoryService.is_requirement_met("silph_bond", "strike", "active"):
		result = await super._run_story_or_legacy_interaction(body, trigger)
	_close_encounter()
	return result


func _after_story_interaction(_player: Node2D, _result: Dictionary) -> void:
	if is_instance_valid(encounter) and StoryService.is_requirement_met("silph_bond"):
		await encounter.break_armor()


func prepare_bond_battle(data: Dictionary) -> void:
	battle_data = data


func present_story_dialogue(id: String, lines: Array[String], speaker: String, params: Dictionary) -> bool:
	if id not in ["kanto_silph_co_11f_bond_guard", "kanto_silph_co_11f_bond_strike"]:
		_close_encounter()
		return await show_dialogue(lines, speaker)
	if not params.has_all(["starterSpeciesName", "partnerSpeciesName", "crystalName"]):
		return false
	if not Encounter.MOVES.has(str(params.crystalName).get_slice(" ", 0).to_lower()):
		return false
	if not battle_data.has_all(["moves", "hp", "maxHp", "level", "types", "shiny"]) or battle_data.moves.is_empty():
		return false
	if not is_instance_valid(encounter):
		var world: Node = GameState.get_world()
		if not world or not world.has_method("start_silph_battle"):
			return false
		encounter = Encounter.new()
		if not world.start_silph_battle(encounter):
			if is_instance_valid(encounter) and not encounter.get_parent():
				encounter.free()
			encounter = null
			return false
		encounter.setup(params, battle_data)
		world.reveal_silph_battle()
		if is_instance_valid(world.battle_screen_host):
			await world.battle_screen_host.wait_until_revealed()
	else:
		encounter.set_moves_for_turn(battle_data.moves)
	await encounter.play_turn(id.ends_with("strike"), lines[0])
	return true


func _close_encounter() -> void:
	if is_instance_valid(encounter):
		var world: Node = GameState.get_world()
		if world:
			world.finish_silph_battle()
		encounter = null
