extends Node2D

const PRESENCE_PATH := "/game/casino/exhibition/presence"

@onready var red := $"../NPCs/CeladonRed"
@onready var blue := $"../NPCs/CeladonBlue"
@onready var red_indicator := $"../NPCs/CeladonRed/BattleIndicator"
@onready var blue_indicator := $"../NPCs/CeladonBlue/BattleIndicator"
@onready var request := HTTPRequest.new()

var round_id := ""
var status := ""
var known := false
var starts_at_ms := 0
var server_clock_offset_ms := 0
var refreshing := false
var requesting_spectate := false


func _ready() -> void:
	request.timeout = 4.0
	add_child(request)
	red_indicator.exhibition_spectate_requested.connect(_spectate)
	blue_indicator.exhibition_spectate_requested.connect(_spectate)
	var timer := Timer.new()
	timer.wait_time = 2.0
	timer.autostart = true
	timer.timeout.connect(_refresh)
	add_child(timer)
	_refresh()


func contestants_can_talk() -> bool:
	return known and status not in ["starting", "running"] and (
		status != "preview" or starts_at_ms > Time.get_ticks_msec() + server_clock_offset_ms
	)


func _refresh() -> void:
	var account_session := str(AuthService.session_token)
	if account_session.is_empty():
		if known:
			_apply_presence({})
		return
	if refreshing:
		return
	refreshing = true
	var presence := await BattleApiClient.send_get_request(request, PRESENCE_PATH)
	refreshing = false
	if account_session == str(AuthService.session_token):
		_apply_presence(presence)


func _apply_presence(presence: Dictionary) -> void:
	known = bool(presence.get("success", false))
	var value: Variant = presence.get("round") if known else null
	var current: Dictionary = value if value is Dictionary else {}
	var was_in_battle := status in ["starting", "running"]
	status = str(current.get("status", ""))
	round_id = str(current.get("roundId", ""))
	starts_at_ms = int(current.get("startsAtMs", 0))
	server_clock_offset_ms = int(presence.get("serverNowMs", 0)) - Time.get_ticks_msec()
	if not was_in_battle and status in ["starting", "running"]:
		red.face_world_position(blue.get_feet_position())
		blue.face_world_position(red.get_feet_position())
	var live_round := round_id if status == "running" else ""
	red_indicator.configure_round(live_round)
	blue_indicator.configure_round(live_round)


func _spectate(requested_round: String) -> void:
	if requesting_spectate or status != "running" or requested_round != round_id:
		return
	var overlay := get_tree().get_first_node_in_group("ui_overlay")
	if overlay == null or GameState.is_overworld_input_locked():
		return
	requesting_spectate = true
	var started := bool(await overlay.call("start_celadon_exhibition_spectate", requested_round))
	requesting_spectate = false
	if not started and is_instance_valid(overlay):
		overlay.add_system_message(LocalizationManager.text("world.celadon.exhibition.unavailable"))
