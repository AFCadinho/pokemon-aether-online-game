@tool
extends TrainerNPC

const Confirmation := preload("res://scenes/interface/aether_confirmation_dialog.tscn")
signal answer_chosen(choice: String)

var riddle_result := ""
var defeated := false


func _apply_trainer_progress(progress: Dictionary, fallback_state: String) -> void:
	super._apply_trainer_progress(progress, fallback_state)
	defeated = bool(progress.get("firstDefeated", false))
	if progress.get("riddleResult") is String:
		riddle_result = progress.riddleResult


func is_gate_open() -> bool:
	return defeated or riddle_result == "passed"


func blocks_world_position(point: Vector2) -> bool:
	# The trainer stands on the left and guards the adjacent passage.
	return super.blocks_world_position(point) or (
		not is_gate_open() and _to_tile(point) == _to_tile(get_feet_position()) + Vector2i.RIGHT
	)


func on_route_gate_blocked(player: Node2D) -> void:
	if trainer_progress_loaded and not is_interacting and not battle_in_progress and not GameState.is_overworld_input_locked():
		await _start_manual_interaction(player)


func _run_story_or_legacy_interaction(body: Node2D, trigger: String) -> Dictionary:
	# Resolve the riddle before the standard solo or co-op battle handoff.
	var handled := {"success": true, "handled": true}
	if not defeated and riddle_result.is_empty():
		var choice := await _ask(LocalizationManager.text("gym.riddle." + trainer_id))
		if choice.is_empty():
			return handled
		var world: Node = GameState.get_world()
		var sync: Dictionary = await world.call("sync_player_position_for_world_action")
		if not sync.get("success", false):
			await GameErrorDialogService.show_response(sync)
			return handled
		var response: Dictionary = await TrainerProgressService.answer_riddle(trainer_id, choice == "yes")
		if not response.get("success", false):
			await GameErrorDialogService.show_response(response)
			return handled
		_apply_trainer_progress(response.progress, STATE_FIRST_ENCOUNTER)
		if riddle_result.is_empty():
			await GameErrorDialogService.show_report_to_staff_message()
			return handled
		await show_dialogue([LocalizationManager.text("gym.riddle." + riddle_result)], display_name)
		if riddle_result == "passed":
			return handled
	elif not defeated and riddle_result == "passed":
		if await _ask(LocalizationManager.text("gym.riddle.optional")) != "yes":
			return handled
	return await super._run_story_or_legacy_interaction(body, trigger)


func _ask(question: String) -> String:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var dialog := Confirmation.instantiate() as AetherConfirmationDialog
	layer.add_child(dialog)
	dialog.configure(display_name, question, LocalizationManager.text("common.yes"), LocalizationManager.text("common.no"))
	dialog.confirmed.connect(func(): answer_chosen.emit("yes"), CONNECT_ONE_SHOT)
	dialog.declined.connect(func(): answer_chosen.emit("no"), CONNECT_ONE_SHOT)
	dialog.canceled.connect(func(): answer_chosen.emit(""), CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(540, 300))
	var choice: String = await answer_chosen
	layer.queue_free()
	return choice
