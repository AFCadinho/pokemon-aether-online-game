extends WorldInteractable

const MACHINE := preload("res://scenes/interface/game_corner_prototype.tscn")
const CABINET_DIRECTIONS := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]

@export_enum("Right", "Left", "Up", "Down") var cabinet_facing: int = 0


func _can_start_manual_interaction() -> bool:
	return super._can_start_manual_interaction() and _is_on_seat(nearby_player)


func _is_on_seat(player: Node2D) -> bool:
	if player == null or (player.has_method("is_tile_moving") and player.call("is_tile_moving")):
		return false
	var feet: Vector2 = player.call("get_feet_position") if player.has_method("get_feet_position") else player.global_position
	return _to_tile(feet) == _to_tile(global_position)


func interact_with_player(player: Node2D) -> void:
	if not _is_on_seat(player):
		return
	if player.has_method("face_world_position"):
		player.call("face_world_position", global_position + CABINET_DIRECTIONS[cabinet_facing] * TILE_SIZE)
	var world := GameState.get_world()
	if world == null:
		return
	var saved: Dictionary = await world.call("save_current_player_state_now")
	if not bool(saved.get("success", false)):
		await GameErrorDialogService.show_response(saved)
		return

	var layer := CanvasLayer.new()
	layer.layer = 130
	var machine := MACHINE.instantiate()
	machine.wallet_service = PlayerWalletService
	layer.add_child(machine)
	add_child(layer)
	await machine.finished
	layer.queue_free()
