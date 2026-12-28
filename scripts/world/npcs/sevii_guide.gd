@tool
extends DialogueNPC

const CONFIRMATION := preload("res://scenes/interface/aether_confirmation_dialog.tscn")
signal boarding_decided(accepted: bool)
var _depart := false


func interact_with_player(player: Node2D) -> void:
	var chapter := StoryService.get_quest("sevii_local_network")
	if chapter.get("status", "") not in ["active", "completed"]:
		# The ordinary quest offer calls back here after acceptance.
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
	_depart = await boarding_decided
	layer.queue_free()


func _start_manual_interaction(body: Node2D) -> void:
	await super._start_manual_interaction(body)
	# Release the conversation lock before handing control to the world.
	if _depart and is_inside_tree() and GameState.current_map == owner:
		_depart = false
		var warp := owner.get_node("Exits/ToOneIsland")
		warp.is_transitioning = true
		await warp._enter_authorized_transition(body, GameState.get_world(), warp.transition_id, "up")
