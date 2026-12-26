extends DialogueNPC


func interact_with_player(player: Node2D) -> void:
	# DialogueNPC calls back here immediately after accepting the optional offer.
	if StoryService.is_requirement_met("silph_lapras", "receive_lapras", "active"):
		await $StoryHook.try_handle_interaction(self, player, "interact")
		return
	await super.interact_with_player(player)
