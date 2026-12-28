extends SceneTree

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	var previous_map = game_state.current_map
	for floor_number in [1, 2, 3]:
		var path := "res://scenes/overworld/kanto/caves/victory_road/%df.tscn" % floor_number
		var floor_map = load(path).instantiate()
		_check_population(floor_map, floor_number)
		root.add_child(floor_map)
		game_state.current_map = floor_map
		var deck = floor_map.get_node("Visual/BridgeDeck")
		var stairs = floor_map.get_node("Visual/stairs")
		_check(deck.z_index > stairs.z_index and not deck.z_as_relative, path + " deck depth")
		for bridge: Rect2i in floor_map.bridges:
			var vertical := bridge.size.y > bridge.size.x
			var across := Vector2i.RIGHT if vertical else Vector2i.DOWN
			var along := Vector2i.DOWN if vertical else Vector2i.RIGHT
			for opening: Rect2i in floor_map.underpasses:
				if not bridge.encloses(opening):
					continue
				var crossing := opening.get_center()
				_check(deck.get_cell_source_id(crossing) != -1, "bridge art at crossing")
				_check(floor_map.bridge_step_level(_center(crossing), _center(crossing + across), false) < 0,
					"deck rail blocks sideways movement")
				_check(floor_map.bridge_step_level(_center(crossing), _center(crossing + along), false) == 0,
					"deck continues over crossing")
				_check(floor_map.bridge_step_level(_center(crossing), _center(crossing + along), true) == 1,
					"turning below the bridge preserves height")
				_check(floor_map.bridge_step_level(_center(crossing - 2 * across), _center(crossing - across), false) == 1,
					"side entry selects lower path")
				_check(floor_map.bridge_step_level(_center(crossing + across), _center(crossing + 2 * across), true) == 0,
					"leaving tunnel clears height")
				var remote = load("res://scripts/world/remote_player_avatar.gd").new()
				var follower := PokemonFollower.new()
				remote.last_direction = Vector2(across)
				for below in [false, true]:
					remote.presence_state = {"movement": {"underBridge": below}}
					remote.global_position = _center(crossing)
					follower.setup(remote)
					for actor in [remote, follower]:
						var z: int = floor_map.get_actor_sort_z_floor_for_actor(_center(crossing), actor)
						_check((z < deck.z_index) == below, "separate actor height at the same coordinates")
				remote.presence_state = {"movement": {}}
				for i in range(1, 3):
					remote.global_position = _center(crossing + across * i)
					follower._update_position_history()
					follower.global_position = _center(crossing + across * (i - 2))
				_check(follower.is_under_bridge(), "follower retains height two steps behind")
				follower.free()
				remote.free()
		game_state.current_map = previous_map
		floor_map.free()
	print("Victory Road bridge checks finished")
	quit(1 if failed else 0)


func _check_population(scene: Node, floor_number: int) -> void:
	var area := "kanto_victory_road_%df" % floor_number
	var method: String = scene.get_step_encounter_type()
	var encounter := MapEncounterProvider.resolve_wild_encounter(scene, Vector2.ZERO, method)
	_check(method == "cave" and encounter.available and encounter.area_id == area
		and is_equal_approx(encounter.chance, 0.07), area + " wild encounter binding")
	var trainers := 0
	var visitors := 0
	for npc in scene.get_node("Entities/NPCs").get_children():
		var key := area + "_" + str(npc.name).to_lower()
		_check(npc.npc_id == key and npc.npc_sprite_frames != null, key + " NPC identity")
		if npc.get("trainer_id") != null:
			trainers += 1
			_check(npc.trainer_id == key and npc.dialogue_id == key + "_intro"
				and npc.sight_range_tiles > 0 and not npc.portrait_id.is_empty(), key + " trainer")
		else:
			visitors += 1
			_check(npc.dialogue_id == key + "_default", key + " dialogue")
		npc.npc_metadata_loaded = true
	_check(trainers == (3 if floor_number == 3 else 2) and visitors == (2 if floor_number == 3 else 1),
		area + " trainer and visitor counts")
	var pokemon := scene.get_node("Entities/Pokemon")
	var ambient_count := 0
	for mon in pokemon.get_children():
		if mon.get("boss_definition") != null:
			_check(floor_number == 2 and mon.boss_definition.boss_id == "moltres", area + " weekly boss")
			continue
		ambient_count += 1
		_check(mon.overworld_pokemon_id == area + "_" + mon.species_id, area + " " + mon.species_id)
		_check(FollowerSpriteService.get_sprite_frames(mon.species_id, false) != null, mon.species_id + " sprite")
		mon.overworld_pokemon_id = "" # Avoid network metadata in this scene test.
	_check(ambient_count == (6 if floor_number == 1 else 8), area + " overworld population")
	if floor_number == 2:
		var boss = pokemon.get_node("MoltresWeeklyBoss")
		boss._apply_boss_definition()
		_check(boss.species_id == "moltres" and boss.movement_behavior == "idle", "Moltres remains stationary")
		_check(FollowerSpriteService.get_sprite_frames("moltres", false) != null, "Moltres sprite")
		var boss_catalog := "account-service/data/weekly_bosses/catalog.json"
		var backend := ProjectSettings.globalize_path("res://../backend/")
		if not FileAccess.file_exists(backend.path_join(boss_catalog)):
			backend = ProjectSettings.globalize_path("res://../pokemon-aether-backend/")
		var weekly: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(backend.path_join(boss_catalog)))
		var expected := Vector2.INF
		for entry in weekly.bosses:
			if entry.bossId == boss.boss_definition.boss_id and entry.mapId == area:
				expected = Vector2(entry.position.x, entry.position.y)
		_check(boss.position == expected, "Moltres matches the account reservation position")


func _center(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 32 + Vector2(16, 16)


func _check(condition: bool, label: String) -> void:
	if not condition:
		failed = true
		printerr("FAIL ", label)
