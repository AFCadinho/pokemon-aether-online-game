extends "res://scripts/world/map_exit.gd"

## The open half of the gangway is next to Bram. Stepping onto it gives
## the same boarding choice as speaking to him, never an automatic voyage.
func can_trigger_automatically() -> bool:
	return StoryService.is_requirement_met("sevii_local_network", "", "started")


func _on_body_entered(body: Node2D) -> void:
	if body.name != player_node_name or not can_trigger_automatically() or is_transitioning:
		return
	if GameState.is_overworld_input_locked() or _is_route_gate_interaction_active(body):
		return
	var world := GameState.get_world()
	if world == null or _is_battle_active(world) or world.is_map_transition_in_progress():
		return
	var sailor := owner.get_node("Entities/NPCs/SailorBram")
	if not sailor.is_interacting:
		await sailor.offer_boarding(body)
