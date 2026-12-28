extends "res://scripts/battle/arenas/shared/indoor_gym.gd"
## The formal garden between Route 22 and the League reception gate.
var limestone := matte(Color("aa9e86"))
var cream := matte(Color("cdbf9f"))
var slate := matte(Color("475363"))
var green := matte(Color("317e69"))
var dark_green := matte(Color("20584c"))
var gold := matte(Color("cf9136"))
var bronze := matte(Color("81502d"))
var glass := matte(Color("294961"))
var glow := matte(Color("ffda82"), 0.95)
var leaf := matte(Color("40834b"))
var pine := matte(Color("235d46"))
var cone := CylinderMesh.new()
var rng := RandomNumberGenerator.new()

func build() -> Node3D:
	var arena := Node3D.new()
	arena.name = "PokemonLeagueApproachArena"
	arena.set_meta("source_map", "kanto_pokemon_league_approach")
	arena.set_meta("surface_height", 0.0)
	rng.seed = 224
	cone.radial_segments = 9
	cone.height = 1.0
	cone.bottom_radius = 1.0
	cone.top_radius = 0.05
	var pavement := ShaderMaterial.new()
	pavement.shader = preload("res://scripts/battle/arenas/maps/pokemon_league_approach/plaza.gdshader")
	box(arena, pavement, Vector3(0, -0.2, 0), Vector3(114, 0.4, 114)).name = "LeaguePlaza"
	_gate(arena)
	var garden := group(arena, "LeagueGardens")
	for i in 4:
		var avenue := group(garden, "Avenue")
		avenue.rotation.y = i * PI / 2.0
		for side in [-1, 1]:
			var bed := group(avenue, "RoseBed", Vector3(side * 14, 0, -21))
			box(bed, limestone, Vector3(0, 0.28, 0), Vector3(10, 0.56, 3.2))
			box(bed, leaf, Vector3(0, 0.72, 0), Vector3(9.8, 0.68, 3))
			_flowers(bed)
			_lamp(avenue, Vector3(side * 8, 0, -21))
			for j in 4:
				_tree(avenue, Vector3(side * (10 + j * 4.3), 0, -26 - rng.randf_range(0, 2)))
			if i % 2 == 0:
				_guardian(avenue, side)
		if i != 0:
			_bench(avenue, -4.4)
			_bench(avenue, 4.4)
			for j in 4:
				_tree(avenue, Vector3(j * 4.5 - 6.75, 0, -27))
	_hills(arena)
	return arena

func _gate(arena: Node3D) -> void:
	var gate := group(arena, "ReceptionGate", Vector3(0, 0, -31))
	gate.scale.y = 0.79
	stairs(gate, limestone, Vector3(0, 0, 3.5), 14, 7)
	box(gate, limestone, Vector3(0, 3.8, 0), Vector3(21, 7.6, 6.5))
	box(gate, slate, Vector3(0, 4.4, 3.3), Vector3(7, 5.5, 0.36))
	for side in [-1, 1]:
		box(gate, glass, Vector3(side * 1.45, 4.25, 3.56), Vector3(2.8, 5, 0.24))
		box(gate, gold, Vector3(side * 0.25, 3.7, 3.71), Vector3(0.13, 1.3, 0.11))
		box(gate, glass, Vector3(side * 7.2, 4.3, 3.28), Vector3(5, 3.2, 0.18))
		for i in range(4, 11, 2):
			box(gate, cream, Vector3(side * i, 4.4, 3.52), Vector3(0.48, 6.4, 0.54))
		lamp(gate, Vector3(side * 4, 4.2, 4), 0, bronze, glow)
	# Deep green tiled eaves with a raised central pediment.
	for i in 6:
		box(gate, dark_green if i == 0 else green, Vector3(0, 7.7 + i * 0.49, 0), Vector3(24 - i, 0.52, 10 - i * 1.4))
	box(gate, gold, Vector3(0, 7.42, 0), Vector3(24.1, 0.18, 10.1))
	var pediment := PrismMesh.new()
	prop(gate, pediment, dark_green, Vector3(0, 8.53, 4.7), Vector3(11, 3.6, 1.8))
	for side in [-1, 1]:
		beam(gate, gold, Vector3(0, 10.48, 5.7), Vector3(side * 5.9, 6.67, 5.7), 0.23)
	var seal := group(gate, "EntranceSeal", Vector3(0, 8.17, 5.82))
	seal.rotation.x = -PI / 2
	emblem(seal, gold, Vector3.ZERO, 1.15)

func _guardian(parent: Node3D, side: int) -> void:
	var figure := group(parent, "GildedGuardian", Vector3(side * 12.6, 0, -21.7))
	figure.rotation.y = -side * 0.57
	box(figure, slate, Vector3(0, 1.1, 0), Vector3(3.2, 2.2, 3.2))
	box(figure, gold, Vector3(0, 2.25, 0), Vector3(3.5, 0.25, 3.5))
	var orb := SphereMesh.new()
	prop(figure, orb, gold, Vector3(0, 3.65, 0), Vector3(2.5, 2.9, 2.5))
	prop(figure, orb, gold, Vector3(0, 5.18, 0.52), Vector3(1.92, 1.92, 1.92))
	var beak := prop(figure, cone, bronze, Vector3(0, 5.1, 1.68), Vector3(0.39, 1.1, 0.4))
	beak.rotation.x = PI * 0.56
	for wing in [-1, 1]:
		prop(figure, orb, bronze, Vector3(wing * 0.48, 5.43, 1.31), Vector3.ONE * 0.27)
		for j in 4:
			var feather := prop(figure, cone, gold, Vector3(wing * (1.11 + 0.38 * j), 4.78 - j * 0.32, -0.34), Vector3(0.8, 4.45 - j * 0.4, 0.53))
			feather.rotation.z = -wing * (0.32 + j * 0.21)

func _tree(parent: Node3D, pos: Vector3) -> void:
	var tree := group(parent, "Cedar", pos)
	var h := rng.randf_range(6.8, 11.5)
	cylinder(tree, bronze, Vector3(0, 1, 0), 0.35, 2)
	for i in 3:
		var w := 2.56 - i * 0.49
		prop(tree, cone, pine if i == 0 else dark_green, Vector3(0, h * (0.35 + i * 0.2), 0), Vector3(w, h * 0.53, w))

func _lamp(parent: Node3D, pos: Vector3) -> void:
	var post := group(parent, "PlazaLamp", pos)
	cylinder(post, slate, Vector3(0, 0.52, 0), 0.48, 1.04, 0.32)
	cylinder(post, slate, Vector3(0, 2.6, 0), 0.19, 4.3, 0.12)
	cylinder(post, gold, Vector3(0, 4.65, 0), 0.29, 0.42, 0.65)
	prop(post, SphereMesh.new(), glow, Vector3(0, 5.47, 0), Vector3.ONE * 1.5)
	cylinder(post, slate, Vector3(0, 6.17, 0), 0.71, 0.62, 0.06)

func _bench(parent: Node3D, x: float) -> void:
	var seat := group(parent, "Bench", Vector3(x, 0, -23.1))
	box(seat, bronze, Vector3(0, 0.94, 0), Vector3(6, 0.25, 1.4))
	for y in [1.5, 2.0]:
		box(seat, bronze, Vector3(0, y, -0.65), Vector3(6, 0.36, 0.2))
	for side in [-1, 1]:
		box(seat, slate, Vector3(side * 2.45, 1, -0.54), Vector3(0.22, 2, 0.24))
		box(seat, slate, Vector3(side * 2.45, 0.45, 0.43), Vector3(0.22, 0.9, 0.24))

func _flowers(bed: Node3D) -> void:
	var buds := MultiMesh.new()
	buds.transform_format = MultiMesh.TRANSFORM_3D
	buds.use_colors = true
	var bloom := SphereMesh.new()
	bloom.radial_segments = 6
	bloom.rings = 3
	buds.mesh = bloom
	buds.instance_count = 96
	var colors := [Color("ffb4c6"), Color("d95388"), Color("fff3db")]
	for i in buds.instance_count:
		var pos := Vector3(rng.randf_range(-4.65, 4.65), rng.randf_range(1.06, 1.49), rng.randf_range(-1.35, 1.35))
		buds.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.32, 0.65)), pos))
		buds.set_instance_color(i, colors[i % 3])
	var node := MultiMeshInstance3D.new()
	node.multimesh = buds
	var flowers := matte(Color.WHITE)
	flowers.vertex_color_use_as_albedo = true
	node.material_override = flowers
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bed.add_child(node)

func _hills(parent: Node3D) -> void:
	var ridge := group(parent, "Foothills")
	var sandstone := matte(Color("785447"))
	var summit := matte(Color("758ba2"))
	var crag := _rock_mesh(44)
	for i in 32:
		var spur := group(ridge, "Outcrop")
		spur.rotation.y = TAU * i / 32
		prop(spur, crag, sandstone, Vector3(0, 0, -40), Vector3(8, rng.randf_range(4, 10), 7))
		prop(spur, cone, summit, Vector3(0, 0, -74), Vector3(20, rng.randf_range(11, 26), 16))
