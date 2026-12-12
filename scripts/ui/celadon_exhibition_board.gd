extends Control

signal closed
signal spectate_requested(round_id: String)

const TEXT_ROOT := "world.celadon.exhibition."
const TOKEN_ICON := preload("res://assets/items/icons/COINCASE.png")
const GOLD := Color("#f0c77c")
const RED := Color("#fa8e96")
const BLUE := Color("#95bbff")
const INK := Color("#eef3fb")
const MUTED := Color("#aebbd0")
const EDGE := Color("#263850")
const PANEL_WIDTH := 900.0

var status_label := Label.new()
var watch_button := Button.new()
var test_round_button := Button.new()
var test_round_notice := Label.new()
var stake_panel := VBoxContainer.new()
var stake_card: PanelContainer
var pool_label := Label.new()
var stake_balance_label := Label.new()
var stake_notice := Label.new()
var settlement_label := Label.new()
var settlement_card: PanelContainer
var stake_side := OptionButton.new()
var stake_amount := LineEdit.new()
var stake_amount_hint := Label.new()
var stake_button := Button.new()
var request := HTTPRequest.new()
var lineup := GridContainer.new()
var pool_meter := ProgressBar.new()
var panel := PanelContainer.new()
var frame := VBoxContainer.new()
var location := Label.new()
var title := Label.new()
var status_card: PanelContainer
var status_actions := BoxContainer.new()
var compact_layout := false
var stake_options_row := BoxContainer.new()
var body_scroll := ScrollContainer.new()
var body := VBoxContainer.new()
var header := VBoxContainer.new()
var footer := BoxContainer.new()
var accent := GOLD
var team_side := ""
var round_data := {}
var upcoming_round := {}
var lineup_id := ""
var server_clock_offset_ms := 0
var request_pending := false
var start_round_now := false
var finished := false
var minimum_stake := 2
var maximum_stake := 0
var legacy_stake_options: Array = []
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
	accent = RED if team_side == "p1" else (BLUE if team_side == "p2" else GOLD)
	theme = _board_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := ColorRect.new()
	shade.color = Color("#050a15c9")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centered := CenterContainer.new()
	add_child(centered)
	centered.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centered.add_child(panel)
	var surface := _surface(Color("#111b2b"), accent.darkened(0.48), 22, 24)
	surface.shadow_color = Color("#020611bb")
	surface.shadow_size = 16
	surface.shadow_offset = Vector2(0, 9)
	panel.add_theme_stylebox_override("panel", surface)

	frame.add_theme_constant_override("separation", 18)
	panel.add_child(frame)
	frame.add_child(header)
	header.add_theme_constant_override("separation", 4)
	location.text = _t("stadium")
	_style_text(location, 18, accent)
	header.add_child(location)
	title.text = _t("stake_attendant") if team_side.is_empty() else ("Celadon Red" if team_side == "p1" else "Celadon Blue")
	_style_text(title, 36, INK)
	var heading_font := FontVariation.new()
	heading_font.base_font = get_theme_default_font()
	heading_font.variation_embolden = 0.55
	title.add_theme_font_override("font", heading_font)
	header.add_child(title)

	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.follow_focus = true
	frame.add_child(body_scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	body_scroll.add_child(body)
	var status_content := VBoxContainer.new()
	status_content.add_theme_constant_override("separation", 10)
	status_card = _add_section(body, status_content, Color("#19283e"), accent.darkened(0.53))
	status_actions.add_theme_constant_override("separation", 14)
	status_content.add_child(status_actions)
	status_label.text = _t("loading")
	_style_text(status_label, 22, INK)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_actions.add_child(status_label)
	watch_button.hide()
	watch_button.custom_minimum_size.y = 48
	watch_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	watch_button.pressed.connect(_watch_round)
	status_actions.add_child(watch_button)
	test_round_button.hide()
	test_round_button.text = _t("test_round_start")
	test_round_button.custom_minimum_size.y = 48
	test_round_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	test_round_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	test_round_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	test_round_button.pressed.connect(_start_test_round)
	status_actions.add_child(test_round_button)
	_style_text(test_round_notice, 19, MUTED)
	test_round_notice.hide()
	status_content.add_child(test_round_notice)
	_style_text(settlement_label, 20, accent)
	settlement_card = _add_section(body, settlement_label, Color("#1b2939"), EDGE)
	settlement_card.hide()

	lineup.hide()
	lineup.add_theme_constant_override("h_separation", 12)
	lineup.add_theme_constant_override("v_separation", 12)
	body.add_child(lineup)
	_build_stakes(body)

	frame.add_child(footer)
	footer.alignment = BoxContainer.ALIGNMENT_END
	var close_button := Button.new()
	close_button.text = _t("close")
	close_button.custom_minimum_size = Vector2(132, 48)
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.pressed.connect(_close)
	footer.add_child(close_button)

	resized.connect(_resize_board)
	body.minimum_size_changed.connect(_resize_board)
	footer.minimum_size_changed.connect(_resize_board)
	_resize_board()


func _resize_board() -> void:
	var width := minf(PANEL_WIDTH, maxf(280.0, size.x - 48.0)) if size.x > 0 else PANEL_WIDTH
	panel.custom_minimum_size.x = width
	lineup.columns = 3 if width >= 660 else 2
	status_actions.vertical = width < 620
	stake_options_row.vertical = width < 500
	footer.vertical = width < 400
	var compact := width < 500
	if compact != compact_layout:
		compact_layout = compact
		location.add_theme_font_size_override("font_size", 14 if compact else 18)
		title.add_theme_font_size_override("font_size", 27 if compact else 36)
		status_label.add_theme_font_size_override("font_size", 18 if compact else 22)
		frame.add_theme_constant_override("separation", 12 if compact else 18)
		_set_inset(panel.get_theme_stylebox("panel") as StyleBoxFlat, 16 if compact else 24)
		_set_inset(status_card.get_theme_stylebox("panel") as StyleBoxFlat, 10 if compact else 16)
	var margins := 104.0 if compact else 130.0
	var outer_height := header.get_combined_minimum_size().y + footer.get_combined_minimum_size().y + margins
	body_scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, maxf(96.0, size.y - outer_height)) if size.y > 0 else body.get_combined_minimum_size().y


func _build_stakes(content: VBoxContainer) -> void:
	stake_panel.add_theme_constant_override("separation", 14)
	stake_card = _add_section(content, stake_panel, Color("#152237"), EDGE)
	stake_panel.hide()
	stake_card.hide()
	var balance_row := HBoxContainer.new()
	balance_row.add_theme_constant_override("separation", 10)
	var coin := TextureRect.new()
	coin.texture = TOKEN_ICON
	coin.custom_minimum_size = Vector2(34, 34)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	balance_row.add_child(coin)
	_style_text(stake_balance_label, 22, GOLD)
	stake_balance_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stake_balance_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	balance_row.add_child(stake_balance_label)
	stake_panel.add_child(balance_row)

	_style_text(pool_label, 19, MUTED)
	stake_panel.add_child(pool_label)
	pool_meter.show_percentage = false
	pool_meter.max_value = 1.0
	pool_meter.step = 0.0
	pool_meter.custom_minimum_size.y = 9
	pool_meter.add_theme_stylebox_override("background", _surface(BLUE.darkened(0.15), Color.TRANSPARENT, 4))
	pool_meter.add_theme_stylebox_override("fill", _surface(RED, Color.TRANSPARENT, 4))
	pool_meter.hide()
	stake_panel.add_child(pool_meter)

	stake_options_row.add_theme_constant_override("separation", 12)
	stake_panel.add_child(stake_options_row)
	stake_side.add_item(_t("stake_choose_side"))
	stake_side.add_item(_t("red"))
	stake_side.add_item(_t("blue"))
	_build_stake_field(_t("stake_side_label"), stake_side)
	stake_side.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stake_side.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stake_side.item_selected.connect(func(_index: int) -> void: _update_stake_controls())
	stake_side.get_popup().theme = theme

	stake_amount.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	stake_amount.text_changed.connect(func(_text: String) -> void: _update_stake_controls())
	var amount_field := _build_stake_field(_t("stake_amount_label"), stake_amount)
	_style_text(stake_amount_hint, 17, Color.WHITE)
	stake_amount_hint.hide()
	amount_field.add_child(stake_amount_hint)

	stake_button.text = _t("stake_place")
	stake_button.custom_minimum_size.y = 55
	stake_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stake_button.pressed.connect(_submit_stake)
	for state: String in ["normal", "hover", "pressed"]:
		var color := GOLD.lightened(0.14) if state == "hover" else (GOLD.darkened(0.13) if state == "pressed" else GOLD)
		stake_button.add_theme_stylebox_override(state, _surface(color, color, 10, 14))
		var font_color_key := "font_color" if state == "normal" else "font_" + state + "_color"
		stake_button.add_theme_color_override(font_color_key, Color("#21190e"))
	stake_button.add_theme_color_override("font_focus_color", Color("#21190e"))
	stake_panel.add_child(stake_button)
	_style_text(stake_notice, 19, MUTED)
	stake_notice.hide()
	stake_panel.add_child(stake_notice)


func _build_stake_field(caption: String, control: Control) -> VBoxContainer:
	var field := VBoxContainer.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_constant_override("separation", 5)
	stake_options_row.add_child(field)
	var label := Label.new()
	label.text = caption
	_style_text(label, 18, MUTED)
	field.add_child(label)
	control.custom_minimum_size.y = 53
	field.add_child(control)
	return field


func _style_text(label: Label, font_size: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _add_section(parent: Container, child: Control, background: Color, border: Color) -> PanelContainer:
	var section := PanelContainer.new()
	section.add_theme_stylebox_override("panel", _surface(background, border, 13, 16))
	parent.add_child(section)
	section.add_child(child)
	return section


func _board_theme() -> Theme:
	var board_theme := Theme.new()
	board_theme.default_font_size = 20
	for kind: String in ["Button", "OptionButton"]:
		board_theme.set_stylebox("normal", kind, _surface(Color("#202f46"), EDGE.lightened(0.06), 10, 14))
		board_theme.set_stylebox("hover", kind, _surface(Color("#2a405d"), accent.darkened(0.32), 10, 14))
		board_theme.set_stylebox("pressed", kind, _surface(Color("#172639"), accent.darkened(0.30), 10, 14))
		board_theme.set_stylebox("disabled", kind, _surface(Color("#172435"), EDGE, 10, 14))
		var focus := _surface(Color.TRANSPARENT, accent, 10)
		focus.set_border_width_all(2)
		board_theme.set_stylebox("focus", kind, focus)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			board_theme.set_color(state, kind, INK)
		board_theme.set_color("font_disabled_color", kind, Color("#8191a9"))
	board_theme.set_stylebox("normal", "LineEdit", _surface(Color("#202f46"), EDGE.lightened(0.06), 10, 14))
	board_theme.set_stylebox("focus", "LineEdit", _surface(Color.TRANSPARENT, accent, 10))
	board_theme.set_stylebox("read_only", "LineEdit", _surface(Color("#172435"), EDGE, 10, 14))
	board_theme.set_color("font_color", "LineEdit", INK)
	board_theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	board_theme.set_color("font_uneditable_color", "LineEdit", MUTED)
	board_theme.set_color("caret_color", "LineEdit", accent)
	board_theme.set_constant("arrow_margin", "OptionButton", 14)
	board_theme.set_stylebox("panel", "PopupMenu", _surface(Color("#18283d"), accent.darkened(0.47), 12, 8))
	board_theme.set_stylebox("hover", "PopupMenu", _surface(Color("#304968"), Color.TRANSPARENT, 7))
	board_theme.set_color("font_color", "PopupMenu", INK)
	board_theme.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	board_theme.set_color("font_disabled_color", "PopupMenu", MUTED)
	board_theme.set_constant("v_separation", "PopupMenu", 14)
	board_theme.set_stylebox("scroll", "VScrollBar", _surface(Color("#18283d"), Color.TRANSPARENT, 4, 4))
	board_theme.set_stylebox("grabber", "VScrollBar", _surface(Color("#49657f"), Color.TRANSPARENT, 4, 4))
	board_theme.set_stylebox("grabber_highlight", "VScrollBar", _surface(accent.darkened(0.4), Color.TRANSPARENT, 4, 4))
	board_theme.set_stylebox("grabber_pressed", "VScrollBar", _surface(accent.darkened(0.3), Color.TRANSPARENT, 4, 4))
	return board_theme


func _surface(background: Color, border: Color, radius: int, inset := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(0 if border == Color.TRANSPARENT else 1)
	style.set_corner_radius_all(radius)
	_set_inset(style, inset)
	return style


func _set_inset(style: StyleBoxFlat, inset: int) -> void:
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, inset)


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
			if start_round_now:
				test_round_button.disabled = true
			stake_panel.hide()
			stake_card.hide()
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
		stake_card.hide()
		watch_button.hide()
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
	var round_status := str(round_data.get("status", ""))
	watch_button.visible = team_side.is_empty() and round_status in ["preview", "starting", "running"]
	watch_button.text = _t("watch_battle" if round_status == "running" else "watch_preview")
	start_round_now = bool(response.get("canStartNow", false)) and round_data.get("status") == "preview"
	test_round_button.visible = team_side.is_empty() and (start_round_now or bool(response.get("canStartTestRound", false)))
	test_round_button.text = _t("test_round_start_now" if start_round_now else "test_round_start")
	test_round_button.disabled = (
		_milliseconds_until_start() <= 0 if start_round_now
		else round_data.get("status") in ["preview", "starting", "running"]
	)
	if not test_round_button.visible or test_round_button.disabled:
		test_round_notice.hide()
	lineup.visible = not team_side.is_empty() and round_data.get("status") == "preview"
	var round_id := str(round_data.get("roundId", ""))
	if round_id != lineup_id:
		lineup_id = round_id
		if not team_side.is_empty():
			_show_lineup(round_data.get("teams", {}).get(team_side, []))
		pending_stake.clear()
		_set_stake_notice("")
		stake_side.select(0)
		stake_amount.clear()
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
	stake_card.visible = stake_panel.visible
	if not stake_panel.visible:
		if response.has("wallet"):
			_show_stake_wallet(response)
		return
	var limits: Dictionary = response.get("stakeLimits", {})
	legacy_stake_options = response.get("stakeOptions", []) if limits.is_empty() else []
	if legacy_stake_options.is_empty():
		minimum_stake = int(limits.get("min", 2))
		maximum_stake = int(limits.get("max", 0))
	else:
		minimum_stake = int(legacy_stake_options.front())
		maximum_stake = int(legacy_stake_options.back())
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
	var red_tokens := int(pool.get("p1", 0))
	var blue_tokens := int(pool.get("p2", 0))
	pool_label.text = _t("stake_pool", {"red": red_tokens, "blue": blue_tokens})
	pool_meter.visible = red_tokens + blue_tokens > 0
	if pool_meter.visible:
		pool_meter.value = float(red_tokens) / (red_tokens + blue_tokens)


func _set_stake_notice(message: String) -> void:
	stake_notice.text = message
	stake_notice.visible = not message.is_empty()


func _show_stake_receipt() -> void:
	pending_stake.clear()
	if own_stake.has("settlement"):
		_set_stake_notice("")
		return
	var is_red: bool = own_stake.get("side") == "p1"
	stake_side.select(1 if is_red else 2)
	var amount_text := str(int(own_stake.get("amount", 0)))
	if amount_text != stake_amount.text:
		stake_amount.text = amount_text
	var side := _t("red" if is_red else "blue")
	_set_stake_notice(_t("stake_receipt", {"amount": int(own_stake.get("amount", 0)), "side": side}))


func _show_settlement(receipt: Variant) -> void:
	settlement_label.hide()
	settlement_card.hide()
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
	settlement_card.show()


func _entered_stake_amount() -> int:
	var value := stake_amount.text.strip_edges()
	if value.length() > 10 or not value.is_valid_int() or value.begins_with("+") or value.begins_with("-"):
		return -1
	return value.to_int()


func _stake_amount_issue(amount: int) -> String:
	if token_balance < minimum_stake or amount > token_balance:
		return "stake_insufficient"
	if amount < 0:
		return "stake_whole_number"
	if amount < minimum_stake:
		return "stake_minimum"
	if amount > maximum_stake or (not legacy_stake_options.is_empty() and amount not in legacy_stake_options):
		return "stake_amount_invalid"
	return ""


func _update_stake_controls() -> void:
	var can_edit: bool = (
		stake_panel.visible and pending_stake.is_empty() and own_stake.is_empty()
		and round_data.get("status") == "preview" and _milliseconds_until_start() > 0
	)
	stake_side.disabled = not can_edit
	stake_amount.editable = can_edit
	var amount := _entered_stake_amount()
	var issue := _stake_amount_issue(amount)
	if stake_amount.text.strip_edges().is_empty() and token_balance >= minimum_stake:
		issue = ""
	stake_amount_hint.visible = can_edit
	if can_edit:
		var range_values := {"min": minimum_stake, "max": mini(token_balance, maximum_stake)}
		var hint := _t("stake_amount_range", range_values) if issue.is_empty() else _t(issue, range_values)
		if hint != stake_amount_hint.text:
			stake_amount_hint.text = hint
		stake_amount_hint.modulate = MUTED if issue.is_empty() else RED
	var can_stake := can_edit and not request_pending and stake_side.selected > 0 and amount >= minimum_stake and issue.is_empty()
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
			"amount": _entered_stake_amount()}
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
			_set_stake_notice(_stake_error(response))
		else:
			_set_stake_notice(_t("stake_retry_notice"))
	_update_stake_controls()


func _start_test_round() -> void:
	if finished or request_pending or not test_round_button.visible or test_round_button.disabled:
		return
	request_pending = true
	test_round_button.disabled = true
	test_round_notice.hide()
	_update_stake_controls()
	var account_session := str(AuthService.session_token)
	var path := "/game/casino/exhibition/test-round"
	if start_round_now:
		path = "/game/casino/exhibition/%s/start-now" % lineup_id.uri_encode()
	var response := await BattleApiClient.send_post_request(request, path, {}, account_session)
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
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 8)
		var card := _add_section(lineup, entry, Color("#19283c").lerp(accent, 0.10), accent.darkened(0.57))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var art := TextureRect.new()
		art.custom_minimum_size.y = 104
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture = PokemonAssets.load_home_sprite(species)
		if art.texture == null:
			art.texture = PokemonAssets.load_party_icon(species)
		entry.add_child(art)
		var species_label := Label.new()
		species_label.text = ContentLocalization.display_name("species", species, species)
		species_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_text(species_label, 20, INK)
		entry.add_child(species_label)

func _watch_round() -> void:
	if finished or not watch_button.visible or lineup_id.is_empty():
		return
	spectate_requested.emit(lineup_id)
	_close()


func _close() -> void:
	if not finished:
		finished = true
		hide()
		closed.emit()
		queue_free()


func _t(key: String, values: Dictionary = {}) -> String:
	return LocalizationManager.text(TEXT_ROOT + key, values)
