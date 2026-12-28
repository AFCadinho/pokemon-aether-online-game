extends "res://scripts/battle/arenas/shared/octagonal_gym.gd"
## Blaine's quiz stations surround a basalt court and a flowing lava channel.
var basalt := matte(Color("352c33"))
var iron := matte(Color("24202b"))
var copper := matte(Color("ad6035"))
var amber := matte(Color("ff812a"), 0.84)
var flame := matte(Color("ffd766"), 1.0)
var lava := ShaderMaterial.new()
var rocks := [_rock_mesh(14), _rock_mesh(25), _rock_mesh(71)]

func build() -> Node3D:
	lava.shader = preload("res://scripts/battle/arenas/maps/cinnabar_gym/lava.gdshader")
	var brick := surface(Color("763e32"), Color("452829"), 1, 0.82)
	var arena := chamber("CinnabarGymArena", "kanto_cinnabar_gym", brick, iron,
		preload("res://scripts/battle/arenas/maps/cinnabar_gym/basalt.gdshader"))
	# The centre is solid. Flow is visible only in the annulus between the two rims.
	var moat := ring(arena, lava, Vector3(0, -0.21, 0), 15.5, 3.1)
	moat.name = "LavaChannel"
	moat.scale.y = 0.12
	for radius in [12.95, 18.05]:
		ring(arena, iron, Vector3(0, 0.05, 0), radius, 0.22)
		ring(arena, copper, Vector3(0, 0.25, 0), radius, 0.045)
	return arena

func _decorate(bay: Node3D, index: int) -> void:
	for x in [-9.6, 9.6]:
		box(bay, basalt, Vector3(x, 5.25, 0.51), Vector3(1.7, 10.5, 1.3))
		for y in [1.0, 8.7]:
			box(bay, copper, Vector3(x, y, 0.6), Vector3(1.95, 0.32, 1.55))
		lamp(bay, Vector3(x, 4.7, 1.4), 0.0, iron, amber)
	for j in 7:
		var size := 1.1 + 0.53 * sin(j * 7.6 + index)
		prop(bay, rocks[j % 3], basalt, Vector3(j * 3 - 9, 0, 3.45), Vector3(1.8, size, 1.48))
	if index in [0, 4]:
		_furnace(bay)
	else:
		_quiz(bay)
	for side in [-1, 1]:
		var duct := group(bay, "Spillway", Vector3(side * 6.6, 0, 0.77))
		box(duct, iron, Vector3(0, 4.8, 0), Vector3(2.7, 7.8, 1.1))
		box(duct, lava, Vector3(0, 3.8, 0.68), Vector3(1.62, 7.6, 0.28))
		box(duct, copper, Vector3(0, 7.75, 0.5), Vector3(3.2, 0.5, 1.5))

func _furnace(bay: Node3D) -> void:
	var hearth := group(bay, "VolcanoSeal", Vector3(0, 4.2, 1))
	cylinder(hearth, iron, Vector3.ZERO, 3.5, 0.9).rotation.x = PI / 2
	for r in [3.0, 3.48]:
		ring(hearth, copper, Vector3(0, 0, 0.48), r, 0.13).rotation.x = PI / 2
	# Three tongues of fire around a yellow core.
	var sphere := SphereMesh.new()
	prop(hearth, sphere, amber, Vector3(0, -0.69, 0.62), Vector3(3.52, 3.0, 0.38))
	for i in range(-1, 2):
		var tongue := cylinder(hearth, amber, Vector3(i * 1.03, 0.45, 0.64), 0.87, 4.0 if i == 0 else 2.28, 0)
		tongue.scale.z = 0.18
		tongue.rotation.z = -i * 0.38 - 0.18
	prop(hearth, sphere, flame, Vector3(0, -1.24, 0.88), Vector3(1.65, 1.66, 0.21))
	cylinder(hearth, flame, Vector3(0, -0.4, 0.89), 0.78, 2.24, 0).scale.z = 0.12

func _quiz(bay: Node3D) -> void:
	var panel := group(bay, "QuizStation", Vector3(0, 4.4, 0.64))
	box(panel, copper, Vector3.ZERO, Vector3(6, 5.8, 0.85))
	box(panel, iron, Vector3(0, 0, 0.5), Vector3(5.58, 5.38, 0.22))
	for cell in [Vector2(-1, 1), Vector2(0, 2), Vector2(1, 2), Vector2(2, 1), Vector2(2, 0), Vector2(1, -1), Vector2(0, -1), Vector2(0, -3)]:
		box(panel, amber, Vector3((cell.x - 0.5) * 0.72, (cell.y + 0.5) * 0.72, 0.7), Vector3(0.69, 0.69, 0.15))
