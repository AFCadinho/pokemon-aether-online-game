extends SceneTree

const ROUTE := "res://scenes/overworld/kanto/routes/kanto_route_22.tscn"
const GATE := "kanto_route_22_league_gate"
const APPROACH := "kanto_pokemon_league_approach"
const CATALOG := "res://generated/world_access_catalog.json"

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var route := (load(ROUTE) as PackedScene).instantiate()
	var gate := (load(loader.scene_for_map(GATE)) as PackedScene).instantiate()
	var approach := (load(loader.scene_for_map(APPROACH)) as PackedScene).instantiate()
	_check(not route.has_node("Entities/Interactables/VictoryRoadPostLock"), "Route 22 gate opened")
	_check(gate.map_id == GATE and approach.map_id == APPROACH, "League map registrations")
	_check_link(route, "ToVictoryRoadPost", gate, "FromSouth", "up", catalog)
	_check_link(gate, "ToNorth", approach, "FromRoute22Gate", "up", catalog)
	_check_link(approach, "ToRoute22Gate", gate, "FromNorth", "down", catalog)
	_check_link(gate, "ToSouth", route, "FromVictoryRoadPost", "down", catalog)
	var validator = load("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
	var tileset := "res://generated/tiled_visuals/pokemon_league_approach/pokemon_league_approach.visual.tileset.tres"
	_check(validator.validate(approach.get_node("Visual"), tileset).is_empty(), "Approach visual atlas")
	for scene in [route, gate, approach]:
		scene.free()
	quit(1 if failed else 0)


func _check_link(source, exit_name: String, destination, marker: String, facing: String, catalog: Dictionary) -> void:
	var portal = source.get_node("Exits/" + exit_name)
	var spawn = destination.get_node("Spawns/" + marker)
	var entry: Dictionary = catalog.transitions[portal.transition_id]
	var label: String = portal.transition_id
	_check(portal.body_entered.is_connected(portal._on_body_entered), label + " signal")
	_check(portal.target_scene_path == destination.scene_file_path and portal.target_spawn_name == marker,
		label + " destination")
	_check(portal.transition_facing_direction == facing, label + " direction")
	_check(entry.sourceMapId == source.map_id and entry.destinationAreaId == destination.map_id,
		label + " catalog")
	_check(entry.destination.spawnMarker == marker and
		Vector2(entry.destination.position.x, entry.destination.position.y) == spawn.position,
		label + " arrival")


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
	else:
		failed = true
		printerr("FAIL ", label)
