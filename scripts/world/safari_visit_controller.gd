extends Node

const WARNING_SECONDS := 60
const RETRY_DELAY_MSEC := 2000
const CLOCK_REFRESH_MSEC := 30000
const SAFARI_GROUP := "kanto_safari_zone"

var world: Node
var was_inside := false
var visit_checked := false
var inside_visit := false
var request_in_flight := false
var next_request_msec := 0
var expiry_unix := 0.0
var deadline_msec := 0
var warned_expiry_unix := 0.0


func _ready() -> void:
	world = get_parent()


func remaining_seconds() -> int:
	return maxi(ceili(float(deadline_msec - Time.get_ticks_msec()) / 1000.0), 0)


func _process(_delta: float) -> void:
	var map: Node = GameState.current_map
	if map == null or bool(world.get("is_loading_map")):
		return

	var inside := str(map.get("world_access_group_id")) == SAFARI_GROUP
	if inside and not was_inside:
		visit_checked = false
		next_request_msec = 0
	was_inside = inside

	var now_msec := Time.get_ticks_msec()
	if not visit_checked:
		if not request_in_flight and now_msec >= next_request_msec:
			_load_visit(inside)
		return

	var remaining := remaining_seconds()
	if inside and remaining > 0 and remaining <= WARNING_SECONDS and warned_expiry_unix != expiry_unix:
		warned_expiry_unix = expiry_unix
		_notify("ui.safari.visit_warning")
	if request_in_flight or now_msec < next_request_msec:
		return
	if remaining > 0:
		_load_visit(inside)
	elif inside and inside_visit and not _battle_in_progress():
		_return_to_gate()


func _battle_in_progress() -> bool:
	return (
		bool(world.get("is_in_battle"))
		or bool(world.get("battle_results_pending"))
		or bool(world.get("wild_battle_resume_pending"))
		or bool(world.get("trainer_resume_request_in_progress"))
	)


func _load_visit(inside: bool) -> void:
	request_in_flight = true
	var response := await WorldTransitionService.get_safari_visit()
	request_in_flight = false
	var map: Node = GameState.current_map
	if map == null or inside != (str(map.get("world_access_group_id")) == SAFARI_GROUP):
		return
	next_request_msec = Time.get_ticks_msec() + RETRY_DELAY_MSEC
	if bool(response.get("success", false)):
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


func _notify(message_key: String) -> void:
	get_tree().call_group("ui_overlay", "add_system_message", LocalizationManager.text(message_key))
