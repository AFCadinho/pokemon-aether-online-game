extends WorldInteractable


func _ready() -> void:
	display_name = LocalizationManager.text("world.celadon.exhibition.screen")
	super._ready()


func interact_with_player(_player: Node2D) -> void:
	var overlay := get_tree().get_first_node_in_group("ui_overlay")
	if overlay != null and overlay.has_method("start_celadon_exhibition_spectate"):
		if await overlay.call("start_celadon_exhibition_spectate"):
			return
	await show_dialogue([LocalizationManager.text("world.celadon.exhibition.unavailable")], display_name)
