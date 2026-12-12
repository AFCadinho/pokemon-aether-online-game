extends Control

signal closed

const TEXT_ROOT := "world.celadon.exhibition."

var status_label := Label.new()
var test_round_button := Button.new()
var test_round_notice := Label.new()
var stake_panel := VBoxContainer.new()
var pool_label := Label.new()
var stake_balance_label := Label.new()
var stake_notice := Label.new()
var settlement_label := Label.new()
var stake_side := OptionButton.new()
var stake_amount := OptionButton.new()
var stake_button := Button.new()
var request := HTTPRequest.new()
var lineup := VBoxContainer.new()
var team_side := ""
var round_data := {}
var upcoming_round := {}
var lineup_id := ""
var server_clock_offset_ms := 0
var request_pending := false
var finished := false
var stake_options: Array = []
var pending_stake := {}
var own_stake := {}
var token_balance := 0


func _ready() -> void:
	_build_board()
	request.timeout = 5.0
	add_child(request)
	var refresh := Timer.new()
	refresh.wait_time = 1.0
	refresh.autostart = true
	refresh.timeout.connect(_refresh)
	add_child(refresh)
	_refresh()


func _build_board() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := ColorRect.new()
	shade.color = Color("#070c18ae")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centered := CenterContainer.new()
	add_child(centered)
	centered.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	centered.add_child(panel)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#152138")
	surface.border_color = Color("#526680")
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(10)
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		surface.set_content_margin(side, 16)
	panel.add_theme_stylebox_override("panel", surface)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	var title := Label.new()
	title.text = _t("stake_attendant") if team_side.is_empty() else ("Celadon Red" if team_side == "p1" else "Celadon Blue")
	title.add_theme_font_size_override("font_size", 22)
	content.add_child(title)
	status_label.text = _t("loading")
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(status_label)
	settlement_label.hide()
	settlement_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(settlement_label)

	lineup.hide()
	lineup.custom_minimum_size.x = 140
	content.add_child(lineup)

	_build_stakes(content)
	test_round_button.hide()
	test_round_button.text = _t("test_round_start")
	test_round_button.custom_minimum_size.y = 36
	test_round_button.pressed.connect(_start_test_round)
	content.add_child(test_round_button)
	test_round_notice.hide()
	test_round_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(test_round_notice)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(buttons)
	var close_button := Button.new()
	close_button.text = _t("close")
	close_button.custom_minimum_size.y = 36
	close_button.pressed.connect(_close)
	buttons.add_child(close_button)


func _build_stakes(content: VBoxContainer) -> void:
	stake_panel.hide()
	content.add_child(stake_panel)
	stake_panel.add_child(pool_label)
	stake_panel.add_child(stake_balance_label)
	var options := HBoxContainer.new()
	stake_panel.add_child(options)
	stake_side.add_item(_t("stake_choose_side"))
	stake_side.add_item(_t("red"))
	stake_side.add_item(_t("blue"))
	stake_side.item_selected.connect(func(_index: int) -> void: _update_stake_controls())
	stake_amount.item_selected.connect(func(_index: int) -> void: _update_stake_controls())
	for control: Control in [stake_side, stake_amount, stake_button]:
		control.custom_minimum_size.y = 36
		options.add_child(control)
	stake_button.text = _t("stake_place")
	stake_button.pressed.connect(_submit_stake)
	stake_panel.add_child(stake_notice)
	stake_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _unhandled_key_input(event: InputEvent) -> void:
	if not finished and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _process(_delta: float) -> void:
	if not round_data.is_empty() and round_data.get("status") == "preview":
		var seconds := maxi(0, ceili(float(_milliseconds_until_start()) / 1000.0))
		if seconds >= 3600:
			status_label.text = _t("countdown_hours", {
				"hours": floori(seconds / 3600.0), "minutes": floori((seconds % 3600) / 60.0),
			})
		elif seconds >= 60:
			status_label.text = _t("countdown_minutes", {"minutes": floori(seconds / 60.0), "seconds": seconds % 60})
		else:
			status_label.text = _t("countdown", {"seconds": seconds}) if seconds > 0 else _t("starting")
		if seconds > 0 and upcoming_round.get("startsAtMs") == round_data.get("startsAtMs"):
			status_label.text = _next_battle_text() + "\n" + status_label.text
		if seconds == 0:
			stake_panel.hide()
			_update_stake_controls()
			if lineup.visible:
				_close()
	if round_data.is_empty() and upcoming_round.has("opensAtMs"):
		_show_upcoming()
	if stake_panel.visible:
		_update_stake_controls()


func _milliseconds_until_start() -> int:
	return int(round_data.get("startsAtMs", 0)) - (Time.get_ticks_msec() + server_clock_offset_ms)


func _refresh() -> void:
	if finished or request_pending:
		return
	request_pending = true
	var account_session := str(AuthService.session_token)
	var response := await BattleApiClient.send_get_request(request, "/game/casino/exhibition")
	request_pending = false
	if finished:
		return
	if account_session != str(AuthService.session_token):
		_close()
		return
	if not bool(response.get("success", false)):
		round_data = {}
		upcoming_round = {}
		status_label.text = _t("refresh_failed")
		lineup.hide()
		stake_panel.hide()
		test_round_button.hide()
		test_round_notice.hide()
		_update_stake_controls()
		return
	_apply_board(response)


func _apply_board(response: Dictionary) -> void:
	var value: Variant = response.get("round")
	round_data = value if value is Dictionary else {}
	var schedule: Variant = response.get("nextRound")
	upcoming_round = schedule if schedule is Dictionary else {}
	server_clock_offset_ms = int(response.get("serverNowMs", 0)) - Time.get_ticks_msec()
	if not team_side.is_empty() and round_data.get("status") in ["starting", "running"]:
		_close()
		return
	test_round_button.visible = team_side.is_empty() and bool(response.get("canStartTestRound", false))
	test_round_button.disabled = round_data.get("status") in ["preview", "starting", "running"]
	if not test_round_button.visible or test_round_button.disabled:
		test_round_notice.hide()
	lineup.visible = not team_side.is_empty() and round_data.get("status") == "preview"
	var round_id := str(round_data.get("roundId", ""))
	if round_id != lineup_id:
		lineup_id = round_id
		if not team_side.is_empty():
			_show_lineup(round_data.get("teams", {}).get(team_side, []))
		pending_stake.clear()
		stake_notice.text = ""
		stake_side.select(0)
		if stake_amount.item_count > 0:
			stake_amount.select(0)
	if team_side.is_empty():
		_apply_stake_board(response)
		_show_settlement(response.get("lastSettlement"))
	match str(round_data.get("status", "")):
		"preview":
			_process(0.0)
		"starting":
			status_label.text = _t("starting")
		"running":
			status_label.text = _t("live")
		"finished":
			var winner := str(round_data.get("winner", "")) if round_data.get("winner") != null else ""
			var side := _t("red" if winner == "p1" else "blue")
			status_label.text = _t("draw") if winner.is_empty() else _t("winner", {"side": side})
		"aborted":
			status_label.text = _t("aborted")
		_:
			_show_upcoming()


func _next_battle_text() -> String:
	var day := "tomorrow" if bool(upcoming_round.get("tomorrow", false)) else "today"
	return _t("next_" + day, {"battle": upcoming_round.get("battleTime")})


func _show_upcoming() -> void:
	if upcoming_round.is_empty():
		status_label.text = _t("unavailable")
		return
	status_label.text = _next_battle_text()
	var remaining_ms := int(upcoming_round.get("opensAtMs", 0)) - (Time.get_ticks_msec() + server_clock_offset_ms)
	var seconds := ceili(remaining_ms / 1000.0)
	if seconds > 0:
		status_label.text += "\n" + _t("preview_opens_in", {"minutes": floori(seconds / 60.0), "seconds": seconds % 60})


func _apply_stake_board(response: Dictionary) -> void:
	stake_panel.visible = (
		bool(response.get("stakesEnabled", false))
		and round_data.get("status") == "preview" and _milliseconds_until_start() > 0
	)
	if not stake_panel.visible:
		if response.has("wallet"):
			_show_stake_wallet(response)
		return
	var available: Array = response.get("stakeOptions", [])
	if available != stake_options:
		stake_options = available.duplicate()
		stake_amount.clear()
		for amount: Variant in stake_options:
			stake_amount.add_item(str(amount), int(amount))
	var receipt: Variant = round_data.get("myStake")
	own_stake = receipt if receipt is Dictionary else {}
	_show_stake_wallet(response)
	_show_pool(round_data.get("pool", {}))
	if not own_stake.is_empty():
		_show_stake_receipt()
	_update_stake_controls()


func _show_stake_wallet(response: Dictionary) -> void:
	var wallet: Dictionary = response.get("wallet", {})
	if wallet.has("casino_tokens"):
		token_balance = int(wallet["casino_tokens"])
		if PlayerSave.casino_tokens != token_balance:
			PlayerWalletService.apply_wallet_result({"success": true, "wallet": {"casino_tokens": token_balance}})
	stake_balance_label.text = _t("stake_balance", {"amount": token_balance})


func _show_pool(pool: Dictionary) -> void:
	pool_label.text = _t("stake_pool", {"red": int(pool.get("p1", 0)), "blue": int(pool.get("p2", 0))})


func _show_stake_receipt() -> void:
	pending_stake.clear()
	if own_stake.has("settlement"):
		stake_notice.text = ""
		return
	var side := _t("red" if own_stake.get("side") == "p1" else "blue")
	stake_notice.text = _t("stake_receipt", {"amount": int(own_stake.get("amount", 0)), "side": side})


func _show_settlement(receipt: Variant) -> void:
	settlement_label.hide()
	if not (receipt is Dictionary):
		return
	var settlement: Variant = receipt.get("settlement")
	if not (settlement is Dictionary):
		return
	var outcome := str(settlement.get("outcome", ""))
	if outcome not in ["won", "lost", "refunded"]:
		return
	var payout := int(settlement.get("payout", 0))
	var net := int(settlement.get("net", 0))
	var net_text := "+%d" % net if net > 0 else str(net)
	settlement_label.text = _t("stake_result_" + outcome, {"amount": payout, "net": net_text})
	var pending := payout - int(settlement.get("credited", 0))
	if pending > 0:
		settlement_label.text += "\n" + _t("stake_credit_pending", {"amount": pending})
	settlement_label.show()


func _update_stake_controls() -> void:
	var can_choose: bool = (
		stake_panel.visible and not request_pending and pending_stake.is_empty() and own_stake.is_empty()
		and round_data.get("status") == "preview" and _milliseconds_until_start() > 0
	)
	stake_side.disabled = not can_choose
	stake_amount.disabled = not can_choose
	var selected_amount := stake_amount.get_selected_id()
	var can_stake := can_choose and stake_side.selected > 0 and selected_amount > 0 and selected_amount <= token_balance
	var can_retry := (
		stake_panel.visible and _milliseconds_until_start() > 0
		and not pending_stake.is_empty() and not request_pending
	)
	stake_button.disabled = not (can_stake or can_retry)
	stake_button.text = _t("stake_retry") if not pending_stake.is_empty() else _t("stake_place")


func _submit_stake() -> void:
	_update_stake_controls()
	if finished or request_pending or stake_button.disabled:
		return
	if pending_stake.is_empty():
		pending_stake = {"roundId": lineup_id, "side": "p1" if stake_side.selected == 1 else "p2",
			"amount": stake_amount.get_selected_id()}
	request_pending = true
	_update_stake_controls()
	var path := "/game/casino/exhibition/%s/stake" % str(pending_stake.roundId).uri_encode()
	var payload := {"side": pending_stake.side, "amount": pending_stake.amount}
	var account_session := str(AuthService.session_token)
	var response := await BattleApiClient.send_post_request(request, path, payload, account_session)
	request_pending = false
	if finished:
		return
	if account_session != str(AuthService.session_token):
		_close()
		return
	var receipt: Variant = response.get("stake")
	if (
		bool(response.get("success", false)) and receipt is Dictionary
		and receipt.get("roundId") == pending_stake.roundId and receipt.get("side") == pending_stake.side
		and int(receipt.get("amount", 0)) == int(pending_stake.amount)
	):
		own_stake = receipt
		_show_stake_wallet(response)
		_show_pool(response.get("pool", {}))
		_show_stake_receipt()
	else:
		var status := int(response.get("status", 0))
		if status >= 400 and status < 500 and status != 429:
			pending_stake.clear()
			stake_notice.text = _stake_error(response)
		else:
			stake_notice.text = _t("stake_retry_notice")
	_update_stake_controls()


func _start_test_round() -> void:
	if finished or request_pending or not test_round_button.visible or test_round_button.disabled:
		return
	request_pending = true
	test_round_button.disabled = true
	test_round_notice.hide()
	_update_stake_controls()
	var account_session := str(AuthService.session_token)
	var response := await BattleApiClient.send_post_request(
		request, "/game/casino/exhibition/test-round", {}, account_session
	)
	request_pending = false
	if finished:
		return
	if account_session != str(AuthService.session_token):
		_close()
		return
	if not bool(response.get("success", false)):
		var key := "test_round_busy" if BackendErrorLocalizationService.error_code(response) == "celadon_manual_busy" else "test_round_failed"
		test_round_notice.text = _t(key)
		test_round_notice.show()
	await _refresh()


func _stake_error(response: Dictionary) -> String:
	match BackendErrorLocalizationService.error_code(response):
		"celadon_stakes_closed":
			return _t("stake_closed")
		"celadon_stake_exists":
			return _t("stake_already_placed")
		"casino_insufficient_tokens":
			return _t("stake_insufficient")
		"celadon_stadium_required":
			return _t("stake_stadium_required")
		"celadon_stakes_unavailable":
			return _t("stake_unavailable")
		_:
			return _t("stake_failed")


func _show_lineup(species_list: Array) -> void:
	for child: Node in lineup.get_children():
		lineup.remove_child(child)
		child.queue_free()
	for value: Variant in species_list:
		var species := str(value)
		var line := HBoxContainer.new()
		lineup.add_child(line)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = PokemonAssets.load_party_icon(species)
		line.add_child(icon)
		var species_label := Label.new()
		species_label.text = ContentLocalization.display_name("species", species, species)
		line.add_child(species_label)


func _close() -> void:
	if not finished:
		finished = true
		hide()
		closed.emit()
		queue_free()


func _t(key: String, values: Dictionary = {}) -> String:
	return LocalizationManager.text(TEXT_ROOT + key, values)
