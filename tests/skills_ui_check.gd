extends SceneTree

const SKILLS_PANEL_PATH := "res://scenes/interface/skills_panel.tscn"

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var skills_service := root.get_node_or_null("SkillsService")
	_check(skills_service != null, "SkillsService is available as an autoload")
	if skills_service == null:
		quit(1)
		return

	var overlay_scene := FileAccess.get_file_as_string("res://scenes/interface/ui_overlay.tscn")
	var overlay_script := preload("res://tests/fixtures/overlay_source.gd").read()
	_check(
		overlay_scene.contains('[node name="SkillsButton" type="Button" parent="Control"]')
		and overlay_scene.contains('path="res://assets/ui/skills.svg" id="34_skills"')
		and overlay_scene.contains('icon = ExtResource("34_skills")'),
		"the bottom-right utility rail contains one Skills button"
	)
	_check(
		overlay_script.contains("SKILLS_PANEL_SCENE")
		and overlay_script.contains("skills_button.pressed.connect(_on_skills_button_pressed)")
		and overlay_script.contains("func _position_skills_panel()"),
		"the overlay connects and positions the Skills window"
	)
	var overlay_packed := load("res://scenes/interface/ui_overlay.tscn") as PackedScene
	_check(overlay_packed != null, "the complete overworld overlay still loads")
	var overlay := overlay_packed.instantiate() as CanvasLayer
	root.add_child(overlay)
	await process_frame
	_check(overlay.get_node_or_null("Control/SkillsButton") is Button, "the runtime overlay exposes the Skills button")
	_check(overlay.get("skills_panel") == null and overlay.get("mount_loadout_panel") == null, "Skills and Mounts wait for first use")
	overlay.call("_on_skills_button_pressed")
	var skills := overlay.get("skills_panel") as Control
	_check(skills != null and skills.visible, "the runtime overlay creates the Skills window")
	overlay.call("_on_mount_button_pressed")
	var mounts := overlay.get("mount_loadout_panel") as Control
	_check(mounts != null and mounts.visible and not skills.visible, "Mounts replaces Skills")
	overlay.call("_on_skills_button_pressed")
	_check(overlay.get("skills_panel") == skills and skills.visible and not mounts.visible, "Reopen reuses Skills")
	overlay.call("_on_skills_button_pressed")
	_check(
		not bool(overlay.call("_has_visible_priority_overlay_panel")),
		"a newly opened overworld has no priority overlay blockers"
	)
	var game_state := root.get_node("GameState")
	var original_current_map: Variant = game_state.get("current_map")
	var original_running_shoes_enabled := bool(game_state.get("running_shoes_enabled"))
	var original_input_locked := bool(game_state.get("input_locked"))
	var original_overworld_input_locked := bool(game_state.get("overworld_input_locked"))
	var original_ui_input_locked := bool(game_state.get("ui_input_locked"))
	var test_map := Node.new()
	test_map.name = "RunningShoesInputTestMap"
	root.add_child(test_map)
	game_state.set("current_map", test_map)
	game_state.set("input_locked", false)
	game_state.set("overworld_input_locked", false)
	game_state.set("ui_input_locked", false)
	var running_shoes_event := InputEventAction.new()
	running_shoes_event.action = "toggle_running_shoes"
	running_shoes_event.pressed = true
	var running_shoes_handled := bool(overlay.call(
		"_try_handle_running_shoes_shortcut",
		running_shoes_event
	))
	_check(
		running_shoes_handled
		and bool(game_state.get("running_shoes_enabled")) != original_running_shoes_enabled,
		"the live overworld overlay accepts the configured Running Shoes action"
	)
	game_state.set("running_shoes_enabled", original_running_shoes_enabled)
	game_state.set("current_map", original_current_map)
	game_state.set("input_locked", original_input_locked)
	game_state.set("overworld_input_locked", original_overworld_input_locked)
	game_state.set("ui_input_locked", original_ui_input_locked)
	test_map.queue_free()
	overlay.queue_free()
	await process_frame

	var panel_scene := load(SKILLS_PANEL_PATH) as PackedScene
	_check(panel_scene != null, "Skills panel scene loads")
	var panel_host := Control.new()
	panel_host.size = Vector2(1280, 900)
	root.add_child(panel_host)
	var panel := panel_scene.instantiate() as Control
	panel_host.add_child(panel)
	await process_frame
	_check(not panel.visible, "Skills panel starts hidden")
	_check(panel.size == Vector2(640, 470), "Skills opens in a compact overview window")
	panel_host.size = Vector2(640, 520)
	panel.call("_fit_window_to_parent")
	_check(panel.size == Vector2(616, 470), "Skills overview shrinks to the available screen width")
	panel_host.size = Vector2(640, 420)
	panel.call("_fit_window_to_parent")
	_check(panel.size == Vector2(616, 396), "Skills overview also fits shorter screens with safe edge margins")
	panel_host.size = Vector2(1280, 900)
	panel.call("_fit_window_to_parent")

	var test_skills: Array = [
		{
			"id": "fishing",
			"unlocked": false,
			"unlockHintKey": "ui.skills.fishing.unlock_hint",
			"nameKey": "ui.skills.fishing.name",
			"descriptionKey": "ui.skills.fishing.description",
			"level": 10,
			"maxLevel": 100,
			"totalExperience": 300,
			"experienceIntoLevel": 30,
			"experienceForNextLevel": 70,
			"progressPercent": 42.86,
			"stats": {"activeTier": 2, "badgeCount": 3},
			"unlocks": [
				{"id": "old_rod", "requiredLevel": 1, "unlocked": true, "labelKey": "ui.skills.unlock.old_rod"},
				{"id": "old_rod_tentacool", "requiredLevel": 5, "unlocked": true, "labelKey": "ui.skills.unlock.old_rod_tentacool"},
				{"id": "good_rod", "requiredLevel": 10, "unlocked": true, "labelKey": "ui.skills.unlock.good_rod"},
			],
		},
		{
			"id": "thieving",
			"unlocked": true,
			"unlockHintKey": "ui.skills.thieving.unlock_hint",
			"nameKey": "ui.skills.thieving.name",
			"descriptionKey": "ui.skills.thieving.description",
			"level": 20,
			"maxLevel": 100,
			"totalExperience": 9500,
			"experienceIntoLevel": 0,
			"experienceForNextLevel": 1000,
			"progressPercent": 0.0,
			"stats": {"wanted": 65, "rewardBonusPercent": 19, "wantedReductionPercent": 9.5, "maximumCatchReductionPercent": 3.8},
			"unlocks": [
				{"id": "child", "requiredLevel": 1, "unlocked": true, "labelKey": "ui.skills.unlock.child"},
				{"id": "elderly", "requiredLevel": 1, "unlocked": true, "labelKey": "ui.skills.unlock.elderly"},
				{"id": "civilian", "requiredLevel": 5, "unlocked": true, "labelKey": "ui.skills.unlock.civilian"},
				{"id": "bug_catcher", "requiredLevel": 10, "unlocked": true, "labelKey": "ui.skills.unlock.bug_catcher"},
				{"id": "worker", "requiredLevel": 15, "unlocked": true, "labelKey": "ui.skills.unlock.worker"},
				{"id": "hiker", "requiredLevel": 20, "unlocked": true, "labelKey": "ui.skills.unlock.hiker"},
				{"id": "trainer", "requiredLevel": 25, "unlocked": false, "labelKey": "ui.skills.unlock.trainer"},
				{"id": "scientist", "requiredLevel": 30, "unlocked": false, "labelKey": "ui.skills.unlock.scientist"},
				{"id": "guide", "requiredLevel": 35, "unlocked": false, "labelKey": "ui.skills.unlock.guide"},
				{"id": "ace_trainer", "requiredLevel": 40, "unlocked": false, "labelKey": "ui.skills.unlock.ace_trainer"},
				{"id": "traveler", "requiredLevel": 45, "unlocked": false, "labelKey": "ui.skills.unlock.traveler"},
				{"id": "skilled_worker", "requiredLevel": 50, "unlocked": false, "labelKey": "ui.skills.unlock.skilled_worker"},
				{"id": "gym_visitor", "requiredLevel": 55, "unlocked": false, "labelKey": "ui.skills.unlock.gym_visitor"},
				{"id": "veteran_trainer", "requiredLevel": 60, "unlocked": false, "labelKey": "ui.skills.unlock.veteran_trainer"},
				{"id": "sailor", "requiredLevel": 65, "unlocked": false, "labelKey": "ui.skills.unlock.sailor"},
				{"id": "black_belt", "requiredLevel": 70, "unlocked": false, "labelKey": "ui.skills.unlock.black_belt"},
				{"id": "safari_guide", "requiredLevel": 75, "unlocked": false, "labelKey": "ui.skills.unlock.safari_guide"},
				{"id": "technician", "requiredLevel": 80, "unlocked": false, "labelKey": "ui.skills.unlock.technician"},
				{"id": "elite_trainer", "requiredLevel": 85, "unlocked": false, "labelKey": "ui.skills.unlock.elite_trainer"},
				{"id": "researcher", "requiredLevel": 90, "unlocked": false, "labelKey": "ui.skills.unlock.researcher"},
				{"id": "psychic", "requiredLevel": 95, "unlocked": false, "labelKey": "ui.skills.unlock.psychic"},
				{"id": "lead_researcher", "requiredLevel": 100, "unlocked": false, "labelKey": "ui.skills.unlock.lead_researcher"},
			],
			"targets": [
				{"npcId": "kanto_viridian_city_league_fan_dorian", "npcType": "elderly", "nameKey": "ui.skills.thieving.target.dorian", "townKey": "ui.skills.thieving.location.viridian_city", "locationKey": "ui.skills.thieving.location.viridian_city", "requiredLevel": 1, "unlocked": true, "attemptedToday": true, "availableToday": false},
				{"npcId": "kanto_viridian_city_school_kid_june", "npcType": "child", "nameKey": "ui.skills.thieving.target.june", "townKey": "ui.skills.thieving.location.viridian_city", "locationKey": "ui.skills.thieving.location.viridian_city", "requiredLevel": 1, "unlocked": true, "attemptedToday": false, "availableToday": true},
				{"npcId": "kanto_viridian_city_forest_scout_nico", "npcType": "bug_catcher", "nameKey": "ui.skills.thieving.target.nico", "townKey": "ui.skills.thieving.location.viridian_city", "locationKey": "ui.skills.thieving.location.viridian_city", "requiredLevel": 10, "unlocked": true, "attemptedToday": false, "availableToday": true},
				{"npcId": "kanto_pewter_city_gym_fan_max", "npcType": "child", "nameKey": "ui.skills.thieving.target.max", "townKey": "ui.skills.thieving.location.pewter_city", "locationKey": "ui.skills.thieving.location.pewter_city", "requiredLevel": 1, "unlocked": true, "attemptedToday": false, "availableToday": true},
			],
		},
		{
			"id": "rock_smash",
			"unlocked": true,
			"unlockHintKey": "ui.skills.rock_smash.unlock_hint",
			"nameKey": "ui.skills.rock_smash.name",
			"descriptionKey": "ui.skills.rock_smash.description",
			"level": 20,
			"maxLevel": 100,
			"totalExperience": 9500,
			"experienceIntoLevel": 0,
			"experienceForNextLevel": 1000,
			"progressPercent": 0.0,
			"stats": {"fossilChancePercent": 0.25, "availableRocks": 4},
			"unlocks": [
				{"id": "rock_smash_training", "requiredLevel": 1, "unlocked": true, "labelKey": "ui.skills.unlock.rock_smash_training"},
				{"id": "rock_smash_fossils", "requiredLevel": 20, "unlocked": true, "labelKey": "ui.skills.unlock.rock_smash_fossils"},
			],
			"rocks": [
				{"rockId": "kanto_pewter_city_training_rock_north", "nameKey": "ui.skills.rock_smash.rock.training_north", "townKey": "ui.skills.rock_smash.location.pewter_city", "locationKey": "ui.skills.rock_smash.location.karate_yard", "requiredLevel": 1, "unlocked": true, "smashedToday": true, "availableToday": false},
				{"rockId": "kanto_pewter_city_training_rock_east", "nameKey": "ui.skills.rock_smash.rock.training_east", "townKey": "ui.skills.rock_smash.location.pewter_city", "locationKey": "ui.skills.rock_smash.location.karate_yard", "requiredLevel": 1, "unlocked": true, "smashedToday": false, "availableToday": true},
				{"rockId": "kanto_pewter_city_training_rock_south", "nameKey": "ui.skills.rock_smash.rock.training_south", "townKey": "ui.skills.rock_smash.location.pewter_city", "locationKey": "ui.skills.rock_smash.location.karate_yard", "requiredLevel": 1, "unlocked": true, "smashedToday": false, "availableToday": true},
				{"rockId": "kanto_pewter_city_training_rock_west", "nameKey": "ui.skills.rock_smash.rock.training_west", "townKey": "ui.skills.rock_smash.location.pewter_city", "locationKey": "ui.skills.rock_smash.location.karate_yard", "requiredLevel": 1, "unlocked": true, "smashedToday": false, "availableToday": true},
				{"rockId": "kanto_mt_moon_1f_rock_west", "nameKey": "ui.skills.rock_smash.rock.cave_west", "townKey": "ui.skills.rock_smash.location.mt_moon", "locationKey": "ui.skills.rock_smash.location.mt_moon_1f", "requiredLevel": 5, "unlocked": true, "smashedToday": false, "availableToday": true},
				{"rockId": "kanto_mt_moon_b2f_rock_north", "nameKey": "ui.skills.rock_smash.rock.cave_north", "townKey": "ui.skills.rock_smash.location.mt_moon", "locationKey": "ui.skills.rock_smash.location.mt_moon_b2f", "requiredLevel": 50, "unlocked": false, "smashedToday": false, "availableToday": false},
				{"rockId": "kanto_route_3_rock_west", "nameKey": "ui.skills.rock_smash.rock.route_west", "townKey": "ui.skills.rock_smash.location.route_3", "locationKey": "ui.skills.rock_smash.location.route_3", "requiredLevel": 5, "unlocked": true, "smashedToday": false, "availableToday": true},
				{"rockId": "kanto_route_4_rock_east", "nameKey": "ui.skills.rock_smash.rock.route_east", "townKey": "ui.skills.rock_smash.location.route_4", "locationKey": "ui.skills.rock_smash.location.route_4", "requiredLevel": 50, "unlocked": false, "smashedToday": false, "availableToday": false},
			],
		},
	]
	skills_service.set("skills", test_skills)
	skills_service.set("state_loaded", true)
	skills_service.set("fishing_catalog", {
		"speciesCount": 3,
		"rods": [
			{
				"id": "old_rod",
				"name": "Old Rod",
				"entries": [{"species": "Magikarp", "requiredFishingLevel": 1, "minPokemonLevel": 5, "maxPokemonLevel": 10, "regions": ["kanto"], "areaIds": ["kanto_pallet_town"], "locationCount": 1}],
			},
			{
				"id": "good_rod",
				"name": "Good Rod",
				"entries": [{"species": "Horsea", "requiredFishingLevel": 18, "minPokemonLevel": 5, "maxPokemonLevel": 15, "regions": ["kanto"], "areaIds": ["kanto_pallet_town"], "locationCount": 1}],
			},
			{
				"id": "super_rod",
				"name": "Super Rod",
				"entries": [{"species": "Dragonair", "requiredFishingLevel": 45, "minPokemonLevel": 25, "maxPokemonLevel": 35, "regions": ["kanto"], "areaIds": ["kanto_safari_zone"], "locationCount": 1}],
			},
		],
	})
	panel.call("_render_skills", test_skills)
	panel.visible = true
	await process_frame
	_check((panel.get("skill_cards") as GridContainer).get_child_count() == 3, "Fishing, Thieving, and Rock Smash receive separate overview cards")
	_check((panel.get("skill_cards") as GridContainer).columns == 1, "the Skills overview uses full-width dashboard cards")
	_check(panel.get("overview_scroll") is ScrollContainer, "the Skills overview remains usable in shorter windows")
	_check((panel.get("overview_summary_label") as Label).text.contains("2/3") and (panel.get("overview_summary_label") as Label).text.contains("40"), "the overview summarizes unlocked skills and total level")
	var fishing_card := (panel.get("skill_cards") as GridContainer).get_child(0) as Button
	var thieving_card := (panel.get("skill_cards") as GridContainer).get_child(1) as Button
	_check(fishing_card.size.y <= 112.0 and thieving_card.size.y <= 112.0, "overview cards stay compact instead of stretching to fill the window")
	_check(
		(panel.get("skill_cards") as Control).get_combined_minimum_size().y <= (panel.get("overview_scroll") as Control).size.y,
		"all three skill cards fit the default overview without unnecessary scrolling"
	)
	var icon_frame := (fishing_card.find_child("SkillIcon", true, false) as TextureRect).get_parent() as Control
	_check(icon_frame.size == Vector2(48, 48), "overview icons keep a small square frame")
	_check(not (fishing_card.find_child("SkillProgress", true, false) as ProgressBar).visible, "locked skills omit an empty XP track")
	_check(fishing_card.find_child("SkillDescription", true, false) is Label and fishing_card.find_child("SkillProgress", true, false) is ProgressBar, "each overview card shows its description and level progress")
	_check((fishing_card.find_child("SkillLevel", true, false) as Label).text.contains("Locked"), "locked skills have a clear overview status")
	_check(is_equal_approx((thieving_card.find_child("SkillProgress", true, false) as ProgressBar).value, 0.0), "unlocked skill cards use the server XP progress")
	_check((thieving_card.find_child("SkillAction", true, false) as Label).text.contains("View skill"), "overview cards clearly link to skill details")
	_check((panel.get("overview_panel") as VBoxContainer).visible, "Skills opens on the level overview")
	_check(not (panel.get("detail_panel") as PanelContainer).visible, "Skill details stay hidden until a skill is selected")
	panel.call("_select_skill", "fishing")
	_check(
		str(panel.call("_skill_forum_guide_url", "fishing")) == "https://forums.pokeaether.com/t/fishing-guide/39"
		and (panel.get("forum_guide_button") as Button).visible,
		"Fishing detail links to its forum guide"
	)
	_check((panel.get("detail_level") as Label).text.contains("Locked"), "locked Fishing is clearly identified")
	_check(not (panel.get("experience_bar") as ProgressBar).visible, "locked Fishing hides unavailable progression")
	_check((panel.get("stats_label") as Label).text.contains("Fishing Guru"), "locked Fishing explains where it is learned")
	test_skills[0]["unlocked"] = true
	skills_service.set("skills", test_skills)
	panel.call("_show_overview")
	panel.call("_select_skill", "thieving")
	_check(
		str(panel.call("_skill_forum_guide_url", "thieving")) == "https://forums.pokeaether.com/t/thieving-guide/27"
		and (panel.get("forum_guide_button") as Button).visible,
		"Thieving detail links to its forum guide"
	)
	await process_frame
	_check(panel.size == Vector2(760, 780), "skill details expand to the larger catalog window")
	_check(not (panel.get("overview_panel") as VBoxContainer).visible, "Selecting Thieving leaves the overview")
	_check((panel.get("detail_panel") as PanelContainer).visible, "Selecting Thieving opens its dedicated interface")
	_check((panel.get("detail_name") as Label).text == "Thieving", "Thieving is the selected detailed skill")
	_check((panel.get("detail_level") as Label).text.contains("20"), "the detail view shows the server level")
	_check((panel.get("stats_label") as Label).text.contains("19"), "Thieving reward and risk modifiers are visible")
	_check((panel.get("wanted_section") as VBoxContainer).visible, "Thieving shows a dedicated Wanted meter")
	_check((panel.get("wanted_title_label") as Label).text == "WANTED LEVEL", "Wanted meter has an explicit title")
	_check(is_equal_approx((panel.get("wanted_bar") as ProgressBar).value, 65.0), "Wanted meter reflects the server percentage")
	_check((panel.get("wanted_value_label") as Label).text == "65%", "Wanted meter keeps an exact percentage label")
	var unlocks_container := panel.get("unlocks_container") as GridContainer
	_check(panel.get("unlocks_scroll") is ScrollContainer, "level unlocks use an internal scroll area")
	_check(unlocks_container.get_child_count() == 22, "class-based target unlocks are listed")
	_check(unlocks_container.columns == 2, "wide progression roadmaps use two columns")
	var unlocked_meta := ((((unlocks_container.get_child(0) as PanelContainer).get_child(0) as HBoxContainer).get_child(1) as VBoxContainer).get_child(0) as Label)
	var next_unlock_meta := ((((unlocks_container.get_child(6) as PanelContainer).get_child(0) as HBoxContainer).get_child(1) as VBoxContainer).get_child(0) as Label)
	var locked_meta := ((((unlocks_container.get_child(7) as PanelContainer).get_child(0) as HBoxContainer).get_child(1) as VBoxContainer).get_child(0) as Label)
	_check(unlocked_meta.text.contains("Unlocked") and next_unlock_meta.text.contains("Next unlock") and locked_meta.text.contains("Locked"), "progression cards distinguish unlocked, next, and locked states")
	panel.size.x = 620.0
	panel.call("_on_window_resized")
	_check(unlocks_container.columns == 1, "narrow progression roadmaps collapse to one column")
	panel.size.x = 760.0
	panel.call("_on_window_resized")
	_check(not (panel.get("targets_section") as VBoxContainer).visible, "Thieving opens on its compact progression tab")
	_check(panel.get_combined_minimum_size().y <= 600.0, "Thieving progression fits the fixed Skills window")
	panel.call("_select_detail_tab", "catalog")
	await process_frame
	_check((panel.get("targets_section") as VBoxContainer).visible, "Thieving has a dedicated target tab")
	_check(not (panel.get("progression_section") as VBoxContainer).visible, "the target tab hides level unlocks")
	_check((panel.get("catalog_tab_button") as Button).text == "Targets", "the secondary Thieving tab is labelled for targets")
	_check(panel.get("targets_scroll") is ScrollContainer, "daily targets use an internal scroll area")
	_check(panel.get_combined_minimum_size().y <= 600.0, "the target catalog does not lengthen the Skills window")
	var area_selector := panel.get("area_selector") as OptionButton
	_check(area_selector.visible and area_selector.item_count == 2, "Thieving offers one compact dropdown entry per area")
	_check(area_selector.get_item_text(0).contains("Viridian City") and area_selector.get_item_text(0).contains("1/3"), "Thieving area options include daily attempt progress")
	_check(str(panel.get("selected_target_town_key")) == "ui.skills.thieving.location.viridian_city", "the first target town is selected initially")
	_check((panel.get("targets_container") as GridContainer).get_child_count() == 3, "only the selected town's targets are listed")
	_check((panel.get("targets_summary_label") as Label).text.contains("3") and (panel.get("targets_summary_label") as Label).text.contains("1/4"), "target summary shows available and attempted counts")
	var first_target := (panel.get("targets_container") as GridContainer).get_child(0) as PanelContainer
	var first_target_content := first_target.get_child(0) as HBoxContainer
	var first_target_status := first_target_content.get_child(1) as Label
	_check(first_target_status.text == "Attempted today", "attempted targets have a clear daily status")
	area_selector.select(1)
	panel.call("_select_area", 1)
	_check(str(panel.get("selected_target_town_key")) == "ui.skills.thieving.location.pewter_city", "selecting a Thieving dropdown area changes the active town")
	_check((panel.get("targets_container") as GridContainer).get_child_count() == 1, "selecting Pewter shows only Pewter targets")
	area_selector.select(0)
	panel.call("_select_area", 0)
	skills_service.call("_on_thieving_state_changed", {
		"unlocked": true,
		"level": 20,
		"totalExperience": 9500,
		"experienceIntoLevel": 0,
		"experienceForNextLevel": 1000,
		"wanted": 70,
		"attemptedNpcIds": [
			"kanto_viridian_city_league_fan_dorian",
			"kanto_viridian_city_school_kid_june",
		],
		"jailed": false,
	})
	var refreshed_second_target := (panel.get("targets_container") as GridContainer).get_child(1) as PanelContainer
	var refreshed_second_content := refreshed_second_target.get_child(0) as HBoxContainer
	_check((refreshed_second_content.get_child(1) as Label).text == "Attempted today", "a successful pickpocket refreshes the daily target status immediately")
	panel.call("_select_skill", "fishing")
	_check((panel.get("detail_name") as Label).text == "Fishing", "Fishing opens its own detailed interface")
	_check(not (panel.get("targets_section") as VBoxContainer).visible, "the target catalog only appears for Thieving")
	_check(not (panel.get("wanted_section") as VBoxContainer).visible, "Fishing hides the Thieving Wanted meter")
	_check(is_equal_approx((panel.get("experience_bar") as ProgressBar).value, 42.86), "XP progress uses the server percentage")
	_check((panel.get("unlocks_container") as GridContainer).get_child_count() == 3 and (panel.get("unlocks_container") as GridContainer).get_child(0) is PanelContainer, "Fishing uses the shared progression roadmap")
	panel.call("_select_detail_tab", "catalog")
	_check((panel.get("fishing_catalog_section") as VBoxContainer).visible, "Fishing has a dedicated catch catalog tab")
	var fishing_area_selector := panel.get("fishing_area_selector") as OptionButton
	_check(fishing_area_selector.item_count == 2, "Fishing groups its catch catalog by area")
	_check(fishing_area_selector.get_item_text(0).contains("Pallet Town") and fishing_area_selector.get_item_text(0).contains("2"), "Fishing area options show their species count")
	await process_frame
	panel.call("_fit_area_popup", fishing_area_selector)
	_check(fishing_area_selector.get_popup().min_size.x == roundi(fishing_area_selector.size.x), "Fishing reuses the full-width Skills area menu")
	var fishing_selector_bottom := fishing_area_selector.position.y + fishing_area_selector.size.y
	var fishing_filter_gap := (panel.get("fishing_rod_filters") as HBoxContainer).position.y - fishing_selector_bottom
	_check(fishing_filter_gap >= 14.0, "Fishing leaves clear space between its area and rod filters")
	_check((panel.get("fishing_rod_filters") as HBoxContainer).get_child_count() == 3, "the catch catalog can be filtered by all three rods")
	_check((panel.get("fishing_catalog_container") as GridContainer).get_child_count() == 1, "the selected area and rod list their fishable Pokémon")
	_check((panel.get("fishing_catalog_container") as GridContainer).columns == 2, "wide Fishing catalogs use two responsive columns")
	var old_rod_row := (panel.get("fishing_catalog_container") as GridContainer).get_child(0) as PanelContainer
	var old_rod_content := old_rod_row.get_child(0) as HBoxContainer
	var old_rod_identity := old_rod_content.get_child(1) as VBoxContainer
	var old_rod_status := old_rod_content.get_child(2) as Label
	_check(old_rod_status.text == "Available", "catalog entries reflect the player's Fishing level and active rod")
	_check((old_rod_identity.get_child(2) as Label).text == "Pallet Town", "Fishing cards identify their selected area")
	panel.call("_select_fishing_rod", "good_rod")
	var good_rod_row := (panel.get("fishing_catalog_container") as GridContainer).get_child(0) as PanelContainer
	var good_rod_status := ((good_rod_row.get_child(0) as HBoxContainer).get_child(2) as Label)
	_check(good_rod_status.text.contains("18"), "species above the player's Fishing level remain visibly locked")
	fishing_area_selector.select(1)
	panel.call("_select_fishing_area", 1)
	_check(str(panel.get("selected_fishing_area_id")) == "kanto_safari_zone", "selecting a Fishing area filters the catalog")
	_check((panel.get("fishing_catalog_container") as GridContainer).get_child(0) is Label, "Fishing explains when the selected rod has no catches in an area")
	fishing_area_selector = panel.get("fishing_area_selector") as OptionButton
	fishing_area_selector.select(0)
	panel.call("_select_fishing_area", 0)
	panel.size.x = 620.0
	panel.call("_on_window_resized")
	_check((panel.get("fishing_catalog_container") as GridContainer).columns == 1, "narrow Fishing catalogs collapse to one readable column")
	panel.size.x = 760.0
	panel.call("_on_window_resized")
	panel.call("_select_skill", "rock_smash")
	_check(
		str(panel.call("_skill_forum_guide_url", "rock_smash")) == "https://forums.pokeaether.com/t/official-rock-smash-guide/59"
		and (panel.get("forum_guide_button") as Button).visible,
		"Rock Smash detail links to its forum guide"
	)
	_check((panel.get("detail_name") as Label).text == "Rock Smash", "Rock Smash opens its own detailed interface")
	_check((panel.get("stats_label") as Label).text.contains("0.25") and (panel.get("stats_label") as Label).text.contains("4"), "Rock Smash shows fossil chance and today's availability")
	_check(not (panel.get("wanted_section") as VBoxContainer).visible, "Rock Smash hides the Thieving Wanted meter")
	_check((panel.get("unlocks_container") as GridContainer).get_child_count() == 2 and (panel.get("unlocks_container") as GridContainer).get_child(0) is PanelContainer, "Rock Smash uses the shared progression roadmap")
	var first_rock_unlock := (panel.get("unlocks_container") as GridContainer).get_child(0) as PanelContainer
	var first_rock_unlock_content := first_rock_unlock.get_child(0) as HBoxContainer
	var first_rock_tier_icon := first_rock_unlock_content.get_child(1) as PanelContainer
	_check(first_rock_tier_icon.name == "RockTierIcon" and first_rock_tier_icon.find_child("RockSprite", true, false) is TextureRect, "Rock Smash progression shows its coloured overworld rock tier")
	panel.call("_select_detail_tab", "catalog")
	_check((panel.get("targets_section") as VBoxContainer).visible, "Rock Smash has a dedicated daily Rocks tab")
	_check((panel.get("catalog_tab_button") as Button).text == "Rocks", "Rock Smash labels its secondary tab for rocks")
	area_selector = panel.get("area_selector") as OptionButton
	_check(area_selector.visible and area_selector.item_count == 4, "Rock Smash offers one compact dropdown entry per area")
	_check(area_selector.get_item_text(0).contains("Pewter City") and area_selector.get_item_text(0).contains("1/4"), "Rock Smash area options include their daily smash progress")
	await process_frame
	panel.call("_fit_area_popup", area_selector)
	var area_popup := area_selector.get_popup()
	_check(area_popup.min_size.x == roundi(area_selector.size.x), "the shared area menu uses the full selector width")
	_check(area_popup.get_theme_font_size("font_size") == 13 and area_popup.get_theme_constant("v_separation") == 12, "the shared area menu uses larger text and roomier rows")
	var area_selector_spacing := panel.get("area_selector_spacing") as Control
	var selector_bottom := area_selector.position.y + area_selector.size.y
	var gap_below_selector := (panel.get("targets_scroll") as ScrollContainer).position.y - selector_bottom
	_check(area_selector_spacing.visible and gap_below_selector >= 14.0, "area selectors leave clear space before their cards")
	_check((panel.get("targets_container") as GridContainer).get_child_count() == 4, "the Pewter rock list contains all four fixed rocks")
	await process_frame
	var pewter_rock_height := ((panel.get("targets_container") as GridContainer).get_child(0) as PanelContainer).size.y
	area_selector.select(1)
	panel.call("_select_area", 1)
	_check(str(panel.get("selected_target_town_key")) == "ui.skills.rock_smash.location.mt_moon", "selecting a dropdown area switches the active rock group")
	_check((panel.get("targets_container") as GridContainer).get_child_count() == 2, "the dropdown only shows rocks from its selected area")
	await process_frame
	var mt_moon_rock_height := ((panel.get("targets_container") as GridContainer).get_child(0) as PanelContainer).size.y
	_check(is_equal_approx(pewter_rock_height, mt_moon_rock_height) and pewter_rock_height <= 55.0, "Pewter and Mt. Moon use the same compact rock cards")
	area_selector.select(2)
	panel.call("_select_area", 2)
	_check(
		str(panel.get("selected_target_town_key")) == "ui.skills.rock_smash.location.route_3"
		and (panel.get("targets_container") as GridContainer).get_child_count() == 1,
		"Route 3 rocks receive their own area group"
	)
	area_selector.select(3)
	panel.call("_select_area", 3)
	_check(
		str(panel.get("selected_target_town_key")) == "ui.skills.rock_smash.location.route_4"
		and (panel.get("targets_container") as GridContainer).get_child_count() == 1,
		"Route 4 rocks receive their own area group"
	)
	area_selector.select(0)
	panel.call("_select_area", 0)
	_check((panel.get("targets_container") as GridContainer).columns == 2, "wide Rock Smash lists use two columns")
	panel.size.x = 620.0
	panel.call("_on_window_resized")
	_check((panel.get("targets_container") as GridContainer).columns == 1, "narrow Rock Smash lists collapse to one readable column")
	panel.size.x = 760.0
	panel.call("_on_window_resized")
	_check((panel.get("targets_summary_label") as Label).text.contains("5") and (panel.get("targets_summary_label") as Label).text.contains("1/8"), "the rock summary shows available and smashed counts")
	var first_rock := (panel.get("targets_container") as GridContainer).get_child(0) as PanelContainer
	var first_rock_status := ((first_rock.get_child(0) as HBoxContainer).get_child(1) as Label)
	_check(first_rock_status.text == "Smashed today", "a completed rock has a clear daily status")
	var completed_rock_badge := first_rock_status.get_theme_stylebox("normal") as StyleBoxFlat
	_check(
		first_rock_status.get_theme_color("font_color") == Color("#ffd36a")
		and completed_rock_badge != null
		and completed_rock_badge.bg_color == Color("#2a210d")
		and completed_rock_badge.border_color == Color("#8f6d29"),
		"a completed rock uses the distinct gold daily-complete badge"
	)
	skills_service.call("_on_rock_smash_state_changed", {
		"unlocked": true,
		"level": 20,
		"totalExperience": 9500,
		"experienceIntoLevel": 0,
		"experienceForNextLevel": 1000,
		"fossilChancePercent": 0.25,
		"smashedRockIds": [
			"kanto_pewter_city_training_rock_north",
			"kanto_pewter_city_training_rock_east",
		],
	})
	var refreshed_second_rock := (panel.get("targets_container") as GridContainer).get_child(1) as PanelContainer
	var refreshed_second_rock_status := ((refreshed_second_rock.get_child(0) as HBoxContainer).get_child(1) as Label)
	_check(refreshed_second_rock_status.text == "Smashed today", "a successful smash refreshes the daily rock status immediately")
	panel.call("_show_overview")
	await process_frame
	_check(panel.size == Vector2(640, 470), "returning to all skills restores the compact overview size")
	_check((panel.get("overview_panel") as VBoxContainer).visible, "the detail back action returns to all skill levels")
	_check(not (panel.get("detail_panel") as PanelContainer).visible, "returning to the overview hides skill-specific content")
	panel.position = Vector2.ZERO
	var drag_press := InputEventMouseButton.new()
	drag_press.button_index = MOUSE_BUTTON_LEFT
	drag_press.pressed = true
	panel.call("_on_window_header_gui_input", drag_press)
	var drag_motion := InputEventMouseMotion.new()
	drag_motion.relative = Vector2(24, 20)
	panel.call("_input", drag_motion)
	_check(panel.position == Vector2(24, 20), "the Skills header drags the window within its parent")
	var drag_release := InputEventMouseButton.new()
	drag_release.button_index = MOUSE_BUTTON_LEFT
	drag_release.pressed = false
	panel.call("_input", drag_release)
	_check(not bool(panel.get("window_dragging")), "releasing the mouse stops Skills window dragging")

	for locale_path: String in [
		"res://localization/en.json",
		"res://localization/nl.json",
		"res://localization/pt_BR.json",
		"res://localization/zh_CN.json",
	]:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(locale_path))
		_check(parsed is Dictionary and (parsed as Dictionary).has("ui.skills.thieving.name"), "%s contains Skills translations" % locale_path)
		_check(
			parsed is Dictionary
			and (parsed as Dictionary).has("ui.skills.overview.summary")
			and (parsed as Dictionary).has("ui.skills.overview.hint")
			and (parsed as Dictionary).has("ui.skills.overview.xp")
			and (parsed as Dictionary).has("ui.skills.overview.open"),
			"%s contains the Skills dashboard translations" % locale_path
		)
		_check(
			parsed is Dictionary and (parsed as Dictionary).has("ui.skills.forum_guide"),
			"%s contains the forum guide button translation" % locale_path
		)
		_check(
			parsed is Dictionary
			and "{currency}" not in str((parsed as Dictionary).get("ui.skills.thieving.stats", ""))
			and "{reward}" in str((parsed as Dictionary).get("ui.skills.thieving.stats", "")),
			"%s presents reward modifiers without a separate Loot currency" % locale_path
		)
		_check(
			parsed is Dictionary
			and (parsed as Dictionary).has("ui.skills.thieving.targets.tab")
			and (parsed as Dictionary).has("ui.skills.thieving.targets.town_summary")
			and (parsed as Dictionary).has("ui.skills.thieving.target.mabel")
			and (parsed as Dictionary).has("ui.skills.thieving.target.victor"),
			"%s contains the grouped target interface translations" % locale_path
		)
		_check(
			parsed is Dictionary
			and (parsed as Dictionary).has("ui.skills.unlock_status.unlocked")
			and (parsed as Dictionary).has("ui.skills.unlock_status.next")
			and (parsed as Dictionary).has("ui.skills.unlock_status.locked")
			and (parsed as Dictionary).has("ui.skills.fishing.catalog.area_option")
			and (parsed as Dictionary).has("ui.skills.fishing.catalog.area_summary")
			and (parsed as Dictionary).has("ui.skills.fishing.catalog.area_empty")
			and (parsed as Dictionary).has("ui.skills.thieving.targets.area_option")
			and (parsed as Dictionary).has("ui.skills.rock_smash.rocks.area_option"),
			"%s contains the shared Skills area dropdown translations" % locale_path
		)

	panel.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	failed = true
	push_error("FAIL %s" % message)
