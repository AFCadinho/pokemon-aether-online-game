extends SceneTree

const WebMaps := preload("res://scripts/services/web_asset_module_service.gd")
const CATALOG := "res://generated/world_access_catalog.json"
var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var seen := {}
	var harbors := 0
	_check(WebMaps.SEVII_MAP_SCENES.size() == 115, "Missing Sevii scene")
	for id: String in WebMaps.SEVII_MAP_SCENES:
		var path := WebMaps.scene_for_map(id)
		_check(WebMaps.module_for_scene(path) == "sevii-maps", path)
		var packed := load(path) as PackedScene
		if packed == null:
			_check(false, path)
			continue
		var room := packed.instantiate()
		var area: Dictionary = catalog.areas[id]
		_check(room.map_id == id and area.scenePath == path, path)
		var visual := room.get_node("Visual")
		_check(visual.get_meta("pao_generated_visual", false), id + " visual")
		_check(visual.scene_file_path.ends_with("/%s.visual.tscn" % id), id + " source")
		for marker in area.spawnPoints.values():
			var spawn := room.get_node("Spawns/" + marker.spawnMarker) as Marker2D
			_check(spawn.position == Vector2(marker.tile.x, marker.tile.y) * 32 + Vector2(16, 16), id + " spawn")
			for portal in room.get_node("Exits").get_children():
				_check(not portal.contains_world_position(spawn.position), id + " arrival triggers an exit")
		var boats := 0
		var active_boats := 0
		for portal in room.get_node("Exits").get_children():
			var key: String = portal.transition_id
			_check(not seen.has(key), "Duplicate " + key)
			seen[key] = true
			var route: Dictionary = catalog.transitions[key]
			var target: Dictionary = catalog.areas[route.destinationAreaId]
			var returning := key == "sevii_one_island__ferry_to_cinnabar_island"
			_check(route.sourceMapId == id, key)
			if returning:
				_check(route.destinationAreaId == "kanto_cinnabar_island", key)
			else:
				_check(WebMaps.SEVII_MAP_SCENES.has(route.destinationAreaId), key)
			_check(portal.target_scene_path == target.scenePath, key + " scene")
			_check(portal.target_spawn_name == route.destination.spawnMarker, key + " marker")
			var facing_matches := false
			for point in target.spawnPoints.values():
				if point.spawnMarker == portal.target_spawn_name:
					facing_matches = point.facingDirection == portal.transition_facing_direction
			_check(facing_matches, key + " facing")
			_check(portal.contains_world_position(portal.position), key + " opening")
			if key.contains("__ferry_to_"):
				boats += 1
				active_boats += int(portal.can_trigger_automatically())
				_check(portal.target_spawn_name == ("FromSevii" if returning else "FromFerry") and not portal.monitoring, key)
			else:
				_check(portal.body_entered.is_connected(portal._on_body_entered), key + " signal")
		if boats > 0:
			harbors += 1
			_check(boats == (9 if id == "sevii_one_island" else 8) and active_boats == 1, id + " ferry routes")
		room.free()
	_check(harbors == 9 and seen.size() == 305, "Incomplete Sevii route set")
	if failures.is_empty():
		print("PASS Sevii Islands: 115 scenes, 305 exits and nine ferry selectors")
	quit(int(not failures.is_empty()))
