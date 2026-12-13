extends "res://scripts/ui/orbit_camera_input.gd"
var battle: Control
const CAMERA_CAPTURE_PATH := "user://battle_camera_capture.json"

func _presenter() -> Node:
	return battle.animation_router.model_presenter if is_instance_valid(battle) else null

func _init() -> void:
	orbit.connect(_rotate_by)
	zoom.connect(_zoom_by)

func _can_drag() -> bool:
	var presenter := _presenter()
	return is_instance_valid(presenter) and _may_rotate(presenter)

func _zoom_by(factor: float) -> void:
	var presenter := _presenter()
	if not is_finite(factor) or factor <= 0.0: return
	var limits: Vector2 = presenter.camera_zoom_limits()
	presenter.user_camera_zoom = clampf(presenter.user_camera_zoom * factor, limits.x, limits.y)

func _rotate_by(delta: Vector2) -> void:
	var presenter := _presenter()
	var next := angles(presenter.user_camera_yaw, presenter.user_camera_pitch, delta)
	presenter.user_camera_yaw = next.x
	presenter.user_camera_pitch = next.y

func _may_rotate(presenter: Node) -> bool:
	if get_node("/root/SettingsManager").battle_presentation_mode != "3d":
		return false
	if presenter.uses_android_camera() and presenter.preview_enabled: return false
	# Screen-space attack effects use captured anchors: keep those shots stable.
	if not presenter.active: return false
	for index in presenter._slot_count():
		if presenter.current_actions[index] not in ["idle", "sleep"] or presenter.lifecycle[index] not in ["idle", "hidden", "empty"]:
			return false
	return true

func _can_start(point: Vector2, check_hover := true) -> bool:
	var presenter = _presenter()
	if not is_instance_valid(presenter) or not _may_rotate(presenter) or not battle.battle_stage.get_global_rect().has_point(point):
		return false
	var host = battle.get_parent().get_parent()
	if host.has_node("Cover") and host.get_node("Cover").visible:
		return false
	var hovered := get_viewport().gui_get_hovered_control() if check_hover else null
	while hovered != null:
		if hovered is BaseButton or hovered is LineEdit or hovered is TextEdit or hovered is RichTextLabel or hovered is ScrollContainer:
			return false
		hovered = hovered.get_parent() as Control
	var reset := battle.battle_stage.get_node_or_null("ResetCameraButton") as Control
	if reset != null and reset.is_visible_in_tree() and reset.get_global_rect().has_point(point): return false
	for key in ["MovesGrid","ActionsDock","UtilityActions","MechanicsPanel","PlayerStagePartyRail","OpponentStagePartyRail","BattleLogRail","CalcDrawer","PlayerHudPanel","EnemyHudPanel","VSPanelContainer","BattleStatusPanel","CurrentActionPanel"]:
		var control := battle.get_node_or_null("%"+key) as Control
		if control != null and control.is_visible_in_tree() and control.get_global_rect().has_point(point):
			return false
	if battle.has_meta("battle_chat_bridge") and battle.get_meta("battle_chat_bridge").contains_pointer(point):
		return false
	return true

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed and event.shift_pressed and event.keycode == KEY_C:
		_capture_camera()
		return
	if handle_pointer(event):
		get_viewport().set_input_as_handled()

func _capture_camera() -> bool:
	# Local desktop development aid. Never capture a move shot or chat input.
	if not OS.is_debug_build() or OS.has_feature("android") or OS.has_feature("web"):
		return false
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return false
	var presenter := _presenter()
	if not is_instance_valid(presenter) or not _may_rotate(presenter) or presenter.preview_enabled:
		return false
	if not is_instance_valid(presenter.camera) or is_instance_valid(presenter.move_camera.effect):
		return false
	var host := battle.get_parent().get_parent()
	if host.has_node("Cover") and host.get_node("Cover").visible:
		return false
	var camera: Camera3D = presenter.camera
	var camera_view := camera.get_viewport()
	# Fixed numeric fields only: no names, teams, battle IDs or account state.
	var record := {"schema_version": 1, "zoom": presenter.user_camera_zoom,
		"yaw_radians": presenter.user_camera_yaw, "pitch_radians": presenter.user_camera_pitch,
		"yaw_degrees": rad_to_deg(presenter.user_camera_yaw), "pitch_degrees": rad_to_deg(presenter.user_camera_pitch),
		"fov_degrees": camera.fov,
		"camera_position": [camera.position.x, camera.position.y, camera.position.z],
		"camera_rotation_degrees": [camera.rotation_degrees.x, camera.rotation_degrees.y, camera.rotation_degrees.z],
		"render_size": [camera_view.get_visible_rect().size.x, camera_view.get_visible_rect().size.y],
		"screen_size": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]}
	var log_rail := battle.get_node_or_null("%BattleLogRail") as Control
	if log_rail != null and log_rail.is_visible_in_tree():
		var rect := log_rail.get_global_rect()
		record.battle_log_rect = [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
	var file := FileAccess.open(CAMERA_CAPTURE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save the desktop camera measurement.")
		return false
	file.store_string(JSON.stringify(record, "\t") + "\n")
	file.close()
	print("DESKTOP_BATTLE_CAMERA_CAPTURE ", JSON.stringify(record))
	get_viewport().set_input_as_handled()
	return true
