@tool
extends DialogueNPC

const CONFIRMATION := preload("res://scenes/interface/aether_confirmation_dialog.tscn")
signal password_decided(code: String)


func _run_story_or_legacy_interaction(body: Node2D, trigger: String) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var dialog := CONFIRMATION.instantiate() as AetherConfirmationDialog
	layer.add_child(dialog)
	var choices := OptionButton.new()
	choices.custom_minimum_size = Vector2(0, 42)
	for password in ["37", "73", "17", "71"]:
		choices.add_item(password)
	dialog.add_custom_control(choices)
	dialog.style_option_button(choices)
	dialog.configure(display_name, LocalizationManager.text("ui.sevii.password"),
		LocalizationManager.text("common.continue"), LocalizationManager.text("common.cancel"))
	dialog.confirmed.connect(func(): password_decided.emit(choices.get_item_text(choices.selected)), CONNECT_ONE_SHOT)
	dialog.canceled.connect(func(): password_decided.emit(""), CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(540, 300))
	var answer: String = await password_decided
	layer.queue_free()
	if answer == "73":
		return await super._run_story_or_legacy_interaction(body, trigger)
	if not answer.is_empty():
		await show_dialogue([LocalizationManager.text("ui.sevii.wrong_code")])
	return {"success": true, "handled": true}
