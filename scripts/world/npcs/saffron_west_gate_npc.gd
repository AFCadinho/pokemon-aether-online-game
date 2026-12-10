@tool
extends GateNPC


func _find_story_hook() -> Node:
	if StoryService.is_requirement_met("travel_to_saffron_from_celadon", "give_tea", "active"):
		return $SaffronStoryHook
	return $TeaRequestStoryHook
