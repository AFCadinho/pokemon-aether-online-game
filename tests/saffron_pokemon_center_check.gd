extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	for id in ["kanto_saffron_city", "kanto_saffron_city_pokemon_center"]:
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
			_check(player.can_move_to(trigger.position) and player.overlaps_exit_at(trigger, trigger.position), trigger.transition_id + " entry")
			_check(trigger.is_connected("body_entered", Callable(trigger, "_on_body_entered")), "trigger connected")
			_check(trigger.transition_facing_direction == ("up" if trigger.name == "ToPokecenter" else "down"), "arrival direction")
		if scene.map_id == "kanto_saffron_city":
			var doors = scene.get_node("MapDoors")
			doors.prepare_player_arrival("FromPokecenter")
			_check(doors.doors["Door87"].arrival_open, "Center door opens on return")
			var entrance = scene.get_node("Exits/ToPokecenter")
			_check(player.overlaps_exit_at(entrance, Vector2(1616, 944)), "Center doorway triggers entry")
			_check(scene.get_node("Spawns/FromPokecenter").position == Vector2(1616, 976), "return on front step")
		if scene.map_id == "kanto_saffron_city_pokemon_center":
			_check(scene.has_node("Entities/Interactables/PokemonPC"), "Center storage PC")
			var nurse = scene.get_node("Entities/NPCs/NurseJoy")
			var state = root.get_node("GameState")
			var previous = state.current_map
			state.current_map = scene
			var respawn: Dictionary = nurse.call("_build_respawn_point_payload")
			state.current_map = previous
			_check(respawn.get("mapId") == scene.map_id and respawn.get("mapScenePath") == scene.scene_file_path, "Saffron respawn")
			_check(respawn.get("spawnMarker") == "HealNPC" and player.can_move_to(scene.get_node("Spawns/HealNPC").position), "walkable healing marker")
	_check(count == 2, "Center entrance and return")
	for scene in maps.values():
		scene.free()
	print("SAFFRON_POKEMON_CENTER ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
