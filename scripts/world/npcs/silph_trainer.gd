@tool
extends TrainerNPC


func supports_trainer_rematches() -> bool:
	return false


func _challenge_unlocked() -> bool:
	# Giovanni is visible through the office door before the guards fall.
	if trainer_id != "kanto_silph_co_11f_giovanni":
		return true
	var story := _root_service("StoryService")
	return story != null and story.is_requirement_met("silph_showdown", "defeat_giovanni", "active")


func _can_start_manual_interaction() -> bool:
	return _challenge_unlocked() and super._can_start_manual_interaction()


func _can_auto_challenge() -> bool:
	return story_visibility_active and _challenge_unlocked() and super._can_auto_challenge()


func _refresh_quest_marker() -> void:
	super._refresh_quest_marker()
	_refresh_rematch_marker()


func _refresh_rematch_marker() -> void:
	super._refresh_rematch_marker()
	if quest_marker == null:
		return
	# Both guards share one objective. Mark only the guard still standing.
	if trainer_progress_loaded and trainer_progress_state != STATE_FIRST_ENCOUNTER:
		quest_marker.hide()
	elif quest_marker.visible and rematch_marker != null:
		rematch_marker.hide()
