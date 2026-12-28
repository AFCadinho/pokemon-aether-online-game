extends WorldInteractable


func _ready() -> void:
	super._ready()
	StoryService.story_changed.connect(_refresh)
	_refresh(StoryService.get_revision())


func _refresh(_revision: int) -> void:
	if interactable_id == "sevii_ruby":
		visible = StoryService.is_requirement_met("sevii_network_machine", "collect_ruby", "active")
		blocks_movement = visible
		set_process(visible)
	else:
		queue_redraw()


func interact_with_player(_player: Node2D) -> void:
	var status := "offline"
	if StoryService.is_requirement_met("sevii_network_machine"):
		status = "online"
	elif StoryService.is_requirement_met("sevii_local_network"):
		status = "local"
	await show_dialogue([LocalizationManager.text("ui.sevii.machine." + status)])


func _draw() -> void:
	if interactable_id != "sevii_machine":
		return
	# Two status lights on the lower rim of the existing screen.
	for index in 2:
		var chapter := "sevii_local_network" if index == 0 else "sevii_network_machine"
		var light := Color("#63ffdc") if StoryService.is_requirement_met(chapter) else Color("#ffad55")
		draw_rect(Rect2(-9 + index * 11, -9, 7, 4), light)
