extends WorldInteractable


func _ready() -> void:
	display_name = LocalizationManager.text("world.celadon.exhibition.screen")
	super._ready()


func interact_with_player(_player: Node2D) -> void:
	var overlay := get_tree().get_first_node_in_group("ui_overlay")
	if overlay != null and overlay.has_method("open_celadon_exhibition_board"):
		var round_id := str(await overlay.call("open_celadon_exhibition_board"))
		if round_id.is_empty():
			return
		if await overlay.call("start_celadon_exhibition_spectate", round_id):
			return
	await show_dialogue([LocalizationManager.text("world.celadon.exhibition.unavailable")], display_name)
