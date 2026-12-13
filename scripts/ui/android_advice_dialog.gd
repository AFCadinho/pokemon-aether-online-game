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
	_cap = Engine.max_fps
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
	var now := Time.get_ticks_usec()
	if _step == 0:
		_start = now
	elif _step > Advice.WARMUP:
		_intervals.append(now - _last)
	_last = now
	_step += 1
	_progress.queue_redraw()
	if _intervals.size() < Advice.SAMPLES and now - _start < Advice.TIMEOUT_US:
		return
	set_process(false)
	result = Advice.evaluate(hardware, _intervals, _cap)
	_progress.hide()
	confirm_button.disabled = false
	refresh_locale()
	confirm_button.grab_focus()

func _draw_progress() -> void:
	# Bounded 2D canvas workload. No texture downloads, readbacks or model loads.
	var cell := _progress.size / Vector2(64, 6)
	var fraction := float(_step) / (Advice.WARMUP + Advice.SAMPLES + 1)
	for x in 64:
		for y in 6:
			var color := COLOR_ACCENT if x < fraction * 64 else COLOR_BORDER
			color.a = 0.6 + 0.4 * sin(x * 0.18 + y * 0.6 - _step * 0.3)
			_progress.draw_rect(Rect2(Vector2(x, y) * cell, cell - Vector2.ONE), color)

func refresh_locale() -> void:
	var message := LocalizationManager.text(KEY + "testing")
	if not result.is_empty():
		message = LocalizationManager.text(KEY + "result", {
			"profile": LocalizationManager.text("ui.settings.android.profile." + result.profile),
			"fps": SettingsManager.AndroidProfile.fps(result.profile)})
		if SettingsManager.android_battery_saver:
			message += "\n" + LocalizationManager.text("ui.settings.android.profile.saving")
	configure(LocalizationManager.text(KEY + "title"), message, LocalizationManager.text(KEY + "apply"),
		LocalizationManager.text(KEY + "manual" if first_run else "common.cancel"))

func _confirm() -> void:
	if result.is_empty():
		return
	if not SettingsManager.finish_android_advice(result.profile, true):
		message_label.text = LocalizationManager.text("ui.visual_choice.save_error")
		return
	super._confirm()
	queue_free()

func _cancel() -> void:
	if first_run and not SettingsManager.finish_android_advice(result.get("profile", Advice.ceiling(hardware)), false):
		message_label.text = LocalizationManager.text("ui.visual_choice.save_error")
		return
	super._cancel()
	queue_free()
