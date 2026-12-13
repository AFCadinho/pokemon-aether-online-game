extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	for id in ["kanto_route_19", "kanto_route_20", "kanto_cinnabar_island"]:
		var scene = load(loader.scene_for_map(id)).instantiate()
		root.add_child(scene)
		maps[id] = scene
	var route = maps.kanto_route_20
	for side in [[maps.kanto_route_19, "Route19", 143, 26, 0, 57, 9], [maps.kanto_cinnabar_island, "CinnabarIsland", 0, 14, 63, 40, 12]]:
		for leg in [[route, side[0], side[1], "Route20", side[2], side[3]], [side[0], route, "Route20", side[1], side[4], side[5]]]:
			var trigger = leg[0].get_node("Exits/To" + leg[2])
			var spawn = leg[1].get_node("Spawns/From" + leg[3])
			_check(trigger.target_scene_path == leg[1].scene_file_path and trigger.target_spawn_name == spawn.name, "destination")
			var entry = catalog.transitions[trigger.transition_id]
			_check(entry.sourceMapId == leg[0].map_id and entry.destinationAreaId == leg[1].map_id, "catalog")
			_check(not leg[1].get_node("Exits/To" + leg[3]).contains_world_position(spawn.position), "return trigger")
			_check(leg[1].is_water_tile_for_actor(spawn.position, null), "Surf arrival")
			for y in range(leg[5], leg[5] + side[6]):
				var tile := Vector2i(leg[4], y)
				var center := Vector2(tile * 32) + Vector2(16, 16)
				_check(trigger.contains_world_position(center), "exit coverage")
				_check(leg[0].is_water_tile_for_actor(center, null), "Surf exit")
				_check(leg[0].get_node("Tiles/Collision").get_cell_source_id(tile) == -1, "open exit")
	for scene in maps.values():
		scene.free()
	print("ROUTE_20_SCENE ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
