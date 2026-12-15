extends SceneTree

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var service_source := FileAccess.get_file_as_string("res://scripts/services/mail_service.gd")
	var overlay_source := preload("res://tests/fixtures/overlay_source.gd").read()

	_check(
		service_source.count('"wallet": _dictionary_from_value(_dictionary_from_value(body.get("wallet", {})).get("wallet", {}))') >= 2,
		"Mail claim responses expose the authoritative wallet state"
	)
	_check(
		overlay_source.count('PlayerWalletService.apply_wallet_result({"success": true, "wallet": wallet_value})') >= 3,
		"Mail claims apply wallet changes immediately"
	)
	_check(
		overlay_source.contains('"currency":')
		and overlay_source.contains("mail_attachment_list.add_child(_create_mail_attachment_row("),
		"Mail renders currency attachments"
	)
	var overlay := load("res://scripts/ui/ui_overlay.gd").new() as CanvasLayer
	overlay.set("active_mail_box", "inbox")
	for sender in ["system", "admin", "guild", "player"]:
		var mail := {"senderType": sender, "senderUsername": "Sender"}
		_check(overlay.call("_mail_can_reply", mail) == (sender == "player"), "Reply policy for %s mail" % sender)
	overlay.free()
	_check(
		overlay_source.contains("add_currency_reward_notification(currency_id, amount)")
		and overlay_source.contains("add_item_reward_notification(item_id, quantity)"),
		"Claimed mail items and currency use reward cards"
	)

	if failures == 0:
		print("System mail reward contract checks passed.")
		quit(0)
	else:
		push_error("%d system mail reward contract check(s) failed." % failures)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
