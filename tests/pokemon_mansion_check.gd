extends SceneTree

var failed := false

class TestDialogue extends Node:
	signal dialogue_finished
	var is_open := false
	var last_lines: Array[String] = []

	func start_dialogue(lines: Array[String], _speaker: String, _portrait: Texture2D, _show: bool) -> void:
		last_lines = lines
		dialogue_finished.emit.call_deferred()


func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	for id in ["kanto_cinnabar_island", "kanto_pokemon_mansion_1f", "kanto_pokemon_mansion_2f",
			"kanto_pokemon_mansion_3f", "kanto_pokemon_mansion_b1f"]:
		var scene = load(loader.scene_for_map(id)).instantiate()
		if id.begins_with("kanto_pokemon_mansion_"):
			for mon in scene.get_node("Entities/Pokemon").get_children():
				_check(mon.overworld_pokemon_id == id + "_" + mon.species_id, id + " overworld identity")
				mon.overworld_pokemon_id = "" # Avoid network metadata in this scene test.
			for npc in scene.get_node("Entities/NPCs").get_children():
				npc.npc_metadata_loaded = true
		root.add_child(scene)
		maps[scene.scene_file_path] = scene
		var player = load("res://scenes/player.tscn").instantiate()
		player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
		player.name = "Probe"
		scene.get_node("Entities/Players").add_child(player)
		player.refresh_map_layers()
	var count := 0
	for scene in maps.values():
		var player = scene.get_node("Entities/Players/Probe")
		for trigger in scene.get_node("Exits").get_children():
			if not maps.has(trigger.target_scene_path):
				continue
			count += 1
			var dest = maps[trigger.target_scene_path]
			var spawn = dest.get_node("Spawns/" + trigger.target_spawn_name)
			var probe = dest.get_node("Entities/Players/Probe")
			_check(probe.can_move_to(spawn.position), trigger.transition_id + " arrival")
			for other in dest.get_node("Exits").get_children():
				_check(not probe.overlaps_exit_at(other, spawn.position), trigger.transition_id + " retrigger")
			var entry = catalog.transitions[trigger.transition_id]
			_check(entry.sourceMapId == scene.map_id and entry.destinationAreaId == dest.map_id, trigger.transition_id)
			_check(entry.destination.spawnMarker == spawn.name, trigger.transition_id + " marker")
			var width := roundi(trigger.get_node("CollisionShape2D").shape.size.x / 32.0) * 32
			for offset in range(16, width, 32):
				var tile = trigger.position + Vector2(offset - width * 0.5, 0)
				_check(player.overlaps_exit_at(trigger, tile) and player.can_move_to(tile), trigger.transition_id + " entry")
		if scene.map_id == "kanto_cinnabar_island":
			var doors = scene.get_node("MapDoors")
			doors.prepare_player_arrival("FromPokemonMansion")
			var door = doors.doors["Door69"]
			_check(door.arrival_open and not door.pieces.is_empty(), "Mansion door opens on return")
			var entryway := scene.get_node("Exits/ToPokemonMansion") as Node2D
			_check(door.activation_rect.has_point(door.to_local(entryway.global_position)), "Door activation covers its entrance")
			var landing := scene.get_node("Spawns/FromPokemonMansion") as Marker2D
			for y in range(int(entryway.position.y), int(landing.position.y) + 1, 32):
				_check(player.can_move_to(Vector2(entryway.position.x, y)), "clear PokemonMansion approach")
		else:
			_check_floor(scene, player)
	_check(count == 15, "island entrance, two exits, five stair pairs and two drops")
	await _check_visit(maps, loader)
	for scene in maps.values():
		scene.free()
	print("POKEMON_MANSION ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check_floor(scene: Node, player: Node) -> void:
	var encounter := MapEncounterProvider.resolve_wild_encounter(scene, player.position, scene.get_step_encounter_type())
	_check(encounter.available and encounter.area_id == scene.map_id and encounter.encounter_type == "cave"
		and is_equal_approx(encounter.chance, 0.07), scene.map_id + " wild encounters")
	_check(scene.get_node("Entities/Pokemon").get_child_count() == 4, scene.map_id + " ambient population")
	var trainers := {"2f": "Jules", "3f": "Silas", "b1f": "Vera"}
	var floor_id = scene.map_id.trim_prefix("kanto_pokemon_mansion_")
	if trainers.has(floor_id):
		var trainer = scene.get_node("Entities/NPCs/" + trainers[floor_id])
		_check(trainer.trainer_id == scene.map_id + "_" + trainers[floor_id].to_lower()
			and trainer.npc_id == trainer.trainer_id and trainer.sight_range_tiles > 0, scene.map_id + " trainer")
	for npc in scene.get_node("Entities/NPCs").get_children():
		_check(npc.dialogue_id.begins_with(npc.npc_id + "_") and npc.npc_sprite_frames != null, npc.name + " dialogue and sprite")
	var validator = load("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
	var visual_id = scene.map_id.trim_prefix("kanto_")
	var tileset = "res://generated/tiled_visuals/%s/%s.visual.tileset.tres" % [visual_id, visual_id]
	_check(validator.validate(scene.get_node("Visual"), tileset).is_empty(), visual_id + " atlas")
	var collision := scene.collision as TileMapLayer
	var authored := collision.tile_map_data.duplicate()
	var devices := scene.get_node("Entities/Interactables")
	var statues := devices.find_children("*Statue", "", false, false)
	var gates := devices.find_children("*Gate", "", false, false)
	_check(not statues.is_empty() and not gates.is_empty(), visual_id + " has switches and gates")
	for statue in statues:
		player.position = statue.position + Vector2.DOWN * 32
		player.last_direction = Vector2.UP
		_check(statue._is_player_facing_interactable(player), "statue accepts adjacent interaction")
		player.last_direction = Vector2.DOWN
		_check(not statue._is_player_facing_interactable(player), "statue requires facing")
		_check(scene.is_position_blocked_by_character(statue.global_position), "solid statue")
		var restored: Vector2 = scene.get_safe_restored_player_position(statue.global_position)
		_check(not scene.is_position_blocked_by_character(restored), "safe login beside statue")
	for moon in [false, true]:
		for gate in gates:
			for x in gate.span.x:
				for y in gate.span.y:
					var point: Vector2 = gate.global_position + Vector2(x, y) * 32
					_check(scene.is_position_blocked_by_character(point) == (gate.moon_gate != moon),
						"only the inactive group blocks the full span")
		scene.toggle_statue()
	_check(collision.tile_map_data == authored, "switches preserve the authored layer")
	if visual_id == "pokemon_mansion_3f":
		for x in [19, 20, 21, 25, 26]:
			var drop = scene.get_node("Exits/To1FDrop" if x <= 21 else "Exits/To2FDrop")
			_check(drop.contains_world_position(Vector2(x * 32 + 16, 592)), "gallery drop lane")
	if visual_id == "pokemon_mansion_1f":
		for exit_name in ["ToCinnabarIsland", "ToSideExit"]:
			var door = scene.get_node("Exits/" + exit_name)
			for offset in [-32, 0, 32]:
				_check(door.contains_world_position(door.global_position + Vector2(offset, 0)), "island exit lane")

func _check_visit(maps: Dictionary, loader: Script) -> void:
	var host := Node.new()
	root.add_child(host)
	current_scene = host
	var box := Node.new()
	box.name = "DialogueBox"
	host.add_child(box)
	var dialogue := TestDialogue.new()
	dialogue.name = "Box"
	box.add_child(dialogue)
	var hall = maps[loader.scene_for_map("kanto_pokemon_mansion_1f")]
	var state := root.get_node("GameState")
	state.current_map = hall
	hall.prepare_player_arrival("FromCinnabarIsland")
	var basement = maps[loader.scene_for_map("kanto_pokemon_mansion_b1f")]
	var key = basement.get_node("Entities/Interactables/SecretKey")
	_check(key.item_id == "secret-key" and key.required_step_id == "find_secret_key" and key.sync_position_before_claim, "Secret Key checks the story and position")
	var story := root.get_node("StoryService")
	story.reset_story()
	await _check_journals(maps, loader, dialogue)
	_check(not key.visible, "reading the journals does not unlock the Secret Key")
	state.current_map = hall
	story.apply_story({"quests": [{"questId": "secrets_of_the_mansion", "status": "active"}]})
	var statue = hall.get_node("Entities/Interactables/HallStatue")
	await statue.interact_with_player(hall.get_node("Entities/Players/Probe"))
	await create_timer(0.4).timeout
	_check(state.mansion_moon_open and dialogue.last_lines.size() == 1, "statue only switches the gates")
	for device in hall.get_node("Entities/Interactables").find_children("*Gate", "", false, false):
		_check(is_equal_approx(device.extension, 1.0 if device.closed else 0.0), "gate slide finishes")
	var upstairs = maps[loader.scene_for_map("kanto_pokemon_mansion_2f")]
	upstairs.prepare_player_arrival("FromMain")
	var gate = upstairs.get_node("Entities/Interactables/LandingGate")
	_check(not gate.closed, "stairs carry the switch state")
	hall.prepare_player_arrival("FromGallery")
	_check(state.mansion_moon_open, "drop keeps the switch state")
	hall.prepare_player_arrival("FromCinnabarIsland")
	_check(not state.mansion_moon_open, "new visit restores sun gates")
	state.current_map = upstairs
	upstairs.prepare_player_arrival("FromMain")
	_check(gate.closed, "moon gate closes on reset")
	var restored: Vector2 = upstairs.get_safe_restored_player_position(gate.global_position)
	_check(restored == gate.global_position and not gate.closed, "safe login inside a gate")
	await _check_journals(maps, loader, dialogue)
	story.apply_story({"quests": [{"questId": "secrets_of_the_mansion", "status": "completed"}]})
	await _check_journals(maps, loader, dialogue)
	state.current_map = null
	host.queue_free()
	await process_frame


func _check_journals(maps: Dictionary, loader: Script, dialogue: TestDialogue) -> void:
	var state := root.get_node("GameState")
	var locale := root.get_node("LocalizationManager")
	var pages := {"1f": ["Hall"], "2f": ["Landing"], "3f": ["Gallery"], "b1f": ["Lab", "Office", "Tanks"]}
	var original_gate_state = state.mansion_moon_open
	for floor_id in pages:
		var floor_scene = maps[loader.scene_for_map("kanto_pokemon_mansion_" + floor_id)]
		state.current_map = floor_scene
		var probe = floor_scene.get_node("Entities/Players/Probe")
		for room in pages[floor_id]:
			var book = floor_scene.get_node("Entities/Interactables/" + room + "Journal")
			var page = "world.mansion.journal.mansion_" + floor_id + "_" + room.to_lower()
			var expected = [locale.text(page)]
			if room == "Office":
				expected.append(locale.text(page + ".continued"))
			_check(book.visible and book.is_processing() and locale.has_key(page), page + " available")
			probe.position = book.position + Vector2.DOWN * 32 * book.blocked_tile_footprint.y
			probe.last_direction = Vector2.UP
			_check(book._is_player_facing_interactable(probe), page + " readable from the front")
			for attempt in 2:
				dialogue.last_lines.clear()
				await book.interact_with_player(probe)
				_check(dialogue.last_lines == expected, page + " shows the full entry on every read")
				_check(state.mansion_moon_open == original_gate_state, page + " leaves gates alone")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
