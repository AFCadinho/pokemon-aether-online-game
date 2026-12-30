extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	var lab: Node
	for id in ["kanto_cinnabar_island", "kanto_cinnabar_lab"]:
		var scene = load(loader.scene_for_map(id)).instantiate()
		if id == "kanto_cinnabar_lab":
			lab = scene
		# Keep this physics check offline when overworld Pokémon enter the tree.
		for actor in scene.get_node("Entities/Pokemon").get_children():
			root.get_node("OverworldPokemonMetadataService").overworld_pokemon_metadata_cache[actor.overworld_pokemon_id] = {"success": true, "metadata": {}}
		root.add_child(scene)
		maps[scene.scene_file_path] = scene
		var player = load("res://scenes/player.tscn").instantiate()
		player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
		player.name = "Probe"
		scene.get_node("Entities/Players").add_child(player)
		player.refresh_map_layers()
	var count := 0
	for scene in maps.values():
		var player = scene.get_node("Entities/Players/Probe")
		for trigger in scene.get_node("Exits").get_children():
			if not maps.has(trigger.target_scene_path):
				continue
			count += 1
			var dest = maps[trigger.target_scene_path]
			var spawn = dest.get_node("Spawns/" + trigger.target_spawn_name)
			var probe = dest.get_node("Entities/Players/Probe")
			_check(probe.can_move_to(spawn.position), trigger.transition_id + " arrival")
			for other in dest.get_node("Exits").get_children():
				_check(not probe.overlaps_exit_at(other, spawn.position), trigger.transition_id + " retrigger")
			var entry = catalog.transitions[trigger.transition_id]
			_check(entry.sourceMapId == scene.map_id and entry.destinationAreaId == dest.map_id, trigger.transition_id)
			_check(entry.destination.spawnMarker == spawn.name, trigger.transition_id + " marker")
			var point: Dictionary = entry.destination.position
			_check(spawn.position == Vector2(point.x, point.y), trigger.transition_id + " server landing")
			var width := roundi(trigger.get_node("CollisionShape2D").shape.size.x / 32.0) * 32
			for offset in range(16, width, 32):
				var tile = trigger.position + Vector2(offset - width * 0.5, 0)
				_check(player.overlaps_exit_at(trigger, tile) and player.can_move_to(tile), trigger.transition_id + " entry")
		if scene.map_id == "kanto_cinnabar_island":
			var doors = scene.get_node("MapDoors")
			doors.prepare_player_arrival("FromPokemonLab")
			var door = doors.doors["Door71"]
			_check(door.arrival_open and not door.pieces.is_empty(), "Lab door opens on return")
			var entryway := scene.get_node("Exits/ToPokemonLab") as Node2D
			_check(door.activation_rect.has_point(door.to_local(entryway.global_position)), "Door activation covers its entrance")
			var landing := scene.get_node("Spawns/FromPokemonLab") as Marker2D
			for y in range(int(entryway.position.y), int(landing.position.y) + 1, 32):
				_check(player.can_move_to(Vector2(entryway.position.x, y)), "clear PokemonLab approach")
	_check(count == 2, "Only the island door uses server transitions")
	for scene in maps.values():
		if scene != lab:
			scene.free()
	await _check_lab(lab)
	lab.free()
	print("CINNABAR_LAB ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _check_lab(lab: Node) -> void:
	var validator = load("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
	var tileset := "res://generated/tiled_visuals/cinnabar_lab/cinnabar_lab.visual.tileset.tres"
	_check(validator.validate(lab.get_node("Visual"), tileset).is_empty(), "Combined atlas")
	var player = lab.get_node("Entities/Players/Probe")
	player.name = "Player"
	player.add_to_group("player")
	root.get_node("GameState").current_map = lab
	player.position = lab.get_node("Spawns/FromCinnabarIsland").position
	await _check_residents(lab, player)
	var mask = lab.get_node("FloorVisibilityMask")
	_check(mask.floor_regions.size() == 4 and mask.follow_player_floor and mask.constrain_camera_to_active_floor, "Four camera regions")
	var doors := lab.get_node("FloorTransitions")
	_check(doors.get_child_count() == 6, "Three pairs of internal doors")
	await process_frame
	for room in ["Lounge", "ResearchRoom", "ExperimentRoom"]:
		var key := StringName(room.to_snake_case())
		var inside = lab.get_node("Spawns/" + room + "Entrance")
		var outside = lab.get_node("Spawns/From" + room)
		var enter = doors.get_node("To" + room)
		var leave = doors.get_node("ReturnFrom" + room)
		for lane in [0, -1, 1]:
			await _walk_through(player, enter, inside, 0)
			_check_view(lab, player, mask, key)
			await _walk_through(player, leave, outside, lane)
			_check_view(lab, player, mask, &"entrance")
		# A login can place the player in any room without firing a door.
		player.position = inside.position
		await process_frame
		await process_frame
		_check_view(lab, player, mask, key)
		player.position = outside.position
		await process_frame
		await process_frame
	root.get_node("GameState").current_map = null


func _check_residents(lab: Node, player: Node2D) -> void:
	var reserved := {}
	for spawn in lab.get_node("Spawns").get_children():
		reserved[spawn.position] = spawn.name
	var species := {}
	var regions: Dictionary = lab.get_node("FloorVisibilityMask").floor_regions
	var occupied_rooms := {}
	var residents := lab.get_node("Entities/NPCs").get_children()
	residents.append_array(lab.get_node("Entities/Pokemon").get_children())
	for actor in residents:
		if actor.get("species_id") != null:
			species[actor.species_id] = true
			_check(not actor.overworld_pokemon_id.is_empty() and not actor.dialogue_id.is_empty(), actor.name + " interaction")
			for room in regions:
				if regions[room].has_point(actor.position):
					occupied_rooms[room] = true
		else:
			_check(not actor.npc_id.is_empty(), actor.name + " identity")
		_check(actor.npc_sprite_frames != null, actor.name + " sprite")
		var axis := Vector2.RIGHT if actor.movement_behavior == "pace_horizontal" else Vector2.DOWN
		var radius: int = 0 if actor.movement_behavior == "idle" else actor.movement_tiles
		for offset in range(-radius, radius + 1):
			var point: Vector2 = actor.position + axis * 32 * offset
			_check(not reserved.has(point), actor.name + " avoids other residents and spawns")
			reserved[point] = actor.name
	_check(occupied_rooms.size() == regions.size(), "Overworld Pokémon in every room")
	_check(species.has_all(["omanyte", "kabuto", "aerodactyl"]), "Kanto fossil exhibits")

	var guide = lab.get_node("Entities/NPCs/GuideLeo")
	var npcs = root.get_node("NpcMetadataService")
	var dialogues = root.get_node("DialogueMetadataService")
	var key: String = npcs._get_cache_key(npcs._get_http_locale(), guide.npc_id)
	npcs.npc_metadata_cache[key] = {"success": true, "metadata": {"dialogueId": guide.dialogue_id}}
	key = dialogues._get_cache_key(dialogues._get_http_locale(), guide.dialogue_id)
	dialogues.dialogue_metadata_cache[key] = {"success": true, "metadata": {"lines": ["Welcome"]}}
	var start := player.position
	player.position = guide.position + Vector2.DOWN * 96
	player.last_direction = Vector2.UP
	for frame in range(3):
		await physics_frame
	_check(guide.player_nearby and guide._is_player_facing_npc(player), "Speak to Leo across the front desk")
	player.position = start


func _walk_through(player: Node2D, door: Area2D, landing: Marker2D, lane: int) -> void:
	var point := door.position + Vector2(lane * 32, 0)
	_check(player.overlaps_exit_at(door, point), str(door.name) + " trigger width")
	player.position = point
	for frame in range(5):
		await physics_frame
	_check(player.position == landing.position and player.target_position == landing.position, str(door.name) + " arrival")
	_check(not player.is_moving and not door.is_transitioning, str(door.name) + " movement released")


func _check_view(lab: Node, player: Node, mask: Node, key: StringName) -> void:
	_check(mask.active_floor == key, "Room selected " + str(key))
	var label := "Cinnabar Pokémon Lab - " + str(key).capitalize()
	_check(lab.get_map_display_name() == label, label)
	var camera := player.get_node("Camera2D") as Camera2D
	var center := Vector2(camera.limit_left + camera.limit_right, camera.limit_top + camera.limit_bottom) / 2.0
	_check(center.is_equal_approx(mask.floor_regions[key].get_center()), label + " camera")
	for room in mask.floor_regions:
		var hidden := false
		for side in ["Top", "Bottom", "Left", "Right"]:
			hidden = hidden or Geometry2D.is_point_in_polygon(mask.floor_regions[room].get_center(), mask.get_node(side).polygon)
		_check(hidden == (room != key), label + " visibility of " + str(room))


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
