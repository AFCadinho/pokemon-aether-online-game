@tool
extends DialogueNPC

const CONFIRMATION := preload("res://scenes/interface/aether_confirmation_dialog.tscn")
signal boarding_decided(accepted: bool)
var _depart := false


func offer_boarding(player: Node2D) -> void:
	await _start_manual_interaction(player)


func interact_with_player(player: Node2D) -> void:
	if not StoryService.is_requirement_met("sevii_local_network", "", "started"):
		await super.interact_with_player(player)
		return

	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var dialog := CONFIRMATION.instantiate() as AetherConfirmationDialog
	layer.add_child(dialog)
	dialog.configure(display_name, LocalizationManager.text("ui.sevii.board"),
		LocalizationManager.text("common.continue"), LocalizationManager.text("common.cancel"))
	dialog.confirmed.connect(func(): boarding_decided.emit(true), CONNECT_ONE_SHOT)
	dialog.canceled.connect(func(): boarding_decided.emit(false), CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(530, 260))
	var accepted: bool = await boarding_decided
	layer.queue_free()
	if accepted:
		# Save the actual boarding position before the world takes the travel lock.
		var result: Dictionary = await GameState.get_world().sync_player_position_for_world_action()
		if not result.get("success", false):
			await GameErrorDialogService.show_response(result)
			return
		_depart = true


func _start_manual_interaction(body: Node2D) -> void:
	await super._start_manual_interaction(body)
	# Release the conversation lock before handing control to the world.
	if _depart and is_inside_tree() and GameState.current_map == owner:
		_depart = false
		var warp := owner.get_node("Exits/ToOneIsland")
		warp.is_transitioning = true
		await warp._enter_authorized_transition(body, GameState.get_world(), warp.transition_id, "up")
