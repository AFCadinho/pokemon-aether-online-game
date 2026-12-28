extends "res://scripts/world/map_exit.gd"

## All routes share a pier. Only its first route opens the selector when the
## player finishes a step. Each choice remains a regular authorized MapExit.
const CONFIRMATION := preload("res://scenes/interface/aether_confirmation_dialog.tscn")

@export var destination_label := ""
@export var boarding_point := false

var _menu: CanvasLayer
var _lock_owner := StringName("sevii_ferry_%s" % get_instance_id())


func can_trigger_automatically() -> bool:
	return boarding_point


func is_route_available() -> bool:
	var destination := transition_id.get_slice("__ferry_to_", 1)
	match destination:
		"cinnabar_island", "one_island":
			# Always provide a way back for a player already on an island.
			return true
		"two_island", "three_isle_port":
			return StoryService.is_requirement_met("sevii_local_network", "", "started")
		"navel_rock", "birth_island":
			return StoryService.is_requirement_met("sevii_network_machine")
		_:
			return StoryService.is_requirement_met("sevii_network_machine", "", "started")


func _on_body_entered(body: Node2D) -> void:
	if not boarding_point or body.name != player_node_name or is_instance_valid(_menu):
		return
	if GameState.is_overworld_input_locked() or _is_route_gate_interaction_active(body):
		return
	var world := GameState.get_world()
	if world == null or _is_battle_active(world) or world.is_map_transition_in_progress():
		return

	var routes: Array[Node] = []
	var choice := OptionButton.new()
	choice.name = "Destinations"
	choice.custom_minimum_size = Vector2(0, 42)
	for sibling in get_parent().get_children():
		if sibling.get_script() == get_script() and sibling.is_route_available():
			routes.append(sibling)
			choice.add_item(sibling.destination_label)

	GameState.acquire_overworld_input_lock(_lock_owner)
	_menu = CanvasLayer.new()
	_menu.name = "FerryMenu"
	_menu.layer = 120
	add_child(_menu)
	var dialog := CONFIRMATION.instantiate() as AetherConfirmationDialog
	_menu.add_child(dialog)
	dialog.add_custom_control(choice)
	dialog.style_option_button(choice)
	dialog.configure(
		"Seagallop Ferry",
		LocalizationManager.text("ui.sevii.ferry.destination"),
		LocalizationManager.text("common.continue"),
		LocalizationManager.text("common.cancel")
	)
	dialog.confirmed.connect(func():
		var selection := choice.selected
		_close_menu()
		if is_instance_valid(body) and contains_world_position(body.global_position) and selection >= 0 and selection < routes.size():
			routes[selection].sail(body)
	, CONNECT_ONE_SHOT)
	dialog.canceled.connect(_close_menu, CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(500, 290))


func sail(player: Node2D) -> void:
	super._on_body_entered(player)


func _close_menu() -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
		_menu = null
		GameState.release_overworld_input_lock(_lock_owner)


func _exit_tree() -> void:
	_close_menu()
