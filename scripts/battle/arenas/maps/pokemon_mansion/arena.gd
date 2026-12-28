extends "res://scripts/battle/arenas/shared/indoor_gym.gd"
## The mansion's research wing has spilled into its old reception hall.
var walnut := matte(Color("482833"))
var oak := surface(Color("633d3a"), Color("402535"), 2, 1.7)
var shadow := matte(Color("191521"))
var brass := matte(Color("b68048"))
var plaster := surface(Color("403144"), Color("352637"), 1, 1.1)
var velvet := matte(Color("59152b"))
var amber := matte(Color("ffb553"), 1.35)
var verdigris := matte(Color("32404a"))
var glass := matte(Color("319286"), 0.48)
var books := ShaderMaterial.new()
var moon := matte(Color("536ca0"), 0.38)

func build() -> Node3D:
	books.shader = preload("res://scripts/battle/arenas/maps/pokemon_mansion/books.gdshader")
	var arena := Node3D.new()
	arena.name = "PokemonMansionArena"
	arena.set_meta("source_map", "kanto_pokemon_mansion_1f")
	arena.set_meta("surface_height", 0.0)
	hall(arena, plaster, walnut, oak)
	var floor_art := ShaderMaterial.new()
	floor_art.shader = preload("res://scripts/battle/arenas/maps/pokemon_mansion/parquet.gdshader")
	box(arena, floor_art, Vector3(0, -0.15, 0), Vector3(52, 0.3, 62)).name = "WornRunner"
	_staircase(arena)
	var lab := group(arena, "AbandonedLab")
	for side in [-1, 1]:
		var gallery := group(arena, "Gallery", Vector3(side * 25, 0, 0))
		gallery.rotation.y = -side * PI / 2
		box(gallery, oak, Vector3(0, 2, 0), Vector3(61, 4, 0.5))
		box(gallery, walnut, Vector3(0, 6, 1), Vector3(61, 0.6, 2.8))
		box(gallery, brass, Vector3(0, 6.2, 2.42), Vector3(61, 0.08, 0.08))
		for i in 6:
			var x := i * 10 - 25
			_pier(gallery, x - 5)
			_window(gallery, x, 6.4)
			if i in [1, 4]:
				_tank(gallery, x, i == 1)
			else:
				_bookcase(gallery, x)
		for z in [-1, 1]:
			var wing := group(lab, "Wing", Vector3(side * 15, 0, z * 29.8))
			wing.rotation.y = PI if z == 1 else 0.0
			box(wing, oak, Vector3(0, 2, 0), Vector3(20, 4, 0.5))
			for x in [-5, 5]:
				_pier(wing, x)
				_window(wing, x + 3.2, 4.7)
			_tank(wing, 0, side == z)
			_tank(wing, side * z * 5, false)
			# Sagging power feed, with stretches torn from the panelling.
			for i in 6:
				beam(wing, shadow, Vector3(i - 3, 5.7 + 0.22 * (i - 3) ** 2, 2), Vector3(i - 2, 5.7 + 0.22 * (i - 2) ** 2, 2), 0.14)
	var entry := group(arena, "BoardedDoors", Vector3(0, 0, 29.9))
	entry.rotation.y = PI
	box(entry, walnut, Vector3(0, 4, 0), Vector3(12, 8, 0.8))
	for side in [-1, 1]:
		box(entry, shadow, Vector3(side * 2.3, 3.5, 0.5), Vector3(4.4, 7, 0.35))
		lamp(entry, Vector3(side * 5, 4, 0.78), 0, brass, amber)
		box(entry, oak, Vector3(0, 3.6, 1 + side * 0.15), Vector3(11, 0.64, 0.27)).rotation.z = side * 0.43
	_window(entry, 0, 8)
	return arena

func _staircase(arena: Node3D) -> void:
	var stair := group(arena, "GrandStaircase", Vector3(0, 0, -29))
	for i in 16:
		var y := (16 - i) * 0.33
		box(stair, oak, Vector3(0, y / 2, i * 0.49), Vector3(13, y, 0.5))
		box(stair, velvet, Vector3(0, y - 0.15, i * 0.49 + 0.03), Vector3(8.8, 0.35, 0.5))
		for side in [-1, 1]:
			if side == 1 or i not in [5, 6, 7, 8]:
				box(stair, walnut, Vector3(side * 6, y + 0.7, i * 0.49), Vector3(0.21, 1.5, 0.21))
	box(stair, oak, Vector3(0, 2.63, -0.91), Vector3(13, 5.26, 1.4))
	for side in [-1, 1]:
		beam(stair, brass, Vector3(side * 6, 6.8, 0), Vector3(side * 6, 1.52, 7.84), 0.21)
		var post := group(stair, "Newel", Vector3(side * 6, 0, 7.8))
		box(post, walnut, Vector3(0, 1, 0), Vector3(0.95, 2, 0.95))
		cylinder(post, brass, Vector3(0, 2, 0), 0.7, 0.24)
		prop(post, SphereMesh.new(), amber, Vector3(0, 2.65, 0))
		box(stair, velvet, Vector3(side * 5, 10.1, -0.65), Vector3(2, 9.5, 0.4))
	var rose := group(stair, "RoseWindow", Vector3(0, 9.6, -0.85))
	cylinder(rose, moon, Vector3.ZERO, 3.35, 0.14).rotation.x = PI / 2
	for r in [1.0, 3.25, 3.58]:
		ring(rose, brass, Vector3(0, 0, 0.16), r, 0.13).rotation.x = PI / 2
	for i in 8:
		var petal := group(rose, "Tracery")
		petal.rotation.z = i * PI / 4
		box(petal, walnut, Vector3(0, 2.1, 0.16), Vector3(0.16, 2.3, 0.18))
		ring(petal, walnut, Vector3(0.81, 1.96, 0.18), 0.8, 0.09).rotation.x = PI / 2

func _pier(parent: Node3D, x: float) -> void:
	box(parent, walnut, Vector3(x, 9.5, 0.65), Vector3(1.3, 19, 1.4))
	for y in [0.45, 5.6, 13.5]:
		box(parent, oak, Vector3(x, y, 0.65), Vector3(1.7, 0.62, 1.8))
	lamp(parent, Vector3(x, 3.9, 1.55), 0, brass, amber)

func _window(parent: Node3D, x: float, sill: float) -> void:
	var frame := group(parent, "Transom", Vector3(x, sill, 0))
	box(frame, shadow, Vector3(0, 3.6, 0), Vector3(4.6, 7.2, 0.45))
	box(frame, moon, Vector3(0, 3.6, 0.24), Vector3(3.9, 6.5, 0.1))
	box(frame, walnut, Vector3(0, 3.6, 0.35), Vector3(0.2, 7, 0.13))
	for y in [2.4, 4.8]:
		box(frame, walnut, Vector3(0, y, 0.35), Vector3(4.2, 0.2, 0.13))
	box(frame, oak, Vector3(0, 1.8, 0.53), Vector3(5, 0.54, 0.22)).rotation.z = 0.42 * sin(x + 1.0)

func _tank(parent: Node3D, x: float, active: bool) -> void:
	var tank := group(parent, "SpecimenTank", Vector3(x, 0, 2.7))
	cylinder(tank, verdigris, Vector3(0, 0.6, 0), 1.68, 1.2, 1.42)
	cylinder(tank, glass if active else shadow, Vector3(0, 3.2, 0), 1.26, 4)
	cylinder(tank, verdigris, Vector3(0, 5.55, 0), 1.56, 0.75, 1.27)
	for y in [1.2, 5.15]:
		ring(tank, brass, Vector3(0, y, 0), 1.32, 0.1)
	for side in [-1, 1]:
		cylinder(tank, verdigris, Vector3(side * 1.18, 3.2, 0.55), 0.14, 4.1)
	if active:
		box(tank, matte(Color("9af8e3"), 0.4), Vector3(-0.74, 3.6, 1.02), Vector3(0.13, 2.4, 0.08))
	else:
		beam(tank, verdigris, Vector3(-1, 1.4, 1.3), Vector3(1, 4.5, 1.3), 0.23)

func _bookcase(parent: Node3D, x: float) -> void:
	var shelf := group(parent, "Archive", Vector3(x, 0, 0.5))
	box(shelf, shadow, Vector3(0, 2.6, 0), Vector3(7, 5.2, 0.55))
	for i in 5:
		box(shelf, oak, Vector3(0, 0.22 + i * 1.2, 0.5), Vector3(7, 0.16, 1))
		if i < 4:
			box(shelf, books, Vector3(i - 1.6, 0.77 + i * 1.2, 0.5), Vector3(4.0 - i * 0.24, 0.91, 0.6))
