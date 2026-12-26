extends SceneTree

var failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var localization_manager := root.get_node_or_null("LocalizationManager")
	if localization_manager != null:
		localization_manager.set_locale("en")
		await process_frame
	_check(root.get_node_or_null("BadgeProgressionService") != null, "badge progression service autoload is available")
	var player_save := root.get_node_or_null("PlayerSave")
	_check(player_save != null, "PlayerSave autoload is available")
	if player_save == null:
		quit(1)
		return
	player_save.call("apply_gym_badge_state", {
		"badges": [
			{"region": "kanto", "badgeId": "boulder", "earned": true},
			{"region": "kanto", "badgeId": "cascade", "earned": true},
			{"region": "kanto", "badgeId": "thunder", "earned": true},
			{"region": "kanto", "badgeId": "rainbow", "earned": false},
		],
	})
	_check(int(player_save.call("gym_badge_count")) == 3, "PlayerSave counts earned server badges")
	_check(bool(player_save.call("has_gym_badge", "kanto", "cascade")), "PlayerSave resolves earned badge ownership")
	_check(not bool(player_save.call("has_gym_badge", "kanto", "rainbow")), "PlayerSave keeps locked badges locked")

	var packed := load("res://scenes/interface/dev_badge_progress_popup.tscn") as PackedScene
	_check(packed != null, "developer badge popup loads at runtime")
	if packed == null:
		quit(1)
		return

	var popup := packed.instantiate() as DevBadgeProgressPopup
	root.add_child(popup)
	await process_frame
	popup.set_badge_state({
		"badges": [
			{"region": "kanto", "badgeId": "boulder", "earned": true},
			{"region": "kanto", "badgeId": "cascade", "earned": true},
			{"region": "kanto", "badgeId": "thunder", "earned": true},
		],
	})
	await process_frame

	var minimum_size := popup.get_combined_minimum_size()
	_check(
		minimum_size.x <= DevBadgeProgressPopup.POPUP_SIZE.x
		and minimum_size.y <= DevBadgeProgressPopup.POPUP_SIZE.y,
		"developer badge controls fit inside the popup (minimum %s)" % minimum_size
	)
	_check(popup.badge_buttons.size() == 8, "developer popup renders all eight Kanto badges")
	var boulder_button := popup.find_child("BoulderBadgeButton", true, false) as Button
	var earth_button := popup.find_child("EarthBadgeButton", true, false) as Button
	_check(boulder_button != null and boulder_button.tooltip_text.contains("Earned"), "earned badge is visibly marked")
	_check(earth_button != null and earth_button.tooltip_text.contains("Locked"), "unearned badge is visibly locked")
	_check(popup.find_child("GrantFirstThreeButton", true, false) != null, "first-three bulk developer action exists")
	_check(popup.find_child("GrantAllButton", true, false) != null, "grant-all developer action exists")
	_check(popup.find_child("ClearAllButton", true, false) != null, "clear-all developer action exists")
	_check(popup.find_child("LevelCapOverrideButton", true, false) != null, "Trainer Progress exposes the level-cap override")
	_check(popup.find_child("BadgesTabButton", true, false) != null, "trainer progress exposes a badges tab")
	_check(popup.find_child("KeyItemsTabButton", true, false) != null, "trainer progress exposes a key-items tab")
	_check(popup.find_child("StoryTabButton", true, false) != null, "trainer progress exposes a dedicated story tab")
	_check(popup.find_child("SideQuestsTabButton", true, false) != null, "trainer progress separates side quests into their own tab")
	var story_chapter_select := popup.find_child("StoryChapterSelect", true, false) as OptionButton
	var story_checkpoint_select := popup.find_child("StoryCheckpointSelect", true, false) as OptionButton
	var side_quest_select := popup.find_child("SideQuestSelect", true, false) as OptionButton
	_check(story_chapter_select != null, "trainer progress exposes a story chapter selector")
	_check(story_checkpoint_select != null, "trainer progress exposes a story checkpoint selector")
	if story_chapter_select != null and story_checkpoint_select != null:
		for index in story_chapter_select.item_count:
			if str(story_chapter_select.get_item_metadata(index)) == "saffron":
				story_chapter_select.select(index)
				popup.call("_on_story_chapter_selected", index)
				break
	var story_checkpoint_ids: Array[String] = []
	if story_checkpoint_select != null:
		for index in story_checkpoint_select.item_count:
			story_checkpoint_ids.append(str(story_checkpoint_select.get_item_metadata(index)))
	_check("saffron_gate_closed" in story_checkpoint_ids, "trainer progress exposes the Saffron lockdown story checkpoint")
	_check("oak_rock_tunnel_advice" in story_checkpoint_ids, "trainer progress exposes Oak's Rock Tunnel advice checkpoint")
	_check(side_quest_select != null and side_quest_select.item_count == 14, "trainer progress exposes all side-quest controls")
	var side_quest_ids: Array[String] = []
	if side_quest_select != null:
		for index in side_quest_select.item_count:
			side_quest_ids.append(str(side_quest_select.get_item_metadata(index)))
	_check("silph_lapras" in side_quest_ids, "Lapras is an optional side quest")
	_check(
		"pokemon_fan_club_chairman" in side_quest_ids,
		"trainer progress exposes the Pokemon Fan Club Chairman side quest"
	)
	_check("cerulean_cave_clearance" in side_quest_ids, "trainer progress exposes Cerulean Cave clearance")
	_check("ss_anne_titanic_pose" in side_quest_ids, "trainer progress exposes Rose's Titanic pose quest")
	_check(popup.find_child("ResetSideQuestButton", true, false) != null, "side quests can be restarted")
	_check(popup.find_child("ActivateSideQuestButton", true, false) != null, "side quests can be given")
	_check(popup.find_child("CompleteSideQuestButton", true, false) != null, "side quests can be completed with rewards")
	_check(
		popup.find_child("ApplyStoryCheckpointButton", true, false).get_parent().get_parent().name == "StoryContent"
		and side_quest_select.get_parent().name == "SideQuestsContent",
		"story checkpoint and side-quest actions are placed in distinct workflows"
	)
	var game_state_service_source := FileAccess.get_file_as_string("res://scripts/services/player_game_state_service.gd")
	_check(
		game_state_service_source.contains("reload_current_map_preserving_player_position"),
		"resetting Rock Smash refreshes removed training-rock nodes in the open map"
	)
	if story_chapter_select != null and story_checkpoint_select != null:
		_check(story_chapter_select.item_count == 20, "story checkpoints cover all chapters through Saffron Gym")
		var largest_chapter_size := 0
		for chapter_index in story_chapter_select.item_count:
			story_chapter_select.select(chapter_index)
			popup.call("_on_story_chapter_selected", chapter_index)
			largest_chapter_size = maxi(largest_chapter_size, story_checkpoint_select.item_count)
		_check(largest_chapter_size <= 8, "no story chapter opens an unbounded checkpoint list")
		for chapter_id in ["celadon", "game_corner", "pokemon_tower", "pokemon_tower_return", "silph_co", "silph_rescue", "saffron_gym"]:
			for chapter_index in story_chapter_select.item_count:
				if str(story_chapter_select.get_item_metadata(chapter_index)) != chapter_id:
					continue
				story_chapter_select.select(chapter_index)
				popup.call("_on_story_chapter_selected", chapter_index)
				var actual: Array[String] = []
				for checkpoint_index in story_checkpoint_select.item_count:
					actual.append(str(story_checkpoint_select.get_item_metadata(checkpoint_index)))
				var expected_by_chapter := {
					"silph_co": ["silph_key_guard", "silph_card_key", "silph_gary", "silph_office_guards", "silph_giovanni", "silph_mewtwo", "silph_escape"],
					"silph_rescue": ["fuji_z_gift", "silph_return", "silph_wide_guard", "silph_z_move", "silph_farewell", "silph_master_ball"],
					"saffron_gym": ["challenge_sabrina"],
					"celadon": ["rocket_route7", "rocket_celadon_battle", "rocket_celadon_escape", "celadon_mira_inquiry", "challenge_erika", "celadon_erika_inquiry"],
					"game_corner": ["game_corner_guard", "game_corner_guard_escape", "rocket_hideout_boss", "rocket_hideout_plan", "rocket_hideout_scope", "rocket_hideout_return"],
					"pokemon_tower": ["fuji_helper", "pokemon_tower_entry", "pokemon_tower_gary"],
					"pokemon_tower_return": ["tower_marowak", "tower_marowak_farewell", "tower_rescue_fuji", "tower_fuji_thanks", "fuji_house_reward"],
				}
				var expected: Array = expected_by_chapter[chapter_id]
				_check(actual == expected, "%s exposes every story phase in order" % chapter_id)
				for locale in ["en", "nl", "pt_BR", "zh_CN"]:
					var translations: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/%s.json" % locale))
					_check(not str(translations.get("ui.staff.story_chapter." + chapter_id, "")).is_empty(), "%s has a %s chapter label" % [locale, chapter_id])
					for checkpoint_id in expected:
						_check(not str(translations.get("ui.staff.story_checkpoint." + str(checkpoint_id), "")).is_empty(), "%s labels %s" % [locale, checkpoint_id])
		var mt_moon_index := -1
		for chapter_index in story_chapter_select.item_count:
			if str(story_chapter_select.get_item_metadata(chapter_index)) == "mt_moon":
				mt_moon_index = chapter_index
				break
		_check(mt_moon_index >= 0, "story chapter selector includes Mt. Moon")
		story_chapter_select.select(mt_moon_index)
		popup.call("_on_story_chapter_selected", mt_moon_index)
		_check(story_checkpoint_select.item_count == 5, "Mt. Moon chapter includes all five phases")
		var checkpoint_ids: Array[String] = []
		for checkpoint_index in story_checkpoint_select.item_count:
			checkpoint_ids.append(str(story_checkpoint_select.get_item_metadata(checkpoint_index)))
		for checkpoint_id in ["mt_moon_warning", "mt_moon_grunts", "mt_moon_miguel", "mt_moon_fossil", "mt_moon_rescue"]:
			_check(checkpoint_id in checkpoint_ids, "story checkpoint selector includes %s" % checkpoint_id)
		var saffron_index := -1
		for chapter_index in story_chapter_select.item_count:
			if str(story_chapter_select.get_item_metadata(chapter_index)) == "saffron":
				saffron_index = chapter_index
				break
		_check(saffron_index >= 0, "story chapter selector includes Saffron and the return to Oak")
		story_chapter_select.select(saffron_index)
		popup.call("_on_story_chapter_selected", saffron_index)
		var saffron_checkpoint_ids: Array[String] = []
		for checkpoint_index in story_checkpoint_select.item_count:
			saffron_checkpoint_ids.append(str(story_checkpoint_select.get_item_metadata(checkpoint_index)))
		_check(saffron_checkpoint_ids == ["saffron_gate_closed", "oak_rock_tunnel_advice"], "Saffron chapter exposes both new main-story checkpoints")
		var after_tower_index := -1
		for chapter_index in story_chapter_select.item_count:
			if str(story_chapter_select.get_item_metadata(chapter_index)) == "after_tower":
				after_tower_index = chapter_index
		_check(after_tower_index >= 0, "story chapter selector includes the post-Tower route search")
		if after_tower_index >= 0:
			story_chapter_select.select(after_tower_index)
			popup.call("_on_story_chapter_selected", after_tower_index)
			var after_tower_ids: Array[String] = []
			for checkpoint_index in story_checkpoint_select.item_count:
				after_tower_ids.append(str(story_checkpoint_select.get_item_metadata(checkpoint_index)))
			_check(after_tower_ids == ["find_saffron_route", "find_secret_route"], "post-Tower chapter holds the Route 8 and alternate-route checkpoints")
		var cerulean_index := -1
		for chapter_index in story_chapter_select.item_count:
			if str(story_chapter_select.get_item_metadata(chapter_index)) == "cerulean":
				cerulean_index = chapter_index
				break
		_check(cerulean_index >= 0, "story chapter selector includes Cerulean City")
		story_chapter_select.select(cerulean_index)
		popup.call("_on_story_chapter_selected", cerulean_index)
		_check(story_checkpoint_select.item_count == 4, "Cerulean chapter includes the Gym, Route 25, Bill, and Misty challenge phases")
		var cerulean_checkpoint_ids: Array[String] = []
		for checkpoint_index in story_checkpoint_select.item_count:
			cerulean_checkpoint_ids.append(str(story_checkpoint_select.get_item_metadata(checkpoint_index)))
		_check("help_bill" in cerulean_checkpoint_ids, "Cerulean checkpoints include Bill's rescue")
		_check("challenge_misty" in cerulean_checkpoint_ids, "Cerulean checkpoints include the Misty challenge")
		_check(story_chapter_select.has_theme_icon_override("arrow"), "story chapter selector uses the custom dropdown arrow")
		var checkpoint_menu := story_checkpoint_select.get_popup()
		_check(
			story_checkpoint_select.has_theme_icon_override("arrow"),
			"story checkpoint selector uses the custom dropdown arrow"
		)
		_check(
			story_checkpoint_select.has_theme_stylebox_override("normal")
			and story_checkpoint_select.has_theme_stylebox_override("hover"),
			"story checkpoint selector uses styled closed states"
		)
		_check(
			checkpoint_menu.has_theme_stylebox_override("panel")
			and checkpoint_menu.has_theme_stylebox_override("hover"),
			"story checkpoint menu uses styled popup states"
		)
		_check(
			checkpoint_menu.has_theme_icon_override("radio_checked")
			and checkpoint_menu.has_theme_icon_override("radio_unchecked"),
			"story checkpoint menu uses custom selection indicators"
		)
	popup.call("_set_key_item_state", [
		{"itemId": "pokedex", "quantity": 1},
	])
	popup.call("_show_tab", "key_items")
	await process_frame
	var pokedex_button := popup.find_child("PokedexKeyItemButton", true, false) as Button
	var town_map_button := popup.find_child("TownMapKeyItemButton", true, false) as Button
	_check(popup.key_item_buttons.size() == 2, "key-items tab renders Pokédex and Town Map")
	_check(pokedex_button != null and pokedex_button.disabled, "owned Pokédex is visibly complete")
	_check(town_map_button != null and not town_map_button.disabled, "missing Town Map remains grantable")
	_check(popup.find_child("GrantAllKeyItemsButton", true, false) != null, "bulk key-item action exists")
	if localization_manager != null:
		localization_manager.set_locale("nl")
		await process_frame
		var grant_all_button := popup.find_child("GrantAllButton", true, false) as Button
		_check(
			grant_all_button != null and grant_all_button.text == "Alles toekennen",
			"developer badge actions refresh live in Dutch"
		)
		var grant_key_items_button := popup.find_child("GrantAllKeyItemsButton", true, false) as Button
		_check(
			grant_key_items_button != null and grant_key_items_button.text == "Pokédex en Town Map toevoegen",
			"developer key-item actions refresh live in Dutch"
		)
		localization_manager.set_locale("en")
		await process_frame

	popup.visible = true
	popup.close()
	await process_frame
	_check(not popup.visible, "developer badge popup closes cleanly")
	quit(1 if failed else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS %s" % label)
		return
	failed = true
	push_error(label)
