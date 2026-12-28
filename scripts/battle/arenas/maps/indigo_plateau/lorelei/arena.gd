extends "res://scripts/battle/arenas/maps/indigo_plateau/hall.gd"
## Frosted glass, glacial pillars and an ice sheet above moving water.
var ice := ShaderMaterial.new()
var silver := matte(Color("74a5bd"))
var slate := matte(Color("294260"))
var aurora := matte(Color("7dfcec"), 0.6)
var stem := CylinderMesh.new()
var point := CylinderMesh.new()
var rock := _rock_mesh(83)

func build() -> Node3D:
	ice.shader = preload("res://scripts/battle/arenas/maps/indigo_plateau/lorelei/prism.gdshader")
	for mesh in [stem, point]:
		mesh.radial_segments = 6
		mesh.bottom_radius = 1.0
		mesh.top_radius = 0.0 if mesh == point else 0.9
		mesh.height = 1.0
	var wall := surface(Color("508397"), Color("39657f"), 1, 1.48)
	return league_room("lorelei", wall, slate, preload("res://scripts/battle/arenas/maps/indigo_plateau/lorelei/court.gdshader"))

func _decorate(bay: Node3D, index: int) -> void:
	box(bay, slate, Vector3(0, 0.57, 1.43), Vector3(WIDTH, 1.14, 3.2))
	box(bay, silver, Vector3(0, 1.21, 1.43), Vector3(WIDTH, 0.18, 3.45))
	if index % 2 == 0:
		_dial(bay)
		stairs(bay, silver, Vector3(0, 0, 3.12), 7.3, 5)
	else:
		guardian(bay, 0, silver, slate, aurora)
		for x in [-3.6, 3.6]:
			box(bay, slate, Vector3(x, 5.57, 0.23), Vector3(2.2, 6.8, 0.5))
			box(bay, ice, Vector3(x, 5.57, 0.54), Vector3(1.9, 6.5, 0.17))
	for side in [-1, 1]:
		var cluster := group(bay, "Glacier", Vector3(side * 7.6, 1.25, 1.58))
		for i in 5:
			var h := 3.1 + 1.28 * cos(i + index) + (3.4 if i == 2 else 0.0)
			var prism := group(cluster, "Crystal", Vector3((i - 2) * 0.89, -0.22, (i % 2) * 0.78))
			prism.rotation.z = (2 - i) * 0.205
			prop(prism, stem, ice, Vector3(0, h * 0.36, 0), Vector3(0.94, h * 0.72, 0.94))
			prop(prism, point, ice, Vector3(0, h * 0.86, 0), Vector3(0.846, h * 0.28, 0.846))
		prop(bay, rock, slate, Vector3(side * 6.2, 0, 3.62), Vector3(1.4, 1.26, 1.3))

func _dial(bay: Node3D) -> void:
	var dial := group(bay, "FrostDial", Vector3(0, 5.15, 0.76))
	cylinder(dial, slate, Vector3.ZERO, 3.76, 0.64).rotation.x = PI / 2
	ring(dial, silver, Vector3(0, 0, 0.38), 3.65, 0.16).rotation.x = PI / 2
	for i in 6:
		var ray := group(dial, "Snowflake")
		ray.rotation.z = i * TAU / 6.0
		box(ray, aurora, Vector3(0, 1.67, 0.43), Vector3(0.17, 3.02, 0.16))
		for side in [-1, 1]:
			beam(ray, aurora, Vector3(0, 1.82, 0.46), Vector3(side * 0.83, 2.56, 0.46), 0.16)
	cylinder(dial, aurora, Vector3(0, 0, 0.55), 0.58, 0.2).rotation.x = PI / 2
