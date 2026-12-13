extends SceneTree
## Offline arena budget. No model bundles, login or gameplay network calls.
const Pool := preload("res://scripts/battle/arenas/shared/environment_pool.gd")
const Catalog := preload("res://scripts/battle/arenas/arena_catalog.gd")
const Quality := preload("res://scripts/services/android_quality_policy.gd")
const Response := preload("res://scripts/battle/battle_ui/material_response.gd")
var failures := 0
var report := {}

func _init() -> void:
	if OS.get_name() != "Android":
		ProjectSettings.set_setting("_custom_features", "android,android_3d_experimental")
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _run() -> void:
	_check(OS.has_feature("android"), "Android feature required")
	_grass()
	_lighting()
	for arena in ["cave", "sea", "stadium"]:
		for preset in ["low", "ultra"]:
			await _sample(arena, preset)
	report.failures = failures
	var file := FileAccess.open("user://android-arena-quality-details.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print("ARENA_QUALITY ", JSON.stringify(report))
	quit(1 if failures else 0)

func _grass() -> void:
	# Production layout and transforms. Substitute a card to avoid downloading art.
	var field := preload("res://scripts/battle/arenas/generic/grassfield_arena.gd").new()
	var card := QuadMesh.new()
	var counts := {}
	var keys := {}
	for preset in ["low", "medium", "high", "ultra"]:
		field.android_quality = preset
		keys[preset] = field._grass_budget_key()
		var batches := field._make_grass_batches(card)
		var total := 0
		for batch in batches:
			total += batch.instance_count
		counts[preset] = total
	_check(counts.low > 0 and counts.low < counts.medium and counts.medium < counts.high and counts.high == counts.ultra, "Grass budgets")
	_check(keys.low != keys.medium and keys.medium != keys.high and keys.high == keys.ultra, "Separate sparse caches")
	field.android_quality = "low"
	field.grass_origin = Catalog.battle_origin("route_4_water")
	_check(field._grass_budget_key() != keys.low and field._grass_density(3, -1) == 14 and field._grass_density(-4, -1) == 0, "Shifted water origin")
	report["grass"] = counts

func _lighting() -> void:
	var pool := Pool.new()
	pool.set_process(false)
	pool.quality_preset = "low"
	pool.arena_id = "forest"
	root.add_child(pool)
	var response := pool._build_pass(true)
	_check(response.arena.find_children("*", "GeometryInstance3D", true, false).is_empty(), "No response terrain")
	_check(response.world.find_children("*", "DirectionalLight3D", true, false).size() == 4, "Forest skylight")
	var clock: Node = response.arena.get_node("OutdoorLighting")
	_check(clock._environment.sky == null, "Irradiance needs no second sky")
	clock.apply_seconds(43200)
	var sunlight: Light3D = response.world.find_children("*", "DirectionalLight3D", true, false)[0]
	var day := sunlight.light_energy
	clock.apply_seconds(0)
	_check(sunlight.light_energy < day and not sunlight.shadow_enabled, "Day and night in response")
	pool.free()
	# Non-pooled presenter must take the same fast path.
	var presenter := preload("res://scripts/battle/battle_ui/experimental_battle_3d.gd").new()
	presenter.arena_id = "cave"
	presenter.quality_preset = "low"
	var world := Node3D.new()
	var camera := Camera3D.new()
	world.add_child(camera)
	var rig := presenter.build_response_arena(world, camera)
	_check(rig.get_child_count() == 0, "Unpooled Low uses lighting only")
	rig.free()
	world.free()
	presenter.free()

func _sample(id: String, preset: String) -> void:
	var pool := Pool.new()
	pool.set_process(false)
	pool.quality_preset = preset
	pool.arena_id = id
	pool.render_size = Quality.dimensions(Vector2i(1280, 720), preset)
	root.add_child(pool)
	var key := id + "_" + preset
	var start := Time.get_ticks_usec()
	var main := pool._build_pass(false)
	var response := pool._build_pass(true)
	var row := {"build_us": Time.get_ticks_usec() - start, "width": pool.render_size.x, "height": pool.render_size.y}
	pool.passes.append(main)
	pool.passes.append(response)
	pool.ready_for_battle = true
	var lease := pool.acquire(root)
	_check(not lease.is_empty(), key + " lease")
	response.viewport.reparent(main.viewport)
	row.main_nodes = main.arena.find_children("*", "GeometryInstance3D", true, false).size()
	row.response_nodes = response.arena.find_children("*", "GeometryInstance3D", true, false).size()
	_check(row.main_nodes > 0 and (row.response_nodes == 0 if preset == "low" else row.response_nodes == row.main_nodes), key + " scenery")
	if id == "stadium":
		var audience: Node = main.arena.get_node("StadiumAudience")
		_check(audience.get_child_count() == (4 if preset == "low" else 97), key + " audience")
	if id == "sea":
		var main_clock: Node = main.arena.get_node("OutdoorLighting")
		var response_clock: Node = response.arena.get_node("OutdoorLighting")
		_check(main_clock._environment.sky != null and (response_clock._environment.sky == null) == (preset == "low"), "Sky budget")
		for clock in [main_clock, response_clock]:
			clock.set_process(false)
			clock.apply_seconds(43200)
		_check(main_clock._environment.ambient_light_color == response_clock._environment.ambient_light_color, "Matched daylight")
		_check(main.arena.has_node("ShallowWater") and main.arena.get_meta("surface_height") == 0.0, "Water contact")
	# Exercise the real two shaders with a plain probe at the battle origin.
	var material := StandardMaterial3D.new()
	var texture := GradientTexture1D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE])
	material.set_meta(Response.META, {"endpoint_0": texture, "endpoint_1": texture, "specular": 0.3})
	var shader_pair := Response.new()
	shader_pair.viewport = response.viewport
	for pass_data in [main, response]:
		var probe := MeshInstance3D.new()
		probe.mesh = SphereMesh.new()
		probe.position = Vector3.UP
		probe.material_override = shader_pair._material(material, pass_data == response, 0)
		pass_data.world.add_child(probe)
		_check(pass_data.camera.position == Catalog.camera_home(id), key + " camera")
		if preset == "low":
			for light in pass_data.world.find_children("*", "Light3D", true, false):
				_check(not light.shadow_enabled, key + " no shadow")
	shader_pair.free()
	if DisplayServer.get_name() != "headless":
		for frame in 15:
			await RenderingServer.frame_post_draw
		for pass_data in [main, response]:
			var view: SubViewport = pass_data.viewport
			var label := "main" if pass_data == main else "response"
			row[label + "_draws"] = view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			row[label + "_primitives"] = view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			var capture := view.get_texture().get_image()
			var point: Vector2i = pass_data.camera.unproject_position(Vector3.UP)
			_check(capture.get_pixelv(point).v > 0.05, key + " lit probe " + label)
			if label == "main":
				capture.save_png("user://arena-" + key + ".png")
	report[key] = row
	print("ARENA ", key, " ", row)
	pool.release(root)
	pool.free()
	await process_frame
