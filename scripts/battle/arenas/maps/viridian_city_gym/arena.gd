extends "res://scripts/battle/arenas/shared/octagonal_gym.gd"
## The public gym: sandstone, palms and the green directional tiles of 1F.
var limestone := surface(Color("956f54"), Color("805840"), 1, 1.0)
var marble := matte(Color("aa9d92"))
var sandstone := matte(Color("785039"))
var dark := matte(Color("50343a"))
var brass := matte(Color("b88137"))
var red := matte(Color("8e2832"))
var glow := matte(Color("ffcf76"), 0.6)
var leaf := matte(Color("347451"))
var tip := matte(Color("527b35"))
var rocks := [_rock_mesh(32), _rock_mesh(66), _rock_mesh(57)]

func build() -> Node3D:
	return chamber("ViridianGymArena", "kanto_viridian_city_gym", limestone, dark,
		preload("res://scripts/battle/arenas/maps/viridian_city_gym/spinners.gdshader"))

func _decorate(bay: Node3D, index: int) -> void:
	box(bay, sandstone, Vector3(0, 1.2, 0.28), Vector3(WIDTH, 2.4, 0.6))
	box(bay, brass, Vector3(0, 2.46, 0.39), Vector3(WIDTH, 0.15, 0.65))
	for side: int in [-1, 1]:
		var x := side * 8.8
		var column := group(bay, "Pillar", Vector3(x, 0, 1.33))
		cylinder(column, marble, Vector3(0, 5.4, 0), 0.81, 10.4, 0.69)
		for y in [0.55, 9.84]:
			box(column, marble, Vector3(0, y, 0), Vector3(2.1, 1.1, 2.1))
			cylinder(column, brass, Vector3(0, y + (0.66 if y < 1 else -0.66), 0), 1.04, 0.27)
		lamp(column, Vector3(0, 4.7, 0.9), 0, brass, glow)
	if index % 2 == 0:
		for side: int in [-1, 1]:
			_palm(bay, side * 6.1)
		if index == 0:
			_dais(bay)
		elif index == 4:
			box(bay, dark, Vector3(0, 3.35, 0.7), Vector3(8, 6.7, 0.6))
			for side: int in [-1, 1]:
				box(bay, red, Vector3(side * 1.78, 3.1, 1.04), Vector3(3.43, 6.2, 0.21))
				box(bay, brass, Vector3(side * 0.35, 2.8, 1.24), Vector3(0.13, 1.5, 0.2))
		else:
			statue(bay, Vector3(0, 0, 2.65), marble, sandstone)
			bay.get_node("LeagueGuardian").scale = Vector3.ONE * 1.56
	else:
		var ridge := group(bay, "PuzzleRidge")
		box(ridge, sandstone, Vector3(0, 0.72, 1.83), Vector3(15, 1.44, 3.4))
		for j in 7:
			var size := 1.25 + 0.68 * sin(index + j * 2.43)
			prop(ridge, rocks[j % 3], sandstone, Vector3(j * 2.12 - 6.4, 1.34, 1.8), Vector3(1.34, size, 1.49))
		for side: int in [-1, 1]:
			_banner(bay, Vector3(side * 3.8, 6.4, 0.54), 0.63)

func _dais(bay: Node3D) -> void:
	var dais := group(bay, "EarthDais")
	box(dais, marble, Vector3(0, 0.57, 1.42), Vector3(10, 1.14, 2.84))
	stairs(dais, marble, Vector3(0, 0, 3), 9, 4)
	for side: int in [-1, 1]:
		var x := side * 3.84
		box(dais, marble, Vector3(x, 4.72, 1.16), Vector3(1.54, 7.16, 1.8))
		for y in [1.46, 8.2]:
			box(dais, brass, Vector3(x, y, 1.16), Vector3(2, 0.54, 2.2))
	_banner(dais, Vector3(0, 4.84, 0.86), 1.0)

func _banner(parent: Node3D, pos: Vector3, size: float) -> void:
	var cloth := group(parent, "EarthBanner", pos)
	cloth.scale = Vector3.ONE * size
	box(cloth, brass, Vector3.ZERO, Vector3(5.2, 7.25, 0.36))
	box(cloth, red, Vector3(0, 0, 0.2), Vector3(4.78, 6.88, 0.16))
	for side: int in [-1, 1]:
		for end in [-1, 1]:
			beam(cloth, brass, Vector3(0, end * 2.66, 0.4), Vector3(side * 1.67, 0, 0.4), 0.28)
	box(cloth, marble, Vector3(0, 0, 0.4), Vector3(1.4, 1.4, 0.24)).rotation.z = PI / 4

func _palm(bay: Node3D, x: float) -> void:
	var plant := group(bay, "Palm", Vector3(x, 0, 2.85))
	cylinder(plant, sandstone, Vector3(0, 0.69, 0), 0.71, 1.38, 1.16)
	cylinder(plant, brass, Vector3(0, 1.34, 0), 1.26, 0.19)
	cylinder(plant, dark, Vector3(0, 2.83, 0), 0.29, 3.15, 0.2)
	var frond := SphereMesh.new()
	frond.radial_segments = 8
	frond.rings = 4
	for j in 10:
		var crown := group(plant, "Frond", Vector3(0, 4.42, 0))
		crown.rotation.y = TAU * j / 10.0
		var high := j % 2 == 0
		var blade := prop(crown, frond, tip if high else leaf, Vector3(0, 0.49 if high else -0.24, 0.94), Vector3(0.91, 0.48, 2.74))
		blade.rotation.x = -0.53 if high else 0.34
