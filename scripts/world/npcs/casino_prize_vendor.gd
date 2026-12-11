@tool
extends DialogueNPC

@export var market_id := ""


func interact_with_player(_player: Node2D) -> void:
	var world: Node = GameState.get_world()
	if world != null and world.has_method("save_current_player_state_now"):
		var saved: Dictionary = await world.call("save_current_player_state_now")
		if not bool(saved.get("success", false)):
			await GameErrorDialogService.show_response(saved)
			return

	var result: Dictionary = await MarketService.load_market(market_id)
	if not bool(result.get("success", false)):
		await GameErrorDialogService.show_response(result, "backend.error.market_load")
		return

	var current_scene := get_tree().current_scene
	var overlay := current_scene.get_node_or_null("UIOverlay") if current_scene != null else null
	if overlay != null and overlay.has_method("open_market"):
		PlayerWalletService.apply_wallet_result(result)
		overlay.open_market(result.market)
