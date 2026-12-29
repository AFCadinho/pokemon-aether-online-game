extends SceneTree
## Real battle host wires encounter kind to the 3D arena selection.
const Arenas = preload("res://scripts/battle/arenas/arena_catalog.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var settings = root.get_node("SettingsManager")
	var old_mode: String = settings.battle_presentation_mode
	# Full 3D owns terrain arenas; 2.5D intentionally uses the classic sprite stage.
	settings.battle_presentation_mode = "3d"
	var battle = load("res://scenes/battle/battle.tscn").instantiate()
	var host = load("res://scenes/battle/battle_screen_host.tscn").instantiate()
	root.add_child(host)
	host.mount(battle)
	await process_frame
	var presenter = battle.animation_router.model_presenter
	assert(presenter != null)
	var player := Pokemon.new("Dragonite", 100)
	var enemy := Pokemon.new("Roaring Moon", 100)
	for example in [
		[battle.BattleType.TRAINER, &"indigo_plateau_lorelei", "trainer", "indigo_plateau_lorelei"],
		[battle.BattleType.TRAINER, &"indigo_plateau_bruno", "trainer", "indigo_plateau_bruno"],
		[battle.BattleType.TRAINER, &"indigo_plateau_agatha", "trainer", "indigo_plateau_agatha"],
		[battle.BattleType.TRAINER, &"indigo_plateau_lance", "trainer", "indigo_plateau_lance"],
		[battle.BattleType.TRAINER, &"indigo_plateau_champion", "trainer", "indigo_plateau_champion"],
		[battle.BattleType.TRAINER, &"cinnabar_gym", "trainer", "cinnabar_gym"],
		[battle.BattleType.TRAINER, &"viridian_city_gym", "trainer", "viridian_city_gym"],
		[battle.BattleType.TRAINER, &"viridian_city_gym_b1f", "trainer", "viridian_city_gym_b1f"],
		[battle.BattleType.WILD, &"victory_road", "wild", "victory_road"],
		[battle.BattleType.TRAINER, &"victory_road", "trainer", "victory_road"],
		[battle.BattleType.TRAINER, &"pokemon_league_approach", "trainer", "pokemon_league_approach"],
		[battle.BattleType.TRAINER, &"celadon_battle_stadium", "trainer", "celadon_battle_stadium"],
		[battle.BattleType.TRAINER, &"celadon_game_corner", "trainer", "celadon_game_corner"],
		[battle.BattleType.TRAINER, &"celadon_gym", "trainer", "celadon_gym"],
		[battle.BattleType.WILD, &"celadon_game_corner", "wild", "celadon_game_corner"],
		[battle.BattleType.WILD, &"celadon_gym", "wild", "celadon_gym"],
		[battle.BattleType.WILD, &"seafoam_islands", "wild", "seafoam_islands"],
		[battle.BattleType.WILD, &"seafoam_islands_water", "wild", "seafoam_islands_water"],
		[battle.BattleType.WILD, &"sevii_icefall_water", "wild", "sevii_icefall_water"],
		[battle.BattleType.TRAINER, &"sevii_trainer_tower_9f", "trainer", "sevii_trainer_tower_9f"],
		[battle.BattleType.TRAINER, &"pokemon_mansion", "trainer", "pokemon_mansion"],
		[battle.BattleType.WILD, &"pokemon_mansion", "wild", "pokemon_mansion"],
		[battle.BattleType.WILD, &"pokemon_tower", "wild", "pokemon_tower"],
		[battle.BattleType.TRAINER, &"pokemon_tower", "trainer", "pokemon_tower"],
		[battle.BattleType.WILD, &"rocket_hideout", "wild", "rocket_hideout"],
		[battle.BattleType.TRAINER, &"rocket_hideout", "trainer", "rocket_hideout"],
		[battle.BattleType.TRAINER, &"saffron_gym", "trainer", "saffron_gym"],
		[battle.BattleType.TRAINER, &"silph_co", "trainer", "silph_co"],
		[battle.BattleType.WILD, &"route_1", "wild", "forest"],
		[battle.BattleType.WILD, &"route_24_water", "wild", "sea"],
		[battle.BattleType.WILD, &"cave", "wild", "cave"],
		[battle.BattleType.TRAINER, &"route_1", "trainer", "route_1"],
		[battle.BattleType.TRAINER, &"pewter_city_gym", "trainer", "pewter_city_gym"],
		[battle.BattleType.TRAINER, &"cerulean_city_gym", "trainer", "cerulean_city_gym"],
	]:
		if example[3] == "route_1":
			# An empty stage prepared before the response must not keep the
			# previous grassfield when the trainer's map is known.
			var prewarmed := SubViewport.new()
			presenter.add_child(prewarmed)
			presenter.viewport = prewarmed
			presenter.arena_id = "forest"
		battle._prepare_battle_setup(example[0], player, enemy, example[1])
		if example[3] == "route_1":
			assert(presenter.viewport == null, "prewarmed arena is replaced")
		assert(presenter.battle_kind == example[2])
		assert(battle.active_battle_environment_id == example[1])
		if str(example[1]).begins_with("sevii_"):
			var profile := preload("res://scripts/battle/battle_environment_catalog.gd").get_profile(example[1])
			assert(battle.battle_background.texture == profile.background_texture)
			assert(battle.battle_background.material is ShaderMaterial)
			assert(battle.battle_background.material != profile.background_material)
		assert(presenter._requested_arena() == example[3])
	battle.pvp_room_code = "test-room"
	battle._prepare_battle_setup(battle.BattleType.TRAINER, player, enemy, &"pvp_stadium")
	assert(presenter.battle_kind == "pvp")
	assert(presenter._requested_arena() == "stadium")
	battle._prepare_battle_setup(battle.BattleType.TRAINER, player, enemy, &"celadon_battle_stadium")
	assert(presenter.battle_kind == "pvp")
	assert(presenter._requested_arena() == "celadon_battle_stadium")
	assert(Arenas.resolve("auto", &"route_1", "wild") == "forest")
	var model_catalog := OS.get_environment("POKEAETHER_ARENA_KIND_CATALOG")
	if model_catalog != "":
		var old_catalog: String = settings.battle_3d_catalog_path
		var old_forest: String = settings.battle_3d_forest_manifest
		var old_manual: bool = settings._manual_model_catalog_this_session
		settings.battle_3d_catalog_path = model_catalog
		settings.battle_3d_forest_manifest = OS.get_environment("POKEAETHER_FOREST_MANIFEST")
		settings._manual_model_catalog_this_session = true
		settings.battle_presentation_mode = "3d"
		battle.pvp_room_code = ""
		for example in [
			[battle.BattleType.WILD, &"route_1", "forest"],
			[battle.BattleType.TRAINER, &"route_1", "route_1"],
			[battle.BattleType.WILD, &"route_24_water", "sea"],
			[battle.BattleType.WILD, &"cave", "cave"],
			[battle.BattleType.TRAINER, &"pewter_city_gym", "pewter_city_gym"],
		]:
			battle._prepare_battle_setup(example[0], player, enemy, example[1])
			presenter.set_combatant(0, "Dragonite")
			presenter.set_combatant(1, "Roaring Moon")
			for frame in 2000:
				await process_frame
				if presenter.active and presenter.arena_id == example[2]:
					break
			assert(presenter.active and presenter.arena_id == example[2], presenter.arena_problem)
			var capture := OS.get_environment("POKEAETHER_ARENA_KIND_CAPTURE")
			if capture != "":
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(capture + "-" + example[2] + ".png") == OK)
		settings.battle_3d_catalog_path = old_catalog
		settings.battle_3d_forest_manifest = old_forest
		settings._manual_model_catalog_this_session = old_manual
	host.release()
	await process_frame
	host.free()
	settings.battle_presentation_mode = old_mode
	print("BATTLE_ARENA_KIND_INTEGRATION_OK")
	quit()
