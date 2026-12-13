extends Node
const BattleQuality := preload("res://scripts/services/battle_quality_policy.gd")
var quality_preset := "ultra"
## One world-session-owned pair of arena passes. Never stores battle state.
const Catalog = preload("res://scripts/battle/arenas/arena_catalog.gd")
const Response = preload("res://scripts/battle/battle_ui/material_response.gd")
const GrassOrder = preload("res://scripts/battle/arenas/shared/android_grass_draw_order.gd")
static var current: WeakRef
var arena_id := "forest"
var passes: Array[Dictionary] = []
var ready_for_battle := false
var failed := false
var borrower: WeakRef
var phase := 0
var started := 0
var preparation_ms := 0
var render_size := Vector2i(1152,648)
var quiet_frames := 0
var last_pipelines: Array = []
var memory_before := 0.0
var retained_render_bytes := 0.0
var discard_requested := false
var grass_order_prepared := false
var grass_order_preparation_ms := 0

static func allows_grass_order(android: bool, experimental: bool, mobile: bool, diagnostic: bool) -> bool:
	return android and experimental and mobile and not diagnostic

func prepare_grass_order(camera: Camera3D) -> void:
	if grass_order_prepared or arena_id != "forest" or passes.is_empty() or camera == null:
		return
	if not allows_grass_order(OS.has_feature("android"), OS.has_feature("android_3d_experimental"), RenderingServer.get_current_rendering_method() == "mobile", OS.has_feature("android_gpu_isolation")):
		return
	grass_order_prepared = true
	var began := Time.get_ticks_msec()
	var batches := 0
	var instances := 0
	for grass: Node in passes[0].arena.find_children("SharedForestGrass", "", true, false):
		for child in grass.get_children():
			if not child is MultiMeshInstance3D or not child.material_override is ShaderMaterial:
				continue
			var shader: Shader = child.material_override.shader
			# Only the authored opaque cutout. Transparent/instance-ID shaders
			# would attach meaning to order and must retain their original buffers.
			if shader == null or not shader.code.contains("ALPHA_SCISSOR_THRESHOLD = alpha_threshold;") or shader.code.contains("INSTANCE_ID") or not shader.code.contains("depth_draw_opaque"):
				continue
			child.multimesh = GrassOrder.ordered(child.multimesh, child.to_local(camera.global_position))
			batches += 1
			instances += child.multimesh.instance_count
	grass_order_preparation_ms = Time.get_ticks_msec() - began
	if OS.has_feature("android_3d_performance_probe"):
		print("ANDROID_3D_GRASS_ORDER ms=", grass_order_preparation_ms, " batches=", batches, " instances=", instances)

func discard_when_unused() -> void:
	# An Android player can return to 2D while the current battle still owns us.
	# Release the viewports after that borrower has finished, never underneath it.
	discard_requested = true
	if borrower == null or borrower.get_ref() == null:
		queue_free()

static func get_current() -> Node:
	var pool: Node = current.get_ref() if current != null else null
	return pool if pool != null and not pool.is_queued_for_deletion() else null

static func prepare(owner_node: Node, manifest: String, dimensions: Vector2i, requested_arena := "forest") -> Node:
	var settings := owner_node.get_node_or_null("/root/SettingsManager")
	var preset: String = settings.get_battle_quality_preset() if settings != null else "ultra"
	var existing := get_current()
	if existing != null and existing.get_parent() == owner_node:
		if existing.arena_id == requested_arena and existing.quality_preset == preset and not existing.discard_requested:
			existing.discard_requested = false
			return existing
		if existing.borrower != null and existing.borrower.get_ref() != null:
			return null
		existing.queue_free()
	if Catalog.uses_forest_assets(requested_arena) and not Catalog.prepare_forest(manifest).is_empty():
		return null
	var pool := new()
	pool.name = "ForestEnvironmentPool"
	pool.arena_id = requested_arena
	pool.quality_preset = preset
	pool.render_size = BattleQuality.dimensions(dimensions, preset, OS.has_feature("android"))
	pool.started = Time.get_ticks_msec()
	pool.memory_before = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	pool.process_mode = Node.PROCESS_MODE_ALWAYS
	current = weakref(pool)
	owner_node.add_child(pool)
	return pool

func _process(_delta: float) -> void:
	if failed or ready_for_battle:
		return
	if Time.get_ticks_msec()-started > 120000:
		failed = true
		for pass_data in passes:
			pass_data.viewport.queue_free()
		passes.clear()
		return
	if Catalog.uses_forest_assets(arena_id) and not Catalog.forest_ready():
		failed = not Catalog.forest_error.is_empty() or Time.get_ticks_msec()-started > 120000
		return
	if passes.size() < 2:
		passes.append(_build_pass(passes.size() == 1))
		phase += 1
		return # Spread mesh assembly over two frames, outside the battle.
	var sample := [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)]
	quiet_frames = quiet_frames + 1 if sample == last_pipelines else 0
	last_pipelines = sample
	if quiet_frames < 8:
		return
	ready_for_battle = true
	phase += 1
	preparation_ms = Time.get_ticks_msec()-started
	retained_render_bytes = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)-memory_before
	_suspend()
	print("FOREST_ENVIRONMENT_READY ms=",preparation_ms," render_memory_delta=",retained_render_bytes)

func _build_pass(light_pass: bool) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	BattleQuality.apply_viewport(viewport, quality_preset)
	viewport.use_hdr_2d = light_pass
	viewport.transparent_bg = light_pass
	viewport.size = render_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.set_meta("pooled_forest_environment",true)
	add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("b4cad6")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.add_child(environment)
	Response.apply_neutral_lighting(world)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	for child in world.get_children():
		if child is DirectionalLight3D:
			child.shadow_blur = 2.0/3.0
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Catalog.camera_home(arena_id)
	camera.fov = 48
	camera.look_at(Catalog.camera_target(arena_id))
	camera.current = true
	var arena := Catalog.build(arena_id, world, camera, quality_preset, light_pass)
	var outdoor := arena.get_node_or_null("OutdoorLighting")
	if outdoor != null:
		outdoor.irradiance_only = light_pass
	world.add_child(arena)
	if light_pass and OS.has_feature("android") and OS.has_feature("android_3d_experimental") and not OS.has_feature("android_3d_full_response_scene"):
		_response_shadow_geometry(arena)
	BattleQuality.apply_lights(world, quality_preset)
	return {"viewport":viewport,"world":world,"camera":camera,"arena":arena,"base":world.get_children()}

static func _response_shadow_geometry(node: Node) -> void:
	# Only actor pixels are sampled from the irradiance texture. Keep scenery
	# in its shadow maps, without drawing its colour a second time. Grass is
	# authored as a non-caster. Zero layers affect only that geometry, so a
	# non-caster parent cannot accidentally hide a casting child. Double-sided
	# casters retain their mode: SHADOWS_ONLY cannot express double-sided casting.
	if node is GeometryInstance3D:
		if node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			node.layers = 0
		elif node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for child in node.get_children():
		_response_shadow_geometry(child)

func acquire(client: Node) -> Dictionary:
	if not ready_for_battle or (borrower != null and borrower.get_ref() != null):
		return {}
	borrower = weakref(client)
	for pass_data in passes:
		pass_data.world.process_mode = Node.PROCESS_MODE_INHERIT
		pass_data.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return {"main":passes[0],"response":passes[1]}

func release(client: Node) -> void:
	if borrower == null or borrower.get_ref() != client:
		return
	for pass_data in passes:
		for child in pass_data.world.get_children():
			if child not in pass_data.base:
				child.free()
	borrower = null
	_suspend()
	if discard_requested:
		queue_free()

func _suspend() -> void:
	for pass_data in passes:
		pass_data.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		pass_data.world.process_mode = Node.PROCESS_MODE_DISABLED
