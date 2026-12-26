extends "res://scripts/battle/arenas/shared/indoor_gym.gd"

const Glass := preload("res://scripts/battle/arenas/maps/silph_co/glass.gdshader")
const Floor := preload("res://scripts/battle/arenas/maps/silph_co/floor.gdshader")

var frame := matte(Color("1d304b"))
var alloy := matte(Color("627f98"))
var porcelain := matte(Color("b1c8d7"))
var graphite := matte(Color("101d32"))
var red := matte(Color("ed3c52"), 0.46)
var cyan := matte(Color("42eafa"), 0.88)
var white := matte(Color("cbe6fa"), 0.34)
var amber := matte(Color("ff9c36"), 0.58)


func build() -> Node3D:
	var arena := Node3D.new()
	arena.name = "SilphCoArena"
	arena.set_meta("source_map", "kanto_silph_co_1f")
	arena.set_meta("surface_height", 0.0)
	hall(arena, frame, alloy, graphite)
	var deck := ShaderMaterial.new()
	deck.shader = Floor
	box(arena, deck, Vector3(0, -0.2, 0), Vector3(52, 0.4, 62)).name = "BattleDeck"
	for side in [-1, 1]:
		var end := group(arena, "Atrium", Vector3(0, 0, side * 29))
		end.rotation.y = PI if side > 0 else 0
		_windows(end, 50.0, side * 12.0)
		_reception(end)
		var wall := group(arena, "ResearchWing", Vector3(side * 24, 0, 0))
		wall.rotation.y = -side * PI / 2
		_windows(wall, 60.0, side * 21.0)
		_airlock(wall)
		for x in [-18, 18]:
			_station(end, x)
		for x in [-21, -11, 11, 21]:
			_station(wall, x)
	for z in [-21, -12, -3, 6, 15, 24]:
		box(arena, white, Vector3(0, 19.35, z), Vector3(38, 0.1, 0.4))
	return arena


func _windows(parent: Node3D, width: float, district: float) -> void:
	var glass := ShaderMaterial.new()
	glass.shader = Glass
	glass.set_shader_parameter("district", district)
	box(parent, glass, Vector3(0, 8.45, 0), Vector3(width, 16, 0.12))
	for i in range(-int(width / 10), int(width / 10) + 1):
		var x := i * 5.0
		box(parent, frame, Vector3(x, 8.5, 0.2), Vector3(0.21, 17, 0.3))
		if i % 3 == 0:
			box(parent, porcelain, Vector3(x, 8.5, 0.5), Vector3(0.68, 17, 0.65))
			box(parent, cyan, Vector3(x, 4.4, 0.86), Vector3(0.12, 6.7, 0.08))
	for y in [0.36, 6.8, 11.6, 16.4]:
		box(parent, frame, Vector3(0, y, 0.37), Vector3(width, 0.29, 0.5))
	box(parent, alloy, Vector3(0, 0.46, 0.44), Vector3(width, 0.92, 0.8))
	box(parent, cyan, Vector3(0, 0.66, 0.89), Vector3(width, 0.055, 0.08))
	box(parent, porcelain, Vector3(0, 7.3, 0.85), Vector3(width, 0.42, 1.8))
	box(parent, white, Vector3(0, 7.05, 1.62), Vector3(width, 0.075, 0.24))


func _reception(parent: Node3D) -> void:
	var lobby := group(parent, "SilphReception", Vector3(0, 0, 1))
	box(lobby, porcelain, Vector3(0, 3.2, 0), Vector3(16, 6.4, 0.8))
	box(lobby, frame, Vector3(0, 3.2, 0.5), Vector3(15.2, 5.8, 0.36))
	for x in [-7, 7]:
		box(lobby, cyan, Vector3(x, 3.25, 0.76), Vector3(0.1, 5, 0.16))
	var logo := group(lobby, "SilphMark", Vector3(-4.3, 3.48, 0.92))
	for i in [-1, 0, 1]:
		box(logo, red, Vector3(i * 0.23, i * 1.04, 0), Vector3(2.4, 0.61, 0.22))
		if i != 0:
			box(logo, red, Vector3(-i * 0.82, i * 0.52, 0), Vector3(0.51, 0.56, 0.2))
	var letters := TextMesh.new()
	letters.text = "SILPH CO."
	letters.font_size = 100
	letters.pixel_size = 0.018
	letters.depth = 0.09
	prop(lobby, letters, white, Vector3(1.7, 3.5, 0.95))
	box(lobby, graphite, Vector3(0, 0.73, 2.45), Vector3(13.6, 1.46, 1.8))
	box(lobby, alloy, Vector3(0, 0.88, 3.4), Vector3(12.5, 0.88, 0.2))
	box(lobby, cyan, Vector3(0, 1.26, 3.52), Vector3(12.5, 0.08, 0.05))
	box(lobby, porcelain, Vector3(0, 1.54, 2.5), Vector3(14, 0.2, 2.4))


func _airlock(parent: Node3D) -> void:
	var door := group(parent, "SecurityShutter", Vector3(0, 0, 1.2))
	box(door, graphite, Vector3(0, 3.2, 0), Vector3(11, 6.4, 0.75))
	for side in [-1, 1]:
		var panel := group(door, "DoorLeaf", Vector3(side * 1.9, 0, 0.53))
		box(panel, alloy, Vector3(0, 2.8, 0), Vector3(3.66, 5.6, 0.21))
		box(panel, frame, Vector3(0, 3.45, 0.13), Vector3(3.66, 1.4, 0.08))
		box(panel, red, Vector3(0, 2.51, 0.13), Vector3(3.66, 0.24, 0.1))
		box(panel, porcelain, Vector3(side * 2.68, 3.1, 0), Vector3(1.22, 6.2, 1))
		box(panel, amber, Vector3(side * 2.68, 3.4, 0.56), Vector3(0.22, 3.2, 0.16))
	box(door, red, Vector3(0, 6, 0.47), Vector3(6, 0.16, 0.12))


func _station(parent: Node3D, x: float) -> void:
	var bench := group(parent, "LabTerminal", Vector3(x, 0, 2.5))
	box(bench, frame, Vector3(0, 0.84, 0), Vector3(5.5, 1.68, 2.2))
	box(bench, porcelain, Vector3(0, 1.6, 0), Vector3(5.8, 0.26, 2.5))
	for side in [-1, 1]:
		box(bench, alloy, Vector3(side * 1.37, 0.84, 1.13), Vector3(2.54, 1.06, 0.1))
		box(bench, cyan, Vector3(side * 1.37, 1.16, 1.2), Vector3(0.66, 0.08, 0.08))
	box(bench, graphite, Vector3(-0.74, 2.76, 0), Vector3(3.4, 2.1, 0.31))
	box(bench, alloy, Vector3(-0.74, 2.78, 0.16), Vector3(3.1, 1.77, 0.03))
	for i in 5:
		box(bench, cyan if i != 1 else white, Vector3(-1.32, 2.25 + 0.27 * i, 0.2), Vector3(1.52 - i % 3 * 0.33, 0.09, 0.04))
	var scan := ring(bench, cyan, Vector3(0.04, 2.78, 0.21), 0.49, 0.05)
	scan.rotation.x = PI / 2
	cylinder(bench, cyan, Vector3(1.92, 2.77, 0), 0.49, 1.83)
	for y in [1.87, 3.69]:
		cylinder(bench, graphite, Vector3(1.92, y, 0), 0.62, 0.3)
