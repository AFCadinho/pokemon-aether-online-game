extends VBoxContainer
## Lives with the in-game settings menu. Closing the menu leaves the test
## running. Leaving the world destroys the panel and its transient result.
const Session := preload("res://scripts/services/android_field_session.gd")
const PREFIX := "ui.settings.field_test."
const GROUPS := {"field_test_pc": "pc", "field_test_pokedex": "pokedex", "field_test_bag": "bag"}
var menu: Control
var session: Session
var running := false
var _world: Node
var _armed := false
var _paused := false
var _last_native := 0
var _next_display := 0
var _title := Label.new()
var _description := Label.new()
var _status := Label.new()
var _toggle := Button.new()
var _copy := Button.new()
var _clear := Button.new()

func _ready() -> void:
	name = "AndroidFieldTest"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	add_child(HSeparator.new())
	for label: Label in [_title, _description, _status]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 17 if label == _title else 14)
		add_child(label)
	var actions := HFlowContainer.new()
	add_child(actions)
	for button: Button in [_toggle, _copy, _clear]:
		button.custom_minimum_size = Vector2(105, 42)
		actions.add_child(button)
	_toggle.pressed.connect(_toggle_test)
	_copy.pressed.connect(_copy_result)
	_clear.pressed.connect(_discard)
	LocalizationManager.locale_changed.connect(_refresh.unbind(1))
	visibility_changed.connect(_refresh)
	_refresh()

func _toggle_test() -> void:
	if running:
		running = false
		set_process(false)
		AndroidPerformanceService.native_sampled.disconnect(_on_native)
	else:
		_world = GameState.get_world()
		if not is_instance_valid(_world):
			_status.text = _t("world_required")
			return
		if not _world.tree_exiting.is_connected(_discard):
			_world.tree_exiting.connect(_discard, CONNECT_ONE_SHOT)
		session = Session.new()
		_armed = true
		_paused = false
		_last_native = Time.get_ticks_usec()
		running = true
		AndroidPerformanceService.native_sampled.connect(_on_native)
		set_process(true)
	_refresh()

func _discard() -> void:
	if running:
		AndroidPerformanceService.native_sampled.disconnect(_on_native)
	running = false
	set_process(false)
	session = null
	_world = null
	_refresh()

func _notification(what: int) -> void:
	if not running or _armed:
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		session.interrupt()
		_paused = true

func _process(_delta: float) -> void:
	if not running:
		return
	if _armed:
		if menu.is_visible_in_tree():
			return
		_armed = false
	var runtime := SettingsManager.android_session
	if runtime != null and (not runtime.foreground() or runtime.idle):
		session.interrupt()
		return
	if _paused:
		session.resumes += 1
		_paused = false
	var now := Time.get_ticks_usec()
	session.tick(now, _scene(), SettingsManager.android_visual_profile, Engine.max_fps)
	# Reuse regular native samples. When sharing is off, read the same local
	# counters directly without enabling collection or entering the upload queue.
	if now - _last_native >= 6000000:
		_on_native(_read_local_counters())
	if is_visible_in_tree() and now >= _next_display:
		_refresh()

func _read_local_counters() -> Dictionary:
	# Standalone Android exports may omit the updater's Java bridge.
	var power := SettingsManager.AndroidSession.read_power()
	var sample := {"thermalStatus": power.thermal}
	if OS.get_name() == "Android" and Engine.has_singleton("JavaClassWrapper"):
		var wrapper := Engine.get_singleton("JavaClassWrapper")
		var debug: Object = wrapper.call("wrap", "android.os.Debug")
		if wrapper.call("get_exception") == null and debug != null:
			var kib: Variant = debug.call("getPss")
			if wrapper.call("get_exception") == null and kib is int and kib > 0:
				sample.processPssBytes = kib * 1024
	return sample

func _on_native(sample: Dictionary) -> void:
	if sample.is_empty():
		return
	_last_native = Time.get_ticks_usec()
	if not _armed and not _paused and running:
		session.native_sample(sample)

func _scene() -> String:
	if menu.is_visible_in_tree():
		return "settings"
	if _world.get("is_loading_map") == true:
		return "loading"
	for group: String in GROUPS:
		var popup := get_tree().get_first_node_in_group(group) as Control
		if popup != null and popup.is_visible_in_tree():
			return GROUPS[group]
	if _world.get("is_in_battle") == true:
		for stage: Node in get_tree().get_nodes_in_group("performance_3d_stage"):
			if stage.is_visible_in_tree() and stage.active and is_instance_valid(stage.viewport):
				return "battle3d"
		return "battle2d"
	return "other" if GameState.is_ui_input_locked() else "world"

func report() -> Dictionary:
	if session == null:
		return {}
	var data := session.summary()
	data.version = str(ProjectSettings.get_setting("application/config/version", "dev"))
	data.schema = 1
	var ram := SettingsManager.AndroidProfile.physical_memory_bytes()
	if ram > 0:
		data.ramMiB = roundi(ram / 1048576.0)
	if OS.get_name() == "Android":
		data.androidApi = OS.get_version().get_slice(".", 0).to_int()
	return data

func _copy_result() -> void:
	if not running and session != null and session.active_usec > 0:
		DisplayServer.clipboard_set(JSON.stringify(report()))
		_copy.text = _t("copied")

func _refresh() -> void:
	if not is_node_ready():
		return
	_next_display = Time.get_ticks_usec() + 1000000
	_title.text = _t("title")
	_description.text = _t("hint")
	_toggle.text = _t("stop" if running else "start")
	_copy.text = _t("copy")
	_clear.text = _t("clear")
	_copy.visible = not running and session != null and session.active_usec > 0
	_clear.visible = session != null
	_status.text = ""
	if session == null:
		return
	if running and _armed:
		_status.text = _t("armed")
		return
	var data := session.summary()
	var lines := PackedStringArray()
	lines.append(_t("running" if running else "finished", {"seconds": data.activeSeconds, "resumes": data.resumes}))
	lines.append(_t("memory", {"pss": data.get("peakPssMiB", "—"), "heat": data.get("peakThermalStatus", "—")}))
	if data.settingsChanged:
		lines.append(_t("changed"))
	for scene: String in data.sections:
		var row: Dictionary = data.sections[scene]
		lines.append(_t("row", {"scene": _t(scene), "seconds": row.seconds, "fps": row.fps,
			"p95": row.p95, "slow": row.over50, "long": row.over100}))
	_status.text = "\n".join(lines)

func _t(key: String, values := {}) -> String:
	return LocalizationManager.text(PREFIX + key, values)
