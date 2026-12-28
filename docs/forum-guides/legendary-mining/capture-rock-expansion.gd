extends SceneTree

const OUTPUT := "res://docs/forum-guides/legendary-mining/"

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	assert(not root.get_node("AuthService").is_authenticated())
	root.get_node("LocalizationManager").set_locale("en")
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUTPUT + "captures-rock-expansion.json"))
	assert(fixture.rocks.size() == 65 and fixture.rewards.fossils.size() == 15)
	var skill := {
		"id": "rock_smash", "nameKey": "ui.skills.rock_smash.name",
		"descriptionKey": "ui.skills.rock_smash.description", "unlocked": true,
		"level": fixture.level, "maxLevel": 100, "totalExperience": fixture.totalExperience,
		"experienceIntoLevel": 0, "experienceForNextLevel": fixture.experienceForNextLevel, "progressPercent": 0,
		"stats": {"availableRocks": fixture.availableRocks, "fossilChancePercent": fixture.rewards.fossilChancePercent},
		"rocks": fixture.rocks, "unlocks": [],
	}
	var skills = root.get_node("SkillsService")
	skills.skills = [skill]
	skills.state_loaded = true
	var viewport := SubViewport.new()
	viewport.size = Vector2i(824, 864)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var panel = load("res://scenes/interface/skills_panel.tscn").instantiate()
	viewport.add_child(panel)
	panel.position = Vector2(12, 12)
	panel.size = Vector2(800, 840)
	panel.show()
	panel._select_skill("rock_smash")
	panel._select_detail_tab("catalog")
	var areas := {
		"route_18": ["04-daily-rocks-route18.png", 8],
		"rock_tunnel": ["05-daily-rocks-rock-tunnel.png", 8],
		"victory_road": ["07-victory-road.png", 3],
	}
	for area: String in areas:
		var index: int = panel.target_town_order.find("ui.skills.rock_smash.location." + area)
		assert(index >= 0)
		panel.area_selector.select(index)
		panel._select_area(index)
		viewport.size = Vector2i(824, 568 if area == "victory_road" else 670)
		panel.size = Vector2(viewport.size) - Vector2(24, 24)
		assert(panel.targets_container.get_child_count() == areas[area][1])
		await _frames()
		await RenderingServer.frame_post_draw
		assert(viewport.get_texture().get_image().save_png(OUTPUT + areas[area][0]) == OK)
	panel.selected_detail_tab = "rewards"
	panel.rewards_section.catalog = fixture.rewards
	panel.rewards_section.player_level = fixture.level
	panel._render_detail_tab(skill)
	await _frames()
	# Supply the successful catalog fixture and invalidate the unauthenticated request.
	panel.rewards_section.request_revision += 1
	panel.rewards_section.retry.hide()
	panel.rewards_section.catalog = fixture.rewards
	var rewards = panel.rewards_section
	for index in [0, 1]:
		rewards.category.select(index)
		rewards._render()
		await _frames()
		var height := ceili(rewards.rows.size.y - rewards.scroll.size.y)
		if height > 0:
			viewport.size.y += height + 12
			panel.size.y += height + 12
			await _frames()
		await RenderingServer.frame_post_draw
		assert(not rewards.retry.visible and rewards.summary.text.contains(str(int(fixture.level))))
		assert(rewards.rows.size.y <= rewards.scroll.size.y)
		var filename := "06-item-rewards.png" if index == 0 else "08-fossil-rewards.png"
		assert(viewport.get_texture().get_image().save_png(OUTPUT + filename) == OK)
	viewport.free()
	print("PASS: five Skills captures with 65 rocks and 15 fossil items")
	quit()

func _frames() -> void:
	for frame in range(8):
		await process_frame
