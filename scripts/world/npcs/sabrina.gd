@tool
extends GymLeaderNPC


func interact_with_player(player: Node2D) -> void:
	# The Gym reopens at the farewell, just before the president hands over the Master Ball.
	if StoryService.get_quest("silph_finale").get("status") == "active":
		await show_dialogue([LocalizationManager.text("npc.sabrina.visit_president")], display_name)
		return
	await super.interact_with_player(player)
