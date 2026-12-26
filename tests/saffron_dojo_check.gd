extends SceneTree

const TOWN := "res://scenes/overworld/kanto/towns/saffron_city/"
var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var story := root.get_node("StoryService")
	var city := (load(TOWN + "saffron_city.tscn") as PackedScene).instantiate()
	var dojo := (load(TOWN + "saffron_fighting_dojo.tscn") as PackedScene).instantiate()
	var state := root.get_node("GameState")
	var previous = state.current_map
	state.current_map = city
	root.add_child(city)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
	city.get_node("Entities/Players").add_child(player)
	player.refresh_map_layers()
	root.add_child(dojo)
	var runner := Node2D.new()
	dojo.get_node("Entities/Players").add_child(runner)
	runner.add_to_group("player")
	var streets := city.get_node("Entities/Interactables/StreetConflict")
	var revision := int(story.get_revision())
	for phase in range(4):
		revision += 1
		story.apply_story({"revision": revision, "quests": [{
			"questId": "free_fighting_dojo", "status": "completed" if phase == 3 else "active",
			"steps": [
				{"stepId": "defeat_rockets", "status": "active" if phase == 0 else "completed"},
				{"stepId": "speak_to_master", "status": ["inactive", "active", "completed", "completed"][phase]},
			],
		}]})
		var locked := phase < 2
		_check(streets.get_child_count() > 0, "Street encounters present during occupation")
		var duels := 0
		for actor in streets.get_children():
			if actor is AnimatedSprite2D:
				_check(actor.sprite_frames.has_animation(actor.animation), "Street actor has a facing sprite")
				_check(streets.blocks_world_position(actor.global_position + Vector2.DOWN * 16),
					"Street actor reserves its own tile")
			else:
				duels += 1
		_check((duels > 0) == (not locked), "The dojo fights back after the briefing")
		for guard in ["RocketGym", "RocketSilphLeft", "RocketSilphRight"]:
			var npc := city.get_node("Entities/NPCs/" + guard)
			var door := city.get_node("Exits/ToSaffronGym" if guard == "RocketGym" else "Exits/ToSilphCo")
			_check(player.overlaps_exit_at(door, npc.position), guard + " guards the exit")
			var blocked: bool = locked or guard == "RocketGym"
			_check(npc.visible == blocked and player.can_move_to(npc.position) != blocked, guard + " phase " + str(phase))
		_check(player.can_move_to(city.get_node("Exits/ToFightingDojo").position), "Dojo entrance stays open")
		var trainers := {}
		var daily := {}
		for npc in dojo.get_node("Entities/NPCs").get_children():
			if npc.name == "DojoGuide":
				_check(npc.visible != locked, "Guide appears after briefing")
				continue
			if npc.name == "DojoMaster":
				_check(npc.visible == locked and npc.get_node("StoryHook").interaction_id == "kanto_saffron_dojo_briefing", "Master briefing")
				continue
			if npc.has_method("_set_daily_wins"):
				daily[npc.bout] = npc
				_check(npc.visible != locked and npc.blocks_world_position(npc.position) != locked, npc.trainer_id)
				_check(not npc._can_auto_challenge() and not npc.supports_trainer_rematches(), "Voluntary solo bout")
				continue
			trainers[npc.trainer_id] = true
			if phase == 0:
				_check_guard_row(dojo, npc, runner)
			else:
				runner.position = npc.position + Vector2.RIGHT * 32
				_check(not npc.guards_world_position(runner.position + Vector2.UP * 32), "Hidden Rocket leaves aisle open")
			_check(npc.get_node("StoryHook").interaction_id == npc.trainer_id + "_challenge", npc.trainer_id)
			_check(npc.visible == (phase == 0) and not npc.supports_trainer_rematches(), npc.trainer_id + " visibility")
			_check(npc.blocks_world_position(npc.position) == (phase == 0), npc.trainer_id + " collision")
			_check(phase == 0 or not npc._can_auto_challenge(), "Hidden trainers cannot challenge")
		_check(trainers.size() == 5, "Five unique Rocket battles")
		_check(daily.size() == 5, "Four Black Belts followed by the Master")
		if phase == 0:
			await _check_approach(dojo.get_node("Entities/NPCs/RocketGrunt1"), runner, 112)
			await _check_approach(dojo.get_node("Entities/NPCs/RocketGrunt2"), runner, 592)
		if not locked:
			var registration := {"success": true, "progress": {"dojoWins": 0, "dojoStarted": false}}
			await daily[1].refresh_opponents(registration)
			for trainer in daily.values():
				_check(not trainer.rematch_marker.visible and trainer.wins == -1, "Register before fighting")
			registration.progress.dojoStarted = true
			await daily[1].refresh_opponents(registration)
			_check(daily[1].rematch_marker.visible, "Guide activates the first opponent")
			for count in range(6):
				for index in daily:
					var trainer: Node = daily[index]
					trainer.apply_battle_victory_progress("daily", {"dojoWins": count, "dojoStarted": true})
					_check(trainer.rematch_marker.visible == (index == count + 1), "Only the next opponent is marked")
			_check(daily[5].position == dojo.get_node("Entities/NPCs/DojoMaster").position, "Master stays in place")
	var previous_tiles: Array = streets.occupied.keys()
	story.apply_story({"revision": revision + 1, "quests": [
		{"questId": "free_fighting_dojo", "status": "completed", "steps": []},
		{"questId": "silph_finale", "status": "active", "steps": [{"stepId": "farewell", "status": "completed"}]},
	]})
	_check(not city.get_node("Entities/NPCs/RocketGym").visible, "Gym opens after farewell")
	_check(streets.get_child_count() == 0, "Restoring peace removes the street encounters")
	for tile: Vector2i in previous_tiles:
		_check(not streets.blocks_world_position(streets.to_global(Vector2(tile * 32) + Vector2(16, 16))),
			"No stale street actor blocks movement")
	var guide := dojo.get_node("Entities/NPCs/DojoGuide")
	var previous_scene := current_scene
	current_scene = dojo
	for accept in [false, true]:
		_answer_guide.call_deferred(dojo, accept)
		var accepted: bool = await guide._confirm_start()
		_check(accepted == accept, "Guide respects the start or cancel choice")
		await process_frame
	current_scene = previous_scene
	state.current_map = previous
	city.free()
	dojo.free()
	print("SAFFRON_DOJO ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _answer_guide(dojo: Node, accept: bool) -> void:
	var dialog := dojo.get_child(-1).get_child(0) as AetherConfirmationDialog
	var button := dialog.confirm_button if accept else dialog.cancel_button
	button.pressed.emit()


func _check_approach(guard: Node2D, runner: Node2D, wall_x: int) -> void:
	var start := guard.position
	runner.position = Vector2(wall_x, start.y)
	var direction := start.direction_to(runner.position)
	_check(guard.facing_direction == -direction, "Start behind " + str(guard.name))
	await guard.walk_to_player(runner)
	_check(guard.facing_direction == direction, "Rocket turns toward player")
	_check(guard.position == runner.position - direction * 32, "Rocket stops beside player")
	guard.position = start


func _check_guard_row(dojo: Node, npc: Node2D, runner: Node2D) -> void:
	var tiles := dojo.get_node("Tiles/Collision") as TileMapLayer
	var row := tiles.local_to_map(npc.position).y
	npc.trainer_progress_loaded = true
	npc.trainer_progress_state = "first_encounter"
	npc._apply_vision_area_configuration()
	var sensor := npc.get_node("VisionArea/CollisionShape2D") as CollisionShape2D
	for x in range(3, 19):
		runner.position = tiles.map_to_local(Vector2i(x, row))
		if runner.position == npc.position:
			_check(npc.blocks_world_position(runner.global_position), "Rocket occupies its own tile")
			continue
		var north := runner.global_position + Vector2.UP * 32
		var label := "%s, column %d" % [npc.name, x]
		_check(not sensor.disabled and sensor.shape.get_rect().has_point(sensor.to_local(runner.global_position)), label + " sensor")
		_check(npc._is_body_in_sight_range(runner), label + " triggers from either side")
		_check(dojo.get_closed_route_gate_npc(north) == npc, label + " cannot sprint past")
		_check(not npc.guards_world_position(runner.global_position + Vector2.DOWN * 32), label + " retreat")
		npc.trainer_progress_loaded = false
		_check(npc.guards_world_position(north), label + " waiting for progress")
		npc.trainer_progress_loaded = true
		npc.trainer_progress_state = "completed"
		_check(not npc.guards_world_position(north), label + " open after win")
		npc.trainer_progress_state = "first_encounter"


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
