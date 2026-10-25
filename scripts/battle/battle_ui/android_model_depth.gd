extends RefCounted
## Mobile has no opaque depth prepass for alpha-prepass materials. Draw model
## cutouts in its opaque pass instead, keeping texture and vertex alpha masking.

static func supported(android: bool = OS.has_feature("android"), renderer: String = RenderingServer.get_current_rendering_method()) -> bool:
	return android and renderer == "mobile"

static func apply(actor: Node, android_mobile: bool = supported()) -> int:
	if not android_mobile:
		return 0
	var materials: Dictionary = {}
	var nodes: Array[Node] = [actor]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		nodes.append_array(node.get_children())
		if not node is MeshInstance3D or node.mesh == null:
			continue
		for surface in node.mesh.get_surface_count():
			var original: Material = node.get_active_material(surface)
			if not original is StandardMaterial3D or original.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				continue
			if original.no_depth_test or original.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED:
				continue
			if not materials.has(original):
				var material := original.duplicate(false) as StandardMaterial3D
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				material.alpha_scissor_threshold = original.alpha_scissor_threshold
				materials[original] = material
			if node.material_override != null:
				node.material_override = materials[original]
			else:
				node.set_surface_override_material(surface, materials[original])
	return materials.size()
