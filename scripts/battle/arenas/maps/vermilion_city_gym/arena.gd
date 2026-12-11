extends "res://scripts/battle/arenas/shared/indoor_gym.gd"
## Surge's switch puzzle surrounds a clear, inset steel court.
var steel := matte(Color("506983"))
var graphite := matte(Color("17273c"))
var silver := matte(Color("9bacbf"))
var copper := matte(Color("cf7041"))
var paint := matte(Color("ffba26"))
var amber := matte(Color("ffad16"), 1.15)
var arc := matte(Color("66e8ff"), 2.0)

func build() -> Node3D:
	var arena := Node3D.new()
	arena.name = "VermilionGymArena"
	arena.set_meta("source_map", "kanto_vermilion_city_gym")
	arena.set_meta("surface_height", 0.0)
	hall(arena, surface(Color("304862"), Color("18283c"), 0, 3), graphite, steel)
	box(arena, surface(Color("374659"), Color("202c41"), 0, 2), Vector3(0, -0.3, 0), Vector3(52, 0.5, 62))
	var court := group(arena, "InductionCourt")
	box(court, surface(Color("617893"), Color("475b74"), 0, 2.5), Vector3(0, -0.1, 0), Vector3(20, 0.2, 15))
	emblem(court, paint, Vector3(0, 0.012, 0), 2.1)
	for side in [-1, 1]:
		box(court, paint, Vector3(0, 0.005, side * 6.7), Vector3(17.5, 0.01, 0.14))
		box(court, paint, Vector3(side * 8.7, 0.005, 0), Vector3(0.14, 0.01, 13.4))
		box(court, graphite, Vector3(side * 9.5, 0.005, 0), Vector3(0.9, 0.01, 15))
		for i in 15:
			box(court, paint, Vector3(side * 9.5, 0.015, i - 7), Vector3(0.95, 0.01, 0.42)).rotation.y = side * 0.55
		# Two circuit traces lead from the floor into the coil pedestals.
		for x in [11, 11.6]:
			box(court, arc, Vector3(side * x, -0.04, 0), Vector3(0.08, 0.02, 46))
		_coil(arena, Vector3(side * 11.3, 0, -24))
		for z in [-24, -12, 0, 12, 24]:
			var pier := group(arena, "TransformerBay", Vector3(side * 24, 0, z))
			box(pier, graphite, Vector3(0, 9.5, 0), Vector3(2, 19, 3))
			box(pier, paint, Vector3(0, 4, 0), Vector3(2.2, 8, 2.4))
			box(pier, arc, Vector3(-side * 1.15, 5, 0), Vector3(0.1, 4, 0.24))
			for y in [10, 11, 12]:
				box(pier, steel, Vector3(0, y, 0), Vector3(2.5, 0.45, 3.2))
		for y in [2, 3, 12]:
			box(arena, copper, Vector3(side * 24.7, y, 0), Vector3(0.4, 0.4, 60))
		for z in [-28, 28]:
			box(arena, graphite, Vector3(side * 18, 5, z), Vector3(9, 10, 3))
			for i in 7:
				box(arena, steel, Vector3(side * 18, 3 + i, z), Vector3(8, 0.5, 3.3))
			box(arena, amber, Vector3(side * 18, 1, z), Vector3(7, 0.18, 3.4))
	var dais := group(arena, "SurgeDais", Vector3(0, 0, -26))
	box(dais, graphite, Vector3(0, 0.75, 0), Vector3(17, 1.5, 7))
	box(dais, paint, Vector3(0, 1.48, 0), Vector3(17.1, 0.1, 7.1))
	for side in [-1, 1]:
		# Status panels on either side of the stairs echo the two puzzle locks.
		var panel := group(dais, "Switchboard", Vector3(side * 6.5, 1.5, 2))
		box(panel, steel, Vector3(0, 0.9, 0), Vector3(3, 1.8, 1.5))
		box(panel, graphite, Vector3(0, 1.9, 0), Vector3(3.2, 0.32, 1.6))
		for x in [-1, 0, 1]:
			box(panel, arc if x == side else amber, Vector3(x, 1.25, 0.78), Vector3(0.55, 0.25, 0.05))
		for z in [-17, -6, 6, 17]:
			var cabinet := group(arena, "BreakerBank", Vector3(side * 23, 0, z))
			cabinet.rotation.y = -side * PI / 2
			box(cabinet, graphite, Vector3(0, 2, 0), Vector3(5, 4, 2))
			for x in [-1.2, 1.2]:
				box(cabinet, steel, Vector3(x, 2, 1), Vector3(2.2, 3.6, 0.15))
				box(cabinet, arc, Vector3(x, 3.2, 1.1), Vector3(1.4, 0.14, 0.06))
				for i in 3:
					box(cabinet, graphite, Vector3(x, 0.9 + i * 0.32, 1.1), Vector3(1.6, 0.15, 0.06))
		for i in 5:
			box(dais, amber, Vector3(side * (4.8 + i * 0.7), 0.7, 3.51), Vector3(0.35, 0.9, 0.05)).rotation.z = -side * 0.4
	stairs(dais, steel, Vector3(0, 0, 3.5), 8, 6)
	var sign_panel := group(arena, "LightningRoundel", Vector3(0, 7, -29))
	cylinder(sign_panel, graphite, Vector3.ZERO, 5.3, 0.5).rotation.x = PI / 2
	ring(sign_panel, amber, Vector3(0, 0, 0.3), 4.9, 0.14).rotation.x = PI / 2
	var bolt := [Vector3(1.4, 3.7, 0.5), Vector3(-1.5, 0, 0.5), Vector3(1.5, 0, 0.5), Vector3(-1.4, -3.7, 0.5)]
	for i in 3:
		beam(sign_panel, amber, bolt[i], bolt[i + 1], 0.85)
	var bins := group(arena, "SwitchBins")
	for row in 3:
		for col in 5:
			var bin := group(bins, "Switch", Vector3((col - 2) * 5, 0, 21 + row * 3))
			cylinder(bin, steel, Vector3(0, 0.85, 0), 0.76, 1.8, 0.94)
			cylinder(bin, silver, Vector3(0, 1.8, 0), 1.0, 0.2)
			box(bin, graphite, Vector3(0, 1.98, 0), Vector3(0.6, 0.2, 0.2))
			box(bin, amber, Vector3(0, 1.3, -0.89), Vector3(0.44, 0.13, 0.1))
	box(arena, graphite, Vector3(0, 4.5, 30), Vector3(13, 9, 0.7))
	for i in 9:
		box(arena, steel, Vector3(0, i + 0.5, 29.5), Vector3(11, 0.9, 0.4))
	return arena

func _coil(parent: Node3D, pos: Vector3) -> void:
	var tower := group(parent, "SparkCoil", pos)
	cylinder(tower, graphite, Vector3(0, 1, 0), 2.6, 2, 2.1)
	cylinder(tower, copper, Vector3(0, 5, 0), 1.2, 7)
	for i in 8:
		ring(tower, arc if i % 3 == 0 else graphite, Vector3(0, 2.4 + i * 0.8, 0), 1.5, 0.24)
	ring(tower, silver, Vector3(0, 9, 0), 1.8, 0.8)
	cylinder(tower, arc, Vector3(0, 9, 0), 1.1, 1.8)
