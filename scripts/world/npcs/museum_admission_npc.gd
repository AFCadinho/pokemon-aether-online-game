@tool
extends "res://scripts/world/npcs/confirmed_admission_npc.gd"


func _offer_admission() -> void:
	var checked := await _refresh_transition_access(true)
	if not bool(checked.get("success", false)):
		await GameErrorDialogService.show_response(checked)
		return
	if bool(transition_access.get("allowed", false)):
		await show_dialogue([LocalizationManager.text("npc.museum.admission_paid")])
		return
	if str(transition_access.get("reasonCode", "")) != "ENTRY_FEE_REQUIRED":
		await _show_transition_denied_dialogue(transition_access)
		return
	var fee := int(transition_access.get("entryFee", 0))
	if fee <= 0:
		await GameErrorDialogService.show_report_to_staff_message()
		return
	if not await _confirm_admission(fee):
		return
	pending_admission = true


func _request_admission() -> Dictionary:
	return await WorldTransitionService.enter_transition(guarded_transition_id, "up", true)


func _confirm_admission(fee: int) -> bool:
	return await _confirm_passage(
		LocalizationManager.text("npc.museum.admission_prompt", {"fee": fee}),
		LocalizationManager.text("npc.museum.admission_pay", {"fee": fee}),
		LocalizationManager.text("npc.museum.admission_cancel")
	)
