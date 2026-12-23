extends SceneTree

const DIRECTORY := "res://scenes/overworld/kanto/towns/saffron_city/"
const CABIN := DIRECTORY + "silph_co_elevator.tscn"
const CITY := DIRECTORY + "saffron_city.tscn"
const MODULES := preload("res://scripts/services/web_asset_module_service.gd")
const VALIDATOR := preload("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd")
var maps := {}
var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var paths := [CITY, CABIN]
	for floor_number in range(1, 12):
		paths.append(DIRECTORY + "silph_co_%df.tscn" % floor_number)
	for path: String in paths:
		var map := (load(path) as PackedScene).instantiate()
		maps[path] = map
		if path == CITY:
			continue
		var slug := path.get_file().get_basename()
		var base := "res://generated/tiled_visuals/%s/%s.visual" % [slug, slug]
		_check(map.get_node("Visual").scene_file_path == base + ".tscn", slug + " Tiled scene")
		var errors := VALIDATOR.new().validate(map.get_node("Visual"), base + ".tileset.tres")
		_check(errors.is_empty(), slug + " atlas " + str(errors))
		_check(MODULES.module_for_scene(path) == MODULES.EXTENDED_MODULE_NAME, slug + " browser pack")
		_check(catalog.areas[map.map_id].locationGroupId == "kanto_silph_co", slug + " world group")
		_check(map.lighting_profile == "indoor" and map.weather_profile == "disabled", slug + " interior")

	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	var body := player.get_node("DetectionShape") as CollisionShape2D
	var pads := 0
	var seen := {}
	for map: Node in maps.values():
		for door: Area2D in map.get_node("Exits").get_children():
			if map == maps[CITY] and door.name != &"ToSilphCo":
				continue
			var id: String = door.transition_id
			_check(not seen.has(id) and catalog.transitions.has(id), id + " registered once")
			seen[id] = true
			var target: Node = maps[door.target_scene_path]
			var spawn := target.get_node("Spawns/" + door.target_spawn_name) as Marker2D
			var entry: Dictionary = catalog.transitions[id]
			_check(entry.sourceMapId == map.map_id and entry.destination.mapId == target.map_id, id + " areas")
			_check(entry.destination.spawnMarker == spawn.name, id + " marker")
			_check(entry.destination.position == {"x": spawn.position.x, "y": spawn.position.y}, id + " coordinates")
			for other in target.get_node("Exits").get_children():
				var trigger := other.get_node_or_null("CollisionShape2D") as CollisionShape2D
				if trigger:
					var arrival := Transform2D(0.0, spawn.position) * body.transform
					_check(not body.shape.collide(arrival, trigger.shape, other.transform * trigger.transform), id + " safe landing")
			if str(door.name).begins_with("RideTo"):
				_check(not door.monitoring and door.get_child_count() == 0, id + " manual travel")
				continue
			_check(door.is_connected("body_entered", Callable(door, "_on_body_entered")), id + " entry")
			if map != maps[CITY] and map != maps[CABIN] and not str(door.name).begins_with("Pad"):
				_check(door.has_node("DoorTransitionHint"), id + " arrow present")
				if not door.has_node("DoorTransitionHint"):
					continue
				var hint := door.get_node("DoorTransitionHint").duplicate() as Node2D
				root.add_child(hint)
				_check(hint.position == Vector2.ZERO, id + " arrow aligned with exit")
				var top := map.get_node("Visual/ObjectsTop") as TileMapLayer
				if top.get_cell_source_id(top.local_to_map(door.position)) != -1:
					_check(not hint.z_as_relative and hint.z_index > top.z_index, id + " arrow above tiles")
				if target != maps[CITY] and target != maps[CABIN]:
					var return_exit := target.get_node("Exits/To" + str(spawn.name).trim_prefix("From")) as Area2D
					var direction := "right" if spawn.position.x > return_exit.position.x else "left"
					_check(door._resolve_arrival_facing_direction(player) == direction, id + " face away from stairs")
					var approach := map.get_node("Spawns/From" + str(door.name).trim_prefix("To")) as Marker2D
					_check(hint.get_flow_vector() == approach.position.direction_to(door.position), id + " arrow toward stairs")
				hint.free()
			if str(door.name).begins_with("Pad"):
				pads += 1
				var layer := map.get_node("Visual/GroundDetail") as TileMapLayer
				var cell := layer.local_to_map(door.position)
				var source := layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource
				_check(source != null and source.texture.resource_path.contains("compact_source_5865_"), id + " painted pad")
				var reverse := target.get_node("Exits/" + str(spawn.name).trim_prefix("From"))
				_check(reverse.target_scene_path == map.scene_file_path and reverse.target_spawn_name == "From" + str(door.name), id + " reciprocal pad")
				_check(spawn.position.distance_to(reverse.position) == 32.0, id + " one step from return pad")
	_check(pads == 32 and seen.size() == 87, "All warp panels, stairs, city doors and lift links")
	player.free()
	await _check_cabin(maps[CABIN])
	for map: Node in maps.values():
		map.free()
	print("SILPH_CO ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _check_cabin(cabin: Node) -> void:
	root.add_child(cabin)
	var panel := cabin.get_node("Entities/Interactables/Panel")
	_check(panel.destination_floors.size() == 11 and panel.destination_exits.size() == 11, "Eleven lift buttons")
	for i in range(11):
		var floor_name := "%dF" % (i + 1)
		cabin.configure_elevator_instance("kanto_silph_co_elevator:7:" + floor_name.to_lower())
		await process_frame
		_check(panel.current_floor == floor_name and panel.destination_floors[i] == floor_name, floor_name + " selected")
		_check(panel.get_node(panel.destination_exits[i]).name == "RideTo" + floor_name, floor_name + " button")
		for candidate: String in panel.destination_floors:
			var door := cabin.get_node("Exits/To" + candidate)
			_check(door.get_node("CollisionShape2D").disabled == (candidate != floor_name), floor_name + " exclusive exit")
			_check(door.get_node("DoorTransitionHint").visible == (candidate == floor_name), floor_name + " exclusive hint")
	cabin.configure_elevator_instance("kanto_rocket_hideout_elevator:7:b1f")
	_check(panel.current_floor.is_empty(), "Reject a different building's private instance")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ", label)
