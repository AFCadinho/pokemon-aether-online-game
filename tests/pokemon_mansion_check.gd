extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	for id in ["kanto_cinnabar_island", "kanto_pokemon_mansion_1f", "kanto_pokemon_mansion_2f",
			"kanto_pokemon_mansion_3f", "kanto_pokemon_mansion_b1f"]:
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
		if scene.map_id == "kanto_cinnabar_island":
			var doors = scene.get_node("MapDoors")
			doors.prepare_player_arrival("FromPokemonMansion")
			var door = doors.doors["Door69"]
			_check(door.arrival_open and not door.pieces.is_empty(), "Mansion door opens on return")
			for y in range(44, 47):
				_check(player.can_move_to(Vector2(336, y * 32 + 16)), "clear Mansion approach")
		else:
			_check_floor(scene, player)
	_check(count == 15, "island entrance, two exits, five stair pairs and two drops")
	for scene in maps.values():
		scene.free()
	print("POKEMON_MANSION ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check_floor(scene: Node, player: Node) -> void:
	var validator = load("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
	var visual_id = scene.map_id.trim_prefix("kanto_")
	var tileset = "res://generated/tiled_visuals/%s/%s.visual.tileset.tres" % [visual_id, visual_id]
	_check(validator.validate(scene.get_node("Visual"), tileset).is_empty(), visual_id + " atlas")
	var pending := []
	for spawn in scene.get_node("Spawns").get_children():
		pending.append(spawn.position)
	var visited := {}
	var bounds: Rect2 = scene.get_node("FloorVisibilityMask").floor_regions[&"ground_floor"]
	while not pending.is_empty():
		var pos: Vector2 = pending.pop_back()
		if visited.has(pos) or not player.can_move_to(pos):
			continue
		if not bounds.has_point(pos):
			_check(false, "open floor edge")
			return
		visited[pos] = true
		var exit_tile := false
		for trigger in scene.get_node("Exits").get_children():
			if trigger.contains_world_position(pos):
				exit_tile = true
		if not exit_tile:
			for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				pending.append(pos + direction * 32)
	var collision := scene.get_node("Tiles/Collision") as TileMapLayer
	_check(visited.size() + collision.get_used_cells().size() == int(bounds.get_area() / 1024),
		visual_id + " has no stranded floor tiles")
	if visual_id == "pokemon_mansion_3f":
		for x in [19, 20, 21, 25, 26]:
			var drop = scene.get_node("Exits/To1FDrop" if x <= 21 else "Exits/To2FDrop")
			_check(drop.contains_world_position(Vector2(x * 32 + 16, 592)), "gallery drop lane")
	if visual_id == "pokemon_mansion_1f":
		for x in [9, 10, 11, 34, 35, 36]:
			var door = scene.get_node("Exits/ToCinnabarIsland" if x <= 11 else "Exits/ToSideExit")
			_check(door.contains_world_position(Vector2(x * 32 + 16, 1104)), "island exit lane")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
