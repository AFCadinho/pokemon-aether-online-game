extends "res://scripts/battle/arenas/generic/stadium_arena.gd"
## Celadon's exhibition hall uses the stadium crowd and its tier spacing.
const COURT_SHADER := preload("res://scripts/battle/arenas/maps/celadon_battle_stadium/court.gdshader")
const STAND_SCALE := 1.2

func build() -> Node3D:
	var arena := Node3D.new()
	arena.name = "CeladonBattleStadium"
	arena.set_meta("source_map", "kanto_celadon_battle_stadium")
	arena.set_meta("surface_height", 0.0)
	var floor_material := ShaderMaterial.new()
	floor_material.shader = COURT_SHADER
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(76, 76)
	_put(arena, floor_mesh, floor_material, Vector3.ZERO, Vector3.ONE).name = "ExhibitionCourt"

	var hall := Node3D.new()
	hall.name = "EnclosedHall"
	hall.scale = Vector3.ONE * STAND_SCALE
	arena.add_child(hall)
	var navy := _finish(Color("172d4c"))
	var brass := _finish(Color("dfa956"), 0.28)
	var wall := _finish(Color("496782"))
	var light := _finish(Color("fff3ca"), 1.6)
	var teams := [_finish(Color("c83d42"), 0.28), _finish(Color("098994"), 0.32)]
	var seats := [_finish(Color("712e42")), _finish(Color("155360"))]
	for side in 4:
		var stand := Node3D.new()
		stand.name = "Grandstand%d" % side
		stand.rotation.y = side * PI / 2.0
		hall.add_child(stand)
		_box(stand, wall, Vector3(0, 10, -30), Vector3(61, 21, 0.6))
		_box(stand, navy, Vector3(0, 1, -18.6), Vector3(45, 2, 0.8))
		for y in [0.18, 1.84]:
			_box(stand, brass, Vector3(0, y, -18.16), Vector3(45, 0.08, 0.08))
		for bank in [-1, 1]:
			var team: Material = teams[0 if bank < 0 else 1]
			for row in 9:
				var seat := Vector3(bank * 11.6, 0.9 + row * 0.65, -20 - row * 1.05)
				_box(stand, seats[0 if bank < 0 else 1], seat, Vector3(21.6, 2.2, 1.1))
			for step in 18:
				var stair := Vector3(bank * 0.4, 1.9 + step * 0.325, -19.7 - step * 0.525)
				_box(stand, wall, stair, Vector3(0.8, 0.16, 0.54))
			_box(stand, team, Vector3(bank * 11, 1, -18.14), Vector3(20, 1.26, 0.08))
			_wordmark(stand, Vector3(bank * 10, 1, -18.07), 5.4)
			for panel in 3:
				var x: float = bank * (7.5 + panel * 7.0)
				_box(stand, navy, Vector3(x, 12, -29.5), Vector3(5.8, 7.5, 0.5))
				_box(stand, team, Vector3(x, 12, -29.2), Vector3(5.2, 6.9, 0.2))
				_box(stand, brass, Vector3(x, 11.7, -29), Vector3(2.4, 2.4, 0.12)).rotation.z = PI / 4
				_box(stand, navy, Vector3(x, 11.7, -28.9), Vector3(1.8, 1.8, 0.12)).rotation.z = PI / 4
				_box(stand, light, Vector3(x, 16.4, -28.9), Vector3(5.5, 0.34, 0.4))
		_box(stand, navy, Vector3(0, 12, -29.1), Vector3(8.5, 7, 0.5))
		_wordmark(stand, Vector3(0, 12, -28.8), 7.6)
		_batch_stand_boxes(stand)
	_box(hall, navy, Vector3(0, 20, 0), Vector3(62, 0.5, 62))
	_crowd(hall)
	return arena

func _background_crowd_tint(rng: RandomNumberGenerator) -> Color:
	return Color.from_hsv(rng.randf(), rng.randf_range(0.25, 0.65), rng.randf_range(0.35, 0.88))
