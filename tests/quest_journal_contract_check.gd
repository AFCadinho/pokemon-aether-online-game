extends SceneTree

const QUEST_JOURNAL_VIEW := preload("res://scripts/ui/quest_journal_view.gd")
const QUEST_LOCALIZATION_KEYS: Array[String] = [
	"story.kanto.find_a_way_to_saffron.title",
	"story.kanto.find_a_way_to_saffron.summary",
	"story.kanto.find_a_way_to_saffron.find_saffron_route",
	"story.kanto.find_a_way_to_saffron.find_secret_route",

	"story.kanto.investigate_pokemon_tower.title",
	"story.kanto.investigate_pokemon_tower.summary",
	"story.kanto.investigate_pokemon_tower.speak_to_fuji_helper",
	"story.kanto.investigate_pokemon_tower.reach_pokemon_tower",
	"story.kanto.investigate_pokemon_tower.battle_gary",

	"ui.quest.open_log",
	"ui.quest.log_title",
	"ui.quest.log_subtitle",
	"ui.quest.main_story",
	"ui.quest.side_quest",
	"ui.quest.previous_side",
	"ui.quest.next_side",
	"ui.quest.list_heading",
	"ui.quest.objectives",
	"ui.quest.rewards",
	"ui.quest.empty",
	"ui.quest.empty_filter",
	"ui.quest.empty_title",
	"ui.quest.empty_detail",
	"ui.quest.filter.all",
	"ui.quest.filter.main",
	"ui.quest.filter.side",
	"ui.quest.filter.sevii",
	"ui.quest.filter.completed",
	"ui.quest.section.active",
	"ui.quest.section.available",
	"ui.quest.section.history",
	"ui.quest.offer_prompt",
	"ui.quest.offer_decline_hint",
	"ui.quest.offer_accepting",
	"ui.quest.offer_error",
	"ui.quest.status.available",
	"ui.quest.status.active",
	"ui.quest.status.completed",
	"ui.quest.status.failed",
	"story.kanto.choose_starter.title",
	"story.kanto.choose_starter.summary",
	"story.kanto.choose_starter.talk_to_father",
	"story.kanto.choose_starter.choose_starter",
	"story.kanto.train_starter.title",
	"story.kanto.train_starter.summary",
	"story.kanto.train_starter.reach_level_10",
	"story.kanto.gary_starter_battle.title",
	"story.kanto.gary_starter_battle.summary",
	"story.kanto.gary_starter_battle.battle_gary",
	"story.kanto.oaks_parcel.title",
	"story.kanto.oaks_parcel.summary",
	"story.kanto.oaks_parcel.talk_to_oak",
	"story.kanto.oaks_parcel.collect_parcel",
	"story.kanto.oaks_parcel.return_to_oak",
	"story.kanto.get_town_map.title",
	"story.kanto.get_town_map.summary",
	"story.kanto.get_town_map.visit_father",
	"story.kanto.get_town_map.receive_town_map",
	"story.kanto.learn_to_fish.title",
	"story.kanto.learn_to_fish.summary",
	"story.kanto.learn_to_fish.receive_old_rod",
	"story.kanto.learn_to_fish.catch_fishing_pokemon",
	"story.kanto.learn_to_fish.return_to_fishing_guru",
	"story.kanto.learn_to_pickpocket.title",
	"story.kanto.learn_to_pickpocket.summary",
	"story.kanto.learn_to_pickpocket.elderly",
	"story.kanto.learn_to_pickpocket.child",
	"story.kanto.learn_to_pickpocket.return_to_rook",
	"story.kanto.catch_mankey.title",
	"story.kanto.catch_mankey.summary",
	"story.kanto.catch_mankey.catch",
	"story.kanto.catch_mankey.return",
	"story.kanto.reach_viridian_city.title",
	"story.kanto.reach_viridian_city.summary",
	"story.kanto.reach_viridian_city.travel",
	"story.kanto.reach_viridian_city.return",
	"story.kanto.trainer_school.title",
	"story.kanto.trainer_school.summary",
	"story.kanto.trainer_school.meet_dadinho",
	"story.kanto.return_to_oak_after_saffron_closed.title",
	"story.kanto.return_to_oak_after_saffron_closed.summary",
	"story.kanto.return_to_oak_after_saffron_closed.visit_saffron_gate",
	"story.kanto.return_to_oak_after_saffron_closed.ask_oak_for_advice",
	"story.kanto.travel_to_lavender_town.title",
	"story.kanto.travel_to_lavender_town.summary",
	"story.kanto.travel_to_lavender_town.cross_rock_tunnel",
	"story.kanto.travel_to_lavender_town.reach_rock_tunnel",
	"story.kanto.travel_to_lavender_town.reach_lavender_town",
	"story.kanto.travel_to_lavender_town.hear_lavender_warning",
	"story.kanto.challenge_pewter_gym.title",
	"story.kanto.challenge_pewter_gym.summary",
	"story.kanto.challenge_pewter_gym.challenge_brock",
	"story.kanto.travel_through_mt_moon.title",
	"story.kanto.travel_through_mt_moon.summary",
	"story.kanto.travel_through_mt_moon.hear_warning",
	"story.kanto.travel_through_mt_moon.stop_rocket_scouts",
	"story.kanto.travel_through_mt_moon.defeat_miguel",
	"story.kanto.travel_through_mt_moon.choose_fossil",
	"story.kanto.travel_through_mt_moon.cross_mt_moon",
	"story.kanto.reach_cerulean_city.title",
	"story.kanto.reach_cerulean_city.summary",
	"story.kanto.reach_cerulean_city.visit_cerulean_gym",
	"story.kanto.explore_cerulean_city.title",
	"story.kanto.explore_cerulean_city.summary",
	"story.kanto.explore_cerulean_city.visit_nugget_bridge",
	"story.kanto.help_bill.title",
	"story.kanto.help_bill.summary",
	"story.kanto.help_bill.meet_bill",
	"story.kanto.help_bill.activate_cell_separator",
	"story.kanto.help_bill.receive_reward",
	"story.kanto.challenge_cerulean_gym.title",
	"story.kanto.challenge_cerulean_gym.summary",
	"story.kanto.challenge_cerulean_gym.challenge_misty",
]

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	get_root().size = Vector2i(1280, 720)
	var story_service := get_root().get_node("StoryService")
	var journal_service := get_root().get_node("QuestJournalService")
	var localization_manager := get_root().get_node("LocalizationManager")
	for locale: String in localization_manager.get_supported_locales():
		var catalog: Dictionary = localization_manager.get_catalog(locale)
		for key: String in QUEST_LOCALIZATION_KEYS:
			_expect(catalog.has(key), "%s quest catalog contains %s" % [locale, key])
	var english_catalog: Dictionary = localization_manager.get_catalog("en")
	_expect(
		str(english_catalog.get("story.kanto.trainer_school.meet_dadinho", ""))
		== "Go to the Trainer School in Viridian City and see if you can learn something new.",
		"Trainer School objective invites exploration without revealing Dadinho"
	)
	_expect(
		str(english_catalog.get("story.kanto.travel_through_mt_moon.title", ""))
		== "Travel through Mt. Moon",
		"post-Brock main quest is framed around Mt. Moon"
	)
	_expect(
		str(english_catalog.get("story.kanto.travel_through_mt_moon.cross_mt_moon", ""))
		== "Survive the Team Rocket ambush.",
		"Mt. Moon chapter ends with the Team Rocket ambush"
	)
	_expect(
		str(english_catalog.get("story.kanto.reach_cerulean_city.visit_cerulean_gym", ""))
		== "Leave Mt. Moon and go to the Cerulean City Gym.",
		"the next main quest directs the player from Mt. Moon to Cerulean Gym"
	)
	_expect(
		str(english_catalog.get("story.kanto.explore_cerulean_city.visit_nugget_bridge", ""))
		== "Head north through Route 24, cross Nugget Bridge, and look for Misty near Bill's house on Route 25.",
		"the closed Gym directs the player through Route 24 to Bill's house on Route 25"
	)
	story_service.apply_story({
		"revision": 1,
		"quests": [{
			"questId": "choose_starter",
			"storylineId": "kanto_main",
			"definitionVersion": 1,
			"questType": "main",
			"titleKey": "story.kanto.choose_starter.title",
			"summaryKey": "story.kanto.choose_starter.summary",
			"status": "active",
			"rewardPreviews": [{
				"type": "item",
				"itemId": "exp-share",
				"quantity": 1,
			}, {
				"type": "currency",
				"currency": "aetherite",
				"amount": 250,
			}, {
				"type": "skill_experience",
				"skillId": "fishing",
				"experience": 130,
			}],
			"steps": [
				{
					"stepId": "talk_to_father",
					"objectiveKey": "story.kanto.choose_starter.talk_to_father",
					"status": "active",
					"currentValue": 0,
					"targetValue": 1,
				},
				{
					"stepId": "choose_starter",
					"objectiveKey": "story.kanto.choose_starter.choose_starter",
					"status": "inactive",
					"currentValue": 0,
					"targetValue": 1,
				},
			],
		}, {
			"questId": "help_neighbor",
			"storylineId": "pallet_side",
			"definitionVersion": 1,
			"questType": "side",
			"titleKey": "",
			"summaryKey": "",
			"status": "active",
			"steps": [{
				"stepId": "find_parcel",
				"objectiveKey": "",
				"status": "active",
				"currentValue": 0,
				"targetValue": 1,
			}],
		}, {
			"questId": "find_friend",
			"storylineId": "pallet_side_two",
			"definitionVersion": 1,
			"questType": "side",
			"titleKey": "",
			"summaryKey": "",
			"status": "active",
			"steps": [{
				"stepId": "ask_around",
				"objectiveKey": "",
				"status": "active",
				"currentValue": 0,
				"targetValue": 1,
			}],
		}, {
			"questId": "lost_keepsake",
			"storylineId": "pallet_side_offer",
			"definitionVersion": 1,
			"questType": "side",
			"titleKey": "",
			"summaryKey": "",
			"status": "available",
			"steps": [{
				"stepId": "find_keepsake",
				"objectiveKey": "",
				"status": "inactive",
				"currentValue": 0,
				"targetValue": 1,
			}],
		}],
	})

	var active_quest: Dictionary = journal_service.get_active_main_quest()
	var active_objective: Dictionary = journal_service.get_active_objective(active_quest)
	_expect(active_quest.get("questId", "") == "choose_starter", "journal selects the active MSQ")
	_expect(
		journal_service.get_active_side_quests().size() == 2,
		"journal exposes active side quests without replacing the active MSQ"
	)
	_expect(
		journal_service.get_entries().size() == 3,
		"available side-quest offers stay hidden until the player accepts them"
	)
	_expect(
		active_objective.get("stepId", "") == "talk_to_father",
		"journal selects the active objective"
	)
	_expect(
		journal_service.get_visible_steps(active_quest).size() == 1,
		"journal hides inactive future objectives"
	)

	var host := Control.new()
	get_root().add_child(host)
	host.position = Vector2.ZERO
	host.size = Vector2(1280, 720)
	var view = QUEST_JOURNAL_VIEW.new()
	host.add_child(view)
	view.set_tracker_top_offset(152.0)
	view.set_tracker_top_offset(152.0)
	await process_frame
	_expect(
		view.tracker_panel.size.y == 90.0,
		"pre-layout rights updates cannot stretch the HUD tracker"
	)
	view.set_tracker_top_offset(76.0)
	_expect(view.tracker_panel.visible, "HUD objective tracker is visible for an active objective")
	var tracker_rect: Rect2 = view.tracker_panel.get_global_rect()
	_expect(
		tracker_rect.position.x > 640.0
		and tracker_rect.end.x <= 1280.0
		and tracker_rect.position.y >= 57.0
		and tracker_rect.end.y <= 166.0,
		"HUD objective tracker aligns below the right action bar"
	)
	_expect(
		view.tracker_objective_label.text == "› Go downstairs and speak with your father.",
		"HUD tracker resolves the objective localization key"
	)
	_expect(
		view.tracker_panel.find_child("QuestRewardEntry", true, false) == null,
		"compact HUD tracker stays focused on the current objective"
	)
	_expect(
		view.side_tracker_panel.visible
		and view.side_tracker_panel.size.y == 78.0
		and view.side_tracker_panel.get_global_rect().position.y == 174.0
		and view.side_tracker_title_label.text == "Help Neighbor"
		and view.side_tracker_objective_label.text == "› Find Parcel",
		"HUD renders active side-quest data below the main story"
	)
	_expect(
		view.side_tracker_previous_button.visible
		and view.side_tracker_next_button.visible
		and view.side_tracker_position_label.text == "1/2",
		"multiple active side quests expose compact tracker navigation"
	)
	view.side_tracker_next_button.pressed.emit()
	_expect(
		view.side_tracker_title_label.text == "Find Friend"
		and view.side_tracker_objective_label.text == "› Ask Around"
		and view.side_tracker_position_label.text == "2/2",
		"next side-quest navigation updates the visible tracker card"
	)
	view.refresh()
	_expect(
		view.side_tracker_title_label.text == "Find Friend",
		"the selected side quest remains stable across tracker refreshes"
	)
	view.side_tracker_previous_button.pressed.emit()
	_expect(
		view.side_tracker_title_label.text == "Help Neighbor"
		and view.side_tracker_position_label.text == "1/2",
		"previous side-quest navigation wraps back through active quests"
	)
	_expect(
		view.get_visible_tracker_count() == 2
		and view.get_visible_tracker_bottom() == view.side_tracker_panel.offset_bottom,
		"HUD reports both active quest trackers and their shared lower edge"
	)
	view.tracker_collapse_button.pressed.emit()
	_expect(
		not view.tracker_panel.visible
		and not view.side_tracker_panel.visible
		and view.tracker_collapse_button.visible
		and view.get_visible_tracker_count() == 0,
		"quest tracker group collapses without losing its reopen control"
	)
	view.tracker_collapse_button.pressed.emit()
	_expect(
		view.tracker_panel.visible
		and view.side_tracker_panel.visible
		and view.get_visible_tracker_count() == 2,
		"quest tracker group expands with its data-driven contents intact"
	)
	view.set_tracker_available(false)
	_expect(
		not view.tracker_panel.visible
		and not view.side_tracker_panel.visible
		and not view.tracker_collapse_button.visible
		and view.get_visible_tracker_count() == 0,
		"arena UI can temporarily remove every quest tracker surface"
	)
	view.set_tracker_available(true)
	_expect(
		view.tracker_panel.visible
		and view.side_tracker_panel.visible
		and view.tracker_collapse_button.visible
		and view.get_visible_tracker_count() == 2,
		"leaving the arena restores the previous quest tracker state"
	)
	var tracker_click := InputEventMouseButton.new()
	tracker_click.button_index = MOUSE_BUTTON_LEFT
	tracker_click.pressed = true
	view.set_filter("main")
	view.side_tracker_panel.gui_input.emit(tracker_click)
	await process_frame
	_expect(
		view.is_journal_open()
		and view.selected_quest_id == "help_neighbor"
		and view.selected_filter == "all"
		and view.detail_title_label.text == "Help Neighbor",
		"clicking the side tracker opens that side quest even from an incompatible filter"
	)
	view.close_journal()
	view.tracker_panel.gui_input.emit(tracker_click)
	await process_frame
	_expect(
		view.is_journal_open()
		and view.selected_quest_id == "choose_starter"
		and view.detail_title_label.text == "A Journey Begins",
		"clicking the main tracker opens the active main quest in the journal"
	)
	view.close_journal()
	view.set_tracker_top_offset(152.0)
	_expect(
		view.tracker_panel.get_global_rect().position.y == 152.0
		and view.tracker_panel.size.y == 90.0,
		"HUD tracker moves below a rights-based action bar without stretching"
	)
	view.set_tracker_top_offset(152.0)
	_expect(view.tracker_panel.size.y == 90.0, "repeated rights layout updates keep the tracker compact")
	view.set_tracker_top_offset(76.0)
	view.open_journal()
	await process_frame
	_expect(view.is_journal_open(), "quest button target opens the full journal")
	_expect(
		view.get_journal_panel().get_global_rect().end.x <= 1280.0
		and view.get_journal_panel().get_global_rect().end.y <= 720.0,
		"quest journal fits the minimum game viewport"
	)
	for locale: String in localization_manager.get_supported_locales():
		localization_manager.set_locale(locale)
		await process_frame
		var journal_rect: Rect2 = view.get_journal_panel().get_global_rect()
		_expect(
			journal_rect.position.x >= 0.0
			and journal_rect.position.y >= 0.0
			and journal_rect.end.x <= 1280.0
			and journal_rect.end.y <= 720.0,
			"quest journal stays in bounds for %s" % locale
		)
	localization_manager.set_locale("en")
	await process_frame
	_expect(view.detail_steps.get_child_count() == 1, "journal renders only revealed objectives")
	_expect(
		view.detail_rewards_heading.visible
		and view.detail_rewards_heading.text == "REWARDS"
		and view.detail_reward_entries.get_child_count() == 3,
		"full quest detail lists every promised reward"
	)
	var item_reward: PanelContainer = _find_reward_entry(view.detail_reward_entries, "item", "exp-share")
	var aetherite_reward: PanelContainer = _find_reward_entry(
		view.detail_reward_entries,
		"currency",
		"aetherite"
	)
	var skill_reward: PanelContainer = _find_reward_entry(
		view.detail_reward_entries,
		"skill_experience",
		"fishing"
	)
	_expect(
		_reward_row_text(item_reward, "QuestRewardTitle") == "Exp. Share"
		and _reward_row_text(item_reward, "QuestRewardAmount") == "×1",
		"quest detail localizes item rewards and shows their quantity"
	)
	_expect(
		_reward_row_text(aetherite_reward, "QuestRewardTitle") == "Aetherite"
		and _reward_row_text(aetherite_reward, "QuestRewardAmount") == "×250",
		"quest detail makes Aetherite rewards explicit"
	)
	_expect(
		_reward_row_text(skill_reward, "QuestRewardTitle") == "Fishing"
		and _reward_row_text(skill_reward, "QuestRewardAmount") == "+130 XP",
		"quest detail supports localized skill-experience rewards"
	)
	_expect(view.filter_buttons["all"].text == "All  3", "all filter includes accepted quests only")
	_expect(view.filter_buttons["main"].text == "Main  1", "main filter reports its quest count")
	_expect(view.filter_buttons["side"].text == "Side  2", "side filter includes accepted side quests")
	_expect(
		view.filter_buttons["completed"].text == "Completed  0",
		"completed filter reports its quest count"
	)
	view.set_filter("side")
	await process_frame
	_expect(
		view.detail_type_label.text.begins_with("SIDE QUEST"),
		"side filter selects and identifies a side quest"
	)
	_expect(view.detail_title_label.text == "Help Neighbor", "side quests have safe title fallbacks")
	view.call("_on_quest_selected", "help_neighbor")
	_expect(
		view.tracker_title_label.text == "A Journey Begins"
		and view.tracker_objective_label.text == "› Go downstairs and speak with your father.",
		"side quest selection does not replace the MSQ HUD tracker"
	)
	view.set_filter("completed")
	await process_frame
	_expect(view.empty_list_label.visible, "empty filters render the dedicated empty state")
	_expect(
		view.detail_type_label.text == "QUEST JOURNAL",
		"an empty filter uses a neutral journal detail state"
	)
	view.set_filter("all")
	await process_frame
	localization_manager.set_locale("nl")
	await process_frame
	_expect(
		view.tracker_objective_label.text == "› Ga naar beneden en praat met je vader.",
		"HUD tracker refreshes when the player changes language"
	)
	_expect(view.side_tracker_title_label.text == "Help Neighbor", "side quests keep safe localized fallbacks")
	localization_manager.set_locale("en")
	await process_frame

	story_service.apply_story({
		"revision": 2,
		"quests": [{
			"questId": "choose_starter",
			"storylineId": "kanto_main",
			"definitionVersion": 1,
			"questType": "main",
			"titleKey": "story.kanto.choose_starter.title",
			"summaryKey": "story.kanto.choose_starter.summary",
			"status": "active",
			"steps": [
				{
					"stepId": "talk_to_father",
					"objectiveKey": "story.kanto.choose_starter.talk_to_father",
					"status": "completed",
					"currentValue": 1,
					"targetValue": 1,
				},
				{
					"stepId": "choose_starter",
					"objectiveKey": "story.kanto.choose_starter.choose_starter",
					"status": "active",
					"currentValue": 0,
					"targetValue": 1,
				},
			],
		}],
	})
	await process_frame
	_expect(
		view.tracker_objective_label.text == "› Visit Professor Oak at his lab.",
		"HUD tracker updates automatically when story progress changes"
	)
	_expect(
		view.tracker_panel.visible
		and not view.side_tracker_panel.visible
		and not view.side_tracker_previous_button.visible
		and not view.side_tracker_next_button.visible
		and view.get_visible_tracker_count() == 1,
		"side tracker disappears when no active side quest remains"
	)
	_expect(view.detail_steps.get_child_count() == 2, "journal retains completed objective history")
	_expect(
		not view.detail_rewards_heading.visible
		and not view.detail_reward_entries.visible
		and not view.detail_rewards_divider.visible,
		"quests without reward previews do not leave an empty reward section"
	)

	story_service.apply_story({
		"revision": 3,
		"quests": [{
			"questId": "help_neighbor",
			"storylineId": "pallet_side",
			"definitionVersion": 1,
			"questType": "side",
			"titleKey": "",
			"summaryKey": "",
			"status": "active",
			"steps": [{
				"stepId": "find_parcel",
				"objectiveKey": "",
				"status": "active",
				"currentValue": 0,
				"targetValue": 1,
			}],
		}],
	})
	await process_frame
	_expect(
		not view.tracker_panel.visible
		and view.side_tracker_panel.visible
		and not view.side_tracker_previous_button.visible
		and not view.side_tracker_next_button.visible
		and view.side_tracker_panel.get_global_rect().position.y == 76.0
		and view.get_visible_tracker_count() == 1,
		"side quests occupy the first tracker position when no main quest is active"
	)

	view.close_journal()
	story_service.reset_story()
	await process_frame
	_expect(
		not view.tracker_panel.visible
		and not view.side_tracker_panel.visible
		and not view.tracker_collapse_button.visible
		and view.get_visible_tracker_count() == 0,
		"quest tracker group disappears when no active objectives remain"
	)
	host.queue_free()
	_verify_integration_contract()
	quit(1 if failed else 0)


func _verify_integration_contract() -> void:
	var overlay := preload("res://tests/fixtures/overlay_source.gd").read()
	_expect(
		overlay.contains("quest_journal_view.open_journal()")
		and overlay.contains("func _refresh_quest_tracker_layout()")
		and overlay.contains('for panel_id in ["actions", "dex_actions"]')
		and overlay.contains("quest_journal_view.set_tracker_top_offset")
		and overlay.contains("tracker_layout_changed.connect(_refresh_quest_tracker_layout)")
		and overlay.contains("quest_journal_view.get_visible_tracker_bottom()")
		and overlay.contains("const HOTBAR_TRACKER_GAP := 16.0")
		and not overlay.contains("Quest Log is not implemented yet."),
		"HUD quest integration opens the journal and keeps the compact hotbar below quest cards"
	)


func _find_reward_entry(
	entries: VBoxContainer,
	reward_type: String,
	reward_id: String
) -> PanelContainer:
	for child: Node in entries.get_children():
		if (
			str(child.get_meta("reward_type", "")) == reward_type
			and str(child.get_meta("reward_id", "")) == reward_id
		):
			return child as PanelContainer
	return null


func _reward_row_text(entry: PanelContainer, node_name: String) -> String:
	if entry == null:
		return ""
	var label := entry.find_child(node_name, true, false) as Label
	return label.text if label != null else ""


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS %s" % label)
		return
	failed = true
	push_error("FAIL %s" % label)
