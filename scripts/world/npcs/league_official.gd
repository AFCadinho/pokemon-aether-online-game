@tool
extends "res://scripts/world/npcs/confirmed_admission_npc.gd"

@export var johto := false


func is_gate_open() -> bool:
	# Admission is a direct transfer, never an open door for the next visit.
	return false


func _offer_admission() -> void:
	if johto:
		var badges: Dictionary = await _load_badges()
		if not badges.get("success", false):
			await GameErrorDialogService.show_response(badges)
			return
		var earned := {}
		for badge in badges.get("badges", []):
			if badge.region == "johto" and badge.earned:
				earned[badge.badgeId] = true
		var lines: Array[String] = []
		if earned.size() < 8:
			lines.append(LocalizationManager.text("npc.league.johto_badges"))
		lines.append(LocalizationManager.text("npc.league.johto_closed"))
		await show_dialogue(lines)
		return

	var checked := await _refresh_transition_access(true)
	if not checked.get("success", false):
		await GameErrorDialogService.show_response(checked)
		return
	match transition_access.get("reasonCode", ""):
		"LEAGUE_BADGES_REQUIRED":
			await show_dialogue([LocalizationManager.text("npc.league.kanto_badges")])
		"LEAGUE_CONFIRMATION_REQUIRED":
			if not await show_dialogue([LocalizationManager.text("npc.league.verified")]):
				return
			if not await _confirm_passage(LocalizationManager.text("npc.league.confirm"),
					LocalizationManager.text("common.yes"), LocalizationManager.text("common.no")):
				return
			var sync: Dictionary = await _sync_position()
			if not sync.get("success", false):
				await GameErrorDialogService.show_response(sync)
				return
			pending_admission = true
		_:
			await _show_transition_denied_dialogue(transition_access)


func _load_badges() -> Dictionary:
	return await get_node("/root/BadgeProgressionService").load_gym_badges()


func _sync_position() -> Dictionary:
	return await GameState.get_world().sync_player_position_for_world_action()


func _request_admission() -> Dictionary:
	return await WorldTransitionService.enter_transition(guarded_transition_id, "up", false, "", true)
