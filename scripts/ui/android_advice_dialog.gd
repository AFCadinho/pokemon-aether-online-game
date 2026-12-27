extends "res://scripts/ui/aether_confirmation_dialog.gd"
const Advice := preload("res://scripts/services/android_hardware_advice.gd")
const KEY := "ui.settings.android.advice."

var hardware: Dictionary
var result := {}
var first_run := false
var _intervals: Array[int] = []
var _step := 0
var _start := 0
var _last := 0
var _progress := Control.new()
var _cap := 0
var _baseline := {}
var _pending := []
var _preset := ""
var _passes: Array[SubViewport] = []
var _scene: Node3D
const Quality := preload("res://scripts/services/android_quality_policy.gd")

func _ready() -> void:
	super._ready()
	set_process(false)
	name = "AndroidAdviceDialog"
	close_button.hide()
	_progress.custom_minimum_size.y = 36
	_progress.draw.connect(_draw_progress)
	add_custom_control(_progress)

func start(onboarding: bool) -> void:
	first_run = onboarding
	hardware = Advice.inspect_device()
	_begin_sample(30)
	confirm_button.disabled = true
	refresh_locale()
	popup_centered(Vector2i(640, 275))
	cancel_button.grab_focus.call_deferred()
	set_process(true)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		# Do not count time spent in the background as a stalled frame.
		_step = 0
		_intervals.clear()

func _process(_delta: float) -> void:
	# A visible system dialog can leave the game rendering at the background cap.
	if not SettingsManager.android_session.foreground():
		return
	if _scene:
		_scene.rotate_y(0.025)
	var now := Time.get_ticks_usec()
	if _step == 0:
		_start = now
	elif _step > Advice.WARMUP:
		_intervals.append(now - _last)
	_last = now
	_step += 1
	_progress.queue_redraw()
	var timed_out := now - _start >= Advice.TIMEOUT_US
	if _intervals.size() < _sample_count() and not timed_out:
		return
	if _baseline.is_empty():
		_baseline = Advice.evaluate(hardware, _intervals, _cap)
		_baseline.fps = 30
		_pending = Advice.candidates(hardware, _intervals, _cap, SettingsManager.is_android_3d_experimental())
	elif _cap == 60:
		# The 30 FPS choice is already safe. Never downgrade it for a failed promotion.
		if not timed_out and Advice.stable_3d(_intervals, 60) and _allow_fast_probe():
			_baseline.fps = 60
	elif not timed_out and Advice.stable_3d(_intervals, 30):
		_baseline.profile = "balanced" if _preset == "low" else "quality"
		_baseline.preset = _preset
		_pending.clear()
		if _preset == "medium" and _allow_fast_probe():
			# Keep both viewports, lights and raster unchanged for the second measurement.
			_begin_sample(60)
			return
	else:
		_baseline.profile = "performance"
	if not _pending.is_empty():
		_start_probe(_pending.pop_front())
		return
	set_process(false)
	_stop_probe()
	result = _baseline
	_progress.hide()
	confirm_button.disabled = false
	refresh_locale()
	confirm_button.grab_focus()

func _allow_fast_probe() -> bool:
	if SettingsManager.android_battery_saver or SettingsManager.android_session.policy.reduced():
		return false
	var power := SettingsManager.AndroidSession.read_power()
	return not power.saver and power.thermal < 1

func _sample_count() -> int:
	return Advice.FAST_SAMPLES if _cap == 60 else Advice.SAMPLES

func _begin_sample(fps: int) -> void:
	_cap = fps
	_step = 0
	_intervals.clear()
	SettingsManager.android_session.set_probe_limit(fps)

func _start_probe(preset: String) -> void:
	_preset = preset
	_begin_sample(30)
	if _passes.is_empty():
		# Two offscreen passes share a private world. No model packs or GPU readbacks.
		var world := World3D.new()
		for index in 2:
			var view := SubViewport.new()
			view.world_3d = world
			view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			add_child(view)
			_passes.append(view)
			var camera := Camera3D.new()
			camera.position.z = 6.0
			view.add_child(camera)
		_scene = Node3D.new()
		_passes[0].add_child(_scene)
		var light := DirectionalLight3D.new()
		light.shadow_enabled = true
		light.rotation_degrees = Vector3(-45, -30, 0)
		_scene.add_child(light)
		var mesh := SphereMesh.new()
		mesh.radial_segments = 32
		mesh.rings = 16
		mesh.height = 1.0
		for i in 96:
			var actor := MeshInstance3D.new()
			actor.mesh = mesh
			actor.position = Vector3(i % 8 - 3.5, (i / 8) % 4 - 1.5, i / 32 - 1)
			_scene.add_child(actor)
	var screen := Vector2i(hardware.screen_width, hardware.screen_height)
	for view in _passes:
		view.size = Quality.dimensions(screen, preset)
		Quality.apply_viewport(view, preset)
	Quality.apply_lights(_scene, preset)

func _stop_probe() -> void:
	if is_instance_valid(SettingsManager.android_session) and _cap > 0:
		SettingsManager.android_session.set_probe_limit(0)
		_cap = 0
	for view in _passes:
		view.queue_free()
	_passes.clear()
	_scene = null

func _exit_tree() -> void:
	_stop_probe()

func _draw_progress() -> void:
	# Bounded 2D canvas workload. No texture downloads, readbacks or model loads.
	var cell := _progress.size / Vector2(64, 6)
	var fraction := float(_step) / (Advice.WARMUP + _sample_count() + 1)
	for x in 64:
		for y in 6:
			var color := COLOR_ACCENT if x < fraction * 64 else COLOR_BORDER
			color.a = 0.6 + 0.4 * sin(x * 0.18 + y * 0.6 - _step * 0.3)
			_progress.draw_rect(Rect2(Vector2(x, y) * cell, cell - Vector2.ONE), color)

func refresh_locale() -> void:
	var message := LocalizationManager.text(KEY + "testing")
	if not result.is_empty():
		var mode := "2D"
		if result.has("preset"):
			mode = "3D · " + LocalizationManager.text("ui.settings.android.quality." + result.preset)
		message = LocalizationManager.text(KEY + "result", {
			"mode": mode,
			"profile": LocalizationManager.text("ui.settings.android.profile." + result.profile),
			"fps": result.fps})
		if result.has("preset"):
			message += "\n" + LocalizationManager.text(KEY + "downloads")
		if SettingsManager.android_battery_saver:
			message += "\n" + LocalizationManager.text("ui.settings.android.profile.saving")
	configure(LocalizationManager.text(KEY + "title"), message, LocalizationManager.text(KEY + "apply"),
		LocalizationManager.text(KEY + "manual" if first_run else "common.cancel"))

func _confirm() -> void:
	if result.is_empty():
		return
	if not SettingsManager.finish_android_advice(result.profile, true, result.get("preset", ""), result.fps):
		message_label.text = LocalizationManager.text("ui.visual_choice.save_error")
		return
	super._confirm()
	queue_free()

func _cancel() -> void:
	if first_run and not SettingsManager.finish_android_advice(result.get("profile", Advice.ceiling(hardware)), false):
		message_label.text = LocalizationManager.text("ui.visual_choice.save_error")
		return
	set_process(false)
	_stop_probe()
	super._cancel()
	queue_free()
