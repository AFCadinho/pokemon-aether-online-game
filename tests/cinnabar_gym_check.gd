extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	for id in ["kanto_cinnabar_island", "kanto_cinnabar_gym"]:
		var scene = load(loader.scene_for_map(id)).instantiate()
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
			doors.prepare_player_arrival("FromGym")
			var door = doors.doors["Door68"]
			_check(door.arrival_open and not door.pieces.is_empty(), "Gym door opens on return")
			var entryway := scene.get_node("Exits/ToGym") as Node2D
			_check(door.activation_rect.has_point(door.to_local(entryway.global_position)), "Door activation covers its entrance")
			var landing := scene.get_node("Spawns/FromGym") as Marker2D
			for y in range(int(entryway.position.y), int(landing.position.y) + 1, 32):
				_check(player.can_move_to(Vector2(entryway.position.x, y)), "clear Gym approach")
		else:
			_check_gym(scene, player)
	_check(count == 2, "reciprocal Gym doors")
	var nova = maps[loader.scene_for_map("kanto_cinnabar_gym")].get_node("Entities/NPCs/Nova")
	for choice in ["yes", "no", ""]:
		_press_answer.call_deferred(nova, choice)
		var selected: String = await nova._ask("Test")
		_check(selected == choice, "Yes, No and closing the question are distinct")
		await process_frame
	for scene in maps.values():
		scene.free()
	print("CINNABAR_GYM ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _press_answer(trainer: Node, choice: String) -> void:
	var dialog = trainer.get_child(-1).get_child(0)
	match choice:
		"yes": dialog.confirm_button.pressed.emit()
		"no": dialog.cancel_button.pressed.emit()
		_: dialog.close_button.pressed.emit()


func _check_gym(scene: Node, player: Node) -> void:
	var validator = load("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
	var tileset := "res://generated/tiled_visuals/cinnabar_gym/cinnabar_gym.visual.tileset.tres"
	_check(validator.validate(scene.get_node("Visual"), tileset).is_empty(), "Gym atlas")
	var detail := scene.get_node("Visual/GroundDetail") as TileMapLayer
	var lava := 0
	for tile in detail.get_used_cells():
		var atlas := detail.tile_set.get_source(detail.get_cell_source_id(tile)) as TileSetAtlasSource
		var coords := detail.get_cell_atlas_coords(tile)
		if atlas.get_tile_animation_frames_count(coords) == 1:
			continue
		lava += 1
		_check(atlas.get_tile_animation_frames_count(coords) == 32, "lava frames")
		_check(is_equal_approx(atlas.get_tile_animation_total_duration(coords), 3.2), "lava cycle")
		_check(not player.can_move_to(Vector2(tile * 32) + Vector2(16, 16)), "blocked lava")
	_check(lava == 87, "animated lava tiles")
	var exit_node = scene.get_node("Exits/ToCinnabarIsland")
	for offset in [-32, 0, 32]:
		_check(exit_node.contains_world_position(exit_node.global_position + Vector2(offset, 0)), "full exit mat")
	# Test live trainer blocking independently of the artist's static tile layout.
	var trainers := scene.get_node("Entities/NPCs")
	var leader = trainers.get_node("GymLeaderBlaine")
	_check(leader.trainer_id == "kanto_cinnabar_gym_blaine" and leader.npc_id == leader.trainer_id, "Blaine encounter")
	_check(leader.badge_id == "volcano" and leader.badge_icon_texture != null, "Volcano Badge")
	_check(leader.required_badge_ids == ["marsh"], "Marsh Badge prerequisite")
	_check(leader.portrait_id == "showdown_blaine_lgpe" and leader.mugshot != null, "Blaine portrait")
	_check(leader.sight_range_tiles == 0 and not leader.supports_trainer_rematches(), "Manual Gym challenge")
	var locale := root.get_node("LocalizationManager")
	for name in ["Nova", "Bas", "Faye", "Hugo", "Jade", "Vera"]:
		var trainer = trainers.get_node(name)
		var lane: Vector2 = trainer.get_feet_position() + Vector2.RIGHT * 32
		_check(trainer.sight_range_tiles == 0, "no automatic battle before answering")
		for lang in ["en", "nl", "pt_BR", "zh_CN"]:
			_check(locale.has_key("gym.riddle." + trainer.trainer_id, lang), "question translated")
		_check(scene.get_closed_route_gate_npc(lane) == trainer, "unanswered riddle blocks passage")
		trainer._apply_trainer_progress({"riddleResult": "wrong"}, "first_encounter")
		_check(trainer.blocks_world_position(lane), "wrong answer requires victory")
		trainer._apply_trainer_progress({"riddleResult": "final" if name == "Vera" else "passed"}, "first_encounter")
		_check(trainer.blocks_world_position(lane) == (name == "Vera"), "only the final trainer insists on battle")
		trainer.apply_battle_victory_progress(trainer.trainer_id, {"firstDefeated": true})
		_check(not trainer.blocks_world_position(lane), "victory opens the passage")
		_check(trainer.blocks_world_position(trainer.get_feet_position()), "trainer stays for voluntary battles")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
