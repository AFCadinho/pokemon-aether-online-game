extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	root.get_node("LocalizationManager").set_locale("en")
	var panel = load("res://scenes/interface/skills_panel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	_check(panel.rewards_tab_button != null, "Rock Smash has a Rewards tab")
	var rewards = panel.rewards_section
	rewards.player_level = 25
	rewards.catalog = {
		"level": 80, "itemChancePercent": 30, "fossilChancePercent": 0.55,
		"items": [
			{"itemId": "pearl", "quantity": 1, "chancePercent": 5.1},
			{"itemId": "resonite-ore", "quantity": 1, "chancePercent": 1.8},
			{"itemId": "repel", "quantity": 1, "chancePercent": 0.6},
			{"itemId": "super-repel", "quantity": 1, "chancePercent": 0.6},
			{"itemId": "max-repel", "quantity": 1, "chancePercent": 0.3},
		],
		"fossils": [],
		"rocks": [{"requiredLevel": 50, "money": 1400, "experience": 70}],
		"experienceMultiplier": 2,
	}
	rewards._render()
	_check(rewards.rows.get_child_count() == 5, "Items renders only its category")
	for index in range(3):
		var labels: Array = rewards.rows.get_child(index + 2).find_children("*", "Label", true, false)
		_check(labels[0].text == ["Repel ×1", "Super Repel ×1", "Max Repel ×1"][index], "Rewards displays the Repel name and amount")
		_check(labels[1].text == ["0.6%", "0.6%", "0.3%"][index], "Rewards displays the per-smash Repel chance")
	_check(not rewards.preview_level.visible, "Level preview starts collapsed")
	_check(rewards.summary.text.contains("80"), "Preview identifies the reward level")
	var fossils := [
		"helix-fossil", "dome-fossil", "root-fossil", "claw-fossil", "skull-fossil", "armor-fossil",
		"old-amber", "cover-fossil", "plume-fossil", "jaw-fossil", "sail-fossil",
		"fossilized-bird", "fossilized-fish", "fossilized-drake", "fossilized-dino",
	]
	for fossil: String in fossils:
		rewards.catalog["fossils"].append({
			"itemId": fossil, "quantity": 1, "chancePercent": 0.018966 if fossil == "old-amber" else 0.037931,
		})
	rewards.category.select(1)
	rewards._render()
	_check(rewards.rows.get_child_count() == 15, "Fossils lists all complete fossils and Galar parts")
	_check(rewards.summary.text.contains("0.55%"), "Fossils shows the overall chance")
	for index in range(fossils.size()):
		var icon = rewards.rows.get_child(index).find_children("*", "TextureRect", true, false)[0]
		_check(icon.texture != null and icon.texture.resource_path.ends_with(
			fossils[index].to_upper().replace("-", "") + ".png"), "Fossil icon " + fossils[index])
	var fossil_labels: Array = rewards.rows.get_child(14).find_children("*", "Label", true, false)
	_check(fossil_labels[0].text == "Fossilized Dino ×1" and fossil_labels[1].text == "0.037931%",
		"Galar parts show the item name and full per-rock chance")
	_check(rewards._percent(0.125) == "0.125%", "Rare chances retain precision")
	rewards.category.select(2)
	rewards._render()
	_check(rewards.rows.get_child_count() == 3, "Money and XP include boost and guild context")
	rewards.catalog["fossils"] = []
	rewards.catalog["legendaryMining"] = [
		{"tier": 1, "requiredLevel": 1, "itemId": "emberite-ore", "chancePercent": 1, "sellPrice": 10000},
		{"tier": 5, "requiredLevel": 75, "itemId": "aetherium-ore", "chancePercent": 0.2625, "sellPrice": 250000},
	]
	rewards.category.select(3)
	rewards._render()
	_check(rewards.rows.get_child_count() == 4, "Legendary Mining shows ores, buyer and protection")
	var mining_labels: Array = rewards.rows.get_child(1).find_children("*", "Label", true, false)
	_check(mining_labels[0].text.contains("Aetherium Ore") and mining_labels[0].text.contains("75"), "Ore rows identify the rock tier requirement")
	_check(mining_labels[1].text.contains("0.2625%") and mining_labels[1].text.contains("250000"), "Ore rows show personal chance and sale value")
	rewards.category.select(1)
	rewards._render()
	_check(rewards.rows.get_child_count() == 1, "Locked fossils have an explanation")
	panel.selected_detail_tab = "progression"
	panel._render_detail_tab({"id": "thieving"})
	_check(not panel.rewards_tab_button.visible and not rewards.visible, "Other skills do not show Rock Smash rewards")
	panel.queue_free()
	await process_frame
	quit(1 if failed else 0)

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL " + message)
	else:
		print("PASS " + message)
