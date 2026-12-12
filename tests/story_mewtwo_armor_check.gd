extends SceneTree
## Offline trainer fixture. Pass a local v16 Mewtwo PCK for the 3D checks.
const Armor = preload("res://scripts/battle/battle_ui/story_mewtwo_armor.gd")
const Pair = preload("res://scripts/services/model_pair_pack.gd")
var battle
var stage
var player
var output := ""
var breaks := 0
var max_pieces := 0

class OfflineSprites extends "res://scripts/services/web_pokemon_sprite_service.gd":
	var front_requests := 0

	func _load_frames_uncached(identity: Dictionary) -> Dictionary:
		if identity.side_folder == "front":
			front_requests += 1
		return {}

func _initialize() -> void:
	_run.call_deferred()

func _snapshot(armored: bool) -> Dictionary:
	var lead := {"species": "Mewtwo", "level": 70, "active": true, "metadataSlot": 1,
		"condition": "200/200", "hp": 200, "maxHp": 200, "moves": ["Psychic"]}
	var foe := lead.duplicate(true)
	lead.ident = "p1: Mewtwo"
	foe.ident = "p2: Mewtwo"
	return {
		"success": true, "battleId": "story-armor-fixture", "eventSeq": 1,
		"battleOptions": {"teamPreview": false, "storyMewtwoArmor": armored},
		"state": {"turn": 1, "ended": false}, "trainerTeam": [foe],
		"decisions": {"p1": {"status": "ACTIVE", "decisionId": "test", "decisionGeneration": 1, "kind": "move"}},
		"requests": {
			"p1": {"side": {"pokemon": [lead]}, "active": [{"moves": [
				{"move": "Psychic", "id": "psychic", "pp": 10, "maxpp": 10}]}]},
			"p2": {"wait": true, "side": {"pokemon": [foe]}},
		},
	}

func _resume(armored: bool) -> void:
	var ok: bool = await battle.resume_trainer_battle_from_response(player, {"name": "Giovanni"},
		_snapshot(armored), &"rocket_hideout")
	assert(ok and not battle._can_use_bag_in_current_battle())
	assert(battle.battle_state.get_active_player_pokemon("p2").species == "Mewtwo")
	assert(battle.enemy_sprite_box._showing_story_armor == armored)
	assert(not battle.player_sprite_box._showing_story_armor)

func _capture(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	for frame in 4:
		await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK)

func _check_intro() -> void:
	var intro = load("res://scenes/battle/battle.tscn").instantiate()
	intro.set_script(load("res://tests/fixtures/trainer_3d_summon_probe.gd"))
	root.add_child(intro)
	_use_offline_previews(intro)
	intro.lead_response = _snapshot(true)
	intro.run_setup(player, _snapshot(true))
	await process_frame
	assert(intro.waiting_for_leads)
	intro.choose_leads.emit()
	var deadline := Time.get_ticks_msec() + 15000
	while not intro.setup_finished and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(intro.setup_finished and intro.battle_actions_ready)
	assert(intro.enemy_sprite_box._showing_story_armor)
	assert(not intro.player_sprite_box._showing_story_armor)
	assert(intro.animation_router.model_presenter.story_mewtwo_armor)
	intro.queue_free()
	await process_frame
	print("PASS story armor on initial lead")

func _use_offline_previews(scene: Node) -> void:
	for layer in [scene.player_team_preview_layer, scene.enemy_team_preview_layer]:
		layer.sprite_loader.free()
		layer.sprite_loader = load("res://tests/fixtures/offline_preview_sprite_loader.gd").new()

func _run() -> void:
	var sprites = root.get_node("WebPokemonSpriteService")
	sprites.set_script(OfflineSprites)
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		output = args[1]
	assert(not Armor.enabled({}))
	assert(not Armor.enabled({"battleOptions": {"storyMewtwoArmor": true, "teamPreview": true}}))
	assert(not Armor.enabled({"battleOptions": {"storyMewtwoArmor": "true"}}))
	assert(not Armor.enabled({"battleOptions": {"storyMewtwoArmor": true}, "isRematch": true}))
	var settings = root.get_node("SettingsManager")
	settings._manual_model_catalog_this_session = true
	settings.battle_presentation_mode = "2d"
	settings.battle_animations = true
	settings.battle_3d_camera_motion = false
	settings.battle_3d_arena = "auto"
	settings.battle_ui_layout = "immersive"
	player = load("res://scripts/data/pokemon_factory.gd").create_pokemon_from_backend_payload(
		_snapshot(true).requests.p1.side.pokemon[0])
	await _check_intro()
	battle = load("res://scenes/battle/battle.tscn").instantiate()
	var host = load("res://scenes/battle/battle_screen_host.tscn").instantiate()
	root.add_child(host)
	host.mount(battle)
	battle.child_entered_tree.connect(_watch_break)
	_use_offline_previews(battle)
	await process_frame
	await _resume(true)
	var box = battle.enemy_sprite_box
	await create_timer(0.5).timeout
	var attempts: int = sprites.front_requests
	box.allow_web_sprite_upgrades(true)
	await create_timer(0.6).timeout
	assert(box.single_sprite.sprite_frames.get_frame_texture("idle", 0).resource_path == Armor.FRONT)
	assert(sprites.front_requests == attempts)
	await _capture("story-2d")
	box.web_sprite_upgrades_allowed = false
	await _check_release("2d")
	await _check_resume()
	await _resume(true)
	for entry in [["Mewtwo", "back", false], ["Mewtwo", "front", true], ["Ditto", "front", false]]:
		box.set_single_pokemon_species(entry[0], entry[1], entry[2])
		assert(not box._showing_story_armor)
	await _resume(true)
	await _resume(false)
	assert(box.single_sprite.sprite_frames.get_frame_texture("idle", 0).resource_path != Armor.FRONT)
	print("PASS story armor 2D and ordinary trainer isolation")
	if not args.is_empty():
		await _check_stage(args[0], settings)
	await create_timer(0.7).timeout
	host.queue_free()
	await create_timer(0.5).timeout
	print("STORY_ARMOR_OK")
	quit()

func _check_stage(path: String, settings: Node) -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/model_pair_release_v16_catalog.json"))
	var rows := []
	for asset: Dictionary in catalog.assets:
		if asset.asset_id == "pokemon_3d:mewtwo:base":
			assert(FileAccess.get_sha256(path) == asset.sha256)
			rows = Pair.catalog_entries(asset, path.get_base_dir())
			for row: Dictionary in rows:
				row.pack_path = path
			break
	assert(rows.size() == 2)
	var file := FileAccess.create_temp(FileAccess.WRITE, "story-armor", "json")
	file.store_string(JSON.stringify(rows))
	file.flush()
	settings.battle_3d_catalog_path = file.get_path_absolute()
	settings.battle_presentation_mode = "3d"
	await _resume(true)
	stage = battle.animation_router.model_presenter
	for frame in 1200:
		if stage.active and is_instance_valid(stage._story_armor):
			break
		await process_frame
	assert(stage.active and is_instance_valid(stage._story_armor), stage.reason)
	stage.user_camera_zoom = 1.25
	for frame in 8:
		await process_frame
	var armor: Node3D = stage._story_armor
	assert(armor.get_parent() == stage.actors[1] and armor.is_visible_in_tree())
	assert(stage.identities[0] == "mewtwo" and stage.identities[1] == "mewtwo")
	assert(stage.actors[0].get_child_count(true) + 1 == stage.actors[1].get_child_count(true))
	assert(stage.material_response.copies[1] != null)
	var rig: Skeleton3D = stage.actors[1].find_child("Skeleton3D", true, false)
	for mount: BoneAttachment3D in armor.get_children():
		var target := rig.global_transform * rig.get_bone_global_pose(mount.bone_idx)
		assert(mount.global_transform.is_equal_approx(target), mount.bone_name)
	var helmet: MeshInstance3D = armor.get_child(0).get_child(0)
	var glow: StandardMaterial3D
	for i in helmet.mesh.get_surface_count():
		if helmet.mesh.surface_get_material(i).resource_name == "glow":
			glow = helmet.get_surface_override_material(i)
	assert(glow != null and glow.emission_enabled)
	var initial_energy := glow.emission_energy_multiplier
	await create_timer(0.18).timeout
	assert(not is_equal_approx(initial_energy, glow.emission_energy_multiplier))
	await _capture("story-3d")
	stage.set_substitute_active("p2", true)
	await process_frame
	assert(not armor.is_visible_in_tree())
	stage.set_substitute_active("p2", false)
	await process_frame
	assert(armor.is_visible_in_tree())
	for action in ["physical_attack", "physical_attack_2", "special_attack", "damage"]:
		stage.start_action("p2", action)
		await process_frame
		assert(stage.current_actions[1] == action, action)
		stage.players[1].seek(stage.players[1].current_animation_length * 0.4, true)
		await _capture(action)
		await stage.wait_action("p2")
	settings.battle_3d_camera_motion = true
	await _check_release("3d")
	assert(max_pieces == 13)
	assert(not is_instance_valid(stage._story_armor))
	assert(not is_instance_valid(stage.armor_break_effect))
	settings.battle_3d_camera_motion = false
	await _resume(false)
	await process_frame
	await process_frame
	assert(not is_instance_valid(stage._story_armor))
	await _resume(true)
	await process_frame
	await process_frame
	assert(is_instance_valid(stage._story_armor))
	stage.set_combatant(1, "")
	await process_frame
	await process_frame
	assert(not is_instance_valid(stage._story_armor))
	print("PASS story armor 3D, lighting, attacks, substitute and cleanup")

func _watch_break(node: Node) -> void:
	if node.get_script() != preload("res://scripts/battle/battle_ui/story_armor_break.gd"):
		return
	breaks += 1
	while is_instance_valid(node) and not node.released:
		await process_frame
	if is_instance_valid(node):
		max_pieces = maxi(max_pieces, node.fragments.size())

func _hit(hp: int, target := "p2a: Mewtwo") -> Dictionary:
	return {"type": "damage", "target": target, "previousHp": 200, "maxHp": 200, "hp": hp,
		"previousCondition": "200/200", "condition": "%d/200" % hp}

func _check_release(mode: String) -> void:
	var box = battle.enemy_sprite_box
	var before := breaks
	await battle._render_battle_events([_hit(100)], false, "test", true)
	assert(box._showing_story_armor and breaks == before)
	var hit := _hit(99)
	hit.previousHp = 100
	hit.previousCondition = "100/200"
	await battle._render_battle_events([hit], false, "test")
	await process_frame
	await process_frame
	assert(not box._showing_story_armor and not box.story_mewtwo_armor)
	assert(box.single_sprite.sprite_frames.get_frame_texture("idle", 0).resource_path != Armor.FRONT)
	assert(breaks == before + 1)
	assert(battle.battle_state.get_active_pokemon_current_hp("p2") == 99)
	await _capture("released-" + mode)
	var heal := _hit(170)
	heal.type = "heal"
	await battle._render_battle_events([heal, _hit(55)], false, "test", true)
	assert(not box._showing_story_armor and breaks == before + 1)
	print("PASS one story armor break below half HP in ", mode)

func _check_resume() -> void:
	var before := breaks
	var snapshot := _snapshot(true)
	snapshot.events = [_hit(10, "p1a: Mewtwo"), _hit(20, "p2a: Ditto"), _hit(0), _hit(100)]
	var helper := BattleHpEventHelper.new()
	assert(not Armor.broken_on_resume(snapshot, [], helper))
	snapshot.events.append(_hit(99))
	assert(await battle.resume_trainer_battle_from_response(player, {}, snapshot, &"rocket_hideout"))
	assert(not battle.enemy_sprite_box._showing_story_armor)
	snapshot.events = []
	snapshot.requests.p2.side.pokemon[0].condition = "80/200"
	snapshot.requests.p2.side.pokemon[0].hp = 80
	assert(await battle.resume_trainer_battle_from_response(player, {}, snapshot, &"rocket_hideout"))
	assert(not battle.enemy_sprite_box._showing_story_armor)
	await _resume(true)
	await battle._render_battle_events([_hit(88)], false, "test", true)
	assert(not battle.enemy_sprite_box._showing_story_armor and breaks == before)
	await _resume(true)
	var settings := root.get_node("SettingsManager")
	settings.battle_animations = false
	await battle._render_battle_events([_hit(55)], false, "test")
	assert(not battle.enemy_sprite_box._showing_story_armor and breaks == before)
	settings.battle_animations = true
	await _resume(true)
	await battle._render_battle_events([_hit(60, "p1a: Mewtwo")], false, "test", true)
	assert(battle.enemy_sprite_box._showing_story_armor and breaks == before)
	await _resume(false)
	await battle._render_battle_events([_hit(55)], false, "test")
	assert(not battle.enemy_sprite_box._showing_story_armor and breaks == before)
	print("PASS story armor resume, animation settings and ordinary battle isolation")
