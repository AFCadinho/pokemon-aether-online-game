extends SceneTree
## Real settings, inventory panels and Android lifecycle, without login or uploads.
const Session := preload("res://scripts/services/android_field_session.gd")
var failures := 0

class FixtureWorld extends Node:
	var is_loading_map := false
	var is_in_battle := false
	var player := self
	var is_moving := false

class FixtureStage extends Control:
	var active := true
	var viewport: SubViewport

func _init() -> void:
	if OS.get_name() != "Android":
		ProjectSettings.set_setting("_custom_features", "android")
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _clock_checks() -> void:
	var sample := Session.new()
	var now := 200
	sample.tick(now, "world", "performance", 30)
	for i in 54000:
		now += 33333
		sample.tick(now, "world", "performance", 30)
	sample.interrupt()
	now += 5000000
	sample.tick(now, "world", "performance", 30)
	for interval in [50000, 50001, 100000, 100001]:
		now += interval
		sample.tick(now, "battle2d", "balanced", 60)
	var report := sample.summary()
	_check(report.sections.world.frames == 54000 and report.sections.world.p95 == "33.4", "Bounded 30-minute histogram")
	_check(report.sections.battle2d.over50 == 3 and report.sections.battle2d.over100 == 1, "Strict frame thresholds")
	_check(report.sections.battle2d.p95 == ">100" and report.sections.battle2d.visits == 1, "Overflow bucket and visit count")
	_check(report.settingsChanged and not report.has("peakPssMiB") and not report.has("peakThermalStatus"), "Missing samples stay unknown")
	sample.native_sample({"processPssBytes": 517 * 1048576, "thermalStatus": 3, "userId": "excluded"})
	sample.native_sample({"processPssBytes": 290 * 1048576, "thermalStatus": 0})
	report = sample.summary()
	_check(report.peakPssMiB == 517 and report.peakThermalStatus == 3 and report.pssSamples == 2, "Native peaks preserved")
	_check(not JSON.stringify(report).contains("excluded"), "Only technical fields retained")

func _run() -> void:
	_clock_checks()
	var settings := root.get_node("SettingsManager")
	var sharing: bool = settings.share_android_performance
	var presentation: String = settings.battle_presentation_mode
	settings.share_android_performance = false
	settings.settings_changed.emit()
	var service := root.get_node("AndroidPerformanceService")
	var replay_scene: PackedScene
	var prepared_overlay: PackedScene
	if OS.get_name() == "Android":
		var loader := load("res://scripts/ui/loading_screen.gd") as GDScript
		prepared_overlay = await loader.prepare_android_overlay(root.get_tree())
		_check(prepared_overlay != null, "Threaded HUD preparation")
		# The real world holds BATTLE_SCENE from startup. Loading the file on
		# the first battle frame instead would add startup work to that frame.
		replay_scene = load("res://scenes/battle/battle.tscn")
		settings.battle_presentation_mode = "2d"
		var sprites := root.get_node("WebPokemonSpriteService")
		for pair in [["eevee", "front"], ["pikachu", "back"]]:
			var actor: Dictionary = await sprites.load_frames(pair[0], pair[1])
			_check(actor.get("frames") != null, "Offline replay sprites")
	var world := FixtureWorld.new()
	world.add_to_group("world")
	root.add_child(world)
	# Only mount the controls. The real overlay's ready callback requests account data.
	var overlay_scene := load("res://scenes/interface/ui_overlay.tscn") as PackedScene
	if OS.get_name() == "Android":
		_check(overlay_scene == prepared_overlay, "Reuse the prepared HUD")
	var overlay: Node = overlay_scene.instantiate()
	var control: Control = overlay.get_node("Control")
	overlay.remove_child(control)
	control.owner = null
	root.add_child(control)
	overlay.root_control = control
	var menu: Node = control.get_node("SettingsMenu")
	if OS.get_name() == "Android":
		_check(not menu._controls_ready, "Overworld settings wait until first open")
	menu.open()
	menu.tab_container.current_tab = menu.tab_container.get_node("Support").get_index()
	var panel: Node = menu.find_child("AndroidFieldTest", true, false)
	if panel == null:
		push_error("Missing field panel")
		quit(1)
		return
	var localizer := root.get_node("LocalizationManager")
	var original: String = localizer.current_locale
	for language in ["nl", "zh_CN", "pt_BR", "en"]:
		localizer.set_locale(language)
		_check(panel._toggle.text == localizer.text("ui.settings.field_test.start"), "Localized control " + language)
		_check(localizer.catalogs.has(language) and localizer.catalogs.has("en") and localizer.catalogs.size() <= 2,
			"Only current language and English retained")
		_check(localizer.registered_translations.size() == localizer.catalogs.size(), "Translation registrations stay bounded")
	localizer.set_locale(original)
	_check(not panel.is_processing() and panel.report().is_empty(), "No recording by default")
	panel._toggle.pressed.emit()
	await process_frame
	_check(panel.running and panel.session.active_usec == 0, "Opening settings does not start frame accounting")
	menu.hide()
	for i in 10:
		await process_frame
	world.is_loading_map = true
	for i in 5:
		await process_frame
	world.is_loading_map = false
	world.is_in_battle = true
	var stage := FixtureStage.new()
	stage.viewport = SubViewport.new()
	stage.add_child(stage.viewport)
	stage.add_to_group("performance_3d_stage")
	root.add_child(stage)
	_check(panel._scene() == "battle3d", "Active viewport counts as 3D")
	stage.hide()
	_check(panel._scene() == "battle2d", "Hidden viewport does not mask 2D")
	stage.free()
	if OS.get_name() == "Android":
		var canvas := CanvasLayer.new()
		root.add_child(canvas)
		var started := Time.get_ticks_usec()
		var replay := preload("res://tests/fixtures/validation_replay.gd").recording()
		var ticket := BattleEnvironmentCatalog.request_profile(BattleEnvironmentCatalog.replay_id(replay))
		var requested := Time.get_ticks_usec()
		var battle: Node = replay_scene.instantiate()
		var created := Time.get_ticks_usec()
		canvas.add_child(battle)
		var mounted := Time.get_ticks_usec()
		await process_frame
		var frame := Time.get_ticks_usec()
		BattleEnvironmentCatalog.collect_profile(ticket)
		var collected := Time.get_ticks_usec()
		if not battle.setup_battle_replay(replay):
			push_error("Missing field replay")
			quit(1)
			return
		print("FIELD_ENTRY_US ", JSON.stringify({"request": requested - started,
			"instantiate": created - requested, "attach": mounted - created, "nextFrame": frame - mounted,
			"collect": collected - frame, "setupReplay": Time.get_ticks_usec() - collected,
			"total": Time.get_ticks_usec() - started}))
		print("SESSION_LIVE field")
		var start := Time.get_ticks_msec()
		var active_before: int = panel.session.active_usec
		var advanced := false
		while Time.get_ticks_msec() - start < 12000:
			var controls: Node = battle.replay_controls
			if not controls.playing and not controls.busy:
				controls._toggle()
			advanced = advanced or controls.index > 0
			await process_frame
		_check(advanced, "Offline replay advanced")
		_check(panel.session.resumes == 1, "Home and resume counted once")
		_check(RenderingServer.render_loop_enabled and settings.android_session.foreground(), "Rendering active on return")
		var active_ms: float = (panel.session.active_usec - active_before) / 1000.0
		_check(Time.get_ticks_msec() - start - active_ms >= 2500, "Home time excluded from active duration")
		await battle.stop_battle_replay()
		canvas.free()
	else:
		for i in 10:
			await process_frame
	world.is_in_battle = false
	for key in ["pc", "pokedex", "bag"]:
		match key:
			"pc": overlay._setup_pc_ui()
			"pokedex": overlay._setup_pokedex_popup()
			"bag": overlay._setup_bag_popup()
		var popup: Control = overlay.get(key + "_popup")
		for i in 3:
			popup.show()
			for j in 4:
				await process_frame
			popup.hide()
			await process_frame
	menu.show()
	for i in 4:
		await process_frame
	panel._toggle.pressed.emit()
	var result: Dictionary = panel.report()
	_check(not panel.running and not panel.is_processing() and panel._copy.visible, "Stopped summary available")
	for key in ["world", "loading", "battle2d", "pc", "pokedex", "bag", "settings"]:
		var row: Dictionary = result.sections.get(key, {})
		_check(row.get("frames", 0) > 0 and row.get("visits", 0) >= (3 if key in ["pc", "pokedex", "bag"] else 1), "Coverage " + key)
	_check(service.queue.is_empty() and service.in_flight.is_empty() and service.request == null and not service.is_processing(), "No upload when sharing disabled")
	if OS.get_name() == "Android":
		_check(result.pssSamples > 0 and result.get("peakPssMiB", 0) > 0, "Local Android PSS available")
		localizer.set_locale("nl")
		_check(panel._toggle.text == localizer.text("ui.settings.field_test.start"), "Reload the Dutch controls after eviction")
		var scroll: ScrollContainer = menu.tab_container.get_node("Support")
		await process_frame
		scroll.scroll_vertical = 100000
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://android-field-report.png")
		localizer.set_locale(original)
	panel._clear.pressed.emit()
	_check(panel.report().is_empty() and not panel._copy.visible, "Clearing removes the report")
	_check(overlay.pokedex_sprite_viewport == null, "Empty dex needs no preview surface")
	overlay._ensure_pokedex_preview()
	var surface: SubViewport = overlay.pokedex_sprite_viewport
	overlay._ensure_pokedex_preview()
	_check(surface != null and surface == overlay.pokedex_sprite_viewport, "Reuse the 2D preview")
	_check(overlay.pokedex_3d_preview.viewport == null, "No hidden 3D viewport in 2D")
	panel._toggle.pressed.emit()
	world.free()
	_check(panel.report().is_empty() and not panel.is_processing(), "World exit discards ongoing tests")
	control.free()
	overlay.free()
	settings.battle_presentation_mode = presentation
	settings.share_android_performance = sharing
	settings.settings_changed.emit()
	result.failures = failures
	var file := FileAccess.open("user://android-field-details.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result))
	file.close()
	print("FIELD_TEST ", JSON.stringify(result))
	quit(1 if failures else 0)
