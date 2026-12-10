extends WorldInteractable

const MACHINE := preload("res://scenes/interface/game_corner_prototype.tscn")


func interact_with_player(_player: Node2D) -> void:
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
