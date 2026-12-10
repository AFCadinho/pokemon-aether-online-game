extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var house := (load("res://scenes/overworld/kanto/towns/fuchsia_city/tall_house.tscn") as PackedScene).instantiate()
	for exit_node in house.get_node("Exits").get_children():
		exit_node.monitoring = false
	root.add_child(house)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
	house.get_node("Entities/Players").add_child(player)
	player.refresh_map_layers()
	await process_frame
	var warden: Node2D = house.get_node("Entities/NPCs/Warden")
	_check(warden.npc_id == "kanto_fuchsia_city_warden", "Warden metadata binding")
	_check(warden.get_script() == load("res://scripts/world/npcs/fuchsia_warden.gd"), "Turn-in script parses and instantiates")
	_check(house.get_node("FloorVisibilityMask").floor_regions[&"ground_floor"].has_point(warden.position), "Warden is downstairs")
	root.get_node("GameState").set("current_map", null)
	house.free()
	await _check_safari_pickup()
	print("FUCHSIA_GOLD_TEETH " + ("FAIL" if failed else "PASS"))
	quit(1 if failed else 0)

func _check_safari_pickup() -> void:
	var safari := (load("res://scenes/overworld/kanto/safari_zone/safari_4.tscn") as PackedScene).instantiate()
	for exit_node in safari.get_node("Exits").get_children():
		exit_node.monitoring = false
	var game_state := root.get_node("GameState")
	game_state.set("current_map", safari)
	root.add_child(safari)
	var pickup := safari.get_node_or_null("Entities/Interactables/Items/GoldTeeth")
	_check(pickup != null, "Safari 4 contains the Gold Teeth pickup")
	if pickup == null:
		game_state.set("current_map", null)
		safari.free()
		return
	_check(pickup.pickup_id == "kanto_safari_4_gold_teeth" and pickup.item_id == "gold-teeth", "Safari pickup matches the reward catalog")
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
	safari.get_node("Entities/Players").add_child(player)
	player.global_position = pickup.global_position + Vector2.DOWN * 32.0
	player.last_direction = Vector2.UP
	await process_frame
	_check(pickup._is_player_facing_interactable(player), "the pickup can be inspected from the adjacent approach")
	pickup.set_claimed(true)
	_check(not pickup.visible and not pickup.blocks_world_position(pickup.global_position), "the collected pickup disappears and clears its footprint")
	game_state.set("current_map", null)
	safari.free()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
