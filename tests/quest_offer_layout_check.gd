extends SceneTree

const DIALOGUE_BOX_SCENE_PATH := "res://scripts/ui/dialogue_box.tscn"

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# WindowFit restores the root design resolution on resize. Exercise the
	# actual logical sizes in a dedicated viewport independent of desktop scale.
	var scene := SubViewport.new()
	root.add_child(scene)
	current_scene = scene
	var layer := (load(DIALOGUE_BOX_SCENE_PATH) as PackedScene).instantiate()
	scene.add_child(layer)
	var dialogue := layer.get_node("Box")
	var quest := {
		"questId": "learn_to_pickpocket",
		"titleKey": "story.kanto.learn_to_pickpocket.title",
		"summaryKey": "story.kanto.learn_to_pickpocket.summary",
		"steps": [{"stepId": "pickpocket", "objectiveKey": "story.kanto.learn_to_pickpocket.child"}],
		"rewardPreviews": [
			{"type": "skill_experience", "skillId": "thieving", "experience": 500},
			{"type": "item", "itemId": "tm-thief", "quantity": 1},
			{"type": "item", "itemId": "black-glasses", "quantity": 1},
			{"type": "currency", "currency": "aetherite", "amount": 75},
		],
	}
	var first_large_panel_height := 0.0
	for viewport_size: Vector2i in [Vector2i(1920, 1080), Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(720, 340)]:
		scene.size = viewport_size
		await process_frame
		dialogue.call("start_quest_offer", quest, "Master Thief Rook")
		if viewport_size.y == 1080:
			_check((dialogue.get_node("PanelContainer") as Control).size.y < 650.0, "quest first frame does not fill the screen")
		await process_frame
		await process_frame
		var panel := dialogue.get_node("PanelContainer") as Control
		var scroll := dialogue.get_node("PanelContainer/MarginContainer/HBoxContainer/Panel/MarginContainer/VBoxContainer/QuestOfferScroll") as ScrollContainer
		var actions := dialogue.get_node("PanelContainer/MarginContainer/HBoxContainer/Panel/MarginContainer/VBoxContainer/QuestOfferActions") as HBoxContainer
		var rewards := dialogue.get_node("PanelContainer/MarginContainer/HBoxContainer/Panel/MarginContainer/VBoxContainer/QuestOfferScroll/QuestOfferContent/RewardCard/RewardMargin/RewardEntries") as HFlowContainer
		_check(panel.global_position.x >= 0.0 and panel.global_position.y >= 0.0, "quest panel starts inside %s viewport" % viewport_size)
		_check(panel.global_position.x + panel.size.x <= viewport_size.x + 1.0 and panel.global_position.y + panel.size.y <= viewport_size.y + 1.0, "quest panel fits %s viewport" % viewport_size)
		if viewport_size.y >= 720:
			_check(panel.global_position.y + panel.size.y / 2.0 < viewport_size.y * 0.42, "quest offer sits in the upper part of the screen")
		if viewport_size.y == 1080:
			_check(panel.size.y < 650.0, "quest panel stays content-sized on first and later openings")
			if first_large_panel_height == 0.0:
				first_large_panel_height = panel.size.y
			else:
				_check(absf(panel.size.y - first_large_panel_height) <= 24.0, "first and later quest openings use the same height")
		_check(actions.global_position.y + actions.size.y <= panel.global_position.y + panel.size.y, "quest action buttons remain visible at %s" % viewport_size)
		_check(scroll.visible and scroll.size.y >= 60.0, "quest details remain scrollable at %s" % viewport_size)
		if viewport_size.y < 400:
			_check(scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "low quest viewport can scroll to every reward")
		_check(rewards.get_child_count() == 4 and rewards.get_child(0) is PanelContainer, "quest rewards use separate compact cards")
		dialogue.call("hide_dialogue")
		await process_frame
	for chapter: String in ["local_network", "network_machine"]:
		var key := "story.sevii." + chapter
		dialogue.call("start_quest_offer", {
			"questId": "sevii_" + chapter, "titleKey": key + ".title", "summaryKey": key + ".summary",
			"rewardPreviews": [{"type": "item", "itemId": "rare-candy", "quantity": 1}] if chapter == "network_machine" else [],
			"steps": [{"objectiveKey": key + (".meet_bill" if chapter == "local_network" else ".collect_ruby")}],
		}, "Bill" if chapter == "local_network" else "Celio")
		await process_frame
		await process_frame
		var panel := dialogue.get_node("PanelContainer") as Control
		_check(panel.get_global_rect().end.x <= scene.size.x + 1 and panel.get_global_rect().end.y <= scene.size.y + 1,
			"Sevii offer fits a compact viewport " + chapter)
		dialogue.call("hide_dialogue")
		await process_frame
	quit(1 if failed else 0)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS %s" % description)
	else:
		failed = true
		push_error("FAIL %s" % description)
