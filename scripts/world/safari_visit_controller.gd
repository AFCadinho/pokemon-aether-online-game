extends CanvasLayer

const WARNING_SECONDS := 60
const RETRY_DELAY_MSEC := 2000
const CLOCK_REFRESH_MSEC := 30000
const SAFARI_GROUP := "kanto_safari_zone"
const TIMER_COLOR := Color("#f0eee3")
const WARNING_COLOR := Color("#ffd079")

var world: Node
var timer_panel: PanelContainer
var timer_label: Label
var visit_checked := false
var inside_visit := false
var request_in_flight := false
var next_request_msec := 0
var expiry_unix := 0.0
var deadline_msec := 0
var warned_expiry_unix := 0.0


func _ready() -> void:
	world = get_parent()
	layer = 3
	timer_panel = PanelContainer.new()
	timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(timer_panel)
	timer_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	timer_panel.offset_top = 18
	timer_panel.offset_bottom = 18
	timer_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#14221def")
	style.border_color = Color("#697d50")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	timer_panel.add_theme_stylebox_override("panel", style)

	timer_label = Label.new()
	timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_size_override("font_size", 16)
	timer_panel.add_child(timer_label)
	timer_panel.hide()


func _process(_delta: float) -> void:
	var map: Node = GameState.current_map
	if map == null or str(map.get("world_access_group_id")) != SAFARI_GROUP:
		visit_checked = false
		inside_visit = false
		next_request_msec = 0
		timer_panel.hide()
		return
	if bool(world.get("is_loading_map")):
		timer_panel.hide()
		return

	var now_msec := Time.get_ticks_msec()
	if not visit_checked:
		if not request_in_flight and now_msec >= next_request_msec:
			_load_visit()
		return
	if not inside_visit:
		return

	var remaining := maxi(ceili(float(deadline_msec - now_msec) / 1000.0), 0)
	if remaining > 0 and remaining <= WARNING_SECONDS and warned_expiry_unix != expiry_unix:
		warned_expiry_unix = expiry_unix
		_notify("ui.safari.visit_warning")

	var battle_in_progress := (
		bool(world.get("is_in_battle"))
		or bool(world.get("battle_results_pending"))
		or bool(world.get("wild_battle_resume_pending"))
		or bool(world.get("trainer_resume_request_in_progress"))
	)
	if battle_in_progress:
		timer_panel.hide()
		return

	_update_timer(remaining)
	if not request_in_flight and now_msec >= next_request_msec:
		if remaining == 0:
			_return_to_gate()
		else:
			_load_visit()


func _load_visit() -> void:
	request_in_flight = true
	var response := await WorldTransitionService.get_safari_visit()
	request_in_flight = false
	next_request_msec = Time.get_ticks_msec() + RETRY_DELAY_MSEC
	var map: Node = GameState.current_map
	if bool(response.get("success", false)) and map != null and str(map.get("world_access_group_id")) == SAFARI_GROUP:
		_apply_status(response.get("body", {}))


func _return_to_gate() -> void:
	request_in_flight = true
	var began: Dictionary = await world.call("begin_authorized_teleport", true)
	if not bool(began.get("success", false)):
		request_in_flight = false
		next_request_msec = Time.get_ticks_msec() + RETRY_DELAY_MSEC
		return

	var response := await WorldTransitionService.return_from_safari()
	var status: Dictionary = response.get("body", {}) if bool(response.get("success", false)) else {}
	var destination: Variant = status.get("returnState")
	if destination is Dictionary and not destination.is_empty():
		var applied: Dictionary = await world.call("apply_authorized_teleport_state", destination)
		if bool(applied.get("success", false)):
			_notify("ui.safari.visit_ended")
		else:
			await GameErrorDialogService.show_response(applied)
	else:
		world.call("cancel_authorized_teleport")
		if not status.is_empty():
			_apply_status(status)
	request_in_flight = false
	if status.is_empty() or deadline_msec <= Time.get_ticks_msec():
		next_request_msec = Time.get_ticks_msec() + RETRY_DELAY_MSEC


func _apply_status(status: Dictionary) -> void:
	visit_checked = true
	inside_visit = bool(status.get("inside", false)) or status.get("returnState") is Dictionary
	var expires: Variant = status.get("expiresAtUnix")
	expiry_unix = float(expires) if expires != null else 0.0
	var server_now := float(status.get("serverTimeUnix", 0.0))
	var now_msec := Time.get_ticks_msec()
	deadline_msec = now_msec + int(maxf(expiry_unix - server_now, 0.0) * 1000.0)
	if deadline_msec > now_msec:
		next_request_msec = mini(deadline_msec, now_msec + CLOCK_REFRESH_MSEC)
	if not inside_visit:
		timer_panel.hide()


func _update_timer(remaining: int) -> void:
	var countdown_key := "ui.safari.visit_countdown_warning" if remaining <= WARNING_SECONDS else "ui.safari.visit_countdown"
	timer_label.text = (
		LocalizationManager.text(countdown_key, {"time": _format_remaining(remaining)})
		if remaining > 0
		else LocalizationManager.text("ui.safari.visit_expired")
	)
	timer_label.add_theme_color_override("font_color", WARNING_COLOR if remaining <= WARNING_SECONDS else TIMER_COLOR)
	timer_panel.show()


func _format_remaining(remaining: int) -> String:
	@warning_ignore("integer_division")
	var hours := remaining / 3600
	@warning_ignore("integer_division")
	var minutes := (remaining % 3600) / 60
	return "%02d:%02d:%02d" % [hours, minutes, remaining % 60]


func _notify(message_key: String) -> void:
	get_tree().call_group("ui_overlay", "add_system_message", LocalizationManager.text(message_key))
