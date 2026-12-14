extends SceneTree
## Offline comparison. Same scenes and camera, with one column per Android profile.
const Policy := preload("res://scripts/services/android_performance_profile.gd")
const GIB := 1024 * 1024 * 1024
var settings: Node
var failures := 0
var report := {}
var menu: Control

func _init() -> void:
	# Match Android before Godot caches the feature flags in the test process.
	if OS.get_name() != "Android":
		ProjectSettings.set_setting("_custom_features", "android")
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _write(path: String, data: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)
	file.close()

func _choose(id: String) -> void:
	var index := Policy.CHOICES.find(id)
	menu.android_profile_options.select(index)
	menu.android_profile_options.item_selected.emit(index)

func _run() -> void:
	settings = root.get_node("SettingsManager")
	var saved := FileAccess.get_file_as_string(settings.SETTINGS_PATH)
	var old_fps := Engine.max_fps
	if not OS.has_feature("android"):
		push_error("Android feature flag missing")
		quit(1)
		return
	_check(Policy.recommend(0) == "performance" and Policy.recommend(4 * GIB) == "performance", "Unknown and low memory")
	_check(Policy.recommend(6 * GIB) == "balanced" and Policy.recommend(8 * GIB) == "quality", "RAM advice")
	_check(Policy.parse_mem_total("MemTotal:        2013352 kB") == 2013352 * 1024 and Policy.parse_mem_total("MemFree: 1 kB") == 0, "Android memory fallback")
	_check(Policy.validate("invalid") == "manual", "Invalid profile preserves manual settings")
	var legacy: Dictionary = JSON.parse_string(saved)
	for key in ["android_profile", "android_battery_saver", "android_override_quality", "android_override_fps"]:
		legacy.erase(key)
	legacy.android_quality_preset = "high"
	legacy.android_fps_limit = 30
	legacy.battle_presentation_mode = "2d"
	legacy.weather_effects = true
	legacy.terrain_effects = true
	_write(settings.SETTINGS_PATH, JSON.stringify(legacy))
	settings.load_settings()
	_check(settings.active_android_profile == "manual" and settings.effective_android_quality() == "high" and Engine.max_fps == 30, "Old settings retained")
	menu = load("res://scenes/interface/settings/settings_menu.tscn").instantiate()
	root.add_child(menu)
	menu._apply_settings_to_controls()
	_choose("auto")
	_check(settings.active_android_profile == settings.android_recommendation, "Auto resolves local advice")
	report = {"platform": OS.get_name(), "memory_mib": Policy.physical_memory_bytes() >> 20, "recommended": settings.android_recommendation, "profiles": {}}
	_choose("quality")
	settings.set_android_quality_preset("high")
	menu.android_fps_options.item_selected.emit(1)
	menu.android_battery_toggle.button_pressed = true
	settings.load_settings()
	_check(settings.android_battery_saver and Engine.max_fps == 30 and settings.effective_android_quality() == "low", "Battery saver survives reload")
	menu.android_battery_toggle.button_pressed = false
	_check(Engine.max_fps == 60 and settings.effective_android_quality() == "high", "Manual overrides return")
	_choose("performance")
	_check(Engine.max_fps == 60 and settings.effective_android_quality() == "high", "Explicit overrides stay in force")
	menu.android_quality_options.item_selected.emit(4)
	menu.android_fps_options.item_selected.emit(2)
	_check(Engine.max_fps == 30 and settings.effective_android_quality() == "low", "Follow profile again")
	settings.load_settings()
	_check(settings.android_profile == "performance" and not settings.android_override_fps and not settings.android_override_quality, "Profile persists")
	var localization := root.get_node("LocalizationManager")
	var previous_locale: String = localization.current_locale
	menu.visible = true
	menu.tab_container.current_tab = 2
	for locale in ["en", "pt_BR", "zh_CN", "nl"]:
		localization.set_locale(locale)
		_check(not root.get_node("ItemLocalization").get_catalog(locale).is_empty(), "Items available in " + locale)
		_check(not root.get_node("ContentLocalization").get_catalog(locale).is_empty(), "Content available in " + locale)
		await process_frame
		_check(menu.android_profile_options.text == localization.text("ui.settings.android.profile.performance"), "Profile translation " + locale)
		_check(not menu.android_profile_hint.text.contains("{recommended}"), "Localized recommendation")
	if OS.get_name() == "Android":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://android-profiles-menu.png")
	localization.set_locale(previous_locale)
	menu.hide()
	await _measure()
	if OS.get_name() == "Android" or "--capture-profiles" in OS.get_cmdline_user_args():
		menu.show()
		for profile in Policy.CHOICES.slice(2):
			_choose(profile)
			await process_frame
			await RenderingServer.frame_post_draw
			var path := "user://android-profiles-%s.png" % profile
			_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + profile)
		menu.hide()
		await _capture_field()
	_check(report.profiles.size() == 4, "All profiles completed")
	_check(settings.battle_presentation_mode == "2d" and settings.weather_effects and settings.terrain_effects, "Player presentation choices preserved")
	menu.free()
	_write(settings.SETTINGS_PATH, saved)
	settings.load_settings()
	Engine.max_fps = old_fps
	report.failures = failures
	_write("user://android-profiles-details.json", JSON.stringify(report, "  "))
	print("PROFILE_RESULT ", JSON.stringify(report))
	quit(1 if failures else 0)

func _measure() -> void:
	var sprites: Node = load("res://scripts/services/web_pokemon_sprite_service.gd").new()
	root.add_child(sprites)
	var weather: Node = load("res://scenes/world/weather/overworld_weather_controller.tscn").instantiate()
	weather.transition_duration = 0.0
	root.add_child(weather)
	weather.set_server_weather("rain")
	var light: Node = load("res://scenes/world/lighting/night_light.tscn").instantiate()
	root.add_child(light)
	var battle: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(battle)
	var effects = battle.weather_presentation
	battle.presentation_state.sync_field_from_snapshot({"effects": [
		{"effectType": "weather", "effectId": "RainDance"},
		{"effectGroup": "terrain", "effectId": "GrassyTerrain"},
	]}, 1)
	battle._update_battle_status_panels()
	var terrain := battle.find_child("GrassyTerrainVisual", true, false)
	var avatars: Array[Node] = []
	var avatar_script = load("res://scripts/world/remote_player_avatar.gd")
	for i in 32:
		var avatar: Node = avatar_script.new()
		root.add_child(avatar)
		avatar.apply_state({"userId": i + 1, "username": "Profile%d" % i, "position": {"x": 64 + i * 32 if i < 8 else 10000, "y": 192}})
		avatar.set_process(false)
		avatars.append(avatar)
	var remote := avatars.back() as Node
	remote._ensure_pokemon_follower()
	await process_frame
	light.set_night_intensity(1.0)
	var expected := {
		"ultra": [60, "ultra", 64, 560, 980, 21, 0],
		"quality": [60, "medium", 64, 560, 784, 17, 0],
		"balanced": [60, "low", 40, 308, 539, 11, 24],
		"performance": [30, "low", 24, 140, 245, 7, 24],
	}
	for profile: String in expected:
		_choose(profile)
		effects.animate(0.0)
		var timings: Array[int] = []
		for tick in 35:
			await process_frame
			var start := Time.get_ticks_usec()
			for avatar in avatars:
				avatar._process(1.0 / 30.0)
			if tick >= 5:
				timings.append(Time.get_ticks_usec() - start)
		timings.sort()
		var paused := avatars.filter(func(a): return a._outside_view).size()
		var observed := [Engine.max_fps, settings.effective_android_quality(), sprites.memory_budget_bytes >> 20,
			weather.rain_particles.amount, effects.weather_particles.amount, terrain._all_field_points().size(), paused]
		_check(observed == expected[profile], "Profile %s: %s" % [profile, observed])
		_check(weather.rain_particles.emitting and effects.weather_particles.emitting and effects.terrain_tint.visible, "Weather and terrain cues retained")
		_check(light.point_light.enabled and is_equal_approx(light.point_light.texture_scale / light.light_texture_scale, {"performance": 0.55, "balanced": 0.8}.get(profile, 1.0)), "Light radius")
		report.profiles[profile] = {
			"fps_limit": observed[0], "quality_3d": observed[1], "cache_mib": observed[2],
			"rain_world": observed[3], "rain_battle": observed[4], "terrain_points": observed[5],
			"paused": paused, "avatar_median_us": timings[15], "avatar_p95_us": timings[28],
			"ground_events_per_second": weather.rain_ground_effects.events_per_second}
		print("PROFILE ", profile, " ", report.profiles[profile])
	_check(remote.pokemon_follower.process_mode == Node.PROCESS_MODE_DISABLED, "Distant follower paused")
	remote.apply_state({"userId": 32, "position": {"x": 10032, "y": 192}, "facingDirection": "right",
		"movement": {"isMoving": true, "startPosition": {"x": 10000, "y": 192}, "targetPosition": {"x": 10032, "y": 192}, "duration": 0.22}})
	for tick in 7:
		remote._process(1.0 / 30.0)
	_check(is_equal_approx(remote.global_position.x, 10032.0), "Suspended avatar completed its movement")
	var old_transform := root.canvas_transform
	root.canvas_transform = Transform2D(0.0, Vector2(-9950, 0))
	remote._process(0.0)
	_check(not remote._outside_view and remote.pokemon_follower.process_mode == Node.PROCESS_MODE_INHERIT and remote.look_node.process_mode == Node.PROCESS_MODE_INHERIT, "Camera return resumes actor and follower")
	root.canvas_transform = old_transform
	_choose("ultra")
	effects.animate(0.0)
	_check(weather.rain_particles.amount == 560 and effects.weather_particles.amount == 980 and terrain._all_field_points().size() == 21, "Ultra restores authored effects")
	# Use synthetic dimensions to exercise eviction without large GPU allocations.
	for i in 8:
		var texture := PlaceholderTexture2D.new()
		texture.size = Vector2(1024, 1024)
		var frames := SpriteFrames.new()
		frames.add_animation("idle")
		frames.add_frame("idle", texture)
		sprites._remember(str(i), {"frames": frames})
	_check(sprites._cache.size() == 8, "Ultra cache holds eight simulated sheets")
	sprites._lookup("0")
	_choose("performance")
	_check(sprites._cache.size() == 6 and sprites._cache.has("0") and not sprites._cache.has("1"), "Shrinking evicts the oldest sheets")
	settings.set_weather_effects(false)
	settings.set_terrain_effects(false)
	_choose("balanced")
	_check(not weather.rain_particles.emitting and not effects.weather_particles.emitting and not effects.terrain_tint.visible, "Explicit effects opt-outs survive profile changes")
	settings.set_weather_effects(true)
	settings.set_terrain_effects(true)
	for avatar in avatars:
		avatar.free()
	battle.free()
	light.free()
	weather.free()
	sprites.free()
	await process_frame

func _capture_field() -> void:
	# Keep readbacks separate from timings. Only mount scenery, no map scripts.
	var city: Node2D = load("res://generated/tiled_visuals/pewter_city/pewter_city.visual.tscn").instantiate()
	root.add_child(city)
	var camera := Camera2D.new()
	camera.position = Vector2(640, 480)
	camera.zoom = Vector2(1.5, 1.5)
	city.add_child(camera)
	var weather: Node = load("res://scenes/world/weather/overworld_weather_controller.tscn").instantiate()
	weather.transition_duration = 0.0
	root.add_child(weather)
	weather.set_server_weather("rain")
	var light: Node = load("res://scenes/world/lighting/night_light.tscn").instantiate()
	light.position = Vector2(390, 510)
	city.add_child(light)
	var avatar_script = load("res://scripts/world/remote_player_avatar.gd")
	for i in 3:
		var avatar: Node = avatar_script.new()
		city.add_child(avatar)
		avatar.apply_state({"userId": i + 1, "username": "Trainer%d" % (i + 1),
			"appearance": {"body": "Red"}, "position": {"x": 528 + i * 112, "y": 576}})
	await process_frame
	light.set_night_intensity(1.0)
	for profile in Policy.CHOICES.slice(2):
		_choose(profile)
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		var path := "user://android-profiles-field-%s.png" % profile
		_check(root.get_texture().get_image().save_png(path) == OK, "Field capture " + profile)
	weather.free()
	city.free()
