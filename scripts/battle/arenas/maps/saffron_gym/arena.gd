extends "res://scripts/battle/arenas/shared/indoor_gym.gd"
## The battle floor stays clear of props even at the lowest camera pitch.
const BAYS := 12
const RADIUS := 24.5
const BAY_ANGLE := TAU / BAYS
const GALLERY_YAW := -0.45 # Align the eye with the default singles camera.

var lapis := matte(Color("262148"))
var basalt := matte(Color("171731"))
var violet := matte(Color("504178"))
var pearl := matte(Color("b4a1d0"))
var gilt := matte(Color("c48445"), 0.18)
var light := matte(Color("ffdaa2"), 1.15)
var lilac := matte(Color("ce90ff"), 1.25)
var crystal := ShaderMaterial.new()
var gem_mesh := CylinderMesh.new()


# Framing large or paired models can put the lens outside the gallery.
# Cut away only the near bays when the camera crosses their inner edge.
class Gallery extends Node3D:
	func _process(_delta: float) -> void:
		var camera := get_viewport().get_camera_3d()
		if camera == null:
			return
		var point := to_local(camera.global_position)
		for bay: Node3D in get_children():
			bay.visible = (point - bay.position).dot(bay.basis.z) > 3.5


func build() -> Node3D:
	var arena := Node3D.new()
	arena.name = "SaffronGymArena"
	arena.set_meta("source_map", "kanto_saffron_gym")
	arena.set_meta("surface_height", 0.0)
	hall(arena, lapis, basalt, basalt)
	# Keep the enclosing shell beyond the high, zoomed-out overview camera.
	arena.get_node("EnclosedHall").scale = Vector3.ONE * 3.0
	var court := ShaderMaterial.new()
	court.shader = preload("res://scripts/battle/arenas/maps/saffron_gym/court.gdshader")
	court.set_shader_parameter("gallery_yaw", GALLERY_YAW)
	box(arena, court, Vector3(0, -0.15, 0), Vector3(156, 0.3, 186)).name = "LotusCourt"

	var gallery := Gallery.new()
	gallery.name = "PsychicGallery"
	gallery.process_priority = 100
	arena.add_child(gallery)
	gallery.rotation.y = GALLERY_YAW
	crystal.shader = preload("res://scripts/battle/arenas/maps/saffron_gym/amethyst.gdshader")
	# The vertex shader tapers the end rings to points around the middle ring.
	gem_mesh.radial_segments = 6
	gem_mesh.rings = 1
	gem_mesh.cap_top = false
	gem_mesh.cap_bottom = false
	var panel := QuadMesh.new()
	var width := 2.0 * RADIUS * tan(BAY_ANGLE / 2.0)
	panel.size = Vector2(width, 20.0)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://scripts/battle/arenas/maps/saffron_gym/gallery.gdshader")
	glass.set_shader_parameter("panel_size", panel.size)
	var eye := glass.duplicate() as ShaderMaterial
	eye.set_shader_parameter("eye", true)
	for i in BAYS:
		var bay := group(gallery, "Alcove")
		bay.rotation.y = i * BAY_ANGLE
		bay.position = bay.basis * Vector3(0, 0, -RADIUS)
		var shrine := i % 2 == 0
		prop(bay, panel, eye if shrine else glass, Vector3(0, panel.size.y * 0.5 - 0.5, 0))
		_column(bay, width * 0.5)
		for y in [0.35, 12.9, 18.5]:
			box(bay, basalt, Vector3(0, y, 0.15), Vector3(width, 0.7, 0.55))
			box(bay, gilt, Vector3(0, y + 0.27, 0.46), Vector3(width, 0.1, 0.1))
		if shrine:
			_shrine(bay)
		else:
			_warp_pad(bay)
	return arena


func _column(parent: Node3D, x: float) -> void:
	var pier := group(parent, "FlutedColumn", Vector3(x, 0, 0.7))
	pier.rotation.y = -0.5 * BAY_ANGLE
	box(pier, basalt, Vector3(0, 9.6, 0), Vector3(2.2, 19.2, 1.3))
	box(pier, violet, Vector3(0, 6.5, 0.66), Vector3(1.95, 12.5, 0.5))
	for side: int in [-1, 1]:
		cylinder(pier, pearl, Vector3(side * 0.67, 6.6, 1.0), 0.24, 10.2)
		box(pier, gilt, Vector3(side * 1.05, 6.6, 0.72), Vector3(0.09, 10.3, 0.12))
	for y in [0.7, 12.45]:
		box(pier, lapis, Vector3(0, y, 0.62), Vector3(2.6, 1.4, 1.8))
		box(pier, gilt, Vector3(0, y, 0.62), Vector3(2.72, 0.16, 1.9))
	for y in [1.46, 11.68]:
		box(pier, gilt, Vector3(0, y, 0.65), Vector3(2.4, 0.2, 1.7))
		box(pier, pearl, Vector3(0, y, 0.68), Vector3(2.44, 0.08, 1.78))
	var sconce := group(pier, "DiamondLamp", Vector3(0, 4.25, 1.2))
	sconce.scale = Vector3(0.75, 1.65, 1)
	box(sconce, gilt, Vector3.ZERO, Vector3(1, 1, 0.25)).rotation.z = PI / 4
	box(sconce, light, Vector3(0, 0, 0.16), Vector3(0.72, 0.72, 0.2)).rotation.z = PI / 4


func _shrine(bay: Node3D) -> void:
	var altar := group(bay, "MindEye")
	for step in 3:
		var h := 0.24 * (step + 1)
		var depth := 3.2 - 0.56 * step
		box(altar, violet, Vector3(0, h * 0.5, depth * 0.5), Vector3(9.6 - step, h, depth))
		box(altar, gilt, Vector3(0, h - 0.06, depth), Vector3(9.6 - step, 0.06, 0.06))
	for side: int in [-1, 1]:
		var x := 4.65 * side
		cylinder(altar, lapis, Vector3(x, 0.88, 1.1), 0.65, 1.76, 0.43)
		cylinder(altar, gilt, Vector3(x, 1.8, 1.1), 0.65, 0.2)
		_gem(altar, Vector3(x, 2.6, 1.1), 0.42)
	var halo := group(altar, "Halo", Vector3(0, 4.35, 0.35))
	halo.rotation.x = PI / 2
	ring(halo, gilt, Vector3.ZERO, 3.24, 0.11)
	ring(halo, light, Vector3.ZERO, 3.05, 0.035)
	_gem(altar, Vector3(0, 4.35, 0.95), 1.0)


func _warp_pad(bay: Node3D) -> void:
	var pad := group(bay, "WarpPad", Vector3(0, 0, 1.8))
	cylinder(pad, basalt, Vector3(0, 0.36, 0), 1.75, 0.72, 1.55)
	cylinder(pad, gilt, Vector3(0, 0.78, 0), 1.64, 0.15)
	cylinder(pad, violet, Vector3(0, 0.95, 0), 1.4, 0.22, 1.6)
	ring(pad, lilac, Vector3(0, 1.08, 0), 1.42, 0.065)
	for i in 2:
		var orbit := ring(pad, gilt, Vector3(0, 3.25, 0), 1.45, 0.045)
		orbit.rotation.z = 0.46 if i == 0 else -0.46
	_gem(pad, Vector3(0, 3.25, 0), 0.82)


func _gem(parent: Node3D, pos: Vector3, size: float) -> void:
	prop(parent, gem_mesh, crystal, pos, Vector3(1.52, 1.48, 1.52) * size).name = "Amethyst"
