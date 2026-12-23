extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	for id in ["kanto_cinnabar_island", "kanto_cinnabar_lab_entrance", "kanto_cinnabar_lab_lounge",
			"kanto_cinnabar_lab_research_room", "kanto_cinnabar_lab_experiment_room"]:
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
			doors.prepare_player_arrival("FromPokemonLab")
			_check(doors.doors["Door71"].arrival_open and not doors.doors["Door71"].pieces.is_empty(), "Lab door opens on return")
			for y in range(58, 61):
				_check(player.can_move_to(Vector2(464, y * 32 + 16)), "clear Lab approach")
		else:
			_check_room(scene, player)
	_check(count == 8, "four reciprocal door pairs")
	for scene in maps.values():
		scene.free()
	print("CINNABAR_LAB ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check_room(scene: Node, player: Node) -> void:
	var validator = load("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
	var visual_id = scene.map_id.trim_prefix("kanto_")
	var tileset = "res://generated/tiled_visuals/%s/%s.visual.tileset.tres" % [visual_id, visual_id]
	_check(validator.validate(scene.get_node("Visual"), tileset).is_empty(), visual_id + " atlas")
	var start = scene.get_node("Spawns").get_child(0).position
	var pending := [start]
	var visited := {}
	var bounds: Rect2 = scene.get_node("FloorVisibilityMask").floor_regions[&"ground_floor"]
	while not pending.is_empty():
		var pos: Vector2 = pending.pop_back()
		if visited.has(pos) or not player.can_move_to(pos):
			continue
		if not bounds.has_point(pos):
			_check(false, "open room edge")
			continue
		visited[pos] = true
		var exit_tile := false
		for trigger in scene.get_node("Exits").get_children():
			if trigger.contains_world_position(pos):
				exit_tile = true
		if not exit_tile:
			for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				pending.append(pos + direction * 32)
	for spawn in scene.get_node("Spawns").get_children():
		_check(visited.has(spawn.position), "connected arrival " + spawn.name)
	for trigger in scene.get_node("Exits").get_children():
		var lanes := 3 if trigger.transition_facing_direction == "down" else 1
		for i in range(lanes):
			var point = trigger.position + Vector2((i - 1) * 32 if lanes == 3 else 0, 0)
			_check(visited.has(point) and trigger.contains_world_position(point), "connected mat " + trigger.name)
	if scene.map_id == "kanto_cinnabar_lab_experiment_room":
		for x in [3, 4]:
			for y in range(9, 15):
				_check(visited.has(Vector2(x * 32 + 16, y * 32 + 16)), "stairs to tanks")
		for x in range(5, 22):
			_check(not player.can_move_to(Vector2(x * 32 + 16, 336)), "glass barrier")
		for x in [8, 16]:
			_check(visited.has(Vector2(x * 32 + 16, 272)), "tank access")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
