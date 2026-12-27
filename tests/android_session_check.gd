extends SceneTree
## Offline diagnostic. The long frame stream is accelerated, not a gameplay soak.
const Policy := preload("res://scripts/services/android_session_policy.gd")
var failures := 0
var report := {}

class TestWorld extends Node:
	var is_in_battle := false
	var is_loading_map := false
	var is_moving := false
	var player := self

func _init() -> void:
	if OS.get_name() != "Android":
		ProjectSettings.set_setting("_custom_features", "android,android_3d_experimental")
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _frames(policy: Policy, count: int, duration: int, target := 60) -> void:
	for i in count:
		policy.record_frame(duration, target)

func _policy_checks() -> void:
	var policy := Policy.new()
	for i in 4:
		_frames(policy, 180, 16667)
		policy.record_frame(2_000_000, 60)
	_check(not policy.reduced(), "Isolated stalls")
	_frames(policy, 200, 50000)
	_check(not policy.reduced(), "Two slow windows are transient")
	policy.interrupt()
	_frames(policy, 200, 50000)
	_check(not policy.reduced(), "Background breaks consecutive slow windows")
	_frames(policy, 100, 50000)
	_check(policy.slow and policy.gameplay_fps(60) == 60, "FPS pressure reduces visuals")
	_frames(policy, 10500, 16667)
	_check(policy.slow, "Early recovery blocked")
	_frames(policy, 300, 16667)
	_check(not policy.slow, "Recovery after three minutes")
	_frames(policy, 300, 50000, 30)
	_check(policy.slow, "30 FPS overload")
	var heat := Policy.new()
	heat.sample_power(1, false)
	_check(heat.reduced() and heat.raster_scale() == 0.9 and heat.gameplay_fps(60) == 60, "Light reduces raster before FPS")
	heat.sample_power(2, false)
	_check(heat.raster_scale() == 0.8 and not heat.hot and heat.gameplay_fps(60) == 60, "Moderate prevents further load")
	for i in 6:
		heat.sample_power(2, false)
	_check(heat.gameplay_fps(60) == 30, "Persistent moderate heat still limits FPS")
	var history := Policy.new()
	for i in 23:
		history._learn_window(true, false)
	_check(not history.cautious_start, "Do not learn transient pressure")
	history._learn_window(true, false)
	_check(history.cautious_start, "Remember prolonged pressure")
	for i in Policy.RECOVERY_WINDOWS:
		history._learn_window(false, true)
	_check(not history.cautious_start, "Stable battle clears caution")
	policy.sample_power(3, false)
	_check(not policy.hot, "Ignore a single severe reading")
	policy.sample_power(3, false)
	_check(policy.hot and policy.gameplay_fps(60) == 30, "Sustained severe")
	for i in Policy.RECOVERY_WINDOWS - 1:
		policy.sample_power(1, false)
	_check(policy.hot, "Keep thermal limit through short recovery")
	policy.sample_power(1, false)
	_check(not policy.hot and policy.slow, "Independent pressure sources")
	_check(policy.thermal_level == 2, "Recover one level at a time")
	for level in [1, 0]:
		for i in Policy.RECOVERY_WINDOWS:
			policy.sample_power(0, false)
		_check(policy.thermal_level == level, "Gradual cooldown")
	_frames(policy, 5400, 33334, 30)
	_check(not policy.reduced(), "30 FPS recovery")
	policy.sample_power(4, false)
	_check(policy.hot, "Critical bypasses delay")
	for i in 3 * Policy.RECOVERY_WINDOWS:
		policy.sample_power(-1, false)
	_check(not policy.reduced(), "Unavailable sensor cannot latch")
	policy.sample_power(-1, true)
	_check(policy.reduced() and policy.gameplay_fps(60) == 30, "System power saver")
	policy.sample_power(-1, false)
	var before := Performance.get_monitor(Performance.MEMORY_STATIC)
	_frames(policy, 108000, 16667)
	report.simulated_frames = 108000
	report.static_delta_bytes = Performance.get_monitor(Performance.MEMORY_STATIC) - before
	# Process-wide memory includes unrelated resource workers. Assert the policy bounds directly.
	_check(not policy.reduced() and policy._elapsed < Policy.WINDOW_USEC and policy._frames < 300 and policy._good_windows == Policy.RECOVERY_WINDOWS, "Bounded frame history over 30 simulated minutes")

func _write(path: String, data: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)
	file.close()

func _history_checks(settings: Node, session: Node) -> void:
	var existed := FileAccess.file_exists(session.HISTORY)
	if existed:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(session.HISTORY))
	# The preceding Android-only idle sample runs with battery saver enabled.
	# Learning belongs to an unrestricted 60 FPS session.
	settings.set_android_battery_saver(false)
	_check(settings.finish_android_advice("quality", true, "medium", 60), "Measured automatic 60 FPS for learning")
	session._scene = session.Scene.BATTLE
	session._battle_3d = true
	# 48 FPS for two minutes is below the sustainable target.
	for i in 24 * 240:
		session._record_interval(20834)
	_check(FileAccess.file_exists(session.HISTORY), "Sustained battle pressure persists locally")
	settings.set_android_adaptive(false)
	_check(settings.android_raster_scale == 1.0, "Manual opt-out ignores history")
	settings.set_android_adaptive(true)
	_check(settings.android_raster_scale == 0.9 and not settings.android_reduced, "Reload 3D margin only")
	settings.set_android_profile("manual")
	_check(settings.android_raster_scale == 1.0, "Manual preset keeps its own raster")
	settings.set_android_profile("auto")
	for i in 36 * 300:
		session._record_interval(16667)
	_check(settings.android_raster_scale == 1.0 and not FileAccess.file_exists(session.HISTORY), "Stable play clears history")
	if existed:
		_write(session.HISTORY, "")

func _run() -> void:
	# Allow asynchronous startup work to settle before measuring the frame loop.
	await create_timer(3.0).timeout
	_policy_checks()
	var settings := root.get_node("SettingsManager")
	var saved := FileAccess.get_file_as_string(settings.SETTINGS_PATH)
	var legacy: Dictionary = JSON.parse_string(saved)
	legacy.erase("android_adaptive")
	legacy.android_battery_saver = false
	legacy.android_profile = "ultra"
	legacy.android_override_fps = false
	legacy.android_override_quality = false
	legacy.share_android_performance = false
	_write(settings.SETTINGS_PATH, JSON.stringify(legacy))
	settings.load_settings()
	var session: Node = settings.android_session
	_check(not settings.android_adaptive and not session.is_processing(), "Opt-in for existing installations")
	settings.set_android_profile("auto")
	_check(settings.android_adaptive and session.is_processing(), "Automatic profile enables thermal control")
	settings.set_android_adaptive(false)
	settings.load_settings()
	_check(not settings.android_adaptive, "Explicit opt-out survives reload")
	settings.set_android_profile("ultra")
	var menu: Node = load("res://scenes/interface/settings/settings_menu.tscn").instantiate()
	root.add_child(menu)
	menu._apply_settings_to_controls()
	menu.android_adaptive_toggle.button_pressed = true
	settings.load_settings()
	_check(session.is_processing() and settings.android_adaptive and not settings.share_android_performance, "Opt-in persists independently")
	menu.free()
	report.power = session.read_power()
	var weather: Node = load("res://scenes/world/weather/overworld_weather_controller.tscn").instantiate()
	root.add_child(weather)
	var stage: Node = load("res://scripts/battle/battle_ui/experimental_battle_3d.gd").new()
	var host := Control.new()
	root.add_child(host)
	host.add_child(stage)
	host.hide()
	_check(stage._hidden_on_android(), "Hidden stage suspends idle rendering")
	stage.warming_render = true
	_check(not stage._hidden_on_android(), "Warmup renders under cover")
	stage.warming_render = false
	host.show()
	stage.size = Vector2(1280, 720)
	stage.viewport = SubViewport.new()
	stage.add_child(stage.viewport)
	stage._sync_render_size()
	var full: Vector2i = stage.viewport.size
	var previous := FileAccess.get_file_as_string(settings.SETTINGS_PATH)
	var arena := Node3D.new()
	stage.viewport.add_child(arena)
	var camera := Camera3D.new()
	arena.add_child(camera)
	var rain := preload("res://scripts/battle/battle_ui/weather_effect_3d.gd").new()
	arena.add_child(rain)
	rain.start("rain", arena, camera, Vector3.ZERO, Callable())
	session.policy.sample_power(1, false)
	session._apply()
	stage._sync_render_size()
	rain._process(0.1)
	_check(rain.field.multimesh.visible_instance_count == 210, "Reduce 3D rain")
	_check(stage.viewport.size == Policy.reduced_size(full, 0.9) and Engine.max_fps == 60 and weather.rain_particles.amount == 140, "Early light raster")
	session.policy.sample_power(2, false)
	session._apply()
	stage._sync_render_size()
	_check(stage.viewport.size == Policy.reduced_size(full) and Engine.max_fps == 60, "Moderate raster")
	session.policy.sample_power(4, false)
	session._apply()
	stage._sync_render_size()
	report.full = str(full)
	report.reduced = str(stage.viewport.size)
	_check(stage.viewport.size == settings.AndroidQuality.dimensions(Policy.reduced_size(full), "low") and settings.get_battle_quality_preset() == "low" and stage.size == Vector2(1280, 720), "Only raster dimensions change")
	_check(Engine.max_fps == 30 and weather.rain_particles.amount == 140 and settings.active_android_profile == "ultra", "Temporary budget")
	_check(FileAccess.get_file_as_string(settings.SETTINGS_PATH) == previous, "Runtime never saves a downgrade")
	settings.set_android_adaptive(false)
	stage._sync_render_size()
	_check(stage.viewport.size == full and weather.rain_particles.amount == 560 and Engine.max_fps == 60, "Opt-out restores immediately")
	rain._process(0.1)
	_check(rain.field.multimesh.visible_instance_count == 420, "Restore 3D rain")
	host.free()
	weather.free()
	var preview := preload("res://scripts/ui/pokedex_model_preview.gd").new()
	var holder := Control.new()
	root.add_child(holder)
	holder.add_child(preview)
	preview._ensure_viewport()
	holder.hide()
	_check(preview.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED and not preview.world.can_process(), "Ancestor hides preview rendering and animations")
	holder.show()
	_check(preview.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS and preview.world.can_process(), "Preview resumes when shown")
	holder.free()
	var pool := preload("res://scripts/battle/arenas/shared/environment_pool.gd").new()
	root.add_child(pool)
	pool.borrower = weakref(session)
	pool.discard_when_unused()
	_check(not pool.is_queued_for_deletion(), "Memory pressure protects the active arena")
	pool.release(session)
	_check(pool.is_queued_for_deletion(), "Discard the arena after its borrower finishes")
	var rendering := RenderingServer.render_loop_enabled
	session._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(RenderingServer.render_loop_enabled == rendering, "Focus loss alone leaves visible dialogs rendering")
	session._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	session._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(not RenderingServer.render_loop_enabled, "Paused app stops rendering")
	settings.set_android_battery_saver(true)
	session._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check(RenderingServer.render_loop_enabled == rendering, "Restore original rendering state once")
	_check(Engine.max_fps == 10 and not session.is_processing(), "Still unfocused after resume")
	session._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	RenderingServer.render_loop_enabled = false
	session._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	session._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check(not RenderingServer.render_loop_enabled, "Preserve an external render suspension")
	RenderingServer.render_loop_enabled = rendering
	_check(Engine.max_fps == 30 and session.is_processing(), "Restore current preference on focus")
	var world := TestWorld.new()
	root.add_child(world)
	world.add_to_group("world")
	var now := Time.get_ticks_usec()
	session._update_scene(now)
	session._update_scene(now + Policy.IDLE_USEC)
	_check(session.idle and Engine.max_fps == 15, "Stationary saver")
	session._input(InputEventScreenTouch.new())
	_check(not session.idle and Engine.max_fps == 30, "Touch wakes immediately")
	world.is_moving = true
	session._update_scene(now + 2 * Policy.IDLE_USEC)
	_check(not session.idle, "Movement prevents idle")
	world.is_moving = false
	world.is_in_battle = true
	session._update_scene(now + 3 * Policy.IDLE_USEC)
	session._update_scene(now + 5 * Policy.IDLE_USEC)
	_check(not session.idle, "No idle in battle")
	world.is_in_battle = false
	settings.set_android_battery_saver(false)
	settings.set_android_adaptive(true)
	session._update_scene(now)
	session._update_scene(now + Policy.IDLE_USEC)
	_check(session.idle and Engine.max_fps == 15, "Adaptive stationary budget")
	session._input(InputEventScreenTouch.new())
	_check(Engine.max_fps == 60, "Wake to gameplay")
	var panel := Control.new()
	root.add_child(panel)
	var overlay = load("res://scripts/ui/ui_overlay.gd").new()
	overlay._track_movement_blocking_ui_panel(panel)
	_check(panel.is_in_group("performance_menu"), "World menu registered")
	session._update_scene(now)
	_check(Engine.max_fps == 30, "Menu budget")
	session._update_scene(now + Policy.IDLE_USEC)
	_check(Engine.max_fps == 15, "Idle menu")
	panel.free()
	overlay.free()
	menu = load("res://scenes/interface/settings/settings_menu.tscn").instantiate()
	root.add_child(menu)
	session._next_scene = Time.get_ticks_usec() + 500000
	menu.show()
	_check(session._next_scene == 0, "Opening settings schedules a scene update")
	session._process(0.0)
	menu.hide()
	_check(session._next_scene == 0, "Closing settings schedules a scene update")
	session._process(0.0)
	_check(Engine.max_fps == 60, "Return to gameplay by the next frame")
	menu.free()
	world.is_loading_map = true
	session._update_scene(now + 2 * Policy.IDLE_USEC)
	_check(not session.idle and Engine.max_fps == 60, "No idle on map load")
	if OS.get_name() == "Android":
		world.is_loading_map = false
		settings.set_android_battery_saver(true)
		print("SESSION_LIVE ", report.power)
		var start := Time.get_ticks_msec()
		report.samples = []
		for i in 5:
			while Time.get_ticks_msec() - start < (i + 1) * 15000:
				await process_frame
			report.samples.append({"limit": Engine.max_fps, "idle": session.idle, "static": Performance.get_monitor(Performance.MEMORY_STATIC)})
			print("SESSION_SAMPLE ", report.samples.back())
	world.free()
	_history_checks(settings, session)
	_write(settings.SETTINGS_PATH, saved)
	settings.load_settings()
	report.failures = failures
	_write("user://android-session-details.json", JSON.stringify(report))
	print("SESSION ", JSON.stringify(report))
	quit(1 if failures else 0)
