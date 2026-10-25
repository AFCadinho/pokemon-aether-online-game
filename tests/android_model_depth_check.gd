extends SceneTree
const Depth = preload("res://scripts/battle/battle_ui/android_model_depth.gd")

func _init() -> void:
	_run.call_deferred()

func _mesh(material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = QuadMesh.new()
	node.mesh.surface_set_material(0, material)
	return node

func _run() -> void:
	assert(Depth.supported(true, "mobile"))
	assert(not Depth.supported(false, "mobile"))
	assert(not Depth.supported(true, "gl_compatibility"))
	assert(not Depth.supported(true, "forward_plus"))
	var original := StandardMaterial3D.new()
	original.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	original.vertex_color_use_as_albedo = true
	original.vertex_color_is_srgb = true
	original.cull_mode = BaseMaterial3D.CULL_DISABLED
	original.render_priority = 3
	original.alpha_scissor_threshold = .4
	var image := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color(1, 1, 1, 0))
	image.set_pixel(1, 0, Color.WHITE)
	original.albedo_texture = ImageTexture.create_from_image(image)
	var actor := Node3D.new()
	var a := _mesh(original)
	var b := _mesh(original)
	actor.add_child(a)
	actor.add_child(b)
	assert(Depth.apply(actor, false) == 0)
	assert(a.get_active_material(0) == original)
	assert(Depth.apply(actor, true) == 1)
	var adapted: StandardMaterial3D = a.get_active_material(0)
	assert(adapted != original and adapted == b.get_active_material(0))
	assert(a.mesh.surface_get_material(0) == original)
	assert(original.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS)
	assert(adapted.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	assert(adapted.albedo_texture == original.albedo_texture)
	assert(adapted.vertex_color_use_as_albedo and adapted.vertex_color_is_srgb)
	assert(adapted.cull_mode == original.cull_mode and adapted.render_priority == 3)
	assert(is_equal_approx(adapted.alpha_scissor_threshold, .4))
	assert(Depth.apply(actor, true) == 0)
	var other_actor := _mesh(original)
	other_actor.material_override = original
	assert(Depth.apply(other_actor, true) == 1)
	assert(other_actor.material_override != original)
	assert(other_actor.material_override != adapted)
	for mode in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
		var untouched := StandardMaterial3D.new()
		untouched.transparency = mode
		var node := _mesh(untouched)
		assert(Depth.apply(node, true) == 0 and node.get_active_material(0) == untouched)
		node.free()
	for disable_depth_test in [true, false]:
		var effect := original.duplicate(false) as StandardMaterial3D
		effect.no_depth_test = disable_depth_test
		if not disable_depth_test:
			effect.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var node := _mesh(effect)
		assert(Depth.apply(node, true) == 0 and node.get_active_material(0) == effect)
		node.free()
	actor.free()
	other_actor.free()
	print("ANDROID_MODEL_DEPTH_OK platform guard, private/shared materials, texture/vertex cutouts, authored effects")
	quit()
