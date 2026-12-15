extends SceneTree
## Offline Android login + settings. Never contacts authentication or news.
const Advice := preload("res://scripts/services/android_hardware_advice.gd")
var failures := 0

func _init() -> void:
	if OS.get_name() != "Android":
		ProjectSettings.set_setting("_custom_features", "android,android_3d_experimental")
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _write(path: String, data: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)
	file.close()

func _policy() -> void:
	var device := {"memory_mib": 7800, "available_mib": 2100, "android_api": 33,
		"screen_width": 2340, "screen_height": 1080, "renderer": "mobile",
		"driver": "vulkan", "etc2": true, "gpu": "Adreno"}
	var frames: Array[int] = []
	frames.resize(Advice.SAMPLES)
	frames.fill(16667)
	_check(Advice.evaluate(device, frames, 60).profile == "quality", "Healthy device")
	# A fast login on a host GPU must still respect the phone's memory tier.
	var tiers := {3072: "performance", 4096: "performance", 6144: "balanced", 8192: "quality"}
	for mib in tiers:
		var hardware := device.merged({"memory_mib": mib}, true)
		_check(Advice.evaluate(hardware, frames, 60).profile == tiers[mib],
			"Full advice for %d MiB at 60 FPS" % mib)
	for key in device:
		var partial := device.duplicate()
		partial.erase(key)
		_check(Advice.ceiling(partial) == "performance", "Missing " + key)
	for change in [{"memory_mib": 3900}, {"available_mib": 450}, {"gpu": "SwiftShader"}, {"gpu": "unclassified"},
			{"etc2": false}, {"renderer": "gl_compatibility"}, {"android_api": 27}]:
		_check(Advice.ceiling(device.merged(change, true)) == "performance", "Conservative " + str(change))
	for change in [{"memory_mib": 5600}, {"screen_width": 3840}, {"android_api": 29}]:
		_check(Advice.ceiling(device.merged(change, true)) == "balanced", "Balanced " + str(change))
	frames.fill(33333)
	_check(Advice.evaluate(device, frames, 30).profile == "quality", "Respect 30 FPS pacing")
	_check(Advice.evaluate(device, frames, 60).profile == "performance", "Slow 60 FPS run")
	frames.fill(16667)
	frames[0] = 55000
	frames[1] = 52000
	_check(Advice.evaluate(device, frames, 60).profile == "performance", "Repeated stalls")
	_check(Advice.evaluate(device, [], 60).profile == "performance", "Incomplete run")

func _login() -> Control:
	var login: Control = load("res://scenes/interface/login_screen.tscn").instantiate()
	login.set_script(load("res://tests/fixtures/offline_visual_choice_login.gd"))
	root.add_child(login)
	return login

func _run() -> void:
	_policy()
	var settings := root.get_node("SettingsManager")
	var reporter := root.get_node("ClientCrashReportService")
	var localization := root.get_node("LocalizationManager")
	var previous_locale: String = localization.current_locale
	var saved := FileAccess.get_file_as_string(settings.SETTINGS_PATH)
	var old_fps := Engine.max_fps
	var old_recovery: bool = reporter.android_3d_recovered_this_session
	var old_pending: bool = reporter.android_3d_recovery_required
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.SETTINGS_PATH))
	settings.load_settings()
	if Advice.ceiling(Advice.inspect_device()) == "performance":
		_check(settings.active_android_profile == "performance" and settings.effective_android_fps() == 30
			and settings.battle_presentation_mode == "2d", "Fresh safe defaults")
	var config := {"android_fps_limit": 60, "android_quality_preset": "high", "share_android_performance": false}
	_write(settings.SETTINGS_PATH, JSON.stringify(config))
	settings.load_settings()
	_check(settings.needs_android_advice() and settings.is_android_3d_experimental(), "Android onboarding pending")
	var login := _login()
	await process_frame
	await process_frame
	var dialog: Control = login.android_advice
	_check(dialog != null and dialog.confirm_button.disabled and login.battle_visual_choice == null, "Advice before battle choice")
	login._submit_login()
	login._on_continue_button_pressed()
	_check(login.android_advice == dialog and not login.is_loading, "Guard duplicate or bypass")
	for frame in 100:
		if not dialog.result.is_empty():
			break
		await process_frame
	var report := {"device": dialog.hardware, "first": dialog.result}
	_check(dialog.result.samples == Advice.SAMPLES and not dialog.confirm_button.disabled, "Full sample")
	for locale in ["en", "pt_BR", "zh_CN", "nl"]:
		localization.set_locale(locale)
		await process_frame
		_check(dialog.confirm_button.text == localization.text("ui.settings.android.advice.apply") and
			dialog.message_label.text.contains("2D") and not dialog.message_label.text.contains("{"), "Advice in " + locale)
	if OS.get_name() == "Android":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://android-advice-dialog.png")
		_check(dialog.hardware.memory_mib > 0 and dialog.hardware.available_mib > 0, "Android memory")
		_check(dialog.hardware.android_api > 0 and not dialog.hardware.gpu.is_empty(), "Android version and GPU")
	var tier: String = dialog.result.profile
	dialog.confirm_button.pressed.emit()
	settings.load_settings()
	_check(not settings.needs_android_advice() and not settings.needs_battle_visual_choice(), "Persist explicit 2D choice")
	_check(settings.active_android_profile == tier and settings.android_profile == "auto" and
		Engine.max_fps == settings.AndroidProfile.fps(tier) and settings.battle_presentation_mode == "2d", "Apply advice")
	_check(not settings.share_android_performance and not login._show_battle_visual_choice(), "No sharing, no repeat")
	login.free()
	await process_frame
	# Previous manual preferences, including 3D consent, survive manual setup.
	config.merge({"android_profile": "ultra", "android_fps_limit": 30, "battle_presentation_mode": "3d",
		"battle_visual_choice_version": 1, "android_visual_choice_version": 1, "battle_visual_choice_completed": true}, true)
	_write(settings.SETTINGS_PATH, JSON.stringify(config))
	settings.load_settings()
	login = _login()
	await process_frame
	await process_frame
	login.android_advice.cancel_button.pressed.emit()
	await process_frame
	var menu: Control = login.settings_menu
	_check(menu.visible and menu.tab_container.current_tab == 2, "Manual opens Graphics")
	_check(settings.android_profile == "ultra" and settings.battle_presentation_mode == "3d", "Preserve preferences")
	settings.set_android_profile("manual")
	settings.android_recommendation = "performance"
	menu._apply_settings_to_controls()
	_check(menu.android_profile_hint.text.contains(localization.text("ui.settings.android.advice.warning")), "Warn for 3D")
	settings.set_battle_presentation_mode("2d")
	menu._apply_settings_to_controls()
	_check(not settings.android_settings_heavy() and Engine.max_fps == 30, "Manual 2D at 30")
	menu.android_fps_options.item_selected.emit(1)
	_check(settings.android_settings_heavy(), "Warn for 60 FPS")
	menu.android_fps_options.item_selected.emit(0)
	if OS.get_name() == "Android":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://android-advice-menu.png")
	menu.android_retest_button.pressed.emit()
	dialog = menu.android_advice
	for frame in 100:
		if not dialog.result.is_empty():
			break
		await process_frame
	report["retest"] = dialog.result
	_check(dialog.result.samples == Advice.SAMPLES and dialog.result.cap == 30, "Full retest at 30 FPS")
	if OS.get_name() == "Android":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://android-advice-retest.png")
	dialog.cancel_button.pressed.emit()
	await process_frame
	_check(settings.android_profile == "manual" and settings.effective_android_quality() == "high" and Engine.max_fps == 30, "Cancel retest")
	settings.set_android_profile("quality")
	settings.set_android_fps_limit(60)
	settings.set_android_quality_preset("ultra")
	settings.set_android_battery_saver(true)
	_check(settings.finish_android_advice("balanced", true) and Engine.max_fps == 30, "Keep battery saver")
	settings.set_android_battery_saver(false)
	_check(Engine.max_fps == 60 and settings.effective_android_quality() == "low", "Follow accepted budgets")
	settings.set_battle_presentation_mode("3d")
	reporter.android_3d_recovery_required = true
	settings.load_settings()
	settings.load_settings()
	_check(settings.battle_presentation_mode == "2d" and settings.active_android_profile == "performance" and
		not settings.needs_android_advice() and not settings.needs_battle_visual_choice(), "Persistent safe recovery")
	login.free()
	_write(settings.SETTINGS_PATH, "{}")
	settings.load_settings()
	login = _login()
	await process_frame
	await process_frame
	login.android_advice._cancel()
	login.settings_menu.close()
	_check(login.battle_visual_choice != null and settings.needs_battle_visual_choice(), "Manual path still requires consent")
	if OS.get_name() == "Android":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://android-advice-choice.png")
	login.free()
	reporter.android_3d_recovery_required = old_pending
	reporter.android_3d_recovered_this_session = old_recovery
	localization.set_locale(previous_locale)
	_write(settings.SETTINGS_PATH, saved)
	settings.load_settings()
	Engine.max_fps = old_fps
	report["failures"] = failures
	_write("user://android-advice-details.json", JSON.stringify(report))
	print("ADVICE ", JSON.stringify(report))
	quit(1 if failures else 0)
