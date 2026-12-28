extends "res://scripts/battle/arenas/shared/octagonal_gym.gd"
## Giovanni's hidden battle floor, behind the public gym's sliding passage.
var steel := matte(Color("515e70"))
var graphite := matte(Color("222836"))
var black := matte(Color("101422"))
var scarlet := matte(Color("e83039"), 0.53)
var white := matte(Color("b8e3fc"), 0.8)
var solutions: Array[ShaderMaterial] = []

func build() -> Node3D:
	for tint in [Color("22bfd9"), Color("f25089"), Color("e6ad3d"), Color("50cc9e")]:
		var fluid := ShaderMaterial.new()
		fluid.shader = preload("res://scripts/battle/arenas/maps/viridian_city_gym_b1f/capsule.gdshader")
		fluid.set_shader_parameter("tint", tint)
		solutions.append(fluid)
	var wall := surface(Color("354252"), Color("212937"), 0, 2.4)
	return chamber("ViridianBasementArena", "kanto_viridian_city_gym_b1f", wall, graphite,
		preload("res://scripts/battle/arenas/maps/viridian_city_gym_b1f/reactor.gdshader"))

func _decorate(bay: Node3D, index: int) -> void:
	for y in [0.83, 8.19]:
		box(bay, black, Vector3(0, y, 0.38), Vector3(WIDTH, 0.67, 0.79))
		box(bay, scarlet, Vector3(0, y, 0.81), Vector3(WIDTH, 0.12, 0.12))
	for side: int in [-1, 1]:
		var x := side * 9.82
		box(bay, graphite, Vector3(x, 5.25, 0.6), Vector3(1.48, 10.5, 1.8))
		box(bay, steel, Vector3(x, 4.12, 1.61), Vector3(0.75, 7.7, 0.36))
		box(bay, white, Vector3(x, 4.4, 1.82), Vector3(0.19, 3.8, 0.08))
		box(bay, steel, Vector3(side * 4.68, 9.43, 0.45), Vector3(8.7, 0.66, 0.92))
	var lab := group(bay, "Containment")
	for side: int in [-1, 1]:
		_capsule(lab, side * 6.84, solutions[(index + (1 if side > 0 else 0)) % 4])
	if index in [0, 4]:
		_insignia(bay)
	elif index % 2:
		_console(bay)
	else:
		_shutter(bay)

func _capsule(parent: Node3D, x: float, fluid: Material) -> void:
	var tube := group(parent, "Tank", Vector3(x, 0, 2.64))
	cylinder(tube, graphite, Vector3(0, 0.67, 0), 2.02, 1.34, 1.62)
	cylinder(tube, fluid, Vector3(0, 4.1, 0), 1.46, 5.54)
	cylinder(tube, graphite, Vector3(0, 7.27, 0), 1.78, 0.92, 1.56)
	cylinder(tube, steel, Vector3(0, 9, 0), 0.81, 2.63)
	for y in [1.32, 6.86]:
		cylinder(tube, steel, Vector3(0, y, 0), 1.89, 0.37)
		ring(tube, black, Vector3(0, y, 0), 1.88, 0.07)
	for side in [-1, 1]:
		cylinder(tube, steel, Vector3(side * 1.43, 4.1, 0.51), 0.16, 5.4)
	box(tube, black, Vector3(0, 0.72, 1.85), Vector3(1.2, 0.49, 0.28))
	box(tube, scarlet, Vector3(0, 0.72, 2), Vector3(0.79, 0.12, 0.08))

func _insignia(bay: Node3D) -> void:
	var panel := group(bay, "RocketInsignia", Vector3(0, 4.06, 1))
	box(panel, steel, Vector3.ZERO, Vector3(9.74, 8.12, 0.86))
	box(panel, black, Vector3(0, 0, 0.5), Vector3(9.32, 7.73, 0.22))
	for side in [-1, 1]:
		box(panel, scarlet, Vector3(side * 4.17, 0, 0.64), Vector3(0.11, 7.7, 0.11))
	box(panel, scarlet, Vector3(-1.68, 0, 0.78), Vector3(1.19, 5.94, 0.2))
	for y in [0.09, 2.41]:
		box(panel, scarlet, Vector3(-0.05, y, 0.77), Vector3(3.42, 1.12, 0.2))
	box(panel, scarlet, Vector3(1.7, 1.24, 0.78), Vector3(1.14, 2.41, 0.2))
	beam(panel, scarlet, Vector3(-0.31, 0.08, 0.68), Vector3(2.03, -2.63, 0.68), 1.12)
	box(panel, graphite, Vector3(0, -3.76, 1.15), Vector3(9.14, 0.64, 2.19))

func _console(bay: Node3D) -> void:
	var desk := group(bay, "ControlDesk", Vector3(0, 0, 1.8))
	box(desk, graphite, Vector3(0, 1.31, 0), Vector3(8.85, 2.62, 2.5))
	box(desk, steel, Vector3(0, 2.64, 0), Vector3(8.94, 0.26, 2.6))
	for i in 3:
		var x := (i - 1) * 2.85
		box(desk, black, Vector3(x, 3.91, -0.5), Vector3(2.72, 2.48, 0.42))
		for j in 4:
			var width := 1.1 + 0.85 * cos(i + j * 2.7)
			box(desk, scarlet if j == 0 else white, Vector3(x - 1 + width / 2, 4.52 - j * 0.37, -0.24), Vector3(width, 0.11, 0.1))
		for y in [0.83, 1.18, 1.53]:
			box(desk, black, Vector3(x, y, 1.28), Vector3(2.04, 0.15, 0.12))

func _shutter(bay: Node3D) -> void:
	var door := group(bay, "BlastDoor", Vector3(0, 0, 0.89))
	box(door, black, Vector3(0, 3.82, 0), Vector3(9.44, 7.64, 0.87))
	for i in 10:
		box(door, steel, Vector3(0, i * 0.66 + 0.31, 0.46), Vector3(8.26, 0.59, 0.28))
	box(door, scarlet, Vector3(0, 7.1, 0.53), Vector3(4.5, 0.18, 0.11))
