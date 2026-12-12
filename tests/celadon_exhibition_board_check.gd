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
	_check(board.watch_button.disabled, "Preview should disable watching.")
	_check(board.status_label.text == localization.text("world.celadon.exhibition.countdown", {"seconds": 20}),
		"Preview should show the server countdown. Got " + board.status_label.text)
	_check(board.teams.p1.get_child_count() == 1 and board.teams.p2.get_child_count() == 1, "Both lineups should render.")
	board.server_clock_offset_ms += 21_000
	board._process(0.0)
	_check(board.status_label.text == localization.text("world.celadon.exhibition.starting"), "Expired preview should show starting.")
	lineup["status"] = "running"
	board._apply_board({"round": lineup, "serverNowMs": 120_000})
	_check(not board.watch_button.disabled, "Running round should allow watching.")
	lineup["status"] = "finished"
	lineup["winner"] = "p2"
	board._apply_board({"round": lineup, "serverNowMs": 121_000})
	var blue := str(localization.text("world.celadon.exhibition.blue"))
	_check(board.watch_button.disabled, "Finished round should disable watching.")
	_check(board.status_label.text == localization.text("world.celadon.exhibition.winner", {"side": blue}),
		"Finished round should display Blue as the winner. Got " + board.status_label.text)
	board.request.free()
	board.free()
	print("CELADON_EXHIBITION_BOARD ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
