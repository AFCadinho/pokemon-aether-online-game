extends "res://scripts/battle/arenas/shared/indoor_gym.gd"
## Koga's dojo. The invisible maze is only suggested at the edge of the court.
var timber := matte(Color("382338"))
var lacquer := matte(Color("913550"))
var brass := matte(Color("cb9657"))
var paper := matte(Color("ffb278"), 0.65)
var silk := matte(Color("774675"), 0.15)
var inlay := matte(Color("e5ba95"))
var plum := matte(Color("532b58"))

func build() -> Node3D:
	var arena := Node3D.new()
	arena.name = "FuchsiaGymArena"
	arena.set_meta("source_map", "kanto_fuchsia_gym")
	arena.set_meta("surface_height", 0.0)
	hall(arena, surface(Color("57365e"), Color("402440"), 2, 4), timber, plum)
	var wood := surface(Color("935349"), Color("5b3235"), 2, 2.4)
	box(arena, wood, Vector3(0, -0.3, 0), Vector3(52, 0.5, 62))
	var court := group(arena, "WovenCourt")
	box(court, surface(Color("99668b"), Color("89597f"), 0, 2), Vector3(0, -0.1, 0), Vector3(20, 0.2, 16))
	emblem(court, inlay, Vector3(0, 0.015, 0), 1.8)
	for side in [-1, 1]:
		box(court, plum, Vector3(side * 9.5, 0.005, 0), Vector3(1, 0.01, 16))
		box(court, plum, Vector3(0, 0.005, side * 7.5), Vector3(18, 0.01, 1))
		for inset in [0.2, 0.8]:
			box(court, brass, Vector3(side * (10 - inset), 0.015, 0), Vector3(0.08, 0.01, 16))
			box(court, brass, Vector3(0, 0.016, side * (8 - inset)), Vector3(20, 0.01, 0.08))
		for z in [-24, -12, 0, 12, 24]:
			var wing := group(arena, "ScreenBay", Vector3(side * 24, 0, z))
			wing.rotation.y = -side * PI / 2
			_screen(wing)
			_lantern(wing, Vector3(0, 6, 1.4))
		for z in [-29, 29]:
			var wing := group(arena, "ScreenBay", Vector3(side * 15, 0, z))
			wing.rotation.y = PI if z > 0 else 0
			_screen(wing)
			for x in [-4, 4]:
				_lantern(wing, Vector3(x, 6, 1.4))
		for z in [-22, 22]:
			box(arena, lacquer, Vector3(0, 13, z), Vector3(50, 0.85, 1))
			box(arena, brass, Vector3(0, 12.5, z), Vector3(50, 0.18, 1))
			_lantern(arena, Vector3(side * 7.5, 7.8, z))
		box(arena, timber, Vector3(side * 3, 4, 29), Vector3(5.9, 8, 0.5))
		box(arena, brass, Vector3(side * 0.6, 3.5, 28.6), Vector3(0.2, 1.4, 0.3))
		statue(arena, Vector3(side * 7, 0, 25), brass, timber)
	var dais := group(arena, "KogaDais", Vector3(0, 0, -26))
	box(dais, lacquer, Vector3(0, 0.75, 0), Vector3(17, 1.5, 7))
	box(dais, wood, Vector3(0, 1.5, 0), Vector3(17.3, 0.14, 7.2))
	stairs(dais, wood, Vector3(0, 0, 3.5), 7, 6)
	for side in [-1, 1]:
		_blossoms(arena, Vector3(side * 11, 0, -23), side)
		for x in [4.5, 6, 7.5]:
			cylinder(dais, timber, Vector3(side * x, 2.2, 3.2), 0.11, 1.4)
			cylinder(dais, brass, Vector3(side * x, 2.95, 3.2), 0.18, 0.18)
		box(dais, lacquer, Vector3(side * 6, 2.7, 3.2), Vector3(3.5, 0.17, 0.18))
	for i in 6:
		box(dais, brass, Vector3(0, 1.48 - i * 0.25, 3.82 + i * 0.6), Vector3(7, 0.07, 0.04))
	_moon_gate(arena)
	_maze(arena)
	return arena

func _screen(parent: Node3D) -> void:
	box(parent, silk, Vector3(0, 6, 0), Vector3(11.9, 10, 0.3))
	for i in range(-2, 3):
		box(parent, timber, Vector3(i * 2, 6, 0.2), Vector3(0.14, 10, 0.16))
	for i in 6:
		box(parent, timber, Vector3(0, 1 + i * 2, 0.3), Vector3(12, 0.16, 0.16))
	box(parent, lacquer, Vector3(-6, 7, 0.5), Vector3(0.9, 14, 0.9))
	for y in [1, 11, 12]:
		box(parent, brass, Vector3(-6, y, 0.5), Vector3(1, 0.25, 1))

func _lantern(parent: Node3D, pos: Vector3) -> void:
	var lantern := group(parent, "SilkLantern", pos)
	cylinder(lantern, timber, Vector3(0, (14 - pos.y) / 2, 0), 0.05, 14 - pos.y)
	cylinder(lantern, paper, Vector3.ZERO, 0.72, 2.2)
	for y in [-0.8, 0.8]:
		cylinder(lantern, lacquer, Vector3(0, y, 0), 0.74, 0.07)
	for y in [-1.12, 1.12]:
		cylinder(lantern, timber, Vector3(0, y, 0), 0.78, 0.18)
	cylinder(lantern, brass, Vector3(0, -1.6, 0), 0.15, 0.9, 0.05)

func _moon_gate(parent: Node3D) -> void:
	var gate := group(parent, "MoonGate", Vector3(0, 7.1, -29))
	cylinder(gate, matte(Color("ffb7af"), 0.42), Vector3.ZERO, 5.2, 0.3).rotation.x = PI / 2
	ring(gate, timber, Vector3.ZERO, 5.35, 0.35).rotation.x = PI / 2
	ring(gate, brass, Vector3(0, 0, 0.3), 5.35, 0.07).rotation.x = PI / 2
	# A dark bamboo silhouette across the round paper window.
	for i in 3:
		var base := Vector3(-4 + i * 0.8, -5.3, 0.4)
		var step := Vector3(0.15 + i * 0.26, 1.7, 0)
		for j in 5 - i:
			var joint := base + step * j
			beam(gate, timber, joint, joint + step * 0.96, 0.2)
			if j > 0:
				for k in [-1, 1]:
					var leaf := cylinder(gate, timber, joint + Vector3(k * 0.5, 0.3, 0), 0.15, 1.3, 0)
					leaf.rotation.z = -k * 1.05

func _maze(parent: Node3D) -> void:
	var maze := group(parent, "MirrorMaze")
	var glass := matte(Color("cf98ef"), 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.22
	var edge := matte(Color("e1aaff"), 0.5)
	for side in [-1, 1]:
		for z in [-15, -3, 9]:
			var turn := group(maze, "HiddenTurn", Vector3(side * 21, 0, z))
			box(turn, glass, Vector3(0, 1.5, 0), Vector3(0.08, 3, 8))
			box(turn, edge, Vector3(0, 3, 0), Vector3(0.1, 0.05, 8))
			box(turn, glass, Vector3(-side * 1.5, 1.5, -4), Vector3(3, 3, 0.08))
			box(turn, edge, Vector3(-side * 1.5, 3, -4), Vector3(3, 0.05, 0.1))

func _blossoms(parent: Node3D, pos: Vector3, side: int) -> void:
	var tree := group(parent, "FloweringPlum", pos)
	cylinder(tree, plum, Vector3(0, 0.65, 0), 1.1, 1.4, 1.6)
	ring(tree, brass, Vector3(0, 1.35, 0), 1.6, 0.1)
	var fork := Vector3(side * 0.45, 3.2, 0)
	beam(tree, timber, Vector3.UP, fork, 0.55)
	var petals := [matte(Color("b33261")), matte(Color("eb6990")), matte(Color("ffacc2"))]
	var crown := SphereMesh.new()
	crown.radial_segments = 10
	crown.rings = 5
	for i in 5:
		var tip := Vector3((i - 2) * 1.25, 4.9 + sin(i * 2.2 + side), cos(i * 2.1))
		beam(tree, timber, fork, tip, 0.24)
		for j in 3:
			var offset := Vector3(sin(i + j) * 0.5, 0.35 * j, cos(j) * 0.45)
			prop(tree, crown, petals[j], tip + offset, Vector3(2.8 - j * 0.45, 1.15, 2.1))
