extends Control

signal finished

# Preview balance validated in docs/game_corner_balance.md.
const STARTING_TOKENS := 30
const STAKE := 2
const MAX_STAKE := 20
const STAKE_OPTIONS := [STAKE, 4, 10, MAX_STAKE]
const BASE_CHANCE := 20
const MAX_CHANCE := 40
const LOSS_BONUS := 5
const GUARANTEE_THRESHOLD := BASE_CHANCE + 3 * LOSS_BONUS
const JACKPOT_CHANCE := 1
const SYMBOLS := ["Cherry", "Bell", "Star", "Crown", "Aether crystal"]
const PAYOUTS := [4, 5, 6, 8, 30]
const JACKPOT_SYMBOL := 4
const IDLE_SYMBOLS := [0, 1, JACKPOT_SYMBOL]
const MAX_CABINET_SCALE := 2.25
const SCREEN_MARGIN := Vector2(14, 14)
const FIRST_STOP_DELAY := 0.42
const REEL_STOP_INTERVAL := 0.16
const WIN_COLOR := Color(0.60, 0.96, 0.73)
const LOSS_COLOR := Color(1.0, 0.69, 0.66)
const CABINET_FONT := preload("res://assets/fonts/DejaVuSans.ttf")
const REEL := preload("res://scripts/ui/game_corner_reel.gd")
const BUY_TOKENS := "Buy Casino Tokens from Iris."
const OUT_OF_TOKENS := "Out of test tokens. Relaunch the preview to play again."

# When injected by the map interactable, the service owns spin outcomes and balance.
var wallet_service: Node
var server_session := ""
var next_sequence := 1
var next_win_chance := BASE_CHANCE
var next_spin_guaranteed := false
var base_win_chance := BASE_CHANCE
var round_payout := 0
var balance_before_spin := 0
var request_pending := false
var retry_spin := false
var machine_available := true
var base_stake := STAKE
var stake := STAKE
var max_stake := 0
var stake_input_valid := true
var last_spin_stake := STAKE
var live_max_chance := MAX_CHANCE
var live_jackpot_chance := JACKPOT_CHANCE
var live_payouts := PackedInt32Array(PAYOUTS)

var rng := RandomNumberGenerator.new()
var token_balance := STARTING_TOKENS
var win_chance := BASE_CHANCE
var live_spin_guaranteed := false
var round_result := PackedInt32Array()
var stopped_reels := 0
var animation_time := 0.0
var next_stop_time := 0.0

@onready var title_label: Label = %Title
@onready var cabinet: PanelContainer = %Cabinet
@onready var open_button: Button = %OpenMachine
@onready var spin_button: Button = %Spin
@onready var close_button: Button = %CloseMachine
@onready var payouts_button: Button = %Payouts
@onready var payout_dialog: AcceptDialog = %PayoutDialog
@onready var payout_rows: GridContainer = %PayoutRows
@onready var payout_shade: ColorRect = %PayoutShade
@onready var balance_label: Label = %Balance
@onready var reels: HBoxContainer = %Reels
@onready var chance_label: Label = %Chance
@onready var reset_hint: Label = %ResetHint
@onready var stake_selector: HBoxContainer = %StakeSelector
@onready var stake_choices: HBoxContainer = %Choices
@onready var stake_input: LineEdit = %StakeInput
@onready var max_stake_button: Button = %MaxStake
@onready var result_label: Label = %Result


func _ready() -> void:
	# Keep scaled text sharp without changing the project's shared font import.
	var font := CABINET_FONT.duplicate() as FontFile
	font.multichannel_signed_distance_field = true
	theme.default_font = font
	payout_dialog.theme = theme
	var heading_font := FontVariation.new()
	heading_font.base_font = font
	heading_font.variation_embolden = 0.6
	title_label.add_theme_font_override("font", heading_font)
	spin_button.add_theme_font_override("font", heading_font)
	open_button.pressed.connect(_open_machine)
	close_button.pressed.connect(_close_machine)
	spin_button.pressed.connect(_spin_pressed)
	payouts_button.pressed.connect(_show_payouts)
	stake_input.text_changed.connect(_on_stake_text_changed)
	max_stake_button.pressed.connect(_choose_max_stake)
	payout_dialog.visibility_changed.connect(func() -> void: payout_shade.visible = payout_dialog.visible)
	for symbol: String in SYMBOLS:
		_add_payout_row(symbol)
	_add_payout_row("No match")
	resized.connect(_layout_cabinet)
	cabinet.minimum_size_changed.connect(_layout_cabinet)
	if wallet_service == null:
		_build_stake_choices(STAKE_OPTIONS, MAX_STAKE)
	_open_machine()
	_layout_cabinet()


func _build_stake_choices(options: Array, limit: int) -> void:
	max_stake = limit
	stake_input.visible = max_stake >= base_stake
	max_stake_button.visible = stake_input.visible
	stake_input.tooltip_text = "Enter an even stake between %d and %d tokens." % [base_stake, max_stake]
	stake_selector.visible = options.size() > 1 or stake_input.visible
	if not stake_selector.visible:
		return
	reset_hint.text = "Resets on change or close"
	stake_selector.get_node("Label").tooltip_text = "The win bonus resets when you spin at a different stake."
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for option: Variant in options:
		var amount := int(option)
		var button := Button.new()
		button.text = str(amount)
		button.theme_type_variation = &"StakeButton"
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = amount == base_stake
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 32
		button.pressed.connect(_choose_stake.bind(amount))
		stake_choices.add_child(button)


func _choose_stake(amount: int) -> void:
	stake_input.text = str(amount)
	_apply_stake(amount)


func _on_stake_text_changed(new_text: String) -> void:
	var value := new_text.strip_edges()
	var amount := value.to_int() if value.is_valid_int() and value.length() <= str(max_stake).length() else 0
	if amount < base_stake or amount > max_stake or amount % base_stake != 0:
		stake_input_valid = false
		_sync_stake_choices()
		result_label.modulate = LOSS_COLOR
		result_label.text = "Enter an even stake from %d to %d." % [base_stake, max_stake]
		_refresh()
		return
	_apply_stake(amount)


func _apply_stake(amount: int) -> void:
	var changed := not stake_input_valid or stake != amount
	stake_input_valid = true
	stake = amount
	_sync_stake_choices()
	if changed:
		result_label.modulate = Color.WHITE
		result_label.text = _token_shortage_message() if token_balance < stake else ""
	_refresh()


func _sync_stake_choices() -> void:
	for choice: Button in stake_choices.get_children():
		choice.set_pressed_no_signal(stake_input_valid and int(choice.text) == stake)


func _maximum_affordable_stake() -> int:
	@warning_ignore("integer_division")
	return mini(token_balance, max_stake) / base_stake * base_stake


func _choose_max_stake() -> void:
	_choose_stake(_maximum_affordable_stake())


func _layout_cabinet() -> void:
	var available := size - SCREEN_MARGIN * 2.0
	if available.x <= 0.0 or available.y <= 0.0:
		return
	var cabinet_size := cabinet.get_combined_minimum_size()
	var fit := minf(available.x / cabinet_size.x, available.y / cabinet_size.y)
	var display_scale := minf(MAX_CABINET_SCALE, fit)
	for panel: Control in [cabinet, open_button]:
		panel.size = panel.get_combined_minimum_size()
		panel.scale = Vector2.ONE * display_scale
		panel.position = ((size - panel.size * display_scale) * 0.5).round()

	var output_scale := get_screen_transform().get_scale().y * display_scale
	for reel in reels.get_children():
		(reel as REEL).fit_symbols(output_scale)


func _unhandled_input(event: InputEvent) -> void:
	if cabinet.visible and not request_pending and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_machine()


func _process(delta: float) -> void:
	animation_time += delta
	for index in range(stopped_reels, reels.get_child_count()):
		var tape_position := animation_time * (6.0 + index) + index * 2
		var cell := int(tape_position)
		var offset := floorf(fposmod(tape_position, 1.0) * REEL.SYMBOL_SPACING)
		var reel := reels.get_child(index) as REEL
		reel.scroll(cell, offset)

	if not round_result.is_empty() and animation_time >= next_stop_time:
		_stop_next_reel()


func _open_machine() -> void:
	result_label.modulate = Color.WHITE
	set_process(false)
	_reset_reels()
	stake = base_stake
	last_spin_stake = base_stake
	stake_input_valid = true
	stake_input.text = str(base_stake)
	_sync_stake_choices()
	if wallet_service != null:
		await _open_live_machine()
		return
	win_chance = BASE_CHANCE
	result_label.text = _token_shortage_message() if token_balance < stake else ""
	cabinet.show()
	open_button.hide()
	_refresh()
	spin_button.grab_focus()


func _close_machine() -> void:
	if request_pending:
		return
	if wallet_service != null:
		if not server_session.is_empty():
			wallet_service.close_casino_machine(server_session)
		finished.emit()
		return

	# A preview spin settles before its reveal.
	round_result.clear()
	stopped_reels = 0
	win_chance = BASE_CHANCE
	set_process(false)
	_reset_reels()
	cabinet.hide()
	open_button.show()
	open_button.grab_focus()


func _open_live_machine() -> void:
	open_button.hide()
	token_balance = 0
	request_pending = true
	_refresh()
	var response: Dictionary = await wallet_service.open_casino_machine()
	request_pending = false
	var payouts: Variant = response.get("payouts")
	if not bool(response.get("success", false)) or not payouts is Array or payouts.size() != SYMBOLS.size() \
			or str(response.get("sessionId", "")).is_empty() or int(response.get("stake", 0)) <= 0:
		machine_available = false
		result_label.text = _machine_error(response, "Could not open the machine. Close it and try again.")
		_refresh()
		return

	server_session = str(response.sessionId)
	base_stake = int(response.stake)
	stake = base_stake
	last_spin_stake = base_stake
	stake_input.text = str(base_stake)
	var options: Variant = response.get("stakeOptions", [])
	if options is Array:
		_build_stake_choices(options, int(response.get("maxStake", 0)))
	base_win_chance = int(response.winChance)
	win_chance = base_win_chance
	live_max_chance = int(response.maxChance)
	live_jackpot_chance = int(response.jackpotChance)
	live_payouts = PackedInt32Array(payouts)
	token_balance = int(response.wallet.casino_tokens)
	wallet_service.apply_wallet_result(response)
	result_label.text = _token_shortage_message() if token_balance < stake else ""
	_refresh()
	spin_button.grab_focus()


func _start_live_spin() -> void:
	if request_pending or not machine_available or (token_balance < stake and not retry_spin):
		return

	request_pending = true
	_start_rolling()
	_refresh()
	var requested_stake := stake if stake_selector.visible else 0
	var response: Dictionary = await wallet_service.spin_casino_machine(server_session, next_sequence, requested_stake)
	request_pending = false
	if not bool(response.get("success", false)):
		_stop_rolling()
		retry_spin = bool(response.get("retryRequired", false))
		machine_available = retry_spin
		var fallback := "Retry to recover this spin." if retry_spin else "Close and reopen the machine to play again."
		result_label.text = _machine_error(response, fallback)
		_refresh()
		return

	var receipt: Dictionary = response.spin if response.get("spin") is Dictionary else {}
	var symbols: Variant = receipt.get("symbols", [])
	var payout := int(receipt.get("payout", -1))
	var next_chance := int(receipt.get("nextChance", -1))
	if str(receipt.get("sessionId", "")) != server_session or int(receipt.get("sequence", 0)) != next_sequence \
			or int(receipt.get("stake", base_stake)) != stake or not _valid_symbols(symbols) \
			or payout < 0 or next_chance < base_win_chance or next_chance > live_max_chance:
		_stop_rolling()
		retry_spin = true
		result_label.text = "Could not read the spin. Retry to recover it."
		_refresh()
		return

	retry_spin = false
	next_sequence += 1
	next_win_chance = next_chance
	next_spin_guaranteed = bool(receipt.get("guaranteedNextSpin", false))
	round_payout = payout
	token_balance = int(response.wallet.casino_tokens)
	wallet_service.apply_wallet_result(response)
	_begin_reveal(PackedInt32Array(symbols))


func _valid_symbols(symbols: Variant) -> bool:
	if not symbols is Array or symbols.size() != 3:
		return false
	for symbol: Variant in symbols:
		if (not symbol is int and not symbol is float) or int(symbol) != symbol or symbol < 0 or symbol >= SYMBOLS.size():
			return false
	return true


func _machine_error(response: Dictionary, fallback: String) -> String:
	match str(response.get("machineError", "")):
		"casino_insufficient_tokens":
			return BUY_TOKENS
		"casino_tokens_balance_overflow":
			return "Your Casino Token balance is too high to spin."
		"casino_machine_required":
			return "Stand on a blue seat to play."
		_:
			return fallback


func _token_shortage_message() -> String:
	if token_balance >= base_stake:
		return "Choose a lower stake."
	if wallet_service != null:
		return BUY_TOKENS
	return OUT_OF_TOKENS


func _add_payout_row(symbol: String) -> void:
	var name_label := Label.new()
	name_label.text = symbol
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	payout_rows.add_child(name_label)
	var amount := Label.new()
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	payout_rows.add_child(amount)


func _show_payouts() -> void:
	for index in SYMBOLS.size():
		var net := _payout_for_symbol(index) - stake
		var amount := _signed_tokens(net)
		if index == JACKPOT_SYMBOL:
			amount += " (%d%%)" % live_jackpot_chance
		_set_payout_amount(index, amount, net)
	_set_payout_amount(SYMBOLS.size(), _signed_tokens(-stake), -stake)

	var dialog_scale := cabinet.scale.x
	payout_dialog.content_scale_factor = dialog_scale
	payout_dialog.popup_centered(Vector2i(Vector2(306, 260) * dialog_scale))


func _set_payout_amount(row: int, amount: String, net: int) -> void:
	var label := payout_rows.get_child(row * 2 + 1) as Label
	label.text = amount
	label.modulate = WIN_COLOR if net >= 0 else LOSS_COLOR


func _spin_pressed() -> void:
	if spin_button.disabled:
		return
	if wallet_service != null:
		await _start_live_spin()
		return

	_start_rolling()
	if stake != last_spin_stake:
		win_chance = base_win_chance
	var symbols := _draw_result()
	round_payout = _get_payout(symbols)
	token_balance += round_payout - stake
	_begin_reveal(symbols)


func _start_rolling() -> void:
	balance_before_spin = token_balance
	stopped_reels = 0
	animation_time = 0.0
	result_label.text = ""
	result_label.modulate = Color.WHITE
	_reset_reels()
	_process(0.0)
	set_process(true)


func _begin_reveal(symbols: PackedInt32Array) -> void:
	round_result = symbols
	next_stop_time = maxf(animation_time, FIRST_STOP_DELAY)
	_refresh()


func _stop_next_reel() -> void:
	var reel := reels.get_child(stopped_reels) as REEL
	var symbol := round_result[stopped_reels]
	reel.reveal(symbol, SYMBOLS[symbol])
	stopped_reels += 1
	next_stop_time = animation_time + REEL_STOP_INTERVAL
	if stopped_reels == round_result.size():
		_finish_spin()
		_refresh()


func _stop_rolling() -> void:
	set_process(false)
	_reset_reels()


func _draw_result() -> PackedInt32Array:
	var roll := rng.randi_range(1, 100)
	if roll <= win_chance or win_chance >= GUARANTEE_THRESHOLD:
		var symbol := JACKPOT_SYMBOL
		if roll > JACKPOT_CHANCE:
			symbol = rng.randi_range(0, JACKPOT_SYMBOL - 1)
		return PackedInt32Array([symbol, symbol, symbol])

	var first := rng.randi_range(0, SYMBOLS.size() - 1)
	var second := rng.randi_range(0, SYMBOLS.size() - 1)
	var third := rng.randi_range(0, SYMBOLS.size() - 1)
	if first == second and second == third:
		third = (third + rng.randi_range(1, SYMBOLS.size() - 1)) % SYMBOLS.size()
	return PackedInt32Array([first, second, third])


func _get_payout(symbols: PackedInt32Array) -> int:
	if symbols[0] == symbols[1] and symbols[1] == symbols[2]:
		return _payout_for_symbol(symbols[0])
	return 0


func _payout_for_symbol(symbol: int) -> int:
	@warning_ignore("integer_division")
	return live_payouts[symbol] * stake / base_stake


func _finish_spin() -> void:
	last_spin_stake = stake
	if wallet_service != null:
		win_chance = next_win_chance
		live_spin_guaranteed = next_spin_guaranteed
	else:
		_advance_preview_chance(round_payout)
	if round_payout > 0:
		for node in reels.get_children():
			(node as REEL).light_up()
	var net := round_payout - stake
	result_label.modulate = WIN_COLOR if net > 0 else LOSS_COLOR
	result_label.text = "%s %s" % [_signed_tokens(net), _token_name()]
	if token_balance < stake:
		result_label.text += "\n" + _token_shortage_message()
	round_result.clear()
	set_process(false)


func _advance_preview_chance(payout: int) -> void:
	win_chance = BASE_CHANCE if payout > 0 else mini(win_chance + LOSS_BONUS, GUARANTEE_THRESHOLD)


func _signed_tokens(amount: int) -> String:
	if amount < 0:
		return "−%d" % absi(amount)
	if amount > 0:
		return "+%d" % amount
	return "0"


func _token_name() -> String:
	return "test tokens" if wallet_service == null else "Casino Tokens"


func _refresh() -> void:
	var spinning := is_processing()
	var shown_balance := balance_before_spin if spinning else token_balance
	var balance_name := "Test tokens" if wallet_service == null else "Casino Tokens"
	balance_label.text = "%s: %d" % [balance_name, shown_balance]
	var same_stake := stake == last_spin_stake
	var shown_chance := win_chance if same_stake else base_win_chance
	var guarantee_ready := win_chance >= GUARANTEE_THRESHOLD if wallet_service == null else live_spin_guaranteed
	var show_guarantee := stake_input_valid and same_stake and guarantee_ready
	chance_label.modulate = WIN_COLOR if show_guarantee else Color.WHITE
	if show_guarantee:
		chance_label.text = "Next spin wins at %d tokens" % stake
	else:
		chance_label.text = "Win chance: %d%%" % shown_chance if stake_input_valid else "Win chance: —"
	var stake_locked := request_pending or spinning or retry_spin or not machine_available
	stake_input.editable = not stake_locked
	max_stake_button.disabled = stake_locked or _maximum_affordable_stake() < base_stake
	for choice: Button in stake_choices.get_children():
		choice.disabled = stake_locked
	close_button.disabled = request_pending
	payouts_button.disabled = request_pending or not machine_available or spinning or not stake_input_valid
	if spinning:
		spin_button.text = "Spinning…"
	elif request_pending:
		spin_button.text = "Connecting…"
	elif retry_spin:
		spin_button.text = "Retry spin"
	elif stake_input_valid:
		spin_button.text = "Spin · %d %s" % [stake, _token_name()]
	else:
		spin_button.text = "Spin"
	spin_button.disabled = request_pending or spinning or not machine_available or not stake_input_valid \
		or (token_balance < stake and not retry_spin)


func _reset_reels() -> void:
	for index in reels.get_child_count():
		(reels.get_child(index) as REEL).reset(IDLE_SYMBOLS[index])
