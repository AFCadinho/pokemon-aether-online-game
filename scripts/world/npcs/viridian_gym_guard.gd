@tool
extends "res://scripts/world/npcs/gate_npc.gd"

var doorway: Vector2
var is_unlocked: bool:
	get:
		return is_gate_open() and not is_npc_moving


func _ready() -> void:
	doorway = position
	super()


func is_gate_open() -> bool:
	return transition_access_resolved and bool(transition_access.get("allowed", false))


func _sync_guard_presence() -> void:
	# Stay on duty beside the door after admission, including on later visits.
	if transition_access_resolved and not is_npc_moving:
		position = doorway + Vector2.LEFT * TILE_SIZE if is_gate_open() else doorway


func on_route_gate_blocked(player: Node2D) -> void:
	if not is_interacting and not is_gate_open():
		await _start_manual_interaction(player)


func show_gate_dialogue() -> void:
	var checked := await _refresh_transition_access(true)
	if not checked.get("success", false):
		await GameErrorDialogService.show_response(checked)
		return
	var needs_admission: bool = transition_access.get("reasonCode", "") == "VIRIDIAN_GUARD_REQUIRED"
	if not needs_admission and not is_gate_open():
		await _show_transition_denied_dialogue(transition_access)
		return
	var lines := await _resolve_dialogue_lines(allowed_dialogue_id, [])
	if lines.is_empty():
		await GameErrorDialogService.show_report_to_staff_message()
		return
	if not await show_dialogue(lines) or not needs_admission:
		return

	var response := await _request_admission()
	if not response.get("success", false):
		await GameErrorDialogService.show_response(response)
		return
	transition_access = response.access
	transition_access_resolved = true
	if not is_gate_open():
		await _show_transition_denied_dialogue(transition_access)
		return

	is_npc_moving = true
	_play_walk_animation(Vector2.LEFT)
	var tween := create_tween()
	tween.tween_property(self, "position", doorway + Vector2.LEFT * TILE_SIZE, 0.3)
	await tween.finished
	_finish_story_path_movement(Vector2.DOWN)


func _request_admission() -> Dictionary:
	var world: Node = GameState.get_world()
	if world == null:
		return {"success": false}
	var sync: Dictionary = await world.sync_player_position_for_world_action()
	if not sync.get("success", false):
		return sync
	return await _root_service("WorldTransitionService").admit_viridian_gym_challenger()
