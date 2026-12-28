extends StoryHook

## Celio, Lostelle's father and the console each have more than one visit.
## Only the current step is bound, including after a reconnect.
@export var local_steps: PackedStringArray
@export var network_steps: PackedStringArray


func is_configured() -> bool:
	interaction_id = _active_interaction("sevii_local_network", local_steps)
	if interaction_id.is_empty():
		interaction_id = _active_interaction("sevii_network_machine", network_steps)
	return super.is_configured()


func _active_interaction(chapter: String, steps: PackedStringArray) -> String:
	for step: String in steps:
		if StoryService.is_requirement_met(chapter, step, "active"):
			return "sevii_" + step
	return ""
