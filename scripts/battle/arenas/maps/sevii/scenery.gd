extends RefCounted
## Batch repeated faceted forms by mesh and motion. No shared mutable instance state.
const Scenery = preload("res://scripts/battle/arenas/maps/sevii/scenery.gdshader")
# Stage the skyline beyond the 1.6x camera orbit (just under 21 m).
# Low shoreline details keep their own scale and stay close to the fighters.
const SKYLINE := Vector3(1.91, 1.34, 1.91)
var batches := {}
var rng := RandomNumberGenerator.new()
var android_quality := "ultra"


func _init(_world: Node3D) -> void:
	pass


func randf_between(low: float, high: float) -> float:
	return rng.randf_range(low, high)


func choose(options: Array):
	return options[rng.randi_range(0, options.size() - 1)]


func radial(angle: float, radius: float, y := 0.0) -> Vector3:
	return Vector3(sin(angle) * radius, y, cos(angle) * radius)


func form(shape: String, p: Vector3, size: Vector3, color: Color, rotation := Basis.IDENTITY, fx := "") -> void:
	var key := shape + ":" + fx
	if not batches.has(key):
		batches[key] = []
	batches[key].append([Transform3D(rotation.scaled_local(size), p), color])


func block(p: Vector3, size: Vector3, color: Color, rotation := Basis.IDENTITY, fx := "") -> void:
	form("box", p, size, color, rotation, fx)


func between(a: Vector3, b: Vector3, width: float, color: Color, shape := "post", fx := "") -> void:
	var axis := b - a
	var basis := Basis(Quaternion(Vector3.UP, axis.normalized()))
	form(shape, (a + b) * 0.5, Vector3(width, axis.length(), width), color, basis, fx)


func _shape(kind: String) -> Mesh:
	if kind == "box":
		return BoxMesh.new()
	if kind == "rock":
		var globe := SphereMesh.new()
		globe.radial_segments = 8
		globe.rings = 3
		return globe
	var mesh := CylinderMesh.new()
	mesh.height = 1.0
	mesh.top_radius = 0.0 if kind == "point" else (0.34 if kind == "taper" else 0.5)
	mesh.radial_segments = 6 if kind == "point" else 9
	return mesh


func assemble(root: Node3D, skyline := true) -> void:
	for key: String in batches:
		var parts := key.split(":")
		var items: Array = batches[key]
		var material := ShaderMaterial.new()
		material.shader = Scenery
		if parts[1] != "":
			material.set_shader_parameter(parts[1], true)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = _shape(parts[0])
		multi.instance_count = items.size()
		for i in items.size():
			multi.set_instance_transform(i, items[i][0])
			multi.set_instance_color(i, items[i][1])
		var node := MultiMeshInstance3D.new()
		node.name = parts[0].capitalize() + parts[1].capitalize()
		node.multimesh = multi
		if skyline:
			node.scale = SKYLINE
		node.material_override = material
		if parts[1] in ["flecks", "steam"]:
			node.extra_cull_margin = 8
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
	batches.clear()
