@tool
extends DialogueNPC

const DailyTrainer := preload("res://scripts/world/npcs/daily_dojo_trainer.gd")
const CONFIRMATION := preload("res://scenes/interface/aether_confirmation_dialog.tscn")
signal registration_resolved(accepted: bool)


func interact_with_player(_player: Node2D) -> void:
	var first := get_node("../DailyBout1") as DailyTrainer
	var result := await TrainerProgressService.get_progress(first.trainer_id)
	if not await first.refresh_opponents(result):
		return
	if first.wins < 0:
		if not await _confirm_start():
			return
		result = await TrainerProgressService.start_daily_dojo()
		if not await first.refresh_opponents(result):
			return
	var wins := int(first.wins)
	var lines: Array[String] = []
	if wins == 5:
		lines.append(LocalizationManager.text("dojo.daily.complete"))
	elif wins == 4:
		lines.append(LocalizationManager.text("dojo.daily.guide_master"))
	else:
		lines.append(LocalizationManager.text("dojo.daily.next", {"number": wins + 1}))
	await show_dialogue(lines, display_name)


func _confirm_start() -> bool:
	var layer := CanvasLayer.new()
	layer.layer = 120
	get_tree().current_scene.add_child(layer)
	var dialog := CONFIRMATION.instantiate() as AetherConfirmationDialog
	layer.add_child(dialog)
	dialog.configure(display_name, LocalizationManager.text("dojo.daily.prompt"),
		LocalizationManager.text("dojo.daily.start"), LocalizationManager.text("common.cancel"))
	dialog.confirmed.connect(func(): registration_resolved.emit(true), CONNECT_ONE_SHOT)
	dialog.canceled.connect(func(): registration_resolved.emit(false), CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(540, 300))
	var accepted: bool = await registration_resolved
	layer.queue_free()
	return accepted
