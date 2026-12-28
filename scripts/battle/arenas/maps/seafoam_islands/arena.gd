extends "res://scripts/battle/arenas/shared/indoor_gym.gd"
## A shelf of pack ice surrounded by a tidal channel and basalt grottoes.
const Tide = preload("res://scripts/battle/arenas/maps/seafoam_islands/tide.gdshader")
const Crystal = preload("res://scripts/battle/arenas/maps/seafoam_islands/crystal.gdshader")
var water_battle := false
var rng := RandomNumberGenerator.new()
var ice := ShaderMaterial.new()
var shard := CylinderMesh.new()
var column := CylinderMesh.new()

func build() -> Node3D:
	var arena := Node3D.new()
	arena.name = "SeafoamIslandsArena"
	arena.set_meta("source_map", "kanto_seafoam_islands_1f")
	arena.set_meta("surface_height", 0.0)
	rng.seed = 140
	ice.shader = Crystal
	for mesh in [shard, column]:
		mesh.radial_segments = 6
		mesh.bottom_radius = 1.0
		mesh.top_radius = 0.0 if mesh == shard else 0.86
		mesh.height = 1.0
	var water := ShaderMaterial.new()
	water.shader = Tide
	var level := 0.0 if water_battle else -0.48
	box(arena, water, Vector3(0, level - 0.1, 0), Vector3(76, 0.2, 76)).name = "TidalChannel"
	if not water_battle:
		var frost := ShaderMaterial.new()
		frost.shader = Tide
		frost.set_shader_parameter("frozen", true)
		var shelf := cylinder(arena, frost, Vector3(0, -0.45, 0), 9.2, 0.9, 9.6)
		shelf.name = "IceShelf"
		shelf.scale.z = 0.83
	var cavern := group(arena, "GlacialVault")
	var basalt := ShaderMaterial.new()
	basalt.shader = preload("res://scripts/battle/arenas/maps/seafoam_islands/basalt.gdshader")
	var rocks := [_rock_mesh(13), _rock_mesh(48), _rock_mesh(76)]
	var snow := matte(Color("93bece"), 0.06)
	box(cavern, basalt, Vector3(0, 23, 0), Vector3(76, 1, 76))
	for i in 36:
		var arc := group(cavern, "Ridge")
		arc.rotation.y = TAU * i / 36.0
		var distance := rng.randf_range(26, 29)
		prop(arc, column, basalt, Vector3(0, 10, -33), Vector3(6, 27, 4))
		# Low openings between buttresses, roof teeth and fractured shore ledges.
		var high := i % 9 not in [0, 1, 8]
		var height := rng.randf_range(9, 21) if high else rng.randf_range(1, 2)
		var cliff := prop(arc, column, basalt, Vector3(0, height / 2 - 1, -distance), Vector3(4.4, height, 3.6))
		cliff.rotation.z = rng.randf_range(-0.15, 0.15)
		var roof := rng.randf_range(5, 9) + (0.0 if high else -2.0)
		prop(arc, rocks[i % 3], basalt, Vector3(0, roof + 4.65, -27.6), Vector3(5, 6.0, 5))
		prop(arc, rocks[(i + 1) % 3], basalt, Vector3(2, 0, -24.4), Vector3(1.95, rng.randf_range(0.9, 3.4), 2.2))
		for j in 3:
			var length := rng.randf_range(1.0, 5.3)
			var tip := prop(arc, shard, ice, Vector3(j * 1.55 - 1.6, roof + 0.8 - length * 0.29, -25.6), Vector3(length * 0.18, length, length * 0.18))
			tip.rotation.z = PI + rng.randf_range(-0.12, 0.12)
		var ledge := rng.randf_range(0.1, 1.3)
		prop(arc, column, basalt, Vector3(0, ledge - 1.4, -24), Vector3(3.9, 2.8, 2.6))
		prop(arc, column, snow, Vector3(0, ledge, -24), Vector3(3.55, 0.22, 2.35))
		if i % 5 in [2, 4]:
			_crystals(arc, ledge)
		if i % 3 != 0:
			var size := rng.randf_range(0.65, 2.4)
			var floe := group(arc, "Floe", Vector3(0, level, -rng.randf_range(13, 19)))
			floe.rotation.y = rng.randf_range(0, PI)
			prop(floe, column, ice, Vector3.ZERO, Vector3(size, 0.36, size * 0.6))
			prop(floe, column, snow, Vector3(0, 0.18, 0), Vector3(size * 0.88, 0.1, size * 0.54))
	return arena

func _crystals(parent: Node3D, y: float) -> void:
	var cluster := group(parent, "IceSpire", Vector3(0, y, -22.9))
	for j in 5:
		var pivot := group(cluster, "Prism", Vector3((j - 2) * 0.75, -0.4, rng.randf_range(-0.55, 0.55)))
		pivot.rotation.z = (2 - j) * 0.36
		var h := rng.randf_range(3, 7) / (1.0 + absf(j - 2) * 0.6)
		var r := h * 0.21
		prop(pivot, column, ice, Vector3(0, h * 0.35, 0), Vector3(r, h * 0.7, r))
		prop(pivot, shard, ice, Vector3(0, h * 0.85, 0), Vector3(r * 0.86, h * 0.3, r * 0.86))
