extends SceneTree
## GPU regression: Mobile alpha-prepass models must occlude their own triangles
## while both texture-alpha and vertex-alpha cutouts remain transparent.
const Depth = preload("res://scripts/battle/battle_ui/android_model_depth.gd")

func _init() -> void:
	_run.call_deferred()

func _quad(builder: SurfaceTool, left: float, right: float, bottom: float, top: float, z: float, color: Color, u: float) -> void:
	for point in [Vector2(left, bottom), Vector2(right, bottom), Vector2(right, top), Vector2(left, bottom), Vector2(right, top), Vector2(left, top)]:
		builder.set_color(color)
		builder.set_uv(Vector2(u, .5))
		builder.add_vertex(Vector3(point.x, point.y, z))

func _run() -> void:
	if RenderingServer.get_current_rendering_method() != "mobile" or DisplayServer.get_name() == "headless":
		push_error("Run with a GPU and --rendering-method mobile")
		quit(1)
		return
	create_timer(20).timeout.connect(func(): quit(1))
	var viewport := SubViewport.new()
	viewport.size = Vector2i(256, 256)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.0
	camera.position = Vector3(0, 0, 5)
	camera.look_at(Vector3.ZERO)
	var texture := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	texture.set_pixel(0, 0, Color(1, 1, 1, 0))
	texture.set_pixel(1, 0, Color.WHITE)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = ImageTexture.create_from_image(texture)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(builder, -1, 0, -1, 1, 1, Color.RED, .25) # Texture-alpha hole.
	_quad(builder, 0, 1, 0, 1, 1, Color(1, 0, 0, 0), .75) # Vertex-alpha hole.
	_quad(builder, 0, 1, -1, 0, 1, Color.RED, .75) # Opaque near surface.
	_quad(builder, -1, 1, -1, 1, 0, Color.BLUE, .75) # Far triangles drawn last.
	var actor := MeshInstance3D.new()
	actor.mesh = builder.commit()
	actor.material_override = material
	viewport.add_child(actor)
	for msaa in [Viewport.MSAA_DISABLED, Viewport.MSAA_4X]:
		viewport.msaa_3d = msaa
		actor.material_override = material
		var before := await _capture(viewport)
		var solid := camera.unproject_position(Vector3(.5, -.5, 1)).round()
		assert(before.get_pixelv(solid).b > .9, "Control must reproduce far triangles showing through the near surface")
		assert(Depth.apply(actor, true) == 1)
		var after := await _capture(viewport)
		assert(after.get_pixelv(solid).r > .9 and after.get_pixelv(solid).b < .1, "Near surface must hide far triangles")
		for point in [Vector3(-.5, 0, 1), Vector3(.5, .5, 1)]:
			var pixel := after.get_pixelv(camera.unproject_position(point).round())
			assert(pixel.b > .9 and pixel.r < .1, "Authored texture/vertex cutouts must reveal the far surface")
	viewport.free()
	print("ANDROID_MODEL_DEPTH_RENDER_OK Mobile self-occlusion, texture/vertex alpha, MSAA off/4x")
	quit()

func _capture(viewport: SubViewport) -> Image:
	for frame in 3: await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()
