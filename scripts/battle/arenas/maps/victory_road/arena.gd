extends "res://scripts/battle/arenas/shared/indoor_gym.gd"
## A worn rock shelf below the last crossing on the climb to Indigo Plateau.
var cliff := ShaderMaterial.new()
var masonry := surface(Color("735b50"), Color("504137"), 1, 0.66)
var cap := matte(Color("9b734d"))
var iron := matte(Color("372d31"))
var embers := matte(Color("ff6116"), 1.4)
var firelight := ShaderMaterial.new()

func build() -> Node3D:
	var arena := Node3D.new()
	arena.name = "VictoryRoadArena"
	arena.set_meta("source_map", "kanto_victory_road_1f")
	arena.set_meta("surface_height", 0.0)
	firelight.shader = preload("res://scripts/battle/arenas/maps/victory_road/fire.gdshader")
	cliff.shader = preload("res://scripts/battle/arenas/maps/victory_road/rock.gdshader")
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = cliff.shader
	floor_mat.set_shader_parameter("path", true)
	var river := ShaderMaterial.new()
	river.shader = preload("res://scripts/battle/arenas/maps/victory_road/river.gdshader")
	box(arena, river, Vector3(0, -0.85, 0), Vector3(94, 0.2, 94)).name = "UndergroundRiver"
	var shelf := cylinder(arena, floor_mat, Vector3(0, -1, 0), 13.2, 2, 12.6)
	shelf.name = "Crossing"
	shelf.scale.z = 0.76
	# Two perpendicular paths beneath the high bridge.
	box(arena, floor_mat, Vector3(0, -1.02, 18), Vector3(9, 2, 32))
	box(arena, floor_mat, Vector3(18, -1.02, 0), Vector3(31, 2, 7))
	_bridge(arena)
	var walls := group(arena, "Gorge")
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var rocks := [_rock_mesh(3), _rock_mesh(25), _rock_mesh(91)]
	box(walls, cliff, Vector3(0, 25, 0), Vector3(98, 1, 98))
	for i in 32:
		var spur := group(walls, "Buttress")
		spur.rotation.y = TAU * i / 32
		box(spur, cliff, Vector3(0, 12, -43), Vector3(10, 31, 3))
		var depth := rng.randf_range(33, 37)
		var height := rng.randf_range(8, 24)
		prop(spur, rocks[i % 3], cliff, Vector3(0, height * 0.3, -depth), Vector3(6, height, 5))
		prop(spur, rocks[(i + 1) % 3], cliff, Vector3(2, 21, -32), Vector3(7, 11, 8))
		var ledge := rng.randf_range(0.25, 4.5)
		if i < 5 or i > 27 or i in [8, 24]:
			ledge = -0.5
		cylinder(spur, cliff, Vector3(0, ledge - 4, -34), 6.7, 8, 5.5)
		if i % 4 == 2 and ledge > 0:
			_beacon(spur, Vector3(0, ledge, -28.9))
		if i % 8 not in [0, 1, 7]:
			var size := rng.randf_range(0.6, 2.2)
			prop(spur, rocks[i % 3], cliff, Vector3(0, -0.9, -rng.randf_range(13.5, 18)), Vector3(size, size * 0.65, size))
	for side in [-1, 1]:
		prop(walls, rocks[1], cliff, Vector3(side * 28, 1, -24.8), Vector3(6, 8, 6))
		var landing := group(arena, "Landing", Vector3(side * 5.3, 0, 23))
		box(landing, masonry, Vector3(0, 0.24, 0), Vector3(2.8, 3.2, 2.8))
		_beacon(landing, Vector3(0, 1.84, 0))
		var trail := group(arena, "HighTrail", Vector3(side * 24, 0, 4))
		trail.rotation.y = -side * PI / 2
		box(trail, masonry, Vector3(0, 1.25, -5), Vector3(23, 5, 6))
		stairs(trail, masonry, Vector3(0, 0, -2), 5, 15)
		for x in [-4, 4]:
			_beacon(trail, Vector3(x, 3.75, -3))
	var tunnel := group(arena, "Tunnel", Vector3(0, 0, 26))
	var dark := matte(Color("0c0710"))
	box(tunnel, dark, Vector3(0, 2.4, 0), Vector3(8, 5, 0.2))
	for side in [-1, 1]:
		prop(tunnel, rocks[0], cliff, Vector3(7 * side, 0, 2), Vector3(4.5, 9, 4))
	prop(tunnel, rocks[1], cliff, Vector3(0, 8, 2), Vector3(8, 4.7, 4))
	return arena

func _bridge(parent: Node3D) -> void:
	var bridge := group(parent, "HighBridge", Vector3(0, 0, -24.8))
	bridge.scale.y = 0.73
	box(bridge, masonry, Vector3(0, 5.35, 0), Vector3(52, 1.3, 4))
	box(bridge, cap, Vector3(0, 5.98, 0), Vector3(52, 0.22, 4.4))
	for x in [-24, -12, 0, 12, 24]:
		box(bridge, masonry, Vector3(x, 1.6, 0), Vector3(3.2, 6.4, 4))
		box(bridge, cap, Vector3(x, 0.16, 0), Vector3(4, 0.6, 4.6))
		_beacon(bridge, Vector3(x, 6.05, 1.6))
	for center in [-18, -6, 6, 18]:
		for side in [-1, 1]:
			box(bridge, masonry, Vector3(center + 3.92 * side, 3.84, 0), Vector3(1.7, 2.45, 3.98))
			box(bridge, masonry, Vector3(center + 2.73 * side, 4.41, 0), Vector3(1.05, 0.82, 3.98))
		# Individual voussoirs follow a semicircle under the road deck.
		for i in 13:
			var angle := (i + 0.5) * PI / 13
			var stone := box(bridge, cap if i == 6 else masonry, Vector3(center + 4.4 * cos(angle), 0.5 + 4.4 * sin(angle), 0), Vector3(1.42, 1.46, 4.2))
			stone.rotation.z = angle
		for i in 5:
			box(bridge, iron, Vector3(center - 4 + 2 * i, 6.7, 1.8), Vector3(0.2, 1.4, 0.2))
		box(bridge, iron, Vector3(center, 7.3, 1.8), Vector3(12, 0.19, 0.2))

func _beacon(parent: Node3D, pos: Vector3) -> void:
	var fire := group(parent, "Brazier", pos)
	cylinder(fire, masonry, Vector3(0, 0.68, 0), 0.68, 1.36, 0.5)
	cylinder(fire, iron, Vector3(0, 1.51, 0), 0.58, 0.52, 1.06)
	cylinder(fire, embers, Vector3(0, 1.77, 0), 0.91, 0.22)
	for i in 3:
		var flame := cylinder(fire, firelight, Vector3((i - 1) * 0.42, 2.16, 0), 0.39, 1.98 if i == 1 else 1.17, 0.0)
		flame.rotation.z = (1 - i) * 0.4
