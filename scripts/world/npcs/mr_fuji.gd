@tool
extends DialogueNPC

const Confirmation := preload("res://scenes/interface/aether_confirmation_dialog.tscn")
signal equip_decided(accepted: bool)
var equip_id := 0
var starter_name := ""
var crystal_name := ""


## Fuji's two story placements share a map with other rooms/floors. Flush the
## player's actual position before the server checks his interaction location.
func _run_story_or_legacy_interaction(body: Node2D, trigger: String) -> Dictionary:
	var world: Node = GameState.get_world()
	if world == null or not world.has_method("sync_player_position_for_world_action"):
		return {"success": false, "handled": true, "status": "world_unavailable"}
	var result: Dictionary = await world.call("sync_player_position_for_world_action")
	if not bool(result.get("success", false)):
		await GameErrorDialogService.show_response(result)
		return {"success": false, "handled": true, "status": "position_sync_failed"}
	if has_node("ZGift") and StoryService.is_requirement_met("fuji_z_power", "return_to_silph", "active"):
		_return_to_sabrina.call_deferred(body, world)
		return {"success": true, "handled": true}
	return await super._run_story_or_legacy_interaction(body, trigger)


func _return_to_sabrina(body: Node2D, world: Node) -> void:
	# Hand off to the normal map transition after the conversation releases its input lock.
	while is_interacting:
		await get_tree().process_frame
	if not is_inside_tree() or GameState.current_map != owner:
		return
	var warp := owner.get_node("Exits/SabrinaReturn")
	warp.authorized_departure_effect = func(_actor: Node2D, active_world: Node):
		await active_world.play_authorized_teleport_departure_effect()
	warp.is_transitioning = true
	await warp._enter_authorized_transition(body, world, warp.transition_id, "right")


func _find_story_hook() -> Node:
	if has_node("ZGift") and StoryService.is_requirement_met("fuji_z_power", "visit_fuji", "active"):
		return get_node("ZGift")
	return super._find_story_hook()


func present_story_dialogue(id: String, lines: Array[String], speaker: String, params: Dictionary) -> bool:
	equip_id = 0
	if id == "kanto_lavender_fuji_z_gift":
		equip_id = int(params.get("equipStarterId", "0"))
		starter_name = str(params.get("starterSpeciesName", ""))
		crystal_name = str(params.get("crystalName", ""))
	return await show_dialogue(lines, speaker)


func _after_story_interaction(_player: Node2D, result: Dictionary) -> void:
	var target := equip_id
	equip_id = 0
	if target <= 0:
		return
	for effect: Dictionary in result.get("effects", []):
		if effect.get("effectId") != "kanto_lavender_fuji_z_gift" or effect.get("alreadyGranted", false):
			continue
		for grant: Dictionary in effect.get("grants", []):
			var item := str(grant.get("itemId", ""))
			if item.ends_with("-z--held") and await _confirm_equip():
				var response := await PlayerPartyStateService.give_pokemon_held_item(target, item)
				if response.get("success", false):
					await InventoryService.load_inventory()
				else:
					await GameErrorDialogService.show_response(response)
				return


func _confirm_equip() -> bool:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var dialog := Confirmation.instantiate() as AetherConfirmationDialog
	layer.add_child(dialog)
	dialog.configure(display_name, LocalizationManager.text("story.kanto.silph_bond.equip",
		{"starter": starter_name, "crystal": crystal_name}),
		LocalizationManager.text("common.yes"), LocalizationManager.text("common.no"))
	dialog.confirmed.connect(func(): equip_decided.emit(true), CONNECT_ONE_SHOT)
	dialog.canceled.connect(func(): equip_decided.emit(false), CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(540, 300))
	var accepted: bool = await equip_decided
	layer.queue_free()
	return accepted
