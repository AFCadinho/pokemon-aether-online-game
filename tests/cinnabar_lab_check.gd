extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	var lab: Node
	for id in ["kanto_cinnabar_island", "kanto_cinnabar_lab"]:
		var scene = load(loader.scene_for_map(id)).instantiate()
		if id == "kanto_cinnabar_lab":
			lab = scene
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
			var point: Dictionary = entry.destination.position
			_check(spawn.position == Vector2(point.x, point.y), trigger.transition_id + " server landing")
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
	_check(count == 2, "Only the island door uses server transitions")
	for scene in maps.values():
		if scene != lab:
			scene.free()
	await _check_lab(lab)
	lab.free()
	print("CINNABAR_LAB ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _check_lab(lab: Node) -> void:
	var validator = load("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
	var tileset := "res://generated/tiled_visuals/cinnabar_lab/cinnabar_lab.visual.tileset.tres"
	_check(validator.validate(lab.get_node("Visual"), tileset).is_empty(), "Combined atlas")
	var player = lab.get_node("Entities/Players/Probe")
	player.name = "Player"
	player.add_to_group("player")
	root.get_node("GameState").current_map = lab
	player.position = lab.get_node("Spawns/FromCinnabarIsland").position
	var mask = lab.get_node("FloorVisibilityMask")
	_check(mask.floor_regions.size() == 4 and mask.follow_player_floor and mask.constrain_camera_to_active_floor, "Four camera regions")
	var doors := lab.get_node("FloorTransitions")
	_check(doors.get_child_count() == 6, "Three pairs of internal doors")
	await process_frame
	for room in ["Lounge", "ResearchRoom", "ExperimentRoom"]:
		var key := StringName(room.to_snake_case())
		var inside = lab.get_node("Spawns/" + room + "Entrance")
		var outside = lab.get_node("Spawns/From" + room)
		var enter = doors.get_node("To" + room)
		var leave = doors.get_node("ReturnFrom" + room)
		for lane in [0, -1, 1]:
			await _walk_through(player, enter, inside, 0)
			_check_view(lab, player, mask, key)
			await _walk_through(player, leave, outside, lane)
			_check_view(lab, player, mask, &"entrance")
		# A login can place the player in any room without firing a door.
		player.position = inside.position
		await process_frame
		await process_frame
		_check_view(lab, player, mask, key)
		player.position = outside.position
		await process_frame
		await process_frame
	root.get_node("GameState").current_map = null


func _walk_through(player: Node2D, door: Area2D, landing: Marker2D, lane: int) -> void:
	var point := door.position + Vector2(lane * 32, 0)
	_check(player.overlaps_exit_at(door, point), str(door.name) + " trigger width")
	player.position = point
	for frame in range(5):
		await physics_frame
	_check(player.position == landing.position and player.target_position == landing.position, str(door.name) + " arrival")
	_check(not player.is_moving and not door.is_transitioning, str(door.name) + " movement released")


func _check_view(lab: Node, player: Node, mask: Node, key: StringName) -> void:
	_check(mask.active_floor == key, "Room selected " + str(key))
	var label := "Cinnabar Pokémon Lab - " + str(key).capitalize()
	_check(lab.get_map_display_name() == label, label)
	var camera := player.get_node("Camera2D") as Camera2D
	var center := Vector2(camera.limit_left + camera.limit_right, camera.limit_top + camera.limit_bottom) / 2.0
	_check(center.is_equal_approx(mask.floor_regions[key].get_center()), label + " camera")
	for room in mask.floor_regions:
		var hidden := false
		for side in ["Top", "Bottom", "Left", "Right"]:
			hidden = hidden or Geometry2D.is_point_in_polygon(mask.floor_regions[room].get_center(), mask.get_node(side).polygon)
		_check(hidden == (room != key), label + " visibility of " + str(room))


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
