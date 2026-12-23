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
			for y in range(25, 28):
				_check(player.can_move_to(Vector2(1488, y * 32 + 16)), "clear Gym approach")
		else:
			_check_gym(scene, player)
	_check(count == 2, "reciprocal Gym doors")
	for scene in maps.values():
		scene.free()
	print("CINNABAR_GYM ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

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
	var entrance := Vector2i(33, 29)
	var exit_node = scene.get_node("Exits/ToCinnabarIsland")
	for x in range(32, 35):
		_check(exit_node.contains_world_position(Vector2(x * 32 + 16, 976)), "full exit mat")
	# The artist's route reserves these positions for future trainers.
	var reserved := [Vector2i(36, 18), Vector2i(31, 8), Vector2i(24, 8), Vector2i(19, 18),
			Vector2i(22, 27), Vector2i(7, 27), Vector2i(11, 18), Vector2i(8, 7)]
	var queue := [entrance]
	var distance := {entrance: 0}
	for tile: Vector2i in queue:
		for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var neighbor: Vector2i = tile + direction
			if distance.has(neighbor) or neighbor in reserved:
				continue
			if not player.can_move_to(Vector2(neighbor * 32) + Vector2(16, 16)):
				continue
			if not Rect2i(0, 0, 42, 35).has_point(neighbor):
				_check(false, "open Gym boundary")
				return
			queue.append(neighbor)
			distance[neighbor] = distance[tile] + 1
	_check(distance.get(Vector2i(8, 8)) == 94, "route through six openings to podium")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
