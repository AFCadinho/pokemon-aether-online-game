@tool
extends TrainerNPC

@export_range(1, 5) var bout := 1
var wins := -1


func supports_trainer_rematches() -> bool:
	return false


func _can_auto_challenge() -> bool:
	# The daily challenge is optional, even when leaving after the briefing.
	return false


func _apply_trainer_progress(progress: Dictionary, _fallback_state: String) -> void:
	var count: Variant = progress.get("dojoWins")
	if count != null:
		_set_daily_wins(int(count) if progress.get("dojoStarted", false) else -1)


func _set_daily_wins(count: int) -> void:
	wins = count
	trainer_progress_loaded = true
	trainer_progress_state = STATE_FIRST_ENCOUNTER if wins == bout - 1 else STATE_COMPLETED
	triggered = false
	_refresh_rematch_marker()


func apply_battle_victory_progress(progress_trainer_id: String, progress: Dictionary) -> void:
	if progress.get("dojoWins") == null:
		return
	if progress_trainer_id == trainer_id:
		battle_in_progress = false
	_apply_trainer_progress(progress, "")


func refresh_opponents(result: Dictionary) -> bool:
	var progress: Dictionary = result.get("progress", {})
	if not result.get("success", false) or progress.get("dojoWins") == null or progress.get("dojoStarted") == null:
		await GameErrorDialogService.show_response(result)
		return false
	for npc in get_parent().get_children():
		if npc.has_method("_set_daily_wins"):
			npc._apply_trainer_progress(progress, "")
	return true


func interact_with_player(player: Node2D) -> void:
	# Refresh on interaction, including when midnight passes on this map.
	var result := await TrainerProgressService.get_progress(trainer_id)
	if not await refresh_opponents(result):
		return
	if wins == bout - 1:
		await super.interact_with_player(player)
		return
	var lines: Array[String] = []
	if wins < 0:
		lines.append(LocalizationManager.text("dojo.daily.register"))
	elif wins == 5:
		lines.append(LocalizationManager.text("dojo.daily.complete"))
	else:
		if bout == 5:
			lines.append(LocalizationManager.text("dojo.daily.rules"))
		if wins == 4:
			lines.append(LocalizationManager.text("dojo.daily.face_master"))
		else:
			lines.append(LocalizationManager.text("dojo.daily.next", {"number": wins + 1}))
	await show_dialogue(lines, display_name)
