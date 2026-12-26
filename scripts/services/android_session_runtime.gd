extends Node
## Owned by SettingsManager on Android. Never writes preferences or sends samples.
const Policy := preload("res://scripts/services/android_session_policy.gd")
enum Scene { OTHER, WORLD, BATTLE, MENU }
var policy := Policy.new()
var idle := false
var _paused := false
var _suspended_rendering := false
var _unfocused := false
var _adaptive := false
var _battery := false
var _configured := 30
var _scene := Scene.OTHER
var _last_activity := 0
var _last_frame := 0
var _next_scene := 0
var _next_power := 0
var _game: Node
var _probe_limit := 0
const HISTORY := "user://android_battle_budget_v1"
var _learn := false
var _battle_3d := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_game = get_node("/root/GameState")
	configure()

func configure() -> void:
	var settings := get_parent()
	_configured = settings.effective_android_fps()
	_battery = settings.android_battery_saver
	_adaptive = settings.android_adaptive
	_learn = _adaptive and not _battery and settings.android_profile == "auto" and _configured == 60 \
		and not settings.android_override_quality and not settings.android_override_fps
	policy.cautious_start = _learn and FileAccess.file_exists(HISTORY)
	if not _adaptive:
		policy = Policy.new()
	_restart()

func foreground() -> bool:
	return not _paused and not _unfocused

func _notification(what: int) -> void:
	var was_active := foreground()
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_paused = true
			# Android may retire the surface while a frame is still pending.
			# Focus loss alone also occurs with visible system dialogs.
			if RenderingServer.render_loop_enabled:
				RenderingServer.render_loop_enabled = false
				_suspended_rendering = true
		NOTIFICATION_APPLICATION_RESUMED:
			_paused = false
			_restore_rendering()
		NOTIFICATION_APPLICATION_FOCUS_OUT: _unfocused = true
		NOTIFICATION_APPLICATION_FOCUS_IN: _unfocused = false
		_: return
	if was_active != foreground() and is_node_ready():
		_restart()

func _restore_rendering() -> void:
	if _suspended_rendering:
		_suspended_rendering = false
		RenderingServer.render_loop_enabled = true

func _exit_tree() -> void:
	_restore_rendering()

func _restart() -> void:
	var enabled := foreground() and (_adaptive or _battery)
	set_process(enabled)
	set_process_input(enabled)
	_last_activity = Time.get_ticks_usec()
	_last_frame = 0
	_next_scene = 0
	_next_power = 0
	policy.interrupt()
	idle = false
	_apply()

# Keep menu pacing and synthetic frames out of the advice test and session samples.
func set_probe_limit(limit: int) -> void:
	_probe_limit = limit
	policy.reset_frames()
	_last_frame = 0
	_activity(Time.get_ticks_usec())
	_apply()

func _apply() -> void:
	var limit := policy.gameplay_fps(_configured)
	if not foreground():
		limit = 10
	elif _probe_limit > 0:
		limit = _probe_limit
	elif idle:
		limit = 15
	elif _scene == Scene.MENU and (_adaptive or _battery):
		limit = mini(limit, 30)
	if Engine.max_fps != limit:
		Engine.max_fps = limit
	var scale := policy.raster_scale()
	if _learn and policy.cautious_start:
		scale = minf(scale, 0.9)
	# The learned margin only affects 3D raster size. Keep 2D and weather independent.
	get_parent().set_android_visual_reduction(policy.reduced(), scale, policy.hot)

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and absf(event.axis_value) < 0.2:
		return
	if event is InputEventMouseMotion and event.relative.is_zero_approx():
		return
	_activity(Time.get_ticks_usec())

func _activity(now: int) -> void:
	_last_activity = now
	if idle:
		idle = false
		_last_frame = 0
		_apply()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _probe_limit > 0:
		return
	if now >= _next_scene:
		_next_scene = now + 500_000
		_update_scene(now)
	if not _adaptive:
		return
	if now >= _next_power:
		_next_power = now + Policy.WINDOW_USEC
		var power := read_power()
		policy.sample_power(power.thermal, power.saver)
		_apply()
	if idle or _scene in [Scene.OTHER, Scene.MENU]:
		return
	if _last_frame > 0:
		_record_interval(now - _last_frame)
	_last_frame = now

func _record_interval(usec: int) -> void:
	var previous := policy.slow
	var cautious := policy.cautious_start
	policy.record_frame(usec, policy.gameplay_fps(_configured), _learn and _battle_3d and _scene == Scene.BATTLE)
	if cautious != policy.cautious_start:
		if policy.cautious_start:
			var marker := FileAccess.open(HISTORY, FileAccess.WRITE)
			if marker != null:
				marker.close()
		else:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(HISTORY))
	if cautious != policy.cautious_start or policy.slow != previous:
		_apply()

func menu_visibility_changed() -> void:
	# Re-evaluate on the next frame, after all overlay parents have changed.
	# Avoid holding the menu cap for half a second on return to a battle.
	_next_scene = 0

func _update_scene(now: int) -> void:
	var world: Node = _game.get_world()
	var scene := Scene.OTHER
	_battle_3d = false
	if world != null and world.get("is_loading_map") != true:
		if world.get("is_in_battle") == true:
			scene = Scene.BATTLE
			for stage in get_tree().get_nodes_in_group("performance_3d_stage"):
				if stage.is_visible_in_tree() and stage.active:
					_battle_3d = true
				if stage.is_visible_in_tree() and (stage.warming_render or stage.arena_preparing or stage._models_pending()):
					scene = Scene.OTHER
					break
		elif not _game.is_ui_input_locked():
			scene = Scene.WORLD
	if world == null or world.get("is_loading_map") != true:
		for menu in get_tree().get_nodes_in_group("performance_menu"):
			if menu.is_visible_in_tree() and menu.get("is_loading") != true:
				scene = Scene.MENU
				break
	if _scene != scene:
		_scene = scene
		policy.reset_frames(true)
		_last_frame = 0
		_activity(now)
		_apply()
	var player: Node = world.get("player") if scene == Scene.WORLD else null
	if (world != null and world.get("is_in_battle") == true) or (scene != Scene.MENU and (player == null or player.get("is_moving") != false)):
		_activity(now)
	elif not idle and now - _last_activity >= Policy.IDLE_USEC:
		idle = true
		policy.reset_frames()
		_last_frame = 0
		_apply()

static func read_power() -> Dictionary:
	var result := {"thermal": -1, "saver": false}
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return result
	var wrapper := Engine.get_singleton("JavaClassWrapper")
	var activity: Object = Engine.get_singleton("AndroidRuntime").call("getActivity")
	if activity == null:
		return result
	var power: Object = activity.call("getSystemService", "power")
	if wrapper.call("get_exception") != null or power == null:
		return result
	var saver: Variant = power.call("isPowerSaveMode")
	if wrapper.call("get_exception") == null and saver is bool:
		result.saver = saver
	if OS.get_version().get_slice(".", 0).to_int() >= 29:
		var thermal: Variant = power.call("getCurrentThermalStatus")
		if wrapper.call("get_exception") == null and thermal is int and thermal >= 0 and thermal <= 6:
			result.thermal = thermal
	return result
