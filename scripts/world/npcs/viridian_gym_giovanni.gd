@tool
extends "res://scripts/world/npcs/dialogue_npc.gd"

const BASEMENT := "kanto_viridian_city_gym_b1f"

var checking_access := true
var departed := false


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		_restore_passage.call_deferred()


func _restore_passage() -> void:
	var result := await _load_access()
	if not is_inside_tree():
		return
	checking_access = false
	if result.get("success", false) and result.get("access", {}).get("allowed", false):
		_open_passage()
		departed = true
	_apply_story_visibility()


func _load_access() -> Dictionary:
	return await _root_service("WorldTransitionService").get_area_access(BASEMENT, true)


func _is_story_visibility_active() -> bool:
	return not checking_access and not departed


func interact_with_player(_player: Node2D) -> void:
	if not _is_story_visibility_active() or not await show_dialogue():
		return
	var result := await _confirm_conversation()
	if not is_inside_tree():
		return
	if not result.get("success", false):
		await GameErrorDialogService.show_response(result)
		return
	if not result.get("access", {}).get("allowed", false):
		await GameErrorDialogService.show_report_to_staff_message()
		return
	_open_passage()
	await story_move_path(["up", "up"])
	departed = true
	_apply_story_visibility()


func _confirm_conversation() -> Dictionary:
	var world: Node = GameState.get_world()
	if world == null:
		return {"success": false}
	var sync: Dictionary = await world.sync_player_position_for_world_action()
	if not sync.get("success", false):
		return sync
	return await _root_service("WorldTransitionService").complete_viridian_giovanni_dialogue()


func _open_passage() -> void:
	owner.get_node("OpenPassage").show()
	var exit_area := owner.get_node("Exits/ToB1F")
	exit_area.show()
	exit_area.automatic_transition = true
