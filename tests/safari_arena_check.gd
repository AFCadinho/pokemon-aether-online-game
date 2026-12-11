extends SceneTree

const Resolver = preload("res://scripts/battle/battle_environment_resolver.gd")
const Arenas = preload("res://scripts/battle/arenas/arena_catalog.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var manifest := OS.get_environment("POKEAETHER_FOREST_MANIFEST")
	if not manifest.is_empty():
		var error := Arenas.prepare_forest(manifest)
		assert(error.is_empty(), error)
		while not Arenas.forest_ready():
			assert(Arenas.forest_error.is_empty(), Arenas.forest_error)
			await process_frame
	for i in range(1, 5):
		var area := "safari_%d" % i
		var context := {"map_id": "kanto_" + area, "battle_kind": "wild"}
		for encounter in ["grass", "surf", "fish", "fishing", "old_rod", "good_rod", "super_rod"]:
			context.encounter_type = encounter
			var expected := area if encounter == "grass" else area + "_water"
			assert(Arenas.resolve("auto", Resolver.resolve(context), "wild") == expected)
		context.encounter_type = ""
		context.player_on_water = true
		assert(Resolver.resolve(context) == StringName(area + "_water"))
		context.battle_kind = "pvp"
		assert(Resolver.resolve(context) == &"pvp_stadium")
		if not manifest.is_empty():
			for suffix in ["", "_water"]:
				_check_scene(area + suffix)
	print("SAFARI_ARENAS_OK")
	quit()

func _check_scene(id: String) -> void:
	var world := Node3D.new()
	var arena := Arenas.build(id, world)
	world.free()
	assert(arena.get_meta("source_map") == "kanto_" + id.trim_suffix("_water"))
	assert(arena.has_node("OutdoorLighting"))
	assert(arena.has_node("RegionScenery/SafariLake/WaterSurface"))
	var origin := Arenas.battle_origin(id)
	var grid: Rect2i = arena.get_meta("mesh_grid")
	var vertices: PackedVector3Array = arena.get_node("MeshTerrain").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for side in 2:
		var spawn := origin + Arenas.spawn(side)
		for x in [floori(spawn.x), ceili(spawn.x)]:
			for z in [floori(spawn.z), ceili(spawn.z)]:
				var point := vertices[(z - grid.position.y) * grid.size.x + x - grid.position.x]
				assert(is_equal_approx(point.y, arena.get_meta("surface_height")), id)
	print("Built ", id)
	arena.free()
