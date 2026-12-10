@tool
extends GateNPC

const CONFIRMATION := preload("res://scenes/interface/aether_confirmation_dialog.tscn")

signal ticket_choice_resolved(ticket_item_id: String)

var entry_requested := false
var selected_ticket_item_id := ""


func _start_manual_interaction(body: Node2D) -> void:
	await super._start_manual_interaction(body)
	await _enter_requested_safari_passage()


func interact_with_player(player: Node2D) -> void:
	var checked := await _refresh_transition_access(true)
	if not bool(checked.get("success", false)):
		await GameErrorDialogService.show_response(checked)
		return
	if transition_access.get("safariAdmission") is Dictionary:
		await _prepare_safari_entry(transition_access)
	elif not bool(transition_access.get("allowed", false)):
		await _show_transition_denied_dialogue(transition_access)
	else:
		await super.interact_with_player(player)


func present_world_transition_denied(access: Dictionary, player: Node2D) -> void:
	if not access.get("safariAdmission") is Dictionary:
		await super.present_world_transition_denied(access, player)
		return
	GameState.lock_overworld_input()
	await _prepare_safari_entry(access)
	GameState.unlock_overworld_input()
	await _enter_requested_safari_passage()


func _prepare_safari_entry(access: Dictionary) -> void:
	if bool(access.get("allowed", false)):
		entry_requested = true
		return

	var admission: Dictionary = access.get("safariAdmission", {})
	var ticket_ids: Array[String] = _get_string_array(admission.get("ticketItemIds", []))
	if ticket_ids.is_empty():
		await show_dialogue([LocalizationManager.text("npc.safari.ticket_required")])
		return

	selected_ticket_item_id = await _choose_ticket(ticket_ids)
	entry_requested = not selected_ticket_item_id.is_empty()


func _choose_ticket(ticket_ids: Array[String]) -> String:
	var layer := CanvasLayer.new()
	layer.layer = 120
	get_tree().current_scene.add_child(layer)
	var dialog := CONFIRMATION.instantiate() as AetherConfirmationDialog
	layer.add_child(dialog)

	var prompt: String = LocalizationManager.text("npc.safari.choose_ticket")
	var choice: OptionButton
	if ticket_ids.size() == 1:
		prompt = LocalizationManager.text("npc.safari.confirm_ticket", {
			"ticket": ItemLocalization.display_name(ticket_ids[0]),
		})
	else:
		choice = OptionButton.new()
		for item_id: String in ticket_ids:
			choice.add_item(ItemLocalization.display_name(item_id))
		choice.custom_minimum_size = Vector2(0, 42)
		dialog.add_custom_control(choice)
		dialog.style_option_button(choice)

	dialog.configure(
		display_name, prompt,
		LocalizationManager.text("npc.safari.use_ticket"),
		LocalizationManager.text("npc.safari.cancel_ticket")
	)
	dialog.confirmed.connect(func(): ticket_choice_resolved.emit(
		ticket_ids[choice.selected if choice != null else 0]
	), CONNECT_ONE_SHOT)
	dialog.canceled.connect(func(): ticket_choice_resolved.emit(""), CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(540, 300))
	var ticket_item_id: String = await ticket_choice_resolved
	layer.queue_free()
	return ticket_item_id


func _enter_requested_safari_passage() -> void:
	if not entry_requested:
		return
	var ticket_item_id := selected_ticket_item_id
	entry_requested = false
	selected_ticket_item_id = ""

	var world: Node = GameState.get_world()
	if world == null:
		await GameErrorDialogService.show_report_to_staff_message()
		return
	var begin_result: Dictionary = await world.call("begin_authorized_teleport", true)
	if not bool(begin_result.get("success", false)):
		await GameErrorDialogService.show_response(begin_result)
		return

	var transition_service := get_node("/root/WorldTransitionService")
	var response: Dictionary = await transition_service.call(
		"enter_transition", guarded_transition_id, "up", false, ticket_item_id
	)
	if not bool(response.get("success", false)):
		world.call("cancel_authorized_teleport")
		await GameErrorDialogService.show_response(response)
		return

	if not bool(response.get("allowed", false)):
		world.call("cancel_authorized_teleport")
		var access: Dictionary = response.get("access", {})
		if str(access.get("reasonCode", "")) == "SAFARI_TICKET_REQUIRED":
			await show_dialogue([LocalizationManager.text("npc.safari.check_tickets_again")])
		else:
			await _show_transition_denied_dialogue(access)
		return

	var state: Dictionary = response.get("state", {})
	if state.is_empty():
		world.call("cancel_authorized_teleport")
		await GameErrorDialogService.show_report_to_staff_message()
		return
	world.call_deferred("apply_authorized_teleport_state", state)
