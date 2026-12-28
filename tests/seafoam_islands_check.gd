extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	for floor_id in ["1f", "b1f", "b2f", "b3f", "b4f", "route_20"]:
		var id = "kanto_route_20" if floor_id == "route_20" else "kanto_seafoam_islands_" + floor_id
		var scene = load(loader.scene_for_map(id)).instantiate()
		if floor_id != "route_20":
			var pokemon = scene.get_node("Entities/Pokemon")
			var ambient_count := 0
			for mon in pokemon.get_children():
				if mon.get("boss_definition") != null:
					_check(floor_id == "b4f" and mon.boss_definition.boss_id == "articuno", id + " weekly boss")
					continue
				ambient_count += 1
				_check(mon.overworld_pokemon_id == id + "_" + mon.species_id, id + " species binding")
				mon.overworld_pokemon_id = "" # Keep the scene check offline.
			_check(ambient_count == 4, id + " overworld population")
			if floor_id == "b4f":
				var boss = pokemon.get_node("ArticunoWeeklyBoss")
				boss._apply_boss_definition()
				_check(boss.species_id == "articuno" and boss.movement_behavior == "idle", "Articuno remains on the island")
				_check(FollowerSpriteService.get_sprite_frames("articuno", false) != null, "Articuno sprite")
				var boss_catalog := "account-service/data/weekly_bosses/catalog.json"
				var backend := ProjectSettings.globalize_path("res://../backend/")
				if not FileAccess.file_exists(backend.path_join(boss_catalog)):
					backend = ProjectSettings.globalize_path("res://../pokemon-aether-backend/")
				var weekly: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(backend.path_join(boss_catalog)))
				var expected := Vector2.INF
				for entry in weekly.bosses:
					if entry.bossId == boss.boss_definition.boss_id and entry.mapId == id:
						expected = Vector2(entry.position.x, entry.position.y)
				_check(boss.position == expected, "Articuno matches the account reservation position")
			var trainers = scene.get_node("Entities/NPCs")
			var names = {"b1f": "finn", "b2f": "liv", "b3f": "nils"}
			if names.has(floor_id):
				var trainer = trainers.get_child(0)
				_check(trainer.trainer_id == id + "_" + names[floor_id] and trainer.npc_id == trainer.trainer_id
					and trainer.dialogue_id == trainer.trainer_id + "_intro" and trainer.sight_range_tiles > 0,
					id + " battle and dialogue binding")
				trainer.npc_metadata_loaded = true
		root.add_child(scene)
		maps[scene.scene_file_path] = scene
		var player = load("res://scenes/player.tscn").instantiate()
		player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
		player.name = "Probe"
		scene.get_node("Entities/Players").add_child(player)
		player.refresh_map_layers()
		if floor_id != "route_20":
			_check(player._is_cave_encounter_map(), id + " cave step detection")
			var methods := {"cave": 0.07}
			if floor_id != "1f":
				methods.merge({"surf": 0.1, "old_rod": 1.0, "good_rod": 1.0, "super_rod": 1.0})
			for method in methods:
				var encounter := MapEncounterProvider.resolve_wild_encounter(scene, player.global_position, method)
				_check(encounter.available and encounter.area_id == id and encounter.encounter_type == method
					and is_equal_approx(encounter.chance, methods[method]), id + " " + method + " encounters")
		if floor_id == "b2f":
			for x in range(27, 45):
				_check(player.can_move_to(Vector2(x * 32 + 16, 688)), "bridge deck")
		if floor_id == "b4f":
			var water = player.water_tilemap.get_used_cells()[0]
			var center = Vector2(water * 32) + Vector2(16, 16)
			_check(not player.can_move_to(center), "lake requires Surf")
			player.surf_activity_active = true
			_check(player.can_move_to(center), "Surf on lake")
			player.surf_activity_active = false
	var count := 0
	for scene in maps.values():
		for trigger in scene.get_node("Exits").get_children():
			if not trigger.transition_id.contains("seafoam"):
				continue
			count += 1
			var dest = maps[trigger.target_scene_path]
			var spawn = dest.get_node("Spawns/" + trigger.target_spawn_name)
			var probe = dest.get_node("Entities/Players/Probe")
			_check(probe.can_move_to(spawn.position), trigger.transition_id + " arrival")
			for other in dest.get_node("Exits").get_children():
				_check(not probe.overlaps_exit_at(other, spawn.position), trigger.transition_id + " return overlap")
			var entry = catalog.transitions[trigger.transition_id]
			_check(entry.sourceMapId == scene.map_id and entry.destinationAreaId == dest.map_id, trigger.transition_id)
			var hitbox = trigger.get_node("CollisionShape2D")
			# Some exits have an offset hitbox and others use a small inset.
			var width = roundi(hitbox.shape.size.x / 32.0) * 32
			for offset in range(16, width, 32):
				var tile = Vector2(hitbox.position.x + trigger.position.x + offset - width * 0.5, trigger.position.y)
				_check(trigger.contains_world_position(tile) and scene.get_node("Entities/Players/Probe").can_move_to(tile), trigger.transition_id + " entry")
	_check(count == 20, "expected twenty transitions")
	for scene in maps.values():
		scene.free()
	print("SEAFOAM_ISLANDS ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
