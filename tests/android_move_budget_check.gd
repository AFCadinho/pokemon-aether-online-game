extends SceneTree
## Offline fixed-clock samples of the real factory, without actors, arena or audio.
const MOVES := ["flamethrower", "thunderbolt", "rockslide", "dracometeor",
	"icebeam", "bubblebeam", "surf", "blizzard", "leafstorm", "hyperbeam"]
const POINTS := {"source": Vector3(-2,1,0), "target": Vector3(2,1,0), "radius": 0.8,
	"actor_center": Vector3(-2,1,0), "actor_radius": 0.8, "actor_ground": Vector3(-2,0,0),
	"target_ground": Vector3(2,0,0), "field": {"center": Vector3.ZERO, "radius": 5.8}}
const TIMING := {"frames": 120.0, "launch_frame": 24.0, "impact_frame": 72.0}
var stage: Node
var world: Node3D
var camera: Camera3D
var failures := 0

func _init() -> void:
	if OS.get_name() != "Android":
		ProjectSettings.set_setting("_custom_features", "android,android_3d_experimental")
	_run.call_deferred()

func _run() -> void:
	stage = load("res://scripts/battle/battle_ui/experimental_battle_3d.gd").new()
	stage.sync_move_art("3d")
	var view := SubViewport.new()
	view.size = Vector2i(320,180)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	world = Node3D.new()
	view.add_child(world)
	camera = Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(0,4,8)
	camera.look_at(Vector3(0,1,0))
	camera.current = true
	await process_frame
	var report := {}
	for preset in ["low","ultra"]:
		stage.quality_preset = preset
		var results := {}
		for key in MOVES:
			var first := await _cast(key)
			var repeat := await _cast(key)
			if first.samples != repeat.samples or first.peak == 0:
				push_error("Missing or unstable effect " + key)
				failures += 1
			results[key] = [first, repeat]
			print("MOVE_BUDGET ", preset, " ", key, " ", JSON.stringify(results[key]))
		report[preset] = results
	for key in MOVES:
		var low: int = report.low[key][0].peak
		var ultra: int = report.ultra[key][0].peak
		if low > ultra or (key not in ["surf", "hyperbeam"] and low == ultra):
			push_error("Unexpected Android detail " + key)
			failures += 1
	for preset in ["medium", "high"]:
		stage.quality_preset = preset
		var sample := await _cast("flamethrower")
		if (preset == "medium" and not (sample.peak > report.low.flamethrower[0].peak and sample.peak < report.ultra.flamethrower[0].peak)) \
				or (preset == "high" and sample.samples != report.ultra.flamethrower[0].samples):
			push_error("Unexpected detail " + preset)
			failures += 1
		report[preset] = {"flamethrower": [sample]}
	stage.sync_move_art("2d")
	view.free()
	stage.free()
	var file := FileAccess.open("user://android-move-budget-details.json", FileAccess.WRITE)
	report.failures = failures
	file.store_string(JSON.stringify(report))
	file.close()
	print("MOVE_BUDGET_DONE failures=", failures)
	quit(1 if failures else 0)

func _cast(key: String) -> Dictionary:
	var before: Array = stage._blocking_pipelines()
	var clock := {"t":0.0}
	var tick := Time.get_ticks_usec()
	var effect: Node3D = stage.new_move_effect(key)
	world.add_child(effect)
	effect.view_camera = camera
	effect.start(key, TIMING, {"show_impact":true}, func(): return clock.t,
		func(): return POINTS, func(): return true)
	effect.set_process(false)
	var result := {"setup_us": Time.get_ticks_usec()-tick, "samples":[], "peak":0, "cpu_us":0}
	for t in [0.18, 0.53, 0.89, 1.18, 1.24, 1.36, 1.52, 1.77]:
		clock.t = t
		tick = Time.get_ticks_usec()
		effect._process(0.0)
		result.cpu_us += Time.get_ticks_usec()-tick
		result.samples.append(effect.cursor)
		result.peak = maxi(result.peak, effect.cursor)
		await process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
	var after: Array = stage._blocking_pipelines()
	for index in after.size():
		after[index] -= before[index]
	result.pipelines = after
	effect.cancel()
	await process_frame
	return result
