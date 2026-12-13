extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	for floor_id in ["1f", "b1f", "b2f", "b3f", "b4f", "route_20"]:
		var id = "kanto_route_20" if floor_id == "route_20" else "kanto_seafoam_islands_" + floor_id
		var scene = load(loader.scene_for_map(id)).instantiate()
		root.add_child(scene)
		maps[scene.scene_file_path] = scene
		var player = load("res://scenes/player.tscn").instantiate()
		player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
		player.name = "Probe"
		scene.get_node("Entities/Players").add_child(player)
		player.refresh_map_layers()
		if floor_id == "b2f":
			for x in range(27, 45):
				_check(player.can_move_to(Vector2(x * 32 + 16, 688)), "bridge deck")
		if floor_id == "b4f":
			var water = scene.get_node("Tiles/Water").get_used_cells()[0]
			var center = Vector2(water * 32) + Vector2(16, 16)
			_check(not player.can_move_to(center), "lake requires Surf")
			player.surf_activity_active = true
			_check(player.can_move_to(center), "Surf on lake")
			player.surf_activity_active = false
	var count := 0
	for scene in maps.values():
		for trigger in scene.get_node("Exits").get_children():
			if not trigger.transition_id.contains("seafoam"):
				continue
			count += 1
			var dest = maps[trigger.target_scene_path]
			var spawn = dest.get_node("Spawns/" + trigger.target_spawn_name)
			var probe = dest.get_node("Entities/Players/Probe")
			_check(probe.can_move_to(spawn.position), trigger.transition_id + " arrival")
			for other in dest.get_node("Exits").get_children():
				_check(not probe.overlaps_exit_at(other, spawn.position), trigger.transition_id + " return overlap")
			var entry = catalog.transitions[trigger.transition_id]
			_check(entry.sourceMapId == scene.map_id and entry.destinationAreaId == dest.map_id, trigger.transition_id)
			var width = int(trigger.get_node("CollisionShape2D").shape.size.x) + 4
			for offset in range(16, width, 32):
				var tile = trigger.position + Vector2(offset - width * 0.5, 0)
				_check(trigger.contains_world_position(tile) and scene.get_node("Entities/Players/Probe").can_move_to(tile), trigger.transition_id + " entry")
	_check(count == 20, "expected twenty transitions")
	for scene in maps.values():
		scene.free()
	print("SEAFOAM_ISLANDS ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
