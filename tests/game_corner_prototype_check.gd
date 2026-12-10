extends SceneTree

const MACHINE := preload("res://scenes/interface/game_corner_prototype.tscn")

var failures := PackedStringArray()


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
	_expect(machine.payout_dialog.visible, "payouts button opens the table")
	_expect(machine.payout_dialog.size.x <= viewport.size.x, "payout table fits narrow portrait")
	_expect(machine.payout_dialog.dialog_text.contains("Aether crystal   ·   30 tokens"), "payout table lists the jackpot")
	_expect(machine.payout_dialog.dialog_text.contains("Jackpot chance: 1%"), "payout table states the fixed jackpot chance")
	machine.payout_dialog.hide()
	_expect(machine.win_chance == 20 and machine.test_tokens == 30, "viewing payouts does not change the spin state")

	viewport.size = Vector2i(640, 360)
	await process_frame
	await process_frame
	_expect_layout(machine.cabinet, viewport.size, "landscape")
	machine.payouts_button.pressed.emit()
	await process_frame
	_expect(machine.payout_dialog.size.y < viewport.size.y - 30, "payout table and title bar fit landscape, found %s" % machine.payout_dialog.size)
	machine.payout_dialog.hide()
	_expect(not machine.is_processing(), "idle reels should stay still")
	_expect(machine.win_chance == 20, "new machine starts at 20%")

	machine.rng.seed = 177
	var saw_win := false
	var saw_loss := false
	var saw_cap := false
	var first_reel = machine.reels.get_child(0)
	_expect(first_reel.current.texture.get_size() == Vector2(120, 24), "atlas contains five 24×24 cells")
	_expect(first_reel.current.hframes == 5, "each reel uses the five atlas symbols")
	for round_index in 60:
		machine.test_tokens = 30
		var previous_chance: int = machine.win_chance
		machine.spin_button.pressed.emit()
		var result: PackedInt32Array = machine.round_result.duplicate()
		_expect(first_reel.incoming.visible, "scrolling reel shows the next symbol")
		var match_three := result[0] == result[1] and result[1] == result[2]
		_expect(machine.balance_label.text == "Test tokens: 28", "balance shows only the stake before reveal")
		_expect(machine.is_processing(), "start animates reels")
		_expect(machine.payouts_button.disabled, "payout table stays closed during a spin")
		for index in 3:
			_expect(machine.spin_button.text == "Stop reel %d" % (index + 1), "one stop per reel")
			machine.spin_button.pressed.emit()
			var reel = machine.reels.get_child(index)
			_expect(reel.current.visible and reel.current.frame == result[index], "each stop reveals the stored symbol")
			_expect(not reel.incoming.visible, "each stop hides the incoming symbol")
			_expect(reel.tooltip_text == machine.SYMBOLS[result[index]], "the stopped symbol has a name")
		_expect(not machine.is_processing(), "three stops end the animation")
		if match_three:
			saw_win = true
			_expect(machine.win_chance == 20, "win resets luck")
			_expect(machine.test_tokens == 28 + machine.PAYOUTS[result[0]], "match pays once")
			_expect(first_reel.get_theme_stylebox("panel") == first_reel.lit_frame, "matching reels light up")
		else:
			saw_loss = true
			_expect(machine.win_chance == mini(previous_chance + 5, 40), "loss adds five points up to 40%")
			_expect(machine.test_tokens == 28, "mismatched symbols do not pay")
			_expect(first_reel.get_theme_stylebox("panel") != first_reel.lit_frame, "mismatched reels stay unlit")
		saw_cap = saw_cap or machine.win_chance == 40
		if saw_win and saw_loss and saw_cap:
			break
	_expect(saw_win and saw_loss and saw_cap, "seeded rounds exercise wins, losses and the cap")

	await create_timer(0.20).timeout
	_expect(is_zero_approx(first_reel.current.position.y), "the stop animation lands in the center")

	machine.win_chance = 35
	machine.spin_button.pressed.emit()
	machine.spin_button.pressed.emit()
	_expect(machine.luck_bar.value == 15, "meter displays the accumulated bonus")
	var settled_balance: int = machine.test_tokens
	machine.close_button.pressed.emit()
	_expect(not machine.cabinet.visible and machine.open_button.visible, "close returns to the preview opener")
	_expect(machine.round_result.is_empty() and not machine.is_processing(), "close stops the pending reveal")
	machine.open_button.pressed.emit()
	_expect(machine.win_chance == 20, "reopen starts at baseline")
	_expect(machine.test_tokens == settled_balance, "close preserves the settled balance")
	_expect(not first_reel.current.visible and not first_reel.incoming.visible, "reopen clears the previous reel art")

	machine.test_tokens = 0
	machine.close_button.pressed.emit()
	machine.open_button.pressed.emit()
	_expect(machine.spin_button.disabled, "empty balance disables spins")
	_expect(machine.result_label.text == machine.OUT_OF_TOKENS, "empty balance explains how to replay")

	_check_spin_distribution(machine)

	if failures.is_empty():
		print("Game Corner prototype checks passed.")
	quit(0 if failures.is_empty() else 1)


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
		if payout == 0:
			machine.win_chance = mini(machine.win_chance + machine.LOSS_BONUS, machine.MAX_CHANCE)
		else:
			wins += 1
			jackpots += int(result[0] == machine.JACKPOT_SYMBOL)
			machine.win_chance = machine.BASE_CHANCE
	_expect(absf(float(wins) / SPINS - 0.28551) < 0.005, "repeated spins match the expected win frequency")
	_expect(absf(float(jackpots) / SPINS - 0.01) < 0.0015, "jackpots stay near 1%")
	_expect(absf(float(tokens_paid) / (SPINS * machine.STAKE) - 0.94209) < 0.02, "repeated spins match the expected payout")


func _expect_layout(panel: Control, bounds: Vector2i, label: String) -> void:
	_expect(Rect2(Vector2.ZERO, Vector2(bounds)).encloses(panel.get_global_rect()), "cabinet fits " + label)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
