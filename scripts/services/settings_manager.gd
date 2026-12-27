extends Node

signal settings_changed
signal android_visual_budget_changed
signal world_pixel_scale_changed(scale: float)
signal mount_loadout_changed(movement_mode: String, mount_id: String)
signal input_binding_changed(action: String, keycode: Key)

const ModelMetadata := preload("res://scripts/services/battle_model_metadata.gd")
const ModelCache := preload("res://scripts/battle/battle_ui/model_resource_cache.gd")
var _model_cache_timer: Timer

const HardwareAdvice := preload("res://scripts/services/android_hardware_advice.gd")
const AndroidSession := preload("res://scripts/services/android_session_runtime.gd")
const AndroidProfile := preload("res://scripts/services/android_performance_profile.gd")
const AndroidQuality := preload("res://scripts/services/android_quality_policy.gd")
const BattleQuality := preload("res://scripts/services/battle_quality_policy.gd")

const PixelPerfectRendering := preload("res://scripts/services/pixel_perfect_rendering.gd")
const MountServiceScript := preload("res://scripts/services/mount_service.gd")
const ContentPacks := preload("res://scripts/services/content_pack_runtime.gd")

const BAG_MOUNT_FILTER := preload("res://scripts/ui/bag_mount_filter.gd")

const SETTINGS_PATH := "user://settings.json"
const BATTLE_VISUAL_CHOICE_VERSION := 1
const ANDROID_VISUAL_CHOICE_VERSION := 1
const SPRITE_STYLE_ANIMATED := "animated"
const SPRITE_STYLE_PIXEL := "pixel"
const BATTLE_MUSIC_DEFAULT := "lysandre_remix_pokemon_legends_z_a_zame"
const MASTER_BUS := "Master"
const MUSIC_BUS := "Music"
const BATTLE_SFX_BUS := "Battle SFX"
const OVERWORLD_SFX_BUS := "Overworld SFX"
const POKEMON_CRY_BUS := "Pokemon Cries"
const UI_BUS := "UI"
const NOTIFICATION_BUS := "Notifications"
const LANGUAGE_CHAT_ZH := "language_zh"
const LANGUAGE_CHAT_PT := "language_pt"
const AVAILABLE_LANGUAGE_CHATS: Array[String] = [
	LANGUAGE_CHAT_ZH,
	LANGUAGE_CHAT_PT,
]
const DEFAULT_LOCALE := "en"
const CONTENT_NAME_LANGUAGE_ENGLISH := "english"
const CONTENT_NAME_LANGUAGE_LOCALIZED := "localized"
const DEFAULT_WINDOW_RESOLUTION := Vector2i(1600, 900)
const DEFAULT_WORLD_PIXEL_SCALE := PixelPerfectRendering.DEFAULT_SCALE
const AVAILABLE_WORLD_PIXEL_SCALES: Array[float] = PixelPerfectRendering.AVAILABLE_SCALES
const WORLD_PIXEL_SCALE_MODE_AUTO := "auto"
const WORLD_PIXEL_SCALE_MODE_FIXED := "fixed"
const MOUNT_MODE_LAND := MountServiceScript.MOVEMENT_MODE_LAND
const MOUNT_MODE_SURF := MountServiceScript.MOVEMENT_MODE_SURF
const DEFAULT_UI_SCALE := 100.0
const MIN_UI_SCALE := 75.0
const MAX_UI_SCALE := 150.0
const DEFAULT_CURSOR_SCALE := 75.0
const MIN_CURSOR_SCALE := 50.0
const MAX_CURSOR_SCALE := 150.0
const CONFIGURABLE_INPUT_ACTIONS: Array[String] = [
	"toggle_running_shoes",
	"fish",
	"mount",
	"pickpocket",
]
const DEFAULT_INPUT_BINDINGS: Dictionary = {
	"toggle_running_shoes": KEY_N,
	"fish": KEY_F,
	"mount": KEY_M,
	"pickpocket": KEY_T,
}
const LEGACY_RUNNING_SHOES_DEFAULT := KEY_X
const AVAILABLE_WINDOW_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]

var battle_animations := true
var battle_presentation_mode := "2d"
var _desktop_models_enabled := false
var battle_visual_choice_completed := false
var battle_visual_choice_version := 0
var android_visual_choice_version := 0
var battle_3d_catalog_path := ""
var _manual_model_catalog_this_session := false
var battle_3d_arena := "auto"
var battle_ui_layout := "immersive"
var immersive_battle_log_open := false
var immersive_chat_height := 420.0
var battle_3d_forest_manifest := ""
var battle_3d_camera_motion := false
var android_3d_move_camera := true
var android_3d_idle_camera_motion := true
var weather_effects := true
var terrain_effects := true
var display_own_name := true
var hide_other_players := false
var android_quality_preset := AndroidQuality.DEFAULT_PRESET
var android_fps_limit := 60
var android_profile := "manual"
var android_battery_saver := false
var _adaptive_override: Variant = null
var android_adaptive: bool:
	get: return _adaptive_override if _adaptive_override is bool else android_profile == "auto"
var android_raster_scale := 1.0
var android_reduce_raster: bool:
	get: return android_raster_scale < 1.0
var android_force_low := false
var android_session: AndroidSession
var android_reduced := false
var android_visual_profile: String:
	get: return "performance" if android_reduced else active_android_profile
var android_override_fps := false
var android_override_quality := false
var android_recommendation := "performance"
var android_memory_known := false
var android_advice_seen := false
var _android_auto_preset := ""
var _android_auto_fps := 30
var _android_saved_tier := ""
var _android_ceiling := "performance"
# Non-Android platforms always use the authored presentation.
var active_android_profile := "manual"
var desktop_battle_quality_preset := BattleQuality.DEFAULT_PRESET
var desktop_fps_limit := 0
var share_android_performance := true
var share_desktop_performance := true
var performance_details := false
var show_performance := false
var fullscreen := false
var window_resolution := DEFAULT_WINDOW_RESOLUTION
var world_pixel_scale := DEFAULT_WORLD_PIXEL_SCALE
var world_pixel_scale_mode := WORLD_PIXEL_SCALE_MODE_AUTO
var bag_mount_tab := "all"
var selected_land_mount_id := MountServiceScript.get_default_mount_id(MOUNT_MODE_LAND)
var selected_surf_mount_id := MountServiceScript.get_default_mount_id(MOUNT_MODE_SURF)
var ui_scale := DEFAULT_UI_SCALE
var cursor_scale := DEFAULT_CURSOR_SCALE
var master_volume := 80.0
var music_volume := 55.0
var battle_sfx_volume := 75.0
var overworld_sfx_volume := 75.0
var pokemon_cry_volume := 75.0
var ui_volume := 75.0
var notification_volume := 75.0
var battle_music_track := BATTLE_MUSIC_DEFAULT
var locale := DEFAULT_LOCALE
var content_name_language := CONTENT_NAME_LANGUAGE_ENGLISH
var enabled_language_chats: Array[String] = []
var input_bindings: Dictionary = DEFAULT_INPUT_BINDINGS.duplicate()


func get_audio_output_bus(preferred_bus: String) -> String:
	# The browser AudioWorklet mixer reliably exposes the Master bus, while
	# dynamically created category buses can remain disconnected on some WebGL
	# builds. Route game playback directly to Master there; desktop keeps its
	# independent category controls; browser one-shots apply category gain explicitly.
	return MASTER_BUS if OS.has_feature("web") else preferred_bus


func _ready() -> void:
	if OS.has_feature("android"):
		var hardware := HardwareAdvice.inspect_device()
		android_memory_known = hardware.memory_mib > 0
		_android_ceiling = HardwareAdvice.ceiling(hardware)
		android_recommendation = _android_ceiling
	_ensure_audio_buses()
	load_settings()
	_apply_runtime_settings()
	if OS.has_feature("android"):
		android_session = AndroidSession.new()
		add_child(android_session)
		_model_cache_timer = Timer.new()
		_model_cache_timer.wait_time = 5.0
		_model_cache_timer.ignore_time_scale = true
		_model_cache_timer.timeout.connect(ModelCache.trim_idle)
		add_child(_model_cache_timer)
		settings_changed.connect(_refresh_model_cache)
		_refresh_model_cache()
	elif OS.has_feature("pc") and supports_3d_presentation():
		settings_changed.connect(_refresh_desktop_metadata)
		_refresh_desktop_metadata()
	set_process(OS.has_feature("web"))


func _refresh_desktop_metadata() -> void:
	# Both native modes use the model catalog. Let the storage workers
	# prepare it before a preview, rather than parsing it in every session.
	var enabled := battle_presentation_mode in ["2.5d", "3d"]
	if enabled != _desktop_models_enabled:
		_desktop_models_enabled = enabled
		ModelMetadata.configure(get_tree(), enabled)


func _refresh_model_cache() -> void:
	var enabled := battle_presentation_mode == "3d"
	ModelCache.configure_android(effective_android_quality(), enabled)
	if not enabled:
		ModelMetadata.configure(get_tree(), false)
		_model_cache_timer.stop()
	elif _model_cache_timer.is_stopped():
		ModelMetadata.configure(get_tree(), true)
		_model_cache_timer.start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING and OS.has_feature("android"):
		ModelCache.memory_warning()
		var pool := preload("res://scripts/battle/arenas/shared/environment_pool.gd").get_current()
		if pool != null:
			pool.discard_when_unused()
		preload("res://scripts/battle/battle_ui/immersive_typography.gd").release_android_font()


func _process(_delta: float) -> void:
	var active := bool(JavaScriptBridge.eval("Boolean(window.pokeaetherFullscreen?.active())", true))
	if fullscreen != active:
		fullscreen = active
		settings_changed.emit()

func load_settings() -> void:
	_adaptive_override = null
	android_advice_seen = false
	_android_auto_preset = ""
	_android_auto_fps = 30
	_android_saved_tier = ""
	android_recommendation = _android_ceiling
	battle_visual_choice_completed = false
	battle_visual_choice_version = 0
	android_visual_choice_version = 0
	if not supports_3d_presentation():
		battle_presentation_mode = "2d"
	if not FileAccess.file_exists(SETTINGS_PATH):
		if OS.has_feature("android") and not OS.has_feature("web") and _android_ceiling == "performance":
			# Safe from the first frame, even when onboarding is skipped.
			android_profile = "performance"
			android_override_fps = false
			android_override_quality = false
			_resolve_android_profile()
		battle_presentation_mode = "2d"
		locale = LocalizationManager.get_preferred_system_locale()
		_apply_launcher_locale_argument()
		content_name_language = _default_content_name_language(locale)
		save_settings()
		return

	var settings_text: String = FileAccess.get_file_as_string(SETTINGS_PATH)
	var parsed_data: Variant = JSON.parse_string(settings_text)
	if not parsed_data is Dictionary:
		_apply_launcher_locale_argument()
		save_settings()
		return

	var data: Dictionary = parsed_data as Dictionary
	# Older clients automatically marked existing profiles as complete. Give
	# every desktop profile one explicit choice for this rollout, then retain it.
	battle_visual_choice_version = int(data.get("battle_visual_choice_version", 0))
	battle_visual_choice_completed = bool(data.get("battle_visual_choice_completed", false)) \
		and battle_visual_choice_version >= BATTLE_VISUAL_CHOICE_VERSION
	android_visual_choice_version = int(data.get("android_visual_choice_version", 0))
	if is_android_3d_experimental() and android_visual_choice_version < ANDROID_VISUAL_CHOICE_VERSION:
		battle_visual_choice_completed = false
	battle_animations = bool(data.get("battle_animations", battle_animations))
	# Older clients called the sprite renderer 2.5D. Preserve that player choice.
	var saved_presentation := str(data.get("battle_presentation_mode", "3d"))
	battle_presentation_mode = saved_presentation if saved_presentation in ["2d", "3d"] or (saved_presentation == "2.5d" and int(data.get("battle_presentation_schema", 1)) >= 2) else ("2d" if saved_presentation == "2.5d" else "3d")
	if is_android_3d_experimental() and (not battle_visual_choice_completed or battle_presentation_mode == "2.5d"):
		battle_presentation_mode = "2d"
	var crash_reporter := get_node_or_null("/root/ClientCrashReportService")
	if is_android_3d_experimental() and crash_reporter != null and crash_reporter.android_3d_recovery_required:
		battle_presentation_mode = "2d"
		crash_reporter.android_3d_recovered_this_session = true
		data["battle_presentation_mode"] = "2d"
		# Do not start a probe or stack another prompt over the recovery report.
		data["android_advice_seen"] = true
		data["android_advice_tier"] = "performance"
		data["android_auto_preset"] = ""
		data["android_auto_fps"] = 30
		var recovery_file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
		if recovery_file != null:
			recovery_file.store_string(JSON.stringify(data))
			recovery_file.close()
			crash_reporter.android_3d_recovery_required = false
	battle_3d_catalog_path = str(data.get("battle_3d_catalog_path", ""))
	battle_ui_layout = "classic" if data.get("battle_ui_layout", "immersive") == "classic" else "immersive"
	if not supports_3d_presentation():
		battle_presentation_mode = "2d"
		# No choice was offered on these platforms. Leave onboarding pending if
		# model rendering becomes available there in a future client.
		battle_visual_choice_completed = false
	if OS.has_feature("mobile"):
		battle_ui_layout = "immersive"
	immersive_battle_log_open = bool(data.get("immersive_battle_log_open", false))
	immersive_chat_height = clampf(float(data.get("immersive_chat_height",420.0)),220,800)
	battle_3d_forest_manifest = str(data.get("battle_3d_forest_manifest", ""))
	# General settings no longer exposes development arena overrides. Do not
	# restore a hidden override from an older client; tools can set one per run.
	battle_3d_arena = "auto"
	battle_3d_camera_motion = bool(data.get("battle_3d_camera_motion", false))
	android_3d_move_camera = bool(data.get("android_3d_move_camera", true))
	android_3d_idle_camera_motion = bool(data.get("android_3d_idle_camera_motion", true))
	weather_effects = bool(data.get("weather_effects", weather_effects))
	terrain_effects = bool(data.get("terrain_effects", terrain_effects))
	display_own_name = bool(data.get("display_own_name", display_own_name))
	hide_other_players = bool(data.get("hide_other_players", hide_other_players))
	android_quality_preset = AndroidQuality.validate_preset(data.get("android_quality_preset", AndroidQuality.DEFAULT_PRESET))
	android_fps_limit = AndroidQuality.validate_fps(data.get("android_fps_limit", 60))
	android_profile = AndroidProfile.validate(data.get("android_profile"))
	if OS.has_feature("android"):
		android_advice_seen = data.get("android_advice_seen") is bool and data.android_advice_seen
		var tier: Variant = data.get("android_advice_tier")
		if tier is String and tier in HardwareAdvice.TIERS:
			_android_saved_tier = tier
			android_recommendation = tier
			var preset := str(data.get("android_auto_preset", ""))
			if HardwareAdvice.valid_preset(tier, preset):
				_android_auto_preset = preset
				# Older automatic Medium recommendations already passed a 60 FPS probe.
				_android_auto_fps = HardwareAdvice.automatic_fps(preset, data.get("android_auto_fps", 60))
			# Offer the new test once to previous automatic 2D users. Preserve recovery.
			if not data.has("android_auto_preset") and tier != "performance" and is_android_3d_experimental() \
					and android_profile == "auto" and battle_presentation_mode == "2d":
				android_advice_seen = false
	# Older builds always wrote false, including when the toggle was never used.
	if data.get("android_adaptive") is bool and (data.get("android_adaptive_explicit", data.android_adaptive) == true):
		_adaptive_override = data.android_adaptive
	android_battery_saver = data.get("android_battery_saver") is bool and data.android_battery_saver
	android_override_fps = data.get("android_override_fps") is bool and data.android_override_fps
	android_override_quality = data.get("android_override_quality") is bool and data.android_override_quality
	_resolve_android_profile()
	desktop_battle_quality_preset = BattleQuality.validate_preset(data.get("desktop_battle_quality_preset", BattleQuality.DEFAULT_PRESET))
	desktop_fps_limit = BattleQuality.validate_fps(data.get("desktop_fps_limit", 0))
	# Enable diagnostics by default, while preserving a saved opt-out. Invalid
	# values remain disabled rather than being coerced into permission to share.
	var saved_performance: Variant = data.get("share_android_performance", true)
	share_android_performance = saved_performance is bool and saved_performance == true
	var saved_desktop_performance: Variant = data.get("share_desktop_performance", true)
	share_desktop_performance = saved_desktop_performance is bool and saved_desktop_performance == true
	performance_details = bool(data.get("performance_details", false))
	show_performance = bool(data.get("show_performance", false))
	fullscreen = bool(data.get("fullscreen", fullscreen))
	window_resolution = _validated_window_resolution(data.get("window_resolution", window_resolution))
	var has_world_pixel_scale := data.has("world_pixel_scale")
	world_pixel_scale = PixelPerfectRendering.validate_scale(
		data.get("world_pixel_scale", world_pixel_scale)
	)
	var has_world_pixel_scale_mode := data.has("world_pixel_scale_mode")
	world_pixel_scale_mode = _validated_world_pixel_scale_mode(
		data.get(
			"world_pixel_scale_mode",
			WORLD_PIXEL_SCALE_MODE_FIXED if has_world_pixel_scale else WORLD_PIXEL_SCALE_MODE_AUTO
		)
	)
	bag_mount_tab = BAG_MOUNT_FILTER.normalize_tab(str(data.get("bag_mount_tab", "all")))
	selected_land_mount_id = MountServiceScript.resolve_mount_id_for_mode(
		str(data.get("selected_land_mount_id", selected_land_mount_id)),
		MOUNT_MODE_LAND,
		true
	)
	selected_surf_mount_id = MountServiceScript.resolve_mount_id_for_mode(
		str(data.get("selected_surf_mount_id", selected_surf_mount_id)),
		MOUNT_MODE_SURF,
		true
	)
	ui_scale = _validated_ui_scale(data.get("ui_scale", DEFAULT_UI_SCALE))
	cursor_scale = _validated_cursor_scale(data.get("cursor_scale", cursor_scale))
	master_volume = _validated_volume(data.get("master_volume", master_volume))
	music_volume = _validated_volume(data.get("music_volume", music_volume))
	_load_sfx_volumes(data)
	pokemon_cry_volume = _validated_volume(data.get("pokemon_cry_volume", pokemon_cry_volume))
	ui_volume = _validated_volume(data.get("ui_volume", ui_volume))
	notification_volume = _validated_volume(data.get("notification_volume", notification_volume))
	battle_music_track = str(data.get("battle_music_track", battle_music_track)).strip_edges()
	if battle_music_track == "":
		battle_music_track = BATTLE_MUSIC_DEFAULT
	locale = LocalizationManager.normalize_locale(
		str(data.get("locale", LocalizationManager.get_preferred_system_locale()))
	)
	var has_content_name_language := data.has("content_name_language")
	var has_legacy_cosmetic_selection := data.has("sprite_style") or data.has("anime_pokemon_cries")
	content_name_language = _validated_content_name_language(
		str(data.get("content_name_language", _default_content_name_language(locale)))
	)
	enabled_language_chats = _validated_language_chats(
		data.get("enabled_language_chats", enabled_language_chats)
	)
	var stored_input_bindings: Variant = data.get("input_bindings", input_bindings)
	var input_bindings_migrated := (
		stored_input_bindings is Dictionary
		and int((stored_input_bindings as Dictionary).get(
			"toggle_running_shoes",
			DEFAULT_INPUT_BINDINGS["toggle_running_shoes"]
		)) == int(LEGACY_RUNNING_SHOES_DEFAULT)
	)
	input_bindings = _validated_input_bindings(stored_input_bindings)
	var launcher_changed := _apply_launcher_locale_argument()
	if not has_content_name_language:
		content_name_language = _default_content_name_language(locale)
	if (
		launcher_changed
		or input_bindings_migrated
		or not has_content_name_language
		or not has_world_pixel_scale_mode
		or has_legacy_cosmetic_selection
	):
		save_settings()
	_apply_runtime_settings()


func _apply_launcher_locale_argument() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--locale="):
			var launcher_locale := LocalizationManager.normalize_locale(argument.trim_prefix("--locale="))
			var changed := locale != launcher_locale
			locale = launcher_locale
			return changed
	return false


func save_settings() -> bool:
	var data: Dictionary = {
		"battle_animations": battle_animations,
		"battle_presentation_mode": battle_presentation_mode,
		"battle_presentation_schema": 2,
		"battle_visual_choice_completed": battle_visual_choice_completed,
		"battle_visual_choice_version": battle_visual_choice_version,
		"android_visual_choice_version": android_visual_choice_version,
		"battle_3d_catalog_path": battle_3d_catalog_path,
		"battle_ui_layout": battle_ui_layout,
		"immersive_battle_log_open": immersive_battle_log_open,
		"immersive_chat_height": immersive_chat_height,
		"battle_3d_forest_manifest": battle_3d_forest_manifest,
		"battle_3d_camera_motion": battle_3d_camera_motion,
		"android_3d_move_camera": android_3d_move_camera,
		"android_3d_idle_camera_motion": android_3d_idle_camera_motion,
		"weather_effects": weather_effects,
		"terrain_effects": terrain_effects,
		"display_own_name": display_own_name,
		"hide_other_players": hide_other_players,
		"android_quality_preset": android_quality_preset,
		"android_fps_limit": android_fps_limit,
		"android_profile": android_profile,
		"android_adaptive": android_adaptive,
		"android_adaptive_explicit": _adaptive_override is bool,
		"android_battery_saver": android_battery_saver,
		"android_override_fps": android_override_fps,
		"android_override_quality": android_override_quality,
		"desktop_battle_quality_preset": desktop_battle_quality_preset,
		"desktop_fps_limit": desktop_fps_limit,
		"share_android_performance": share_android_performance,
		"share_desktop_performance": share_desktop_performance,
		"performance_details": performance_details,
		"show_performance": show_performance,
		"fullscreen": fullscreen,
		"window_resolution": {
			"width": window_resolution.x,
			"height": window_resolution.y,
		},
		"world_pixel_scale": world_pixel_scale,
		"world_pixel_scale_mode": world_pixel_scale_mode,
		"bag_mount_tab": bag_mount_tab,
		"selected_land_mount_id": selected_land_mount_id,
		"selected_surf_mount_id": selected_surf_mount_id,
		"ui_scale": ui_scale,
		"cursor_scale": cursor_scale,
		"master_volume": master_volume,
		"music_volume": music_volume,
		"battle_sfx_volume": battle_sfx_volume,
		"overworld_sfx_volume": overworld_sfx_volume,
		"pokemon_cry_volume": pokemon_cry_volume,
		"ui_volume": ui_volume,
		"notification_volume": notification_volume,
		"battle_music_track": battle_music_track,
		"locale": locale,
		"content_name_language": content_name_language,
		"enabled_language_chats": enabled_language_chats,
		"input_bindings": input_bindings,
	}
	if OS.has_feature("android"):
		data["android_advice_seen"] = android_advice_seen
		data["android_advice_tier"] = _android_saved_tier
		data["android_auto_preset"] = _android_auto_preset
		data["android_auto_fps"] = _android_auto_fps

	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save settings to %s" % SETTINGS_PATH)
		return false

	file.store_string(JSON.stringify(data, "\t"))
	var saved := file.get_error() == OK
	file.close()
	return saved


func needs_battle_visual_choice() -> bool:
	return supports_3d_presentation() and not battle_visual_choice_completed


func supports_3d_presentation() -> bool:
	return supports_battle_visual_choice(OS.has_feature("web"), OS.has_feature("mobile"), is_android_3d_experimental())

func is_android_3d_experimental() -> bool:
	return OS.has_feature("android") and not OS.has_feature("web") and OS.has_feature("android_3d_experimental")


static func supports_battle_visual_choice(is_web: bool, is_mobile: bool, android_experimental := false) -> bool:
	return not is_web and (not is_mobile or android_experimental)


func confirm_battle_visual_choice(mode: String) -> bool:
	if mode not in ["2d", "3d"] or not supports_3d_presentation():
		return false
	var previous_mode := battle_presentation_mode
	var previous_completed := battle_visual_choice_completed
	var previous_version := battle_visual_choice_version
	var previous_android_version := android_visual_choice_version
	battle_presentation_mode = mode
	battle_visual_choice_completed = true
	battle_visual_choice_version = BATTLE_VISUAL_CHOICE_VERSION
	if is_android_3d_experimental():
		android_visual_choice_version = ANDROID_VISUAL_CHOICE_VERSION
	if not save_settings():
		battle_presentation_mode = previous_mode
		battle_visual_choice_completed = previous_completed
		battle_visual_choice_version = previous_version
		android_visual_choice_version = previous_android_version
		return false
	settings_changed.emit()
	return true


func set_battle_animations(enabled: bool) -> void:
	if battle_animations == enabled:
		return

	battle_animations = enabled
	_save_and_emit()

func set_battle_presentation_mode(mode: String) -> void:
	if is_android_3d_experimental() and mode == "2.5d":
		return
	var validated := mode if mode in ["2d", "2.5d", "3d"] and supports_3d_presentation() else "2d"
	var completing_choice := needs_battle_visual_choice() and mode in ["2d", "2.5d", "3d"]
	if battle_presentation_mode == validated and not completing_choice:
		return
	battle_presentation_mode = validated
	if completing_choice:
		battle_visual_choice_completed = true
		battle_visual_choice_version = BATTLE_VISUAL_CHOICE_VERSION
		if is_android_3d_experimental():
			android_visual_choice_version = ANDROID_VISUAL_CHOICE_VERSION
	_save_and_emit()

func set_battle_3d_catalog_path(path: String) -> void:
	var previous := get_battle_3d_catalog_path()
	_manual_model_catalog_this_session = true
	if battle_3d_catalog_path == path and previous == path:
		return
	battle_3d_catalog_path = path
	_save_and_emit()

func get_battle_3d_catalog_path() -> String:
	if not OS.has_feature("web") and not _manual_model_catalog_this_session:
		var selected := OS.get_environment("POKEAETHER_MODEL_CATALOG")
		if selected.is_absolute_path() and not selected.is_empty():
			return selected
	return battle_3d_catalog_path

func has_manual_battle_3d_catalog_selection() -> bool:
	return _manual_model_catalog_this_session

func set_battle_3d_arena(id: String) -> void:
	battle_3d_arena = preload("res://scripts/battle/arenas/arena_catalog.gd").validate_selection(id)
	_save_and_emit()

func set_battle_ui_layout(value: String) -> void:
	battle_ui_layout = "classic" if value == "classic" and not OS.has_feature("mobile") else "immersive"
	_save_and_emit()

func set_immersive_battle_log_open(value: bool) -> void:
	immersive_battle_log_open = value
	_save_and_emit()

func set_immersive_chat_height(value: float) -> void:
	immersive_chat_height = clampf(value,220,800)
	_save_and_emit()

func set_battle_3d_forest_manifest(path: String) -> void:
	battle_3d_forest_manifest = path
	_save_and_emit()

func get_battle_3d_forest_manifest() -> String:
	if is_android_3d_experimental():
		var service := get_node_or_null("/root/Android3DEnvironmentService")
		return service.manifest_path() if service != null else ""
	var configured_manifest := battle_3d_forest_manifest.strip_edges()
	if not configured_manifest.is_empty() and FileAccess.file_exists(configured_manifest):
		return configured_manifest
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		var installed := OS.get_environment("POKEAETHER_FOREST_MANIFEST")
		if installed.is_absolute_path() and FileAccess.file_exists(installed):
			return installed
	var editor_manifest := _editor_installed_forest_manifest(
		ProjectSettings.globalize_path("user://"),
		OS.has_feature("editor")
	)
	if not editor_manifest.is_empty():
		return editor_manifest
	# Developer installs made before the required launcher pack keep their
	# deterministic forest runtime beside the explicitly selected local catalog.
	if not OS.has_feature("web") and not OS.has_feature("mobile") and not battle_3d_catalog_path.is_empty():
		var candidate := battle_3d_catalog_path.get_base_dir().get_base_dir().get_base_dir().path_join("forest-runtime/forest.json")
		if FileAccess.file_exists(candidate):
			return candidate
	return ""


func _editor_installed_forest_manifest(game_user_data_dir: String, editor_build: bool) -> String:
	if not editor_build:
		return ""
	var app_userdata_dir := game_user_data_dir.trim_suffix("/").get_base_dir()
	var launcher_data_dir := app_userdata_dir.path_join("PokeAether Launcher/game")
	var manifest := launcher_data_dir.path_join("forest-runtime/forest.json")
	var pack := manifest.get_base_dir().path_join("forest.pck")
	return manifest if FileAccess.file_exists(manifest) and FileAccess.file_exists(pack) else ""


func set_battle_3d_camera_motion(enabled: bool) -> void:
	if battle_3d_camera_motion == enabled:
		return
	battle_3d_camera_motion = enabled
	_save_and_emit()


func set_android_3d_move_camera(enabled: bool) -> void:
	if android_3d_move_camera == enabled:
		return
	android_3d_move_camera = enabled
	_save_and_emit()


func set_android_3d_idle_camera_motion(enabled: bool) -> void:
	if android_3d_idle_camera_motion == enabled:
		return
	android_3d_idle_camera_motion = enabled
	_save_and_emit()


func set_weather_effects(enabled: bool) -> void:
	if weather_effects == enabled:
		return

	weather_effects = enabled
	_save_and_emit()


func set_terrain_effects(enabled: bool) -> void:
	if terrain_effects == enabled:
		return

	terrain_effects = enabled
	_save_and_emit()


func set_display_own_name(enabled: bool) -> void:
	if display_own_name == enabled:
		return

	display_own_name = enabled
	_save_and_emit()


func set_hide_other_players(enabled: bool) -> void:
	if hide_other_players == enabled:
		return

	hide_other_players = enabled
	_save_and_emit()


func get_active_sprite_style() -> String:
	if OS.has_feature("mobile"):
		return SPRITE_STYLE_ANIMATED
	return SPRITE_STYLE_PIXEL if ContentPacks.has_sprite_collection_style("gen5") else SPRITE_STYLE_ANIMATED


func get_battle_quality_preset() -> String:
	if OS.has_feature("android"): return "low" if android_force_low else effective_android_quality()
	return desktop_battle_quality_preset if OS.has_feature("pc") else BattleQuality.DEFAULT_PRESET


func set_desktop_battle_quality_preset(value: String) -> void:
	var preset := BattleQuality.validate_preset(value)
	if preset == desktop_battle_quality_preset: return
	desktop_battle_quality_preset = preset
	if OS.has_feature("pc"):
		var pool := preload("res://scripts/battle/arenas/shared/environment_pool.gd").get_current()
		if pool != null: pool.discard_when_unused()
	_save_and_emit()


func set_desktop_fps_limit(value: int) -> void:
	desktop_fps_limit = BattleQuality.validate_fps(value)
	_apply_frame_limit()
	_save_and_emit()


func needs_android_advice() -> bool:
	return OS.has_feature("android") and not OS.has_feature("web") and not android_advice_seen


func android_settings_heavy() -> bool:
	if not OS.has_feature("android") or android_recommendation != "performance":
		return false
	return effective_android_fps() > 30 or active_android_profile in ["balanced", "quality", "ultra"] \
		or battle_presentation_mode == "3d"


func finish_android_advice(tier: String, apply: bool, preset := "", fps := 30) -> bool:
	if not OS.has_feature("android") or tier not in HardwareAdvice.TIERS:
		return false
	# Persist the complete decision in one write, before changing runtime budgets.
	var previous := effective_android_quality()
	var before := {}
	for key in ["_android_auto_preset", "_android_auto_fps", "android_advice_seen", "_android_saved_tier", "android_recommendation", "android_profile",
			"android_override_fps", "android_override_quality", "battle_presentation_mode",
			"battle_visual_choice_completed", "battle_visual_choice_version", "android_visual_choice_version"]:
		before[key] = get(key)
	android_advice_seen = true
	# Choosing manual setup must not change an existing automatic profile.
	if apply or android_profile != "auto":
		_android_auto_preset = preset if is_android_3d_experimental() and HardwareAdvice.valid_preset(tier, preset) else ""
		_android_auto_fps = HardwareAdvice.automatic_fps(_android_auto_preset, fps)
		_android_saved_tier = tier
		android_recommendation = tier
	if apply:
		android_profile = "auto"
		android_override_fps = false
		android_override_quality = false
		battle_presentation_mode = "2d" if _android_auto_preset.is_empty() else "3d"
		if supports_3d_presentation():
			battle_visual_choice_completed = true
			battle_visual_choice_version = BATTLE_VISUAL_CHOICE_VERSION
			if is_android_3d_experimental():
				android_visual_choice_version = ANDROID_VISUAL_CHOICE_VERSION
	if not save_settings():
		for key in before:
			set(key, before[key])
		return false
	_update_android_budgets(previous)
	settings_changed.emit()
	return true


func _resolve_android_profile() -> void:
	active_android_profile = AndroidProfile.resolve(android_profile, android_recommendation, android_battery_saver) if OS.has_feature("android") else "manual"


func effective_android_quality() -> String:
	if active_android_profile == "manual" or (android_override_quality and not android_battery_saver):
		return android_quality_preset
	if android_profile == "auto" and HardwareAdvice.valid_preset(active_android_profile, _android_auto_preset):
		return _android_auto_preset
	return AndroidProfile.battle_quality(active_android_profile)


func effective_android_fps() -> int:
	if active_android_profile == "manual" or (android_override_fps and not android_battery_saver):
		return android_fps_limit
	return android_profile_fps()


func android_profile_fps() -> int:
	if android_profile == "auto" and not android_battery_saver:
		return _android_auto_fps
	return AndroidProfile.fps(active_android_profile)


func set_android_profile(value: String) -> void:
	var previous := effective_android_quality()
	android_profile = AndroidProfile.validate(value)
	_apply_android_preferences(previous)


func set_android_adaptive(enabled: bool) -> void:
	_adaptive_override = enabled
	_apply_frame_limit()
	_save_and_emit()


func set_android_visual_reduction(reduced: bool, scale := 1.0, force_low := false) -> void:
	android_raster_scale = scale
	android_force_low = force_low
	if android_reduced != reduced:
		android_reduced = reduced
		android_visual_budget_changed.emit()


func set_android_battery_saver(enabled: bool) -> void:
	var previous := effective_android_quality()
	android_battery_saver = enabled
	_apply_android_preferences(previous)


func set_android_quality_preset(value: String) -> void:
	var previous := effective_android_quality()
	android_override_quality = android_profile != "manual" and value != "profile"
	if value != "profile":
		android_quality_preset = AndroidQuality.validate_preset(value)
	_apply_android_preferences(previous)


func set_android_fps_limit(value: int) -> void:
	var previous := effective_android_quality()
	android_override_fps = android_profile != "manual" and value != 0
	if value != 0:
		android_fps_limit = AndroidQuality.validate_fps(value)
	_apply_android_preferences(previous)


func _apply_android_preferences(previous_quality: String) -> void:
	_update_android_budgets(previous_quality)
	_save_and_emit()


func _update_android_budgets(previous_quality: String) -> void:
	_resolve_android_profile()
	if OS.has_feature("android"):
		_apply_frame_limit()
		# Keep a borrowed arena intact until its battle finishes.
		if previous_quality != effective_android_quality():
			var pool := preload("res://scripts/battle/arenas/shared/environment_pool.gd").get_current()
			if pool != null:
				pool.discard_when_unused()


func set_share_android_performance(enabled: bool) -> void:
	share_android_performance = enabled
	save_settings()
	settings_changed.emit()


func set_share_desktop_performance(enabled: bool) -> void:
	share_desktop_performance = enabled
	save_settings()
	settings_changed.emit()


func _apply_frame_limit() -> void:
	if OS.has_feature("android"):
		if android_session != null:
			android_session.configure()
		else:
			Engine.max_fps = effective_android_fps()
	elif OS.has_feature("pc"):
		Engine.max_fps = desktop_fps_limit


func set_performance_details(enabled: bool) -> void:
	if performance_details == enabled:
		return
	performance_details = enabled
	_save_and_emit()


func set_show_performance(enabled: bool) -> void:
	if show_performance == enabled:
		return
	show_performance = enabled
	_save_and_emit()


func set_fullscreen(enabled: bool) -> void:
	if OS.has_feature("mobile"):
		return
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.pokeaetherFullscreen?.request(%s)" % ("true" if enabled else "false"), true)
		return
	if fullscreen == enabled:
		return

	fullscreen = enabled
	_apply_display_settings()
	_save_and_emit()


func set_window_resolution(resolution: Vector2i) -> void:
	if OS.has_feature("mobile"):
		return
	var validated_resolution: Vector2i = _validated_window_resolution(resolution)
	if window_resolution == validated_resolution:
		return

	window_resolution = validated_resolution
	_apply_display_settings()
	_save_and_emit()


func set_world_pixel_scale(value: float) -> void:
	var validated_scale := PixelPerfectRendering.validate_scale(value)
	if world_pixel_scale_mode == WORLD_PIXEL_SCALE_MODE_FIXED and world_pixel_scale == validated_scale:
		return

	world_pixel_scale = validated_scale
	world_pixel_scale_mode = WORLD_PIXEL_SCALE_MODE_FIXED
	world_pixel_scale_changed.emit(world_pixel_scale)
	_save_and_emit()


func set_world_pixel_scale_auto() -> void:
	if world_pixel_scale_mode == WORLD_PIXEL_SCALE_MODE_AUTO:
		return
	world_pixel_scale_mode = WORLD_PIXEL_SCALE_MODE_AUTO
	world_pixel_scale_changed.emit(get_effective_world_pixel_scale())
	_save_and_emit()


func is_world_pixel_scale_auto() -> bool:
	return world_pixel_scale_mode == WORLD_PIXEL_SCALE_MODE_AUTO


func get_effective_world_pixel_scale(viewport_size: Vector2i = Vector2i.ZERO) -> float:
	var resolved_viewport_size := viewport_size
	if resolved_viewport_size == Vector2i.ZERO and get_tree() != null:
		resolved_viewport_size = get_window().size
	if is_world_pixel_scale_auto():
		return PixelPerfectRendering.default_scale_for_viewport(resolved_viewport_size)
	return PixelPerfectRendering.resolve_scale(world_pixel_scale, resolved_viewport_size)


func get_selected_mount_id(movement_mode: String) -> String:
	match movement_mode.strip_edges().to_lower():
		MOUNT_MODE_LAND:
			return selected_land_mount_id
		MOUNT_MODE_SURF:
			return selected_surf_mount_id
	return ""


func set_input_binding(action: String, keycode: Key) -> bool:
	var normalized_action := action.strip_edges().to_lower()
	if normalized_action not in CONFIGURABLE_INPUT_ACTIONS or keycode == KEY_NONE:
		return false
	if int(input_bindings.get(normalized_action, KEY_NONE)) == int(keycode):
		_apply_input_binding(normalized_action, keycode)
		return true
	input_bindings[normalized_action] = int(keycode)
	_apply_input_binding(normalized_action, keycode)
	input_binding_changed.emit(normalized_action, keycode)
	_save_and_emit()
	return true


func reset_input_binding(action: String) -> bool:
	var normalized_action := action.strip_edges().to_lower()
	if normalized_action not in CONFIGURABLE_INPUT_ACTIONS:
		return false
	var default_keycode: Key = int(DEFAULT_INPUT_BINDINGS.get(normalized_action, KEY_NONE))
	return set_input_binding(normalized_action, default_keycode)


func get_input_binding_keycode(action: String) -> Key:
	var normalized_action := action.strip_edges().to_lower()
	var keycode: Key = int(input_bindings.get(
		normalized_action,
		DEFAULT_INPUT_BINDINGS.get(normalized_action, KEY_NONE)
	))
	return keycode


func get_input_binding_label(action: String) -> String:
	var keycode := get_input_binding_keycode(action)
	var label := OS.get_keycode_string(keycode).strip_edges()
	return label if not label.is_empty() else "?"


func set_selected_mount_id(movement_mode: String, mount_id: String) -> bool:
	var normalized_mode := movement_mode.strip_edges().to_lower()
	if normalized_mode not in MountServiceScript.AVAILABLE_MOVEMENT_MODES:
		return false
	var resolved_mount_id := MountServiceScript.resolve_mount_id_for_mode(
		mount_id,
		normalized_mode
	)
	if resolved_mount_id == "":
		return false
	if get_selected_mount_id(normalized_mode) == resolved_mount_id:
		return true

	if normalized_mode == MOUNT_MODE_LAND:
		selected_land_mount_id = resolved_mount_id
	else:
		selected_surf_mount_id = resolved_mount_id
	mount_loadout_changed.emit(normalized_mode, resolved_mount_id)
	_save_and_emit()
	return true


func set_ui_scale(value: float) -> void:
	var validated := _validated_ui_scale(value)
	if is_equal_approx(ui_scale, validated):
		return
	ui_scale = validated
	WindowFit.apply_ui_scale()
	_save_and_emit()


func _validated_ui_scale(value: Variant) -> float:
	if not (value is float or value is int) or not is_finite(float(value)):
		return DEFAULT_UI_SCALE
	return clampf(float(value), MIN_UI_SCALE, MAX_UI_SCALE)


func set_cursor_scale(value: float) -> void:
	var validated_scale := _validated_cursor_scale(value)
	if is_equal_approx(cursor_scale, validated_scale):
		return

	cursor_scale = validated_scale
	CursorThemeManager.set_cursor_scale(cursor_scale)
	_save_and_emit()


func set_locale(value: String) -> void:
	var validated_locale: String = LocalizationManager.normalize_locale(value)
	if locale == validated_locale:
		LocalizationManager.set_locale(locale)
		return

	locale = validated_locale
	LocalizationManager.set_locale(locale)
	_save_and_emit()


func set_content_name_language(value: String) -> void:
	var validated_value := _validated_content_name_language(value)
	if content_name_language == validated_value:
		return

	content_name_language = validated_value
	_save_and_emit()
	LocalizationManager.refresh_current_locale()


func get_content_name_locale() -> String:
	return (
		LocalizationManager.DEFAULT_LOCALE
		if content_name_language == CONTENT_NAME_LANGUAGE_ENGLISH
		else LocalizationManager.current_locale
	)


func set_master_volume(volume: float) -> void:
	var validated_volume: float = _validated_volume(volume)
	if is_equal_approx(master_volume, validated_volume):
		return

	master_volume = validated_volume
	_apply_audio_bus_volume(MASTER_BUS, master_volume)
	if OS.has_feature("web"):
		MusicManager.refresh_web_volume()
	_save_and_emit()


func set_music_volume(volume: float) -> void:
	var validated_volume: float = _validated_volume(volume)
	if is_equal_approx(music_volume, validated_volume):
		return

	music_volume = validated_volume
	_apply_audio_bus_volume(MUSIC_BUS, music_volume)
	if OS.has_feature("web"):
		MusicManager.refresh_web_volume()
	_save_and_emit()


func _load_sfx_volumes(data: Dictionary) -> void:
	# Preserve the previous mix on first upgrade, including muted SFX. Each
	# explicit new preference wins over the legacy value independently.
	var legacy := _validated_volume(data.get("sfx_volume", 75.0))
	battle_sfx_volume = _validated_volume(data.get("battle_sfx_volume", legacy))
	overworld_sfx_volume = _validated_volume(data.get("overworld_sfx_volume", legacy))


func set_battle_sfx_volume(volume: float) -> void:
	var validated_volume := _validated_volume(volume)
	if is_equal_approx(battle_sfx_volume, validated_volume):
		return
	battle_sfx_volume = validated_volume
	_apply_audio_bus_volume(BATTLE_SFX_BUS, battle_sfx_volume)
	_save_and_emit()


func set_overworld_sfx_volume(volume: float) -> void:
	var validated_volume := _validated_volume(volume)
	if is_equal_approx(overworld_sfx_volume, validated_volume):
		return
	overworld_sfx_volume = validated_volume
	_apply_audio_bus_volume(OVERWORLD_SFX_BUS, overworld_sfx_volume)
	_save_and_emit()


func get_audio_category_volume(bus: String) -> float:
	match bus:
		BATTLE_SFX_BUS: return battle_sfx_volume
		OVERWORLD_SFX_BUS: return overworld_sfx_volume
		NOTIFICATION_BUS: return notification_volume
		UI_BUS: return ui_volume
		POKEMON_CRY_BUS: return pokemon_cry_volume
		MUSIC_BUS: return music_volume
	return 100.0


func set_pokemon_cry_volume(volume: float) -> void:
	var validated_volume: float = _validated_volume(volume)
	if is_equal_approx(pokemon_cry_volume, validated_volume):
		return

	pokemon_cry_volume = validated_volume
	_apply_audio_bus_volume(POKEMON_CRY_BUS, pokemon_cry_volume)
	_save_and_emit()


func set_ui_volume(volume: float) -> void:
	var validated_volume: float = _validated_volume(volume)
	if is_equal_approx(ui_volume, validated_volume):
		return

	ui_volume = validated_volume
	_apply_audio_bus_volume(UI_BUS, ui_volume)
	_save_and_emit()


func set_notification_volume(volume: float) -> void:
	var validated_volume: float = _validated_volume(volume)
	if is_equal_approx(notification_volume, validated_volume):
		return

	notification_volume = validated_volume
	_apply_audio_bus_volume(NOTIFICATION_BUS, notification_volume)
	_save_and_emit()


func set_battle_music_track(track_id: String) -> void:
	var validated_track_id: String = track_id.strip_edges()
	if validated_track_id == "":
		validated_track_id = BATTLE_MUSIC_DEFAULT
	if battle_music_track == validated_track_id:
		return

	battle_music_track = validated_track_id
	_save_and_emit()


func set_enabled_language_chats(channels: Array[String]) -> void:
	var validated_channels := _validated_language_chats(channels)
	if enabled_language_chats == validated_channels:
		return

	enabled_language_chats = validated_channels
	_save_and_emit()


func reset_enabled_language_chats() -> void:
	set_enabled_language_chats([])


func set_bag_mount_tab(tab_id: String) -> void:
	var normalized := BAG_MOUNT_FILTER.normalize_tab(tab_id)
	if bag_mount_tab == normalized:
		return
	bag_mount_tab = normalized
	save_settings()


func _save_and_emit() -> void:
	save_settings()
	settings_changed.emit()


func _validated_content_name_language(value: String) -> String:
	return (
		CONTENT_NAME_LANGUAGE_LOCALIZED
		if value == CONTENT_NAME_LANGUAGE_LOCALIZED
		else CONTENT_NAME_LANGUAGE_ENGLISH
	)


func _default_content_name_language(interface_locale: String) -> String:
	return (
		CONTENT_NAME_LANGUAGE_LOCALIZED
		if LocalizationManager.normalize_locale(interface_locale) in ["pt_BR", "zh_CN"]
		else CONTENT_NAME_LANGUAGE_ENGLISH
	)


func _validated_volume(volume: Variant) -> float:
	return clampf(float(volume), 0.0, 100.0)


func _validated_cursor_scale(value: Variant) -> float:
	return clampf(float(value), MIN_CURSOR_SCALE, MAX_CURSOR_SCALE)


func _validated_world_pixel_scale_mode(value: Variant) -> String:
	return (
		WORLD_PIXEL_SCALE_MODE_AUTO
		if str(value) == WORLD_PIXEL_SCALE_MODE_AUTO
		else WORLD_PIXEL_SCALE_MODE_FIXED
	)


func _validated_language_chats(value: Variant) -> Array[String]:
	var channels: Array[String] = []
	if value is Array:
		for channel_value: Variant in value as Array:
			var channel := str(channel_value)
			if channel in AVAILABLE_LANGUAGE_CHATS and not channels.has(channel):
				channels.append(channel)
	return channels


func _validated_input_bindings(value: Variant) -> Dictionary:
	var source: Dictionary = value as Dictionary if value is Dictionary else {}
	var bindings := DEFAULT_INPUT_BINDINGS.duplicate()
	for action: String in CONFIGURABLE_INPUT_ACTIONS:
		var keycode := int(source.get(action, bindings.get(action, KEY_NONE)))
		if action == "toggle_running_shoes" and keycode == int(LEGACY_RUNNING_SHOES_DEFAULT):
			keycode = int(DEFAULT_INPUT_BINDINGS[action])
		if keycode != int(KEY_NONE):
			bindings[action] = keycode
	return bindings


func _validated_window_resolution(resolution: Variant) -> Vector2i:
	if resolution is Vector2i:
		return _closest_available_resolution(resolution as Vector2i)

	if resolution is Vector2:
		var vector_resolution: Vector2 = resolution as Vector2
		return _closest_available_resolution(Vector2i(int(vector_resolution.x), int(vector_resolution.y)))

	if resolution is Dictionary:
		var resolution_data: Dictionary = resolution as Dictionary
		return _closest_available_resolution(Vector2i(
			int(resolution_data.get("width", DEFAULT_WINDOW_RESOLUTION.x)),
			int(resolution_data.get("height", DEFAULT_WINDOW_RESOLUTION.y))
		))

	if resolution is Array:
		var resolution_parts: Array = resolution as Array
		if resolution_parts.size() >= 2:
			return _closest_available_resolution(Vector2i(int(resolution_parts[0]), int(resolution_parts[1])))

	return DEFAULT_WINDOW_RESOLUTION


func _closest_available_resolution(resolution: Vector2i) -> Vector2i:
	for available_resolution: Vector2i in AVAILABLE_WINDOW_RESOLUTIONS:
		if available_resolution == resolution:
			return available_resolution

	return DEFAULT_WINDOW_RESOLUTION


func _ensure_audio_buses() -> void:
	_ensure_audio_bus(MUSIC_BUS)
	_ensure_audio_bus(BATTLE_SFX_BUS)
	_ensure_audio_bus(OVERWORLD_SFX_BUS)
	_ensure_audio_bus(POKEMON_CRY_BUS)
	_ensure_audio_bus(UI_BUS)
	_ensure_audio_bus(NOTIFICATION_BUS)


func _ensure_audio_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return

	AudioServer.add_bus()
	var bus_index: int = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(bus_index, bus_name)
	AudioServer.set_bus_send(bus_index, MASTER_BUS)


func _apply_runtime_settings() -> void:
	_apply_frame_limit()
	WindowFit.apply_ui_scale()
	_apply_pixel_rendering_defaults()
	_apply_input_bindings()
	LocalizationManager.set_locale(locale)
	CursorThemeManager.set_cursor_scale(cursor_scale)
	_apply_audio_settings()
	_apply_display_settings()


func _apply_input_bindings() -> void:
	for action: String in CONFIGURABLE_INPUT_ACTIONS:
		_apply_input_binding(action, get_input_binding_keycode(action))


func _apply_input_binding(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action) or keycode == KEY_NONE:
		return
	InputMap.action_erase_events(action)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)


func _apply_pixel_rendering_defaults() -> void:
	if get_tree() == null:
		return
	var root_viewport := get_tree().root
	root_viewport.snap_2d_transforms_to_pixel = true
	root_viewport.snap_2d_vertices_to_pixel = true


func _apply_audio_settings() -> void:
	_apply_audio_bus_volume(MASTER_BUS, master_volume)
	_apply_audio_bus_volume(MUSIC_BUS, music_volume)
	_apply_audio_bus_volume(BATTLE_SFX_BUS, battle_sfx_volume)
	_apply_audio_bus_volume(OVERWORLD_SFX_BUS, overworld_sfx_volume)
	_apply_audio_bus_volume(POKEMON_CRY_BUS, pokemon_cry_volume)
	_apply_audio_bus_volume(UI_BUS, ui_volume)
	_apply_audio_bus_volume(NOTIFICATION_BUS, notification_volume)


func _apply_audio_bus_volume(bus_name: String, volume: float) -> void:
	var bus_index: int = AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return

	var normalized_volume: float = clampf(volume / 100.0, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_index, normalized_volume <= 0.0)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(normalized_volume, 0.0001)))


func _apply_display_settings() -> void:
	if OS.has_feature("mobile"):
		return
	if OS.has_feature("web"):
		# Never enter fullscreen automatically from persisted settings.
		fullscreen = bool(JavaScriptBridge.eval("Boolean(window.pokeaetherFullscreen?.active())", true))
		return

	if fullscreen:
		WindowFit.apply_fullscreen()
		WindowFit.apply_fullscreen_deferred()
		return

	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	WindowFit.fit_window_to_screen_deferred(window_resolution)
