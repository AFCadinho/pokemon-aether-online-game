extends RefCounted
## Model-space roots, growth axes and lengths measured on the pm0131 shell.
## Keep the original spikes enclosed so the source mesh and rig remain shared.
const SPIKES := [
	[Vector3(-.543,.732,.036), Vector3(-.87,.39,.26), .24],
	[Vector3(0,.777,-.769), Vector3(0,.70,-.78), .26],
	[Vector3(.417,.780,-.577), Vector3(.78,.48,-.46), .24],
	[Vector3(-.416,.812,-.519), Vector3(-.71,.66,-.45), .27],
	[Vector3(-.363,.974,-.082), Vector3(-.68,.90,-.02), .31],
	[Vector3(.53,.801,-.153), Vector3(.86,.48,0), .25],
	[Vector3(.312,1.01,.025), Vector3(.41,.86,.25), .31],
	[Vector3(-.049,1.128,-.048), Vector3(-.04,1,.06), .41],
	[Vector3(.042,1.055,-.447), Vector3(.06,1,-.38), .36],
]
const HORN := [[Vector3(0,1.788,1.34), Vector3(0,.8,.54), .24]]
const PARTS := ["body_a", "body_b", "r_eye", "l_eye"]
const MARKINGS := """
<path fill="#21dce9" d="M216 10l5 8-5 12-4-10z M201 36l8 13-9 17-6-15z
 M189 75l9 15-12 21-7-17z M177 119l7 13-9 12-6-10z M176 150l3 5-4 8-3-7z
 M18 138Q32 176 47 230Q19 178 18 138 M49 185l9 19-9 18-6-18z
 M120 404l18 11-21 6-14-10z M159 419L99 432 132 420z M158 303l12-9 5 20-13 8z"/>
<path fill="#b5ffff" d="M216 10l0 13-4-3z M201 36l-1 20-6-5z M189 75l-1 21-9-2z
 M177 119l-2 17-6-2z M49 185l0 20-6-1z M120 404l-3 17-14-10z"/>
"""
static var textures := {}


static func _texture(source: Texture2D, part: String, shiny: bool) -> Texture2D:
	var key := part + ("_shiny" if shiny else "")
	if textures.has(key):
		return textures[key]
	var image := source.get_image()
	if not image or (image.is_compressed() and image.decompress() != OK):
		return null
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	if image.get_width() > 512:
		image.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	var shell := part == "body_b"
	var eye := part.ends_with("eye")
	var dark := Color("371976") if shiny else Color("051335")
	var bright := Color("a373ee") if shiny else Color("164699")
	var pearl := Color("eef7ff")
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if eye:
				if color.r < .75:
					color = Color("061937").lerp(Color("49fffe"), clampf((color.r - .14) * 5, 0, 1))
			elif shell:
				if y > 304 and x > 60 and x < 452:
					color = Color("168fd3")
				else:
					color = Color("6486ba").lerp(pearl, clampf((color.r - .35) * 2.6, 0, 1))
			elif color.b > color.r and color.b > color.g:
				color = dark.lerp(bright, clampf((color.b - .42) * 2.1, 0, 1))
			elif color.g > .4:
				color = Color("768dc1").lerp(pearl, clampf((color.r - .45) * 1.9, 0, 1))
			image.set_pixel(x, y, color)
	if part == "body_a":
		var overlay := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">%s<g transform="translate(512 0) scale(-1 1)">%s</g></svg>'
		if overlay.load_svg_from_string(svg % [MARKINGS, MARKINGS], image.get_width() / 512.0) != OK:
			return null
		image.blend_rect(overlay, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	image.generate_mipmaps()
	textures[key] = ImageTexture.create_from_image(image)
	return textures[key]


static func _facet(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_normal((c - a).cross(b - a).normalized())
	surface.set_color(color)
	for point in [a, b, c]:
		surface.add_vertex(point)


static func _crystals(points: Array) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := [Color("21dce9"), Color("1075c6"), Color("2360b6"), Color("44ebff"), Color("85ffff"), Color("159fe0")]
	for spec: Array in points:
		var origin: Vector3 = spec[0]
		var axis: Vector3 = spec[1].normalized()
		var height: float = spec[2]
		var radius := clampf(height * .42, .103, .14)
		if points == HORN:
			radius = .076
		var ray := axis.cross(Vector3.BACK).normalized() * radius
		for i in 6:
			var next := ray.rotated(axis, TAU / 6)
			var a := origin + ray - axis * .055
			var b := origin + next - axis * .055
			var c := origin + ray * .80 + axis * height * .69
			var d := origin + next * .80 + axis * height * .69
			var color: Color = colors[i]
			_facet(surface, a, b, c, color.darkened(.21))
			_facet(surface, c, b, d, color)
			_facet(surface, c, d, origin + axis * height, color.lightened(.55))
			ray = next
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = .22
	material.emission_enabled = true
	material.emission = Color("005380")
	material.emission_energy_multiplier = .38
	var result := MeshInstance3D.new()
	result.mesh = surface.commit()
	result.material_override = material
	return result


static func apply(actor: Node3D, species: String, shiny: bool) -> Array:
	var rig := actor.find_child("Skeleton3D", true, false) as Skeleton3D
	if species != "lapras" or not rig or rig.find_bone("head") < 0 or rig.find_bone("waist") < 0:
		return []
	var previous := []
	var found := {}
	for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		for index in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(index) as StandardMaterial3D
			if not mat or mat.resource_name not in PARTS or not mat.albedo_texture:
				continue
			var texture := _texture(mat.albedo_texture, mat.resource_name, shiny)
			if not texture:
				continue
			var copy := mat.duplicate() as StandardMaterial3D
			copy.albedo_texture = texture
			previous.append([mesh, index, mesh.get_surface_override_material(index)])
			mesh.set_surface_override_material(index, copy)
			found[mat.resource_name] = true
	if found.size() != PARTS.size():
		restore(previous)
		return []
	var gems := Node3D.new()
	gems.name = "SilphCrystals"
	actor.add_child(gems, false, Node.INTERNAL_MODE_BACK)
	for bone in ["waist", "head"]:
		var mount := BoneAttachment3D.new()
		gems.add_child(mount)
		mount.use_external_skeleton = true
		mount.external_skeleton = mount.get_path_to(rig)
		mount.bone_name = bone
		var crystal := _crystals(SPIKES if bone == "waist" else HORN)
		mount.add_child(crystal)
		crystal.transform = rig.get_bone_global_rest(rig.find_bone(bone)).affine_inverse() * Transform3D(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, Vector3.ZERO)
	previous.append(gems)
	return previous


static func restore(previous: Array) -> void:
	for entry in previous:
		if entry is Node:
			entry.free()
		else:
			entry[0].set_surface_override_material(entry[1], entry[2])
