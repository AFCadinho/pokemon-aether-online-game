@tool
extends TrainerNPC


func supports_trainer_rematches() -> bool:
	return false


func _can_auto_challenge() -> bool:
	return story_visibility_active and visible and super._can_auto_challenge()
