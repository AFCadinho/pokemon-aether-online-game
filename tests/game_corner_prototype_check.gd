extends SceneTree

const MACHINE := preload("res://scenes/interface/game_corner_prototype.tscn")

var failures := PackedStringArray()


class LiveWallet extends Node:
	var sequences := PackedInt32Array()
	var stakes := PackedInt32Array()
	var balances := PackedInt32Array()
	var closed_session := ""
	var opening_balance := 20

	func open_casino_machine() -> Dictionary:
		return {"success": true, "sessionId": "fixture", "wallet": {"casino_tokens": opening_balance},
			"stake": 2, "stakeOptions": [2, 4, 10, 20], "maxStake": 20, "winChance": 20, "maxChance": 40, "jackpotChance": 1, "payouts": [4, 5, 6, 8, 30]}

	func spin_casino_machine(session_id: String, sequence: int, stake: int) -> Dictionary:
		sequences.append(sequence)
		stakes.append(stake)
		await get_tree().process_frame
		if sequences.size() == 1:
			return {"success": false, "retryRequired": true}
		if sequence == 2:
			return {"success": true, "wallet": {"casino_tokens": 46},
				"spin": {"sessionId": session_id, "sequence": sequence, "stake": stake, "symbols": [0, 4, 3],
					"payout": 0, "nextChance": 35, "guaranteedNextSpin": true}}
		return {"success": true, "wallet": {"casino_tokens": 48 if sequence == 1 else 130},
			"spin": {"sessionId": session_id, "sequence": sequence, "stake": stake, "symbols": [4, 4, 4],
				"payout": 15 * stake, "nextChance": 20}}

	func apply_wallet_result(response: Dictionary) -> void:
		balances.append(int(response.wallet.casino_tokens))

	func close_casino_machine(session_id: String) -> void:
		closed_session = session_id


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(320, 480)
	viewport.gui_embed_subwindows = true
	root.add_child(viewport)
	var machine = MACHINE.instantiate()
	viewport.add_child(machine)
	await process_frame
	await process_frame
	_expect_layout(machine.cabinet, viewport.size, "narrow portrait")

	machine.payouts_button.pressed.emit()
	await process_frame
	_expect(machine.payout_dialog.visible and machine.payout_shade.visible, "payouts button opens the modal table")
	_expect(machine.payout_dialog.size.x <= viewport.size.x, "payout table fits narrow portrait")
	var payout_labels := PackedStringArray()
	for label: Label in machine.payout_rows.get_children():
		payout_labels.append(label.text)
	_expect("Aether crystal|+28 (1%)" in "|".join(payout_labels), "payout table lists the net jackpot and odds")
	_expect("No match|−2" in "|".join(payout_labels), "payout table lists the amount lost")
	machine.payout_dialog.hide()
	_expect(not machine.payout_shade.visible, "closing the payout table clears the backdrop")
	_expect(machine.win_chance == 20 and machine.token_balance == 30, "viewing payouts does not change the spin state")

	viewport.size = Vector2i(640, 360)
	await process_frame
	await process_frame
	_expect_layout(machine.cabinet, viewport.size, "landscape")
	machine.payouts_button.pressed.emit()
	await process_frame
	_expect(machine.payout_dialog.size.y < viewport.size.y - 30, "payout table and title bar fit landscape, found %s" % machine.payout_dialog.size)
	machine.payout_dialog.hide()
	viewport.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	_expect_layout(machine.cabinet, viewport.size, "desktop")
	_expect(_panel_bounds(machine.cabinet).size.x >= 540.0, "desktop cabinet uses the available space")
	var desktop_symbol := machine.reels.get_child(0).get_node("%Current") as Sprite2D
	var pixel_size := desktop_symbol.get_screen_transform().get_scale().y
	_expect(pixel_size >= 1.0 and is_equal_approx(pixel_size, roundf(pixel_size)), "desktop reel uses whole output pixels")

	viewport.size = Vector2i(640, 360)
	await process_frame
	await process_frame
	_expect(not machine.is_processing(), "idle reels should stay still")
	_expect(machine.win_chance == 20, "new machine starts at 20%")
	_expect(machine.result_label.text.is_empty(), "idle machine leaves the area above Spin clear")
	_expect(machine.stake_input.text == "2" and machine.stake_choices.get_child(0).button_pressed
		and machine.spin_button.text == "Spin · 2 test tokens",
		"default stake is already selected for a quick spin")
	var idle_spin_bounds := _panel_bounds(machine.spin_button)

	machine.rng.seed = 177
	var saw_win := false
	var saw_loss := false
	var saw_guarantee := false
	var first_reel = machine.reels.get_child(0)
	var reel_texture: Texture2D = first_reel.current.texture
	var source := Image.new()
	var source_bytes := FileAccess.get_file_as_bytes("res://assets/ui/game_corner/reel_symbols.png")
	_expect(source.load_png_from_buffer(source_bytes) == OK, "source spritesheet is readable")
	_expect(reel_texture is ImageTexture, "the scene loads a native texture without the PNG import")
	_expect(reel_texture.get_image().get_data() == source.get_data(), "embedded art matches the source spritesheet")
	_expect(first_reel.current.texture.get_size() == Vector2(120, 24), "atlas contains five 24×24 cells")
	_expect(first_reel.current.hframes == 5, "each reel uses the five atlas symbols")
	var payline := machine.get_node("%Payline") as Control
	_expect(is_equal_approx(_panel_bounds(payline).get_center().y, _panel_bounds(first_reel).get_center().y),
		"the highlighted payline crosses the middle of every reel")
	_expect(is_equal_approx(payline.size.y, first_reel.SYMBOL_SPACING), "the payline highlights exactly one row")
	_expect_idle_symbols(machine)
	for round_index in 60:
		machine.token_balance = 30
		var previous_chance: int = machine.win_chance
		machine.spin_button.pressed.emit()
		var result: PackedInt32Array = machine.round_result.duplicate()
		_expect(first_reel.frames.size() == 4, "a fourth symbol feeds into the three visible rows")
		var match_three := result[0] == result[1] and result[1] == result[2]
		if previous_chance == machine.GUARANTEE_THRESHOLD:
			_expect(match_three, "fourth spin wins after three losses")
			saw_guarantee = true
		_expect(machine.balance_label.text == "Test tokens: 30", "balance stays steady before reveal")
		_expect(machine.is_processing() and machine.spin_button.disabled, "one press animates the reels")
		machine._process(machine.FIRST_STOP_DELAY * 0.5)
		_expect(machine.stopped_reels == 0, "the first reel spins briefly before it stops")
		_expect(machine.payouts_button.disabled, "payout table stays closed during a spin")
		for index in 3:
			machine._process(machine.FIRST_STOP_DELAY)
			_expect(machine.stopped_reels == index + 1, "one reel stops at a time without another press")
			var reel = machine.reels.get_child(index)
			_expect(reel.current.frame == result[index], "each stop reveals the stored symbol on the payline")
			_expect(reel.strip.get_node("Above").visible and reel.strip.get_node("Below").visible,
				"neighboring symbols remain in the reel window after a stop")
			_expect(reel.tooltip_text == machine.SYMBOLS[result[index]], "the stopped symbol has a name")
		_expect(not machine.is_processing(), "three stops end the animation")
		if match_three:
			saw_win = true
			_expect(machine.win_chance == 20, "win resets luck")
			var net: int = machine.PAYOUTS[result[0]] - 2
			_expect(machine.token_balance == 30 + net, "match pays once")
			_expect(machine.balance_label.text == "Test tokens: %d" % (30 + net), "balance updates in one step")
			_expect(machine.result_label.text == "+%d test tokens" % net, "win displays only the net tokens gained")
			_expect(first_reel.get_theme_stylebox("panel") == first_reel.lit_frame, "matching reels light up")
		else:
			saw_loss = true
			_expect(machine.win_chance == previous_chance + 5, "loss adds five points until a guaranteed spin")
			_expect(machine.token_balance == 28, "mismatched symbols do not pay")
			_expect(machine.balance_label.text == "Test tokens: 28", "loss updates the balance in one step")
			_expect(machine.result_label.text == "−2 test tokens", "loss displays only the tokens removed")
			if machine.win_chance == machine.GUARANTEE_THRESHOLD:
				_expect(machine.chance_label.text == "Next spin wins at 2 tokens", "third loss displays the guarantee")
			_expect(first_reel.get_theme_stylebox("panel") != first_reel.lit_frame, "mismatched reels stay unlit")
		if saw_win and saw_loss and saw_guarantee:
			break
	_expect(saw_win and saw_loss and saw_guarantee, "seeded rounds exercise wins, losses and a guaranteed spin")

	await create_timer(0.20).timeout
	_expect(_panel_bounds(machine.spin_button).is_equal_approx(idle_spin_bounds),
		"showing a spin result keeps the Spin button in place")
	_expect(is_zero_approx(first_reel.strip.position.y), "the stop animation lands in the center")

	machine.win_chance = 30
	machine.spin_button.pressed.emit()
	_expect(machine.chance_label.text == "Win chance: 30%", "win chance displays the accumulated bonus")
	var settled_balance: int = machine.token_balance
	machine.close_button.pressed.emit()
	_expect(not machine.cabinet.visible and machine.open_button.visible, "close returns to the preview opener")
	_expect(machine.round_result.is_empty() and not machine.is_processing(), "close stops the pending reveal")
	machine.open_button.pressed.emit()
	_expect(machine.win_chance == 20, "reopen starts at baseline")
	_expect(machine.token_balance == settled_balance, "close preserves the settled balance")
	_expect_idle_symbols(machine)

	machine.token_balance = 0
	machine.close_button.pressed.emit()
	machine.open_button.pressed.emit()
	_expect(machine.spin_button.disabled, "empty balance disables spins")
	_expect(machine.result_label.text == machine.OUT_OF_TOKENS, "empty balance explains how to replay")

	_check_spin_distribution(machine)
	await _check_live_spin(viewport)

	if failures.is_empty():
		print("Game Corner prototype checks passed.")
	quit(0 if failures.is_empty() else 1)


func _check_live_spin(viewport: SubViewport) -> void:
	var service := LiveWallet.new()
	viewport.add_child(service)
	var machine = MACHINE.instantiate()
	machine.wallet_service = service
	viewport.add_child(machine)
	await process_frame
	_expect(machine.balance_label.text == "Casino Tokens: 20", "live machine loads the server balance")
	_expect(machine.result_label.text.is_empty(), "live machine opens without a result message")
	_expect_idle_symbols(machine)
	machine.spin_button.pressed.emit()
	machine.spin_button.pressed.emit()
	_expect(machine.close_button.disabled, "a pending request settles before the interface can close")
	_expect(machine.spin_button.disabled and machine.spin_button.text == "Spinning…", "pending spin has immediate visible feedback")
	_expect(machine.round_result.is_empty() and machine.is_processing(), "reels move before server confirmation")
	var first_reel = machine.reels.get_child(0)
	var initial_offset: float = first_reel.strip.position.y
	machine._process(0.125)
	_expect(first_reel.strip.position.y != initial_offset, "pending reel art moves through the window")
	await process_frame
	await process_frame
	_expect(service.sequences == PackedInt32Array([1]), "double input sends only one pending spin")
	_expect(machine.spin_button.text == "Retry spin", "ambiguous result offers a retry")
	_expect(machine.stake_choices.get_child(2).disabled and not machine.stake_input.editable
		and machine.max_stake_button.disabled, "all stake controls stay locked while a spin needs retry")
	_expect_idle_symbols(machine)
	machine.spin_button.pressed.emit()
	await process_frame
	await process_frame
	_expect(service.sequences == PackedInt32Array([1, 1]) and service.stakes == PackedInt32Array([2, 2]),
		"retry uses the original sequence and stake")
	_expect(service.balances == PackedInt32Array([20, 48]), "settled wallet is applied once before reveal")
	_expect(machine.balance_label.text == "Casino Tokens: 20", "live balance waits for the full result")
	_expect(machine.round_result == PackedInt32Array([4, 4, 4]), "live reels use server symbols")
	_expect(machine.is_processing() and machine.spin_button.disabled, "confirmed spin continues automatically")
	await create_timer(0.9).timeout
	_expect(machine.balance_label.text == "Casino Tokens: 48", "live round shows the settled balance")
	_expect(machine.result_label.text == "+28 Casino Tokens", "live jackpot shows net gain")
	machine.spin_button.pressed.emit()
	await process_frame
	await process_frame
	for index in 3:
		machine._process(machine.FIRST_STOP_DELAY)
	for reel in machine.reels.get_children():
		_expect(reel.strip.get_node("Above").frame == 1, "the decorative top row matches")
	_expect(machine.balance_label.text == "Casino Tokens: 46" and machine.result_label.text == "−2 Casino Tokens",
		"a match outside the highlighted row does not pay")
	_expect(machine.chance_label.text == "Next spin wins at 2 tokens", "live guarantee appears after the reveal")
	machine.max_stake_button.pressed.emit()
	_expect(machine.stake_input.text == "20", "Max caps an affordable stake at twenty")
	_expect(machine.chance_label.text == "Win chance: 20%", "Max cannot display the guarantee at a higher stake")
	machine.stake_choices.get_child(2).pressed.emit()
	_expect(machine.stake_input.text == "10", "a quick choice fills the input")
	for invalid: String in ["", "3", "22", "2.5", "200", "text"]:
		machine.stake_input.text = invalid
		machine.stake_input.text_changed.emit(invalid)
		_expect(machine.spin_button.disabled and machine.payouts_button.disabled, "invalid draft cannot spin: " + invalid)
	machine.stake_input.text = "6"
	machine.stake_input.text_changed.emit("6")
	_expect(not machine.spin_button.disabled and machine.spin_button.text == "Spin · 6 Casino Tokens",
		"the button shows the typed stake")
	_expect(machine.chance_label.text == "Win chance: 20%", "the selected stake starts at the base chance")
	machine._show_payouts()
	await process_frame
	_expect(machine.payout_rows.get_child(3).text == "+9" and machine.payout_rows.get_child(9).text == "+84 (1%)",
		"Bell and jackpot payouts reflect the typed stake")
	machine.payout_dialog.hide()
	machine.spin_button.pressed.emit()
	await process_frame
	await process_frame
	for index in 3:
		machine._process(machine.FIRST_STOP_DELAY)
	_expect(service.stakes[-1] == 6 and machine.result_label.text == "+84 Casino Tokens",
		"the live spin sends the typed stake and shows net winnings")
	machine.close_button.pressed.emit()
	_expect(service.closed_session == "fixture", "closing invalidates this machine session")
	machine.queue_free()
	await process_frame

	service.opening_balance = 9
	var odd_wallet_machine = MACHINE.instantiate()
	odd_wallet_machine.wallet_service = service
	viewport.add_child(odd_wallet_machine)
	await process_frame
	odd_wallet_machine.max_stake_button.pressed.emit()
	_expect(odd_wallet_machine.stake_input.text == "8", "Max preserves the odd token when the balance is below the cap")
	odd_wallet_machine.queue_free()

	service.opening_balance = 0
	var empty_machine = MACHINE.instantiate()
	empty_machine.wallet_service = service
	viewport.add_child(empty_machine)
	await process_frame
	await process_frame
	_expect_idle_symbols(empty_machine)
	_expect(empty_machine.spin_button.disabled and empty_machine.max_stake_button.disabled,
		"without two tokens, neither Max nor Spin can be used")
	_expect(empty_machine.result_label.text.contains("Iris"), "a player with no tokens is directed to the cashier")
	_expect_layout(empty_machine.cabinet, viewport.size, "landscape with a zero balance")
	empty_machine.queue_free()
	service.queue_free()


func _expect_idle_symbols(machine: Control) -> void:
	_expect(not machine.is_processing(), "idle reels remain still")
	for index in machine.reels.get_child_count():
		var reel = machine.reels.get_child(index)
		var above: Sprite2D = reel.strip.get_node("Above")
		var below: Sprite2D = reel.strip.get_node("Below")
		_expect(above.visible and reel.current.visible and below.visible, "idle reel displays three symbols")
		_expect(above.position.y < reel.current.position.y and reel.current.position.y < below.position.y,
			"the three symbols occupy separate rows")
		_expect(reel.current.frame == machine.IDLE_SYMBOLS[index], "the starting symbol appears in the middle row")


func _check_spin_distribution(machine: Control) -> void:
	const SPINS := 100_000
	machine.rng.seed = 306
	machine.win_chance = machine.BASE_CHANCE
	var wins := 0
	var jackpots := 0
	var tokens_paid := 0
	for index in SPINS:
		var result: PackedInt32Array = machine._draw_result()
		var payout: int = machine._get_payout(result)
		tokens_paid += payout
		machine._advance_preview_chance(payout)
		if payout > 0:
			wins += 1
			jackpots += int(result[0] == machine.JACKPOT_SYMBOL)
	_expect(absf(float(wins) / SPINS - 0.35461) < 0.005, "repeated spins match the expected win frequency")
	_expect(absf(float(jackpots) / SPINS - 0.01) < 0.0015, "jackpots stay near 1%")
	_expect(absf(float(tokens_paid) / (SPINS * machine.STAKE) - 1.14075) < 0.02, "repeated spins match the expected payout")


func _expect_layout(panel: Control, bounds: Vector2i, label: String) -> void:
	_expect(Rect2(Vector2.ZERO, Vector2(bounds)).encloses(_panel_bounds(panel)), "cabinet fits " + label)


func _panel_bounds(panel: Control) -> Rect2:
	return panel.get_global_transform() * Rect2(Vector2.ZERO, panel.size)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
