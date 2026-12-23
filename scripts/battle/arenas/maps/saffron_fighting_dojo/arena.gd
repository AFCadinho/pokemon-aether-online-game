extends "res://scripts/battle/arenas/shared/indoor_gym.gd"

var cedar := matte(Color("542f2a"))
var vermilion := matte(Color("932b22"))
var brass := matte(Color("c7944b"))
var indigo := matte(Color("24304a"))
var paper := matte(Color("d4ad78"), 0.16)
var glow := matte(Color("ff9844"), 0.85)
var boards := surface(Color("78442e"), Color("542f28"), 2, 1.8)


func build() -> Node3D:
	var arena := Node3D.new()
	arena.name = "FightingDojoArena"
	arena.set_meta("source_map", "kanto_saffron_fighting_dojo")
	arena.set_meta("surface_height", 0.0)
	hall(arena, boards, cedar, indigo)
	box(arena, boards, Vector3(0, -0.3, 0), Vector3(52, 0.5, 62))
	var straw := ShaderMaterial.new()
	straw.shader = preload("res://scripts/battle/arenas/maps/saffron_fighting_dojo/tatami.gdshader")
	box(arena, straw, Vector3(0, -0.1, 0), Vector3(18, 0.2, 15)).name = "Tatami"
	for side in [-1, 1]:
		var wall := group(arena, "SideGallery", Vector3(side * 24, 0, 0))
		wall.rotation.y = -side * PI / 2
		for x in [-24, -12, 0, 12, 24]:
			_screen(wall, x)
		var end := group(arena, "EndGallery", Vector3(0, 0, side * 29))
		end.rotation.y = PI if side > 0 else 0
		for x in [-18, 18]:
			_screen(end, x)
		if side > 0:
			_screen(end, -6)
			_screen(end, 6)
		for z in [-9, 9]:
			_banner(wall, z)
		_banner(end, -11)
		_banner(end, 11)
	_dais(arena)
	return arena


func _screen(parent: Node3D, x: float) -> void:
	var bay := group(parent, "Shoji", Vector3(x, 0, 0))
	box(bay, paper, Vector3(0, 5, 0), Vector3(12, 8, 0.2))
	for i in range(-4, 5):
		box(bay, cedar, Vector3(i * 1.25, 5, 0.14), Vector3(0.09, 8, 0.12))
	for y in [1, 2.5, 4, 5.5, 7, 8.5, 9]:
		box(bay, cedar, Vector3(0, y, 0.22), Vector3(12, 0.12, 0.1))
	box(bay, boards, Vector3(0, 0.5, 0), Vector3(12, 1, 0.5))
	box(bay, cedar, Vector3(0, 9.5, 0), Vector3(12, 0.7, 1))
	box(bay, vermilion, Vector3(-6, 9.5, 0.3), Vector3(0.65, 19, 0.8))
	for y in [0.6, 8.9, 10.1]:
		box(bay, brass, Vector3(-6, y, 0.3), Vector3(0.76, 0.22, 0.9))
	_lantern(bay, Vector3(0, 4, 1.25))


func _lantern(parent: Node3D, pos: Vector3) -> void:
	var lamp := group(parent, "PaperLantern", pos)
	cylinder(lamp, cedar, Vector3(0, 3.1, 0), 0.045, 4.8)
	cylinder(lamp, glow, Vector3.ZERO, 0.55, 1.4)
	for side in [-1, 1]:
		cylinder(lamp, cedar, Vector3(0, side * 0.74, 0), 0.5, 0.12)
		cylinder(lamp, vermilion, Vector3(0, side * 0.54, 0), 0.56, 0.06)


func _banner(parent: Node3D, x: float) -> void:
	var flag := group(parent, "DojoBanner", Vector3(x, 5.5, 1))
	box(flag, vermilion, Vector3.ZERO, Vector3(2.6, 8, 0.1))
	for y in [-3.6, -3.35, 3.6]:
		box(flag, brass, Vector3(0, y, 0.07), Vector3(2.6, 0.09, 0.08))
	var crest := group(flag, "Crest", Vector3(0, -1.65, 0.1))
	crest.rotation.x = PI / 2
	emblem(crest, paper, Vector3.ZERO, 0.87)


func _dais(arena: Node3D) -> void:
	var stage := group(arena, "MasterDais", Vector3(0, 0, -26))
	box(stage, cedar, Vector3(0, 0.5, 0), Vector3(19, 1, 7))
	box(stage, boards, Vector3(0, 1, 0), Vector3(19.4, 0.12, 7.3))
	stairs(stage, matte(Color("905236")), Vector3(0, 0, 3.6), 7, 4)
	box(stage, indigo, Vector3(0, 6, -2.6), Vector3(21, 12, 0.5))
	var sun := group(stage, "RisingSun", Vector3(0, 4.2, -2))
	sun.rotation.x = PI / 2
	cylinder(sun, vermilion, Vector3.ZERO, 2.6, 0.1)
	ring(sun, brass, Vector3.ZERO, 2.8, 0.07)
	emblem(sun, brass, Vector3(0, 0.1, 0), 1.8)
	for side in [-1, 1]:
		for i in 3:
			box(stage, brass, Vector3(side * (5.5 + i % 2), 3 + i * 0.4, -2), Vector3(6 - i, 0.1, 0.1))
		box(stage, vermilion, Vector3(side * 9, 6, -1.8), Vector3(0.8, 12, 0.8))
		_lantern(stage, Vector3(side * 8.7, 4, -0.5))
		var drum := group(stage, "Taiko", Vector3(side * 6, 2.7, 1.6))
		drum.rotation.y = -side * 0.35
		for leg in [-1, 1]:
			beam(drum, cedar, Vector3(leg, -1.7, 0), Vector3(-leg, -0.3, 0), 0.26)
		var body := group(drum, "DrumHead")
		body.rotation.x = PI / 2
		cylinder(body, vermilion, Vector3.ZERO, 1.15, 1.8)
		cylinder(body, paper, Vector3(0, 0.92, 0), 1.08, 0.08)
		ring(body, cedar, Vector3(0, 0.94, 0), 1.1, 0.09)
		ring(body, brass, Vector3(0, 0.98, 0), 0.87, 0.035)
