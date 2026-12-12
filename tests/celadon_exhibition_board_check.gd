extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


var failed := false


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _run() -> void:
	var board_script: Script = load("res://scripts/ui/celadon_exhibition_board.gd")
	var overlay_script: Script = load("res://scripts/ui/ui_overlay.gd")
	if not board_script.can_instantiate() or not overlay_script.can_instantiate():
		push_error("Celadon board or overlay script did not compile")
		quit(1)
		return
	var board: Control = board_script.new()
	board._build_board()
	var lineup := {
		"roundId": "fixture",
		"status": "preview",
		"startsAtMs": 120_000,
		"teams": {"p1": ["Pikachu"], "p2": ["Eevee"]},
		"winner": null,
	}
	board._apply_board({"round": lineup, "serverNowMs": 100_000})
	var localization := root.get_node("LocalizationManager")
	_check(not board.stake_panel.visible, "The board should hide stakes while they are disabled.")
	_check(not board.test_round_button.visible, "The test-round action should require server authorization.")
	_check(board.status_label.text == localization.text("world.celadon.exhibition.countdown", {"seconds": 20}),
		"Preview should show the server countdown. Got " + board.status_label.text)
	_check(not board.lineup.visible, "The attendant does not show teams.")
	_check(board.watch_button.visible and board.watch_button.text == localization.text("world.celadon.exhibition.watch_preview"),
		"The attendant can open both teams as soon as the round is published.")
	_check(board.panel.custom_minimum_size.x == 900.0 and board.stake_button.custom_minimum_size.y >= 52.0,
		"The betting panel and primary action should have a larger default size.")
	_check(board.stake_side.get_popup().theme == board.theme,
		"Drop-down menus should use the stadium theme.")
	var trainer: Control = board_script.new()
	trainer.team_side = "p1"
	trainer._build_board()
	trainer._apply_board({"round": lineup, "serverNowMs": 100_000, "stakesEnabled": true, "canStartTestRound": true, "canStartNow": true})
	_check(trainer.lineup.visible and trainer.lineup.get_child_count() == 1,
		"The Red contestant should show only one lineup.")
	var species_label := trainer.lineup.get_child(0).get_child(0).get_child(1) as Label
	_check(species_label.text == root.get_node("ContentLocalization").display_name("species", "Pikachu", "Pikachu"),
		"The Red contestant should show the Red team.")
	_check(not trainer.stake_panel.visible and not trainer.test_round_button.visible,
		"Team preview excludes betting and staff actions.")
	lineup["pool"] = {"p1": 8, "p2": 14}
	var stake_board := {"round": lineup, "serverNowMs": 100_000, "stakesEnabled": true,
		"stakeLimits": {"min": 2, "max": 2_147_483_647}, "wallet": {"casino_tokens": 10}}
	board._apply_board(stake_board)
	_check(board.stake_panel.visible and board.stake_button.disabled, "Stakes require an explicit choice of side.")
	board.stake_side.select(1)
	for value: String in ["", "1", "3.5", "11", "99999999999"]:
		board.stake_amount.text = value
		board._update_stake_controls()
		_check(board.stake_button.disabled, "The amount field must reject " + value)
	board.stake_amount.text = "7"
	board._update_stake_controls()
	_check(not board.stake_button.disabled and board._entered_stake_amount() == 7, "Odd whole amounts can be entered.")
	board._apply_board(stake_board)
	_check(board.stake_amount.text == "7", "Polling should preserve the typed stake.")
	stake_board["wallet"] = {"casino_tokens": 105}
	board._apply_board(stake_board)
	board.stake_amount.text = "105"
	board._update_stake_controls()
	_check(not board.stake_button.disabled and board._entered_stake_amount() == 105, "The full wallet balance can be staked.")
	_check(board.pool_label.text == localization.text("world.celadon.exhibition.stake_pool", {"red": 8, "blue": 14}),
		"The board should show the held tokens on both sides.")
	_check(board.pool_meter.visible and is_equal_approx(board.pool_meter.value, 8.0 / 22.0),
		"The visual pool should represent the two sides' shares.")
	board.server_clock_offset_ms += 21_000
	board._process(0.0)
	_check(board.status_label.text == localization.text("world.celadon.exhibition.starting"), "Expired preview should show starting.")
	_check(board.stake_button.disabled and not board.stake_panel.visible,
		"The cutoff should stop new stakes even before the phase changes.")
	board.pending_stake = {"roundId": lineup.roundId, "side": "p1", "amount": 6}
	board._update_stake_controls()
	_check(board.stake_button.disabled, "There is no stake submission after the cutoff.")
	lineup["myStake"] = {"roundId": lineup.roundId, "side": "p1", "amount": 6}
	stake_board["wallet"] = {"casino_tokens": 4}
	board._apply_board(stake_board)
	_check(board.pending_stake.is_empty() and board.stake_button.disabled and board.token_balance == 4 and board.stake_amount.text == "6",
		"A recovered receipt should lock the stake and update the token balance.")
	lineup["status"] = "running"
	board._apply_board({"round": lineup, "serverNowMs": 120_000})
	_check(not board.stake_panel.visible, "A running round keeps the stake window closed.")
	_check(board.watch_button.text == localization.text("world.celadon.exhibition.watch_battle"),
		"The attendant links to the same round while the battle is running.")
	trainer._apply_board({"round": lineup, "serverNowMs": 120_000})
	_check(trainer.finished and not trainer.visible, "A running round closes the team preview.")
	trainer.request.free()
	trainer.free()
	lineup["status"] = "finished"
	lineup["winner"] = "p2"
	board._apply_board({"round": lineup, "serverNowMs": 121_000})
	var blue := str(localization.text("world.celadon.exhibition.blue"))
	_check(board.status_label.text == localization.text("world.celadon.exhibition.winner", {"side": blue}),
		"Finished round should display Blue as the winner. Got " + board.status_label.text)
	lineup["roundId"] = "next"
	lineup["status"] = "preview"
	lineup.erase("myStake")
	var receipt := {"roundId": "fixture", "settlement": {"outcome": "won", "payout": 11, "net": 5, "credited": 9}}
	board._apply_board({"round": lineup, "lastSettlement": receipt, "wallet": {"casino_tokens": 13}})
	var expected := str(localization.text("world.celadon.exhibition.stake_result_won", {"amount": 11, "net": "+5"}))
	expected += "\n" + str(localization.text("world.celadon.exhibition.stake_credit_pending", {"amount": 2}))
	_check(board.settlement_label.visible and board.settlement_label.text == expected and board.token_balance == 13,
		"The latest payout should survive the next preview and show any pending credit.")
	for result in [{"outcome": "lost", "payout": 0, "net": -6}, {"outcome": "refunded", "payout": 6, "net": 0}]:
		result["credited"] = result.payout
		receipt["settlement"] = result
		board._apply_board({"round": lineup, "lastSettlement": receipt})
		expected = str(localization.text("world.celadon.exhibition.stake_result_" + result.outcome,
			{"amount": result.payout, "net": str(result.net)}))
		_check(board.settlement_label.visible and board.settlement_label.text == expected,
			"The settlement should display " + result.outcome + " with the net amount.")
	board._apply_board({"round": null, "serverNowMs": 100_000, "stakesEnabled": true, "lastSettlement": receipt,
		"nextRound": {"battleTime": "12:00", "opensAtMs": 400_000, "tomorrow": true}})
	_check(not board.lineup.visible and not board.stake_panel.visible,
		"The cooldown does not show a lineup or let players stake.")
	_check(not board.watch_button.visible, "A spectator cannot join a preview during the cooldown.")
	var next_text := str(localization.text("world.celadon.exhibition.next_tomorrow", {"battle": "12:00"}))
	var cooldown_text := str(localization.text("world.celadon.exhibition.preview_opens_in", {"minutes": 5, "seconds": 0}))
	_check(board.status_label.text == next_text + "\n" + cooldown_text and board.settlement_label.visible,
		"The board shows the upcoming battle, cooldown, and previous result together.")
	board.server_clock_offset_ms += 300_000
	board._process(0.0)
	_check(board.status_label.text == next_text, "The cooldown countdown disappears at the reopening deadline.")
	lineup["startsAtMs"] = 7_300_000
	board._apply_board({"round": lineup, "serverNowMs": 100_000, "stakesEnabled": true, "stakeLimits": {"min": 2, "max": 2_147_483_647},
		"nextRound": {"startsAtMs": 7_300_000, "battleTime": "12:00", "tomorrow": true}})
	var hours_text := str(localization.text("world.celadon.exhibition.countdown_hours", {"hours": 2, "minutes": 0}))
	_check(board.stake_panel.visible and board.status_label.text == next_text + "\n" + hours_text,
		"A scheduled battle opens betting hours beforehand and displays its exact game time.")
	lineup["startsAtMs"] = 700_000
	board._apply_board({"round": lineup, "serverNowMs": 100_000})
	_check(board.status_label.text == localization.text("world.celadon.exhibition.countdown_minutes",
		{"minutes": 10, "seconds": 0}), "The preview should count down in minutes and seconds.")
	board._apply_board({"round": null, "canStartTestRound": true})
	_check(board.test_round_button.visible and not board.test_round_button.disabled,
		"Authorized staff can manually start a round while the stadium is idle.")
	board._apply_board({"round": lineup, "serverNowMs": 100_000, "canStartTestRound": true})
	_check(board.test_round_button.visible and board.test_round_button.disabled,
		"An active preview prevents a second manual round.")
	board._apply_board({"round": lineup, "serverNowMs": 100_000, "canStartNow": true})
	_check(board.test_round_button.visible and not board.test_round_button.disabled and board.start_round_now,
		"Authorized staff can start the current scheduled preview immediately.")
	_check(board.test_round_button.text == localization.text("world.celadon.exhibition.test_round_start_now"),
		"The action should say it starts the battle immediately.")
	_check(board.test_round_button.get_parent() == board.status_label.get_parent()
		and board.test_round_button.get_parent() != board.footer,
		"The action belongs next to battle timing, outside the footer and betting controls.")
	board._apply_board({"round": lineup, "serverNowMs": 700_000, "canStartNow": true})
	_check(board.test_round_button.disabled, "The already scheduled cutoff disables the early start action.")
	board._apply_board({"round": null})
	_check(not board.test_round_button.visible, "Removing server authorization should hide the test-round action.")
	board.size = Vector2(440, 500)
	board._resize_board()
	_check(board.panel.custom_minimum_size.x <= 392.0 and board.lineup.columns == 2 and board.stake_options_row.vertical and board.status_actions.vertical,
		"A narrow viewport should stack the fields and reduce the roster grid to two columns.")
	board.request.free()
	board.free()
	print("CELADON_EXHIBITION_BOARD ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
