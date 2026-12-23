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
		for guard in ["RocketGym", "RocketSilphLeft", "RocketSilphRight"]:
			var npc := city.get_node("Entities/NPCs/" + guard)
			var door := city.get_node("Exits/ToSaffronGym" if guard == "RocketGym" else "Exits/ToSilphCo")
			_check(player.overlaps_exit_at(door, npc.position), guard + " guards the exit")
			_check(npc.visible == locked and player.can_move_to(npc.position) != locked, guard + " phase " + str(phase))
		_check(player.can_move_to(city.get_node("Exits/ToFightingDojo").position), "Dojo entrance stays open")
		var trainers := {}
		var daily := {}
		for npc in dojo.get_node("Entities/NPCs").get_children():
			if npc.name == "DojoMaster":
				_check(npc.visible == locked and npc.get_node("StoryHook").interaction_id == "kanto_saffron_dojo_briefing", "Master briefing")
				continue
			if npc.has_method("_set_daily_wins"):
				daily[npc.bout] = npc
				_check(npc.visible != locked and npc.blocks_world_position(npc.position) != locked, npc.trainer_id)
				_check(not npc._can_auto_challenge() and not npc.supports_trainer_rematches(), "Voluntary solo bout")
				continue
			trainers[npc.trainer_id] = true
			_check(npc.get_node("StoryHook").interaction_id == npc.trainer_id + "_challenge", npc.trainer_id)
			_check(npc.visible == (phase == 0) and not npc.supports_trainer_rematches(), npc.trainer_id + " visibility")
			_check(npc.blocks_world_position(npc.position) == (phase == 0), npc.trainer_id + " collision")
			_check(phase == 0 or not npc._can_auto_challenge(), "Hidden trainers cannot challenge")
		_check(trainers.size() == 5, "Five unique Rocket battles")
		_check(daily.size() == 5, "Four Black Belts followed by the Master")
		if not locked:
			for count in range(6):
				for index in daily:
					var trainer: Node = daily[index]
					trainer.apply_battle_victory_progress("daily", {"dojoWins": count})
					_check(trainer.rematch_marker.visible == (index == count + 1), "Only the next opponent is marked")
			_check(daily[5].position == dojo.get_node("Entities/NPCs/DojoMaster").position, "Master stays in place")
	state.current_map = previous
	city.free()
	dojo.free()
	print("SAFFRON_DOJO ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
