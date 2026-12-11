extends "res://scripts/battle/arenas/shared/cerulean_region.gd"
## Land and water share each preserve's trails, skyline and shore.
const LAYOUTS := {
	"safari_1": {
		"house": Vector2(18, -23), "radii": Vector2(13, 16),
		"trail": [Vector2(-38, 17), Vector2(18, 12), Vector2(18, -21)],
		"lookout": Vector2(-14, -33), "roof": "green",
	},
	"safari_2": {
		"house": Vector2(-5, -27), "radii": Vector2(14, 11),
		"trail": [Vector2(-40, -10), Vector2(-5, -12), Vector2(-5, -25)],
		"lookout": Vector2(29, -23), "roof": "gold",
	},
	"safari_3": {
		"house": Vector2(-24, -18), "radii": Vector2(18, 12),
		"trail": [Vector2(-11, 40), Vector2(-11, -9), Vector2(-24, -16)],
		"lookout": Vector2(-16, -43), "roof": "blue",
	},
	"safari_4": {
		"house": Vector2(-23, -22), "radii": Vector2(12, 15),
		"trail": [Vector2(40, 11), Vector2(12, 11), Vector2(12, -13), Vector2(-23, -20)],
		"lookout": Vector2(22, 24), "roof": "red",
	},
}

var area: String
var lake: Vector2
var radii: Vector2
var house: Vector2
var trail: Array

func _init(id: String) -> void:
	area = id.trim_suffix("_water")
	water_battle = id != area
	var center := Framing.battle_origin(area + "_water")
	lake = Vector2(center.x, center.z)
	radii = LAYOUTS[area].radii
	house = LAYOUTS[area].house
	trail = LAYOUTS[area].trail

func _cache_key() -> String:
	return area + ("_water" if water_battle else "")

func _grass_key() -> String:
	return area

func _grid_rect() -> Rect2i:
	return Rect2i(-80, -80, 161, 161)

func _grass_rect() -> Rect2i:
	return Rect2i(-5, -5, 10, 10)

func _orbit_centers() -> Array[Vector2]:
	return [Vector2.ZERO, lake]

func _road(p: Vector2) -> float:
	var distance := INF
	for i in range(1, trail.size()):
		distance = minf(distance, _segment_distance(p, trail[i - 1], trail[i]))
	return distance

func _wet(p: Vector2) -> bool:
	return ((p - lake) / radii).length() < 1.24

func _height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var ridge := smoothstep(44, 64, p.length()) * (9 + 3 * sin(x * 0.17) + 2 * cos(z * 0.24))
	return BASE_HEIGHT + ridge - _basin(p, lake, radii, water_battle)

func _dirt(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var bank := 1.0 - smoothstep(1.09, 1.25, ((p - lake) / radii).length())
	return maxf(bank, 1.0 - smoothstep(1.2, 2.4, _road(p)))

func _has_grass(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	return p.length() > 7 and not _wet(p) and _road(p) > 2.4 and p.distance_to(house) > 4

func build(_camera: Camera3D = null) -> Node3D:
	rng.seed = area.hash()
	var scenery := _begin_region(area.to_pascal_case(), area)
	_pond(scenery, "SafariLake", lake, radii, water_battle)
	for i in 16:
		var angle := i * 2.4
		var p := lake + Vector2.from_angle(angle) * radii * rng.randf_range(0.69, 0.85)
		_detail(scenery, "lily", Vector3(p.x, BASE_HEIGHT + WATER_LEVEL, p.y), Vector3(0.85, 0.14, 0.85), angle)

	if area == "safari_3":
		_mountain_peaks(scenery, [Vector2(-9, -55), Vector2(1, -56),
			Vector2(12, -54), Vector2(22, -52), Vector2(31, -49)])
	var trees := _group(scenery, "Woodland")
	for ring in [29, 39, 50]:
		var count := int(TAU * ring / 4.8)
		for i in count:
			var p: Vector2 = Vector2.from_angle(TAU * i / count) * (ring + rng.randf_range(-2, 2))
			if _road(p) > 4 and p.distance_to(house) > 8 and p.distance_to(LAYOUTS[area].lookout) > 6:
				_plant_tree(trees, p, i)
	var props := _group(scenery, "SafariLandmarks")
	kit.materials.blue = kit.materials[LAYOUTS[area].roof]
	kit.cottage(props, _point(house), "SecretHouse" if area == "safari_4" else "RestHouse")
	kit.signpost(props, _point(house + Vector2(4, 4)))
	kit.fence(props, _point(house + Vector2(-11, 4)), 8)
	kit.fence(props, _point(house + Vector2(5, 4)), 6)
	_watchtower(props, LAYOUTS[area].lookout)
	_rocks_and_flowers(scenery, [Vector2(-7, -6), Vector2(7, -7), Vector2(6, 8),
		house + Vector2(-6, 3)], [Vector2(-9, 6), Vector2(8, -5)])
	_grass(scenery)
	_finish_surface()
	return route_scene

func _watchtower(parent: Node3D, p: Vector2) -> void:
	var tower := _group(parent, "RangerLookout")
	tower.position = _point(p)
	for x in [-1.6, 1.6]:
		for z in [-1.6, 1.6]:
			kit._box(tower, "timber", Vector3(x, 3.2, z), Vector3(0.32, 6.4, 0.32))
		kit._box(tower, "timber", Vector3(x, 4.8, 0), Vector3(0.2, 0.22, 3.2))
		kit._box(tower, "timber", Vector3(0, 4.8, x), Vector3(3.2, 0.22, 0.2))
		var roof: MeshInstance3D = kit._box(tower, "green", Vector3(x * 0.7, 6.7, 0), Vector3(2.5, 0.24, 4.6))
		roof.rotation.z = -signf(x) * 0.38
	kit._box(tower, "timber", Vector3(0, 3.6, 0), Vector3(4, 0.35, 4))
	for x in [-0.55, 0.55]:
		kit._box(tower, "timber", Vector3(x, 1.8, 1.8), Vector3(0.13, 3.6, 0.16))
	for i in 10:
		kit._box(tower, "timber", Vector3(0, 0.3 + i * 0.35, 1.8), Vector3(1.2, 0.14, 0.18))
