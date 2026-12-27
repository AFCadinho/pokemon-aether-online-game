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
	_check(Advice.candidates(device, frames, 60, false).is_empty(), "No 3D build")
	_check(Advice.candidates(device, frames, 60, true) == ["medium", "low"], "Normal quality")
	_check(Advice.candidates(device.merged({"memory_mib": 6144}, true), frames, 60, true) == ["low"], "Balanced")
	_check(Advice.candidates(device.merged({"memory_mib": 4000}, true), frames, 60, true).is_empty(), "Low RAM")
	_check(not Advice.stable_3d([], 30), "Probe timeout")
	var probe: Array[int] = []
	probe.resize(Advice.SAMPLES)
	probe.fill(33333)
	_check(Advice.stable_3d(probe, 30) and not Advice.stable_3d(probe, 60), "Stable 30 is sufficient for 3D only")
	probe.fill(38000)
	_check(not Advice.stable_3d(probe, 30), "Reject sustained misses at 30")
	probe.resize(Advice.FAST_SAMPLES)
	probe.fill(16667)
	_check(Advice.stable_3d(probe, 60), "Stable fast sample")
	probe[0] = 55000
	_check(not Advice.stable_3d(probe, 60), "Reject a long stall during promotion")
	probe.fill(16667)
	for i in 3: probe[i] = 24000
	_check(not Advice.stable_3d(probe, 60), "Reject inconsistent fast pacing")
	_check(Advice.automatic_fps("low", 60) == 30 and Advice.automatic_fps("medium", "60") == 30, "Reject unsafe or malformed saved caps")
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

func _sample(dialog: Control, micros: int) -> void:
	dialog._intervals.resize(dialog._sample_count())
	dialog._intervals.fill(micros)
	dialog._step = 0
	dialog._process(0.0)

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
	for frame in 200:
		if not dialog.result.is_empty():
			break
		await process_frame
	var report := {"device": dialog.hardware, "first": dialog.result}
	_check(dialog.result.samples == Advice.SAMPLES and not dialog.confirm_button.disabled, "Full sample")
	for locale in ["en", "pt_BR", "zh_CN", "nl"]:
		localization.set_locale(locale)
		await process_frame
		_check(dialog.confirm_button.text == localization.text("ui.settings.android.advice.apply") and
			dialog.message_label.text.contains("3D" if dialog.result.has("preset") else "2D") and not dialog.message_label.text.contains("{"), "Advice in " + locale)
	if OS.get_name() == "Android":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://android-advice-dialog.png")
		_check(dialog.hardware.memory_mib > 0 and dialog.hardware.available_mib > 0, "Android memory")
		_check(dialog.hardware.android_api > 0 and not dialog.hardware.gpu.is_empty(), "Android version and GPU")
	var tier: String = dialog.result.profile
	dialog.confirm_button.pressed.emit()
	settings.load_settings()
	_check(not settings.needs_android_advice() and not settings.needs_battle_visual_choice(), "Persist explicit choice")
	_check(settings.active_android_profile == tier and settings.android_profile == "auto" and
		settings.effective_android_fps() == report.first.fps and settings.battle_presentation_mode == ("3d" if report.first.has("preset") else "2d"), "Apply advice")
	_check(not settings.share_android_performance and not login._show_battle_visual_choice(), "No sharing, no repeat")
	login.free()
	await process_frame
	if OS.get_name() != "Android":
		var legacy := {"android_advice_seen": true, "android_advice_tier": "balanced",
			"android_profile": "auto", "battle_presentation_mode": "2d"}
		_write(settings.SETTINGS_PATH, JSON.stringify(legacy))
		settings.load_settings()
		_check(settings.needs_android_advice(), "Retest old automatic advice once")
		login = _login()
		await process_frame
		await process_frame
		dialog = login.android_advice
		dialog.hardware = {"memory_mib": 11000, "available_mib": 3200, "android_api": 35,
			"screen_width": 3120, "screen_height": 1440, "renderer": "mobile",
			"driver": "vulkan", "etc2": true, "gpu": "Adreno"}
		dialog.set_process(false)
		_sample(dialog, 16667)
		_check(dialog._preset == "medium" and dialog._passes.size() == 2, "Sustained quality ceiling")
		await process_frame
		await process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			for view in dialog._passes:
				_check(view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,
					Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) > 0, "Probe renders geometry")
		_check(Engine.max_fps == 30, "Medium starts at 30")
		_sample(dialog, 45000)
		_check(dialog._preset == "low" and dialog._passes[0].size.y == 480, "Retry Low")
		_sample(dialog, 16667)
		_check(dialog.message_label.text.contains("3D") and dialog.result.preset == "low" and dialog.result.fps == 30, "Show measured Low at 30")
		dialog.confirm_button.pressed.emit()
		settings.load_settings()
		_check(settings.battle_presentation_mode == "3d" and settings.effective_android_quality() == "low"
			and not settings.needs_android_advice(), "Persist tested 3D")
		login.free()
		_check(settings.effective_android_fps() == 30, "Automatic Low persists at 30")
		for scenario in ["slow", "timeout", "saving", "hot", "cancel", "stable"]:
			settings.set_android_battery_saver(scenario == "saving")
			var test_dialog: Control = load("res://scenes/interface/aether_confirmation_dialog.tscn").instantiate()
			test_dialog.set_script(load("res://scripts/ui/android_advice_dialog.gd"))
			root.add_child(test_dialog)
			test_dialog.start(false)
			test_dialog.set_process(false)
			test_dialog.hardware = {"memory_mib": 11000, "available_mib": 3200, "android_api": 35,
				"screen_width": 3120, "screen_height": 1440, "renderer": "mobile",
				"driver": "vulkan", "etc2": true, "gpu": "Adreno"}
			_sample(test_dialog, 33333)
			var original: SubViewport = test_dialog._passes[0]
			if scenario == "stable":
				test_dialog._step = Advice.WARMUP + 2
				test_dialog._intervals.append(33333)
				settings.android_session._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				test_dialog._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				test_dialog._process(0.0)
				_check(test_dialog._step == 0 and test_dialog._intervals.is_empty(), "Ignore background frames and restart interrupted sample")
				settings.android_session._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
				_check(Engine.max_fps == 30, "Resume the outstanding Medium probe")
			if scenario == "hot":
				settings.android_session.policy.sample_power(1, false)
			_sample(test_dialog, 33333)
			if scenario in ["saving", "hot"]:
				_check(not test_dialog.result.is_empty(), "Skip fast probe during power or heat reduction")
				settings.set_android_battery_saver(false)
				if scenario == "hot":
					for i in settings.android_session.policy.RECOVERY_WINDOWS:
						settings.android_session.policy.sample_power(0, false)
			else:
				_check(test_dialog.result.is_empty() and Engine.max_fps == 60 and test_dialog._passes[0] == original, "Separate fast probe uses the same scene")
				if scenario == "cancel":
					test_dialog.cancel_button.pressed.emit()
					await process_frame
					_check(Engine.max_fps == 30 and settings.effective_android_fps() == 30, "Cancel promotion restores the previous limit")
					continue
				if scenario == "timeout":
					test_dialog._step = 1
					test_dialog._start = Time.get_ticks_usec() - Advice.TIMEOUT_US
					test_dialog._process(0.0)
				else:
					_sample(test_dialog, 16667 if scenario == "stable" else 26000)
			var expected := 60 if scenario == "stable" else 30
			_check(test_dialog.result.preset == "medium" and test_dialog.result.fps == expected, "Keep Medium independently of FPS")
			_check(test_dialog.message_label.text.contains(str(expected)), "Show measured FPS")
			test_dialog.confirm_button.pressed.emit()
			settings.load_settings()
			_check(settings.effective_android_quality() == "medium" and settings.android_adaptive and settings.effective_android_fps() == expected, "Measured Medium FPS survives reload")
			settings.set_android_fps_limit(60 if expected == 30 else 30)
			_check(settings.effective_android_fps() != expected and settings.android_profile_fps() == expected, "Manual override leaves advice intact")
			settings.set_android_fps_limit(0)
			_check(settings.effective_android_fps() == expected, "Restore measured limit")
			await process_frame
		var old_auto: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(settings.SETTINGS_PATH))
		old_auto.erase("android_auto_fps")
		_write(settings.SETTINGS_PATH, JSON.stringify(old_auto))
		settings.load_settings()
		_check(settings.effective_android_fps() == 60, "Existing tested Medium cap survives migration")
		old_auto.android_auto_preset = "low"
		old_auto.android_advice_tier = "balanced"
		_write(settings.SETTINGS_PATH, JSON.stringify(old_auto))
		settings.load_settings()
		_check(settings.effective_android_fps() == 30, "Legacy automatic Low follows Balanced at 30")
		settings.set_android_profile("manual")
		_check(settings.effective_android_quality() == "ultra", "Manual preset preserved")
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
	for frame in 200:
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
	if OS.get_name() != "Android":
		for cancel in [true, false]:
			menu.android_retest_button.pressed.emit()
			dialog = menu.android_advice
			dialog.hardware = {"memory_mib": 6144, "available_mib": 1500, "android_api": 33,
				"screen_width": 2340, "screen_height": 1080, "renderer": "mobile",
				"driver": "vulkan", "etc2": true, "gpu": "Adreno"}
			_sample(dialog, 33333)
			_check(Engine.max_fps == 30 and dialog._preset == "low", "Probe at target FPS")
			if not cancel:
				_sample(dialog, 46000)
				_check(dialog.result.profile == "performance" and not dialog.result.has("preset"), "Fallback to 2D")
			dialog.cancel_button.pressed.emit()
			await process_frame
			_check(Engine.max_fps == 30, "Restore limit")
	_check(settings.android_profile == "manual" and settings.effective_android_quality() == "high" and Engine.max_fps == 30, "Cancel retest")
	settings.set_android_profile("quality")
	settings.set_android_fps_limit(60)
	settings.set_android_quality_preset("ultra")
	settings.set_android_battery_saver(true)
	_check(settings.finish_android_advice("balanced", true) and Engine.max_fps == 30, "Keep battery saver")
	settings.set_android_battery_saver(false)
	_check(Engine.max_fps == 30 and settings.effective_android_quality() == "low", "Follow accepted budgets")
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
