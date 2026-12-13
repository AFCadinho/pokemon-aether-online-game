extends RefCounted
## Estimate reviewed model textures without instantiation, image readback or
## decoding vertex buffers. Only numeric IDs and sizes survive inspection.

static func inspect(scene: PackedScene) -> Dictionary:
	var textures := {}
	_collect(scene, {}, textures)
	return textures

static func total(textures: Dictionary) -> int:
	var bytes := 0
	for id in textures:
		bytes += int(textures[id])
	return bytes

static func _collect(resource: Variant, seen: Dictionary, textures: Dictionary) -> void:
	if not resource is Resource or seen.has(resource):
		return
	seen[resource] = true
	if resource is Texture2D:
		# Charge RGBA8 plus a complete mip chain even if compressed or unmipped.
		var width: int = resource.get_width()
		var height: int = resource.get_height()
		var bytes := 0
		while width > 0 and height > 0:
			bytes += width * height * 4
			if width == 1 and height == 1:
				break
			width = maxi(1, width >> 1)
			height = maxi(1, height >> 1)
		textures[resource.get_instance_id()] = bytes
	elif resource is PackedScene:
		var state: SceneState = resource.get_state()
		for index in state.get_node_count():
			_collect(state.get_node_instance(index), seen, textures)
			for prop in state.get_node_property_count(index):
				_collect(state.get_node_property_value(index, prop), seen, textures)
	elif resource is Mesh:
		for surface in resource.get_surface_count():
			_collect(resource.surface_get_material(surface), seen, textures)
	elif resource is Material:
		_collect(resource.next_pass, seen, textures)
		if resource is BaseMaterial3D:
			for slot in BaseMaterial3D.TEXTURE_MAX:
				_collect(resource.get_texture(slot), seen, textures)
			var response: Variant = resource.get_meta("pokeaether_material_response", {})
			if response is Dictionary:
				_collect(response.get("endpoint_0"), seen, textures)
				_collect(response.get("endpoint_1"), seen, textures)
		elif resource is ShaderMaterial:
			for prop in resource.get_property_list():
				if str(prop.name).begins_with("shader_parameter/"):
					_collect(resource.get(prop.name), seen, textures)
