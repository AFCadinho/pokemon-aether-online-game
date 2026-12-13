extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	for id in ["kanto_saffron_city", "kanto_saffron_gym", "kanto_saffron_fighting_dojo"]:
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
			var width = int(trigger.get_node("CollisionShape2D").shape.size.x) + 2
			for offset in range(16, width, 32):
				var tile = trigger.position + Vector2(offset - width * 0.5, 0)
				_check(trigger.contains_world_position(tile) and player.can_move_to(tile), trigger.transition_id + " entry")
		if scene.map_id == "kanto_saffron_city":
			var doors = scene.get_node("MapDoors")
			doors.prepare_player_arrival("FromSaffronGym")
			_check(doors.doors["Door84"].arrival_open, "Gym door opens on return")
		if scene.map_id == "kanto_saffron_gym":
			_check_gym(scene)
		if scene.map_id == "kanto_saffron_fighting_dojo":
			var tiles = scene.get_node("Tiles/Collision")
			_check(22 * 35 - tiles.get_used_cells().size() == 354, "dojo floor and seven trainer positions")
			for y in range(7, 31):
				_check(player.can_move_to(Vector2(336, y * 32 + 16)), "dojo central aisle")
			for y in [12, 18, 24]:
				for x in [3, 4, 5, 6, 15, 16, 17, 18]:
					_check(not player.can_move_to(Vector2(x * 32 + 16, y * 32 + 16)), "dojo fence")
	_check(count == 37, "expected four doors and 33 teleporters")
	for scene in maps.values():
		scene.free()
	print("SAFFRON_INTERIORS ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check_gym(scene: Node) -> void:
	var pads := {}
	for trigger in scene.get_node("Exits").get_children():
		if trigger.name.begins_with("Pad"):
			pads[trigger.position] = scene.get_node("Spawns/" + trigger.target_spawn_name).position
	var entrance = scene.get_node("Spawns/FromSaffronCity").position
	var reachable := _reachable(scene, pads, entrance)
	for pad in pads:
		_check(reachable.has(pad), "reachable pad " + str(pad))
	_check(reachable.has(scene.get_node("Spawns/FromPadLin").position), "leader room")
	_check(_reachable(scene, pads, scene.get_node("Spawns/FromPadLin").position).has(entrance), "return from leader")

func _reachable(scene: Node, pads: Dictionary, start: Vector2) -> Dictionary:
	var player = scene.get_node("Entities/Players/Probe")
	var pending := [start]
	var visited := {}
	while not pending.is_empty():
		var pos: Vector2 = pending.pop_back()
		if not Rect2(0, 0, 41 * 32, 43 * 32).has_point(pos):
			_check(false, "gym boundary")
			continue
		if visited.has(pos) or not player.can_move_to(pos):
			continue
		visited[pos] = true
		if pads.has(pos):
			pending.append(pads[pos])
		else:
			for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				pending.append(pos + direction * 32)
	return visited

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
