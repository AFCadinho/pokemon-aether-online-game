extends "res://scripts/battle/arenas/shared/indoor_gym.gd"
## Eight inward-facing walls, with the leader's dais opposite the singles camera.
const RADIUS := 26.0
const WIDTH := 2.0 * RADIUS * tan(PI / 8.0)
const YAW := 0.1575

# A zoomed-out doubles camera can move beyond the walls. Cut away the
# near sections independently in the colour and material-response views.
class Gallery extends Node3D:
	func _process(_delta: float) -> void:
		var camera := get_viewport().get_camera_3d()
		if camera == null:
			return
		var point := to_local(camera.global_position)
		for bay: Node3D in get_children():
			bay.visible = (point - bay.position).dot(bay.basis.z) > 5.5

func chamber(label: String, map_id: String, wall: Material, trim: Material, floor_shader: Shader) -> Node3D:
	var arena := Node3D.new()
	arena.name = label
	arena.set_meta("source_map", map_id)
	arena.set_meta("surface_height", 0.0)
	hall(arena, wall, trim, trim)
	arena.get_node("EnclosedHall").scale = Vector3.ONE * 3.0
	var court := ShaderMaterial.new()
	court.shader = floor_shader
	box(arena, court, Vector3(0, -0.15, 0), Vector3(156, 0.3, 186)).name = "BattleFloor"
	var gallery := Gallery.new()
	gallery.name = "Gallery"
	gallery.rotation.y = YAW
	gallery.process_priority = 100
	arena.add_child(gallery)
	for i in 8:
		var bay := group(gallery, "Bay%d" % i)
		bay.rotation.y = i * PI / 4.0
		bay.position = bay.basis * Vector3(0, 0, -RADIUS)
		box(bay, wall, Vector3(0, 11, -0.5), Vector3(WIDTH + 0.2, 23, 1))
		for y in [0.35, 10.6, 21.8]:
			box(bay, trim, Vector3(0, y, 0.22), Vector3(WIDTH, 0.7, 0.54))
		_decorate(bay, i)
	return arena

func _decorate(_bay: Node3D, _index: int) -> void:
	pass
