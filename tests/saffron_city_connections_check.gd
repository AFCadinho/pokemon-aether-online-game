extends SceneTree

const CITY := "res://scenes/overworld/kanto/towns/saffron_city/saffron_city.tscn"
const GATE5 := "res://scenes/overworld/kanto/transition_buildings/route_5_saffron_gate.tscn"
const GATE6 := "res://scenes/overworld/kanto/transition_buildings/route_6_saffron_gate.tscn"
const GATE8 := "res://scenes/overworld/kanto/transition_buildings/route_8_saffron_gate.tscn"
const ROUTE5 := "res://scenes/overworld/kanto/routes/kanto_route_5.tscn"
const ROUTE6 := "res://scenes/overworld/kanto/routes/kanto_route_6.tscn"
const ROUTE8 := "res://scenes/overworld/kanto/routes/kanto_route_8.tscn"
var failed := false
var maps: Dictionary = {}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	for path in [CITY, GATE5, GATE6, GATE8, ROUTE5, ROUTE6, ROUTE8]:
		var packed := load(path) as PackedScene
		_expect(packed != null, "scene loads: " + path.get_file())
		if packed == null:
			quit(1)
			return
		var map := packed.instantiate()
		maps[path] = map
	var city: Node = maps[CITY]
	var validator = load("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
	var atlas_errors: Array = validator.validate(city.get_node("Visual"), "res://generated/tiled_visuals/saffron_city/saffron_city.visual.tileset.tres")
	_expect(atlas_errors.is_empty(), "Saffron import passes compact atlas validation")
	var visual := city.get_node("Visual")
	_expect(visual.scene_file_path == "res://generated/tiled_visuals/saffron_city/saffron_city.visual.tscn", "city instances the current generated visual")
	var layers := {
		"Ground": 5600,
		"GroundDetail": 3245,
		"Objects": 1689,
		"Doors": 14,
		"ObjectsTop": 2264,
	}
	for layer_name in layers:
		var layer := visual.get_node_or_null(layer_name) as TileMapLayer
		_expect(layer != null and layer.get_used_cells().size() == layers[layer_name], "imported tile count for " + layer_name)
	var ground := visual.get_node_or_null("Ground") as TileMapLayer
	_expect(ground != null and ground.get_used_rect() == Rect2i(0, 0, 80, 70), "Saffron uses the complete 80x70 city")
	var top := visual.get_node_or_null("ObjectsTop") as TileMapLayer
	_expect(top != null and top.z_index >= 2048, "upper scenery renders above players")
	var gates := visual.get_node_or_null("Objects") as TileMapLayer
	if gates != null:
		var north := []
		var south := []
		var west := []
		var east := []
		for x in range(80):
			if gates.get_cell_source_id(Vector2i(x, 0)) != -1:
				north.append(x)
			if gates.get_cell_source_id(Vector2i(x, 69)) != -1:
				south.append(x)
		for y in range(70):
			if gates.get_cell_source_id(Vector2i(0, y)) != -1:
				west.append(y)
			if gates.get_cell_source_id(Vector2i(79, y)) != -1:
				east.append(y)
		_expect(north == range(21, 27) and south == range(45, 51), "north and south gate artwork matches the TMX")
		_expect(west == range(45, 53) and east == range(28, 36), "west and east gate artwork matches the TMX")
	_expect(city.get_node("Spawns/FromRoute5").position == Vector2(784, 176), "Route 5 arrival matches the new city layout")
	_expect(city.get_node("Spawns/FromRoute6").position == Vector2(1520, 2032), "Route 6 arrival matches the new city layout")
	_expect(city.get_node("Spawns/FromRoute8").position == Vector2(2384, 1040), "Route 8 arrival matches the new city layout")
	_expect(maps[ROUTE8].get_node("Spawns/FromSaffronGate").position == Vector2(144, 528), "Route 8 arrival matches its authored Saffron gate")
	for gate_path in [GATE5, GATE6]:
		var gate: Node = maps[gate_path]
		_expect(gate.lighting_profile == "indoor" and gate.weather_profile == "disabled", "gate uses indoor lighting and weather")
		var mask: Node = gate.get_node("FloorVisibilityMask")
		_expect(not mask.follow_player_floor, "gate inherits a fixed indoor visibility mask")
		for spawn in gate.get_node("Spawns").get_children():
			_expect(mask.floor_regions[&"ground_floor"].has_point(spawn.position), "gate arrival is inside its visible floor")
		var collision := gate.get_node("Collision") as TileMapLayer
		var corridor_clear := true
		for y in range(8, 19):
			corridor_clear = corridor_clear and collision.get_cell_source_id(Vector2i(10, y)) == -1
		_expect(not gate.get_node("Entities/NPCs/GateNPC").requires_party_pokemon, "gate attendant does not block traversal")
	var route8_gate: Node = maps[GATE8]
	var route8_guard: Node = route8_gate.get_node("Entities/NPCs/GateNPC")
	_expect(route8_gate.lighting_profile == "indoor" and route8_gate.weather_profile == "disabled", "Route 8 gate uses the horizontal indoor template")
	_expect(not route8_guard.requires_party_pokemon, "Route 8 guard only gates the Saffron transition")
	_expect(
		route8_guard.guard_role == "transition_guard"
		and route8_guard.guarded_transition_id == "kanto_route_8_saffron_gate__to_saffron_city",
		"Route 8 guard holds the player at the Saffron entrance"
	)
	_expect(route8_guard.blocked_dialogue_id == "kanto_route_8_saffron_gate_unsafe" and route8_guard.story_blocked_dialogue_id == "kanto_route_8_saffron_gate_unsafe", "Route 8 guard uses its local Saffron lockdown dialogue")
	var route8_gate_collision := route8_gate.get_node("Tiles/Collision") as TileMapLayer
	var horizontal_corridor_clear := true
	for x in range(3, 17):
		horizontal_corridor_clear = horizontal_corridor_clear and route8_gate_collision.get_cell_source_id(Vector2i(x, 10)) == -1

	var legs := [
		[ROUTE5, "ToSaffronNorth", GATE5, "FromNorth", "down"],
		[GATE5, "ToSouth", CITY, "FromRoute5", "down"],
		[CITY, "ToRoute6Gate", GATE6, "FromNorth", "down"],
		[GATE6, "ToSouth", ROUTE6, "FromSaffronSouth", "down"],
		[ROUTE6, "ToSaffronSouth", GATE6, "FromSouth", "up"],
		[GATE6, "ToNorth", CITY, "FromRoute6", "up"],
		[CITY, "ToRoute5Gate", GATE5, "FromSouth", "up"],
		[GATE5, "ToNorth", ROUTE5, "FromSaffronNorth", "up"],
		[ROUTE8, "ToSaffronGate", GATE8, "FromEast", "left"],
		[GATE8, "ToEast", ROUTE8, "FromSaffronGate", "right"],
		[CITY, "ToRoute8Gate", GATE8, "FromWest", "right"],
		[GATE8, "ToWest", CITY, "FromRoute8", "left"],
	]
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	for leg in legs:
		var source: Node = maps[leg[0]]
		var destination: Node = maps[leg[2]]
		var exit_node: Node = source.get_node("Exits/" + leg[1])
		_expect(exit_node.target_scene_path == leg[2] and exit_node.target_spawn_name == leg[3], "round-trip endpoint: " + exit_node.transition_id)
		_expect(exit_node.transition_facing_direction == leg[4], "arrival direction: " + exit_node.transition_id)
		_expect(exit_node.is_connected("body_entered", Callable(exit_node, "_on_body_entered")), "exit trigger is connected")
		var arrival: Node2D = destination.get_node("Spawns/" + leg[3])
		var safe := true
		for target_exit in destination.get_node("Exits").get_children():
			# Include the body's center offset and radius, not only marker feet.
			for offset in [Vector2.ZERO, Vector2(0, -16), Vector2(0, 8)]:
				safe = safe and not target_exit.contains_world_position(arrival.global_position + offset)
		_expect(safe, "arrival does not retrigger an exit: " + leg[3])
		var entry: Dictionary = catalog.transitions.get(exit_node.transition_id, {})
		_expect(entry.get("destinationAreaId") == destination.map_id and entry.get("sourceMapId") == source.map_id, "catalog matches runtime transition")
	_expect(catalog.areas.has("kanto_saffron_city") and catalog.areas.has("kanto_route_6_saffron_gate") and catalog.areas.has("kanto_route_8_saffron_gate"), "city and all Saffron gates are registered")
	for map in maps.values():
		map.free()
	print("SAFFRON_CITY_CONNECTIONS ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _expect(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		failed = true
		push_error(label)
