extends RefCounted
## Arena presentation contract. No battle rules or species-specific offsets.
const IDS := ["celadon_battle_stadium", "celadon_game_corner", "celadon_gym", "pokemon_tower", "rocket_hideout", "ss_anne", "pallet_town", "pallet_town_water", "viridian_city", "viridian_city_water", "pewter_city", "pewter_city_gym", "cerulean_city_gym", "vermilion_city_gym", "fuchsia_gym", "classic", "forest", "cave", "sea", "stadium", "route_1", "route_1_water", "route_22", "route_22_water", "route_3", "route_2", "route_2_water", "route_4", "route_4_water", "cerulean_city", "cerulean_city_water", "route_24", "route_24_water", "route_25", "route_25_water", "safari_1", "safari_1_water", "safari_2", "safari_2_water", "safari_3", "safari_3_water", "safari_4", "safari_4_water"]
const Framing = preload("res://scripts/battle/arenas/shared/framing.gd")
const Grassland = preload("res://scripts/battle/arenas/shared/mesh_grassland.gd")
const OutdoorLighting = preload("res://scripts/battle/arenas/shared/outdoor_lighting.gd")
const CAMERA_FOV := Framing.CAMERA_FOV
const SELECTION_IDS := ["auto", "classic", "forest", "cave", "sea", "stadium"]

static func validate_selection(id: String) -> String:
	return id if id in SELECTION_IDS else "auto"

static func resolve(selection: String, environment_id: StringName, battle_kind: String = "") -> String:
	if validate_selection(selection) != "auto":
		return validate(selection)
	var local_arena := validate(preload("res://scripts/battle/battle_environment_catalog.gd").get_profile(environment_id).arena_3d_id)
	# Wild encounters keep the map's terrain (including surf/fishing and caves)
	# while using its quieter generic arena. Trainer and gym battles keep the
	# location-specific scene. Dungeon interiors opt in to retaining their scene
	# for wild encounters too. An explicit review selection wins above.
	if battle_kind == "wild" and definition(local_arena).scope == "map" and not definition(local_arena).get("retain_for_wild", false):
		match str(definition(local_arena).terrain):
			"water", "pool": return "sea"
			"cave", "stone": return "cave"
			"deck": return local_arena
			_: return "forest"
	return local_arena
# Compatibility API names retain existing settings, preparation UI and metrics.
# These methods now load only shared art; they never mount a native extension.
const Art = preload("res://scripts/battle/arenas/shared/forest_art_pack.gd")
static var forest_error := ""
static var forest_load_ms := 0

static func forest_progress() -> Array:
	return Art.progress()

static func forest_ready() -> bool:
	var result := Art.ready()
	forest_error = Art.error
	forest_load_ms = Art.load_ms
	return result

static func prepare_forest(manifest_path: String) -> String:
	forest_error = Art.prepare(manifest_path)
	return forest_error

# Stable IDs preserve saved selections. Scope/type make the authoring structure explicit.
const DEFINITIONS := {
	"celadon_battle_stadium": {"scope": "map", "map_id": "kanto_celadon_battle_stadium", "terrain": "stadium", "lighting": "enclosed", "retain_for_wild": true, "builder": "maps/celadon_battle_stadium/arena.gd"},
	"celadon_game_corner": {"scope": "map", "map_id": "kanto_celadon_game_corner", "terrain": "carpet", "lighting": "enclosed", "retain_for_wild": true, "builder": "maps/celadon_game_corner/arena.gd"},
	"vermilion_city_gym": {"scope": "map", "map_id": "kanto_vermilion_city_gym", "terrain": "metal", "lighting": "enclosed", "retain_for_wild": true, "builder": "maps/vermilion_city_gym/arena.gd"},
	"fuchsia_gym": {"scope": "map", "map_id": "kanto_fuchsia_gym", "terrain": "wood", "lighting": "enclosed", "retain_for_wild": true, "builder": "maps/fuchsia_gym/arena.gd"},
	"celadon_gym": {"scope": "map", "map_id": "kanto_celadon_gym", "terrain": "grass", "lighting": "enclosed", "retain_for_wild": true, "builder": "maps/celadon_gym/arena.gd"},
	"pokemon_tower": {"scope": "map", "map_id": "kanto_lavender_town_pokemon_tower", "terrain": "stone", "lighting": "enclosed", "retain_for_wild": true, "builder": "maps/pokemon_tower/arena.gd"},
	"rocket_hideout": {"scope": "map", "map_id": "kanto_rocket_hideout_b1f", "terrain": "metal", "lighting": "enclosed", "retain_for_wild": true, "builder": "maps/rocket_hideout/arena.gd"},
	"ss_anne": {"scope": "map", "map_id": "kanto_ss_anne_3f", "terrain": "deck", "lighting": "outdoor", "builder": "maps/ss_anne/arena.gd"},
	"pallet_town": {"scope": "map", "map_id": "kanto_pallet_town", "terrain": "grass", "lighting": "outdoor", "builder": "maps/pallet_town/arena.gd"},
	"pallet_town_water": {"scope": "map", "map_id": "kanto_pallet_town", "terrain": "water", "lighting": "outdoor", "builder": "maps/pallet_town/arena.gd"},
	"viridian_city": {"scope": "map", "map_id": "kanto_viridian_city", "terrain": "grass", "lighting": "outdoor", "builder": "maps/viridian_city/arena.gd"},
	"viridian_city_water": {"scope": "map", "map_id": "kanto_viridian_city", "terrain": "water", "lighting": "outdoor", "builder": "maps/viridian_city/arena.gd"},
	"pewter_city": {"scope": "map", "map_id": "kanto_pewter_city", "terrain": "grass", "lighting": "outdoor", "builder": "maps/pewter_city/arena.gd"},
	"pewter_city_gym": {"scope": "map", "map_id": "kanto_pewter_city_gym", "terrain": "stone", "lighting": "enclosed", "builder": "maps/pewter_city_gym/arena.gd"},
	"cerulean_city_gym": {"scope": "map", "map_id": "kanto_cerulean_city_gym", "terrain": "pool", "lighting": "enclosed", "builder": "maps/cerulean_city_gym/arena.gd"},
	"cerulean_city": {"scope": "map", "map_id": "kanto_cerulean_city", "terrain": "grass", "lighting": "outdoor", "builder": "maps/cerulean_city/arena.gd"},
	"cerulean_city_water": {"scope": "map", "map_id": "kanto_cerulean_city", "terrain": "water", "lighting": "outdoor", "builder": "maps/cerulean_city/arena.gd"},
	"route_24": {"scope": "map", "map_id": "kanto_route_24", "terrain": "grass", "lighting": "outdoor", "builder": "maps/route_24/arena.gd"},
	"route_24_water": {"scope": "map", "map_id": "kanto_route_24", "terrain": "water", "lighting": "outdoor", "builder": "maps/route_24/arena.gd"},
	"safari_1": {"scope": "map", "map_id": "kanto_safari_1", "terrain": "grass", "lighting": "outdoor", "retain_for_wild": true, "builder": "maps/safari_zone/arena.gd"},
	"safari_1_water": {"scope": "map", "map_id": "kanto_safari_1", "terrain": "water", "lighting": "outdoor", "retain_for_wild": true, "builder": "maps/safari_zone/arena.gd"},
	"safari_2": {"scope": "map", "map_id": "kanto_safari_2", "terrain": "grass", "lighting": "outdoor", "retain_for_wild": true, "builder": "maps/safari_zone/arena.gd"},
	"safari_2_water": {"scope": "map", "map_id": "kanto_safari_2", "terrain": "water", "lighting": "outdoor", "retain_for_wild": true, "builder": "maps/safari_zone/arena.gd"},
	"safari_3": {"scope": "map", "map_id": "kanto_safari_3", "terrain": "grass", "lighting": "outdoor", "retain_for_wild": true, "builder": "maps/safari_zone/arena.gd"},
	"safari_3_water": {"scope": "map", "map_id": "kanto_safari_3", "terrain": "water", "lighting": "outdoor", "retain_for_wild": true, "builder": "maps/safari_zone/arena.gd"},
	"safari_4": {"scope": "map", "map_id": "kanto_safari_4", "terrain": "grass", "lighting": "outdoor", "retain_for_wild": true, "builder": "maps/safari_zone/arena.gd"},
	"safari_4_water": {"scope": "map", "map_id": "kanto_safari_4", "terrain": "water", "lighting": "outdoor", "retain_for_wild": true, "builder": "maps/safari_zone/arena.gd"},
	"route_25": {"scope": "map", "map_id": "kanto_route_25", "terrain": "grass", "lighting": "outdoor", "builder": "maps/route_25/arena.gd"},
	"route_25_water": {"scope": "map", "map_id": "kanto_route_25", "terrain": "water", "lighting": "outdoor", "builder": "maps/route_25/arena.gd"},

	"classic": {"scope": "generic", "terrain": "fallback", "lighting": "fallback", "builder": ""},
	"forest": {"scope": "generic", "terrain": "grass", "lighting": "outdoor", "builder": "generic/grassfield_arena.gd"},
	"cave": {"scope": "generic", "terrain": "cave", "lighting": "enclosed", "builder": "generic/cave_arena.gd"},
	"sea": {"scope": "generic", "terrain": "water", "lighting": "outdoor", "builder": "generic/water_arena.gd"},
	"stadium": {"scope": "generic", "terrain": "stadium", "lighting": "enclosed", "builder": "generic/stadium_arena.gd"},
	"route_1": {"scope": "map", "map_id": "kanto_route_1", "terrain": "grass", "lighting": "outdoor", "builder": "maps/route_1/arena.gd"},
	"route_1_water": {"scope": "map", "map_id": "kanto_route_1", "terrain": "water", "lighting": "outdoor", "builder": "maps/route_1/arena.gd"},
	"route_22": {"scope": "map", "map_id": "kanto_route_22", "terrain": "grass", "lighting": "outdoor", "builder": "maps/route_22/arena.gd"},
	"route_22_water": {"scope": "map", "map_id": "kanto_route_22", "terrain": "water", "lighting": "outdoor", "builder": "maps/route_22/arena.gd"},
	"route_3": {"scope": "map", "map_id": "kanto_route_3", "terrain": "grass", "lighting": "outdoor", "builder": "maps/route_3/arena.gd"},
	"route_2": {"scope": "map", "map_id": "kanto_route_2", "terrain": "grass", "lighting": "outdoor", "builder": "maps/route_2/arena.gd"},
	"route_2_water": {"scope": "map", "map_id": "kanto_route_2", "terrain": "water", "lighting": "outdoor", "builder": "maps/route_2/arena.gd"},
	"route_4": {"scope": "map", "map_id": "kanto_route_4", "terrain": "grass", "lighting": "outdoor", "builder": "maps/route_4/arena.gd"},
	"route_4_water": {"scope": "map", "map_id": "kanto_route_4", "terrain": "water", "lighting": "outdoor", "builder": "maps/route_4/arena.gd"},
}

static func definition(id: String) -> Dictionary:
	return DEFINITIONS.get(validate(id), DEFINITIONS.classic).duplicate(true)

const BUILDERS := {
	"celadon_battle_stadium": preload("res://scripts/battle/arenas/maps/celadon_battle_stadium/arena.gd"),
	"celadon_game_corner": preload("res://scripts/battle/arenas/maps/celadon_game_corner/arena.gd"),
	"vermilion_city_gym": preload("res://scripts/battle/arenas/maps/vermilion_city_gym/arena.gd"),
	"fuchsia_gym": preload("res://scripts/battle/arenas/maps/fuchsia_gym/arena.gd"),
	"celadon_gym": preload("res://scripts/battle/arenas/maps/celadon_gym/arena.gd"),
	"pokemon_tower": preload("res://scripts/battle/arenas/maps/pokemon_tower/arena.gd"),
	"rocket_hideout": preload("res://scripts/battle/arenas/maps/rocket_hideout/arena.gd"),
	"ss_anne": preload("res://scripts/battle/arenas/maps/ss_anne/arena.gd"),
	"pewter_city_gym": preload("res://scripts/battle/arenas/maps/pewter_city_gym/arena.gd"),
	"cerulean_city_gym": preload("res://scripts/battle/arenas/maps/cerulean_city_gym/arena.gd"),
	"cave": preload("res://scripts/battle/arenas/generic/cave_arena.gd"),
	"sea": preload("res://scripts/battle/arenas/generic/water_arena.gd"),
	"stadium": preload("res://scripts/battle/arenas/generic/stadium_arena.gd"),
}

static func validate(id: String) -> String:
	return id if id in IDS else "classic"

static func spawn(index: int) -> Vector3:
	return Framing.spawn(index)

static func battle_origin(id: String) -> Vector3:
	return Framing.battle_origin(id)

static func camera_home(id: String) -> Vector3:
	return Framing.camera_home(id)

static func camera_target(id: String) -> Vector3:
	return Framing.camera_target(id)

static func uses_forest_assets(id: String) -> bool:
	return id in ["pallet_town", "pallet_town_water", "viridian_city", "viridian_city_water", "pewter_city", "forest", "route_1", "route_1_water", "route_22", "route_22_water", "route_3", "route_2", "route_2_water", "route_4", "route_4_water", "cerulean_city", "cerulean_city_water", "route_24", "route_24_water", "route_25", "route_25_water", "safari_1", "safari_1_water", "safari_2", "safari_2_water", "safari_3", "safari_3_water", "safari_4", "safari_4_water"]

static func uses_outdoor_lighting(id: String) -> bool:
	return str(definition(id).get("lighting", "fallback")) == "outdoor"

static func _apply_lighting(id: String, arena: Node3D, lights_only := false) -> Node3D:
	if arena != null and uses_outdoor_lighting(id):
		var lighting := OutdoorLighting.new()
		lighting.name = "OutdoorLighting"
		lighting.lights_only = lights_only
		arena.add_child(lighting)
	return arena

static func _landscape(id: String, builder: RefCounted, camera: Camera3D, budget: String) -> Node3D:
	builder.android_quality = budget
	builder.grass_origin = battle_origin(id)
	return _apply_lighting(id, builder.build(camera))

static func build(id: String, world: Node3D, camera: Camera3D = null, preset := "ultra", response := false) -> Node3D:
	# The owner passes its frozen preset, even if settings change between passes.
	var budget := preset if OS.has_feature("android") else "ultra"
	if response and budget == "low" and id != "classic" and not OS.has_feature("android_3d_full_response_scene"):
		# No shadows on Low. Actor irradiance still needs the same camera, lights
		# and outdoor clock, but no terrain, spectators or their animations.
		var rig := Node3D.new()
		rig.name = "ArenaLighting"
		if uses_forest_assets(id):
			Grassland.add_skylight(rig)
		return _apply_lighting(id, rig, true)
	if uses_forest_assets(id) and not Art.mounted_path.is_empty() and Art.error.is_empty():
		for child in world.get_children():
			if child is WorldEnvironment:
				child.environment.background_color = Color("b4cad6")
		if id in ["pallet_town", "pallet_town_water"]:
			var town = preload("res://scripts/battle/arenas/maps/pallet_town/arena.gd").new()
			town.water_battle = id.ends_with("_water")
			return _landscape(id, town, camera, budget)
		if id in ["viridian_city", "viridian_city_water"]:
			var town = preload("res://scripts/battle/arenas/maps/viridian_city/arena.gd").new()
			town.water_battle = id.ends_with("_water")
			return _landscape(id, town, camera, budget)
		if id == "pewter_city":
			var town = preload("res://scripts/battle/arenas/maps/pewter_city/arena.gd").new()
			town.water_battle = id.ends_with("_water")
			return _landscape(id, town, camera, budget)
		if id in ["route_1", "route_1_water"]:
			var route = preload("res://scripts/battle/arenas/maps/route_1/arena.gd").new()
			route.water_battle = id == "route_1_water"
			return _landscape(id, route, camera, budget)
		if id in ["route_22", "route_22_water"]:
			var route = preload("res://scripts/battle/arenas/maps/route_22/arena.gd").new()
			route.water_battle = id == "route_22_water"
			return _landscape(id, route, camera, budget)
		if id in ["route_2", "route_2_water"]:
			var route = preload("res://scripts/battle/arenas/maps/route_2/arena.gd").new()
			route.water_battle = id == "route_2_water"
			return _landscape(id, route, camera, budget)
		if id in ["route_4", "route_4_water"]:
			var route = preload("res://scripts/battle/arenas/maps/route_4/arena.gd").new()
			route.water_battle = id == "route_4_water"
			return _landscape(id, route, camera, budget)
		if id in ["cerulean_city", "cerulean_city_water"]:
			var region = preload("res://scripts/battle/arenas/maps/cerulean_city/arena.gd").new()
			region.water_battle = id.ends_with("_water")
			return _landscape(id, region, camera, budget)
		if id in ["route_24", "route_24_water"]:
			var region = preload("res://scripts/battle/arenas/maps/route_24/arena.gd").new()
			region.water_battle = id.ends_with("_water")
			return _landscape(id, region, camera, budget)
		if id.begins_with("safari_"):
			var safari = preload("res://scripts/battle/arenas/maps/safari_zone/arena.gd").new(id)
			return _landscape(id, safari, camera, budget)
		if id in ["route_25", "route_25_water"]:
			var region = preload("res://scripts/battle/arenas/maps/route_25/arena.gd").new()
			region.water_battle = id.ends_with("_water")
			return _landscape(id, region, camera, budget)
		if id == "route_3":
			return _landscape(id, preload("res://scripts/battle/arenas/maps/route_3/arena.gd").new(), camera, budget)
		return _landscape(id, preload("res://scripts/battle/arenas/generic/grassfield_arena.gd").new(), camera, budget)
	if not BUILDERS.has(id):
		return null
	var builder = BUILDERS[id].new(world)
	builder.android_quality = budget
	return _apply_lighting(id, builder.build())
