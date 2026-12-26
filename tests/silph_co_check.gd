extends SceneTree

const DIRECTORY := "res://scenes/overworld/kanto/towns/saffron_city/"
const CABIN := DIRECTORY + "silph_co_elevator.tscn"
const CITY := DIRECTORY + "saffron_city.tscn"
const MODULES := preload("res://scripts/services/web_asset_module_service.gd")
const VALIDATOR := preload("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd")
var maps := {}
var failed := false


func _init() -> void:
	_run.call_deferred()


func _cache_quest_npc(id: String, markers: Array) -> void:
	var service := root.get_node("NpcMetadataService")
	var key: String = service.call("_get_cache_key", service.call("_get_http_locale"), id)
	service.npc_metadata_cache[key] = {"success": true, "metadata": {
		"id": id, "name": id, "questMarkers": markers,
	}}


func _run() -> void:
	_cache_quest_npc("kanto_lavender_fuji_helper", [])
	_cache_quest_npc("kanto_silph_co_7f_gary", [])
	_cache_quest_npc("kanto_silph_co_7f_caretaker", [
		{"questId": "silph_lapras", "statuses": ["available"], "visibilityQuestId": "silph_rival"},
		{"questId": "silph_lapras", "stepId": "receive_lapras", "statuses": ["active"]},
	])
	_cache_quest_npc("kanto_silph_co_5f_grunt", [{"questId": "silph_under_occupation", "stepId": "secure_key", "statuses": ["active"]}])
	for guard in ["west", "east"]:
		_cache_quest_npc("kanto_silph_co_11f_guard_" + guard, [{"questId": "silph_showdown", "stepId": "clear_guards", "statuses": ["active"]}])
	_cache_quest_npc("kanto_silph_co_11f_giovanni", [{"questId": "silph_showdown", "stepId": "defeat_giovanni", "statuses": ["active"]}])
	_cache_quest_npc("kanto_lavender_mr_fuji", [{"questId": "fuji_z_power", "statuses": ["active"]}])
	_cache_quest_npc("kanto_silph_co_11f_president", [
		{"questId": "silph_finale", "stepId": "master_ball", "statuses": ["active"]},
	])
	_cache_quest_npc("kanto_silph_co_11f_future_self", [
		{"questId": "silph_finale", "stepId": "farewell", "statuses": ["active"]},
		{"questId": "fuji_z_power", "stepId": "return_to_silph", "statuses": ["active"]},
		{"questId": "silph_bond", "stepId": "guard", "statuses": ["active"]},
		{"questId": "silph_bond", "stepId": "strike", "statuses": ["active"]},
	])
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var paths := [CITY, CABIN]
	for floor_number in range(1, 12):
		paths.append(DIRECTORY + "silph_co_%df.tscn" % floor_number)
	for path: String in paths:
		var map := (load(path) as PackedScene).instantiate()
		maps[path] = map
		if path == CITY:
			continue
		var slug := path.get_file().get_basename()
		var base := "res://generated/tiled_visuals/%s/%s.visual" % [slug, slug]
		_check(map.get_node("Visual").scene_file_path == base + ".tscn", slug + " Tiled scene")
		var errors := VALIDATOR.new().validate(map.get_node("Visual"), base + ".tileset.tres")
		_check(errors.is_empty(), slug + " atlas " + str(errors))
		_check(MODULES.module_for_scene(path) == MODULES.EXTENDED_MODULE_NAME, slug + " browser pack")
		_check(catalog.areas[map.map_id].locationGroupId == "kanto_silph_co", slug + " world group")
		_check(map.lighting_profile == "indoor" and map.weather_profile == "disabled", slug + " interior")

	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	var body := player.get_node("DetectionShape") as CollisionShape2D
	var pads := 0
	var seen := {}
	for map: Node in maps.values():
		var painted := {}
		if map != maps[CITY] and map != maps[CABIN] and map.map_id != "kanto_silph_co_1f":
			var detail := map.get_node("Visual/GroundDetail") as TileMapLayer
			for tile in detail.get_used_cells():
				if detail.get_cell_atlas_coords(tile) != Vector2i.ZERO:
					continue
				var atlas := detail.tile_set.get_source(detail.get_cell_source_id(tile)) as TileSetAtlasSource
				if atlas and atlas.texture.resource_path.contains("compact_source_5865_"):
					painted[tile] = true
		for door: Area2D in map.get_node("Exits").get_children():
			if map == maps[CITY] and door.name != &"ToSilphCo":
				continue
			var id: String = door.transition_id
			_check(door.is_teleport_pad() == str(door.name).begins_with("Pad"), id + " warp effect")
			_check(not seen.has(id) and catalog.transitions.has(id), id + " registered once")
			seen[id] = true
			if id == "kanto_silph_co_11f__sabrina_rescue":
				_check(not door.monitoring and not door.automatic_transition, "Manual rescue")
				_check(door.target_scene_path.ends_with("/mr_fuji_house.tscn") and
					catalog.transitions[id].destination.spawnMarker == "FromLavenderTown", "Fuji destination")
				continue
			var target: Node = maps[door.target_scene_path]
			var spawn := target.get_node("Spawns/" + door.target_spawn_name) as Marker2D
			var entry: Dictionary = catalog.transitions[id]
			_check(entry.sourceMapId == map.map_id and entry.destination.mapId == target.map_id, id + " areas")
			_check(entry.destination.spawnMarker == spawn.name, id + " marker")
			_check(entry.destination.position == {"x": spawn.position.x, "y": spawn.position.y}, id + " coordinates")
			for other in target.get_node("Exits").get_children():
				var trigger := other.get_node_or_null("CollisionShape2D") as CollisionShape2D
				if trigger:
					var arrival := Transform2D(0.0, spawn.position) * body.transform
					_check(not body.shape.collide(arrival, trigger.shape, other.transform * trigger.transform), id + " safe landing")
			if str(door.name).begins_with("RideTo"):
				_check(not door.monitoring and door.get_child_count() == 0, id + " manual travel")
				continue
			_check(door.is_connected("body_entered", Callable(door, "_on_body_entered")), id + " entry")
			if map != maps[CITY] and map != maps[CABIN] and not str(door.name).begins_with("Pad"):
				_check(door.has_node("DoorTransitionHint"), id + " arrow present")
				if not door.has_node("DoorTransitionHint"):
					continue
				var hint := door.get_node("DoorTransitionHint").duplicate() as Node2D
				root.add_child(hint)
				_check(hint.position == Vector2.ZERO, id + " arrow aligned with exit")
				var top := map.get_node("Visual/ObjectsTop") as TileMapLayer
				if top.get_cell_source_id(top.local_to_map(door.position)) != -1:
					_check(not hint.z_as_relative and hint.z_index > top.z_index, id + " arrow above tiles")
				if target != maps[CITY] and target != maps[CABIN]:
					var return_exit := target.get_node("Exits/To" + str(spawn.name).trim_prefix("From")) as Area2D
					var direction := "right" if spawn.position.x > return_exit.position.x else "left"
					_check(door._resolve_arrival_facing_direction(player) == direction, id + " face away from stairs")
					var approach := map.get_node("Spawns/From" + str(door.name).trim_prefix("To")) as Marker2D
					_check(hint.get_flow_vector() == approach.position.direction_to(door.position), id + " arrow toward stairs")
				hint.free()
			if str(door.name).begins_with("Pad"):
				pads += 1
				var layer := map.get_node("Visual/GroundDetail") as TileMapLayer
				var cell := layer.local_to_map(door.position)
				_check(painted.erase(cell), id + " unique painted pad")
				var shape := door.get_node("CollisionShape2D") as CollisionShape2D
				var standing := Transform2D(0.0, layer.map_to_local(cell)) * body.transform
				_check(door.can_trigger_automatically() and door.monitoring and not shape.disabled
					and (door.collision_mask & player.collision_layer) != 0
					and body.shape.collide(standing, shape.shape, door.transform * shape.transform),
					id + " stepping on the panel triggers travel")
				var reverse := target.get_node("Exits/" + str(spawn.name).trim_prefix("From"))
				_check(reverse.target_scene_path == map.scene_file_path and reverse.target_spawn_name == "From" + str(door.name), id + " reciprocal pad")
				var facing := {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}
				_check(facing.get(door._resolve_arrival_facing_direction(player)) == reverse.position.direction_to(spawn.position),
					id + " face away from the return panel")
				_check(spawn.position.distance_to(reverse.position) == 32.0, id + " one step from return pad")
		_check(painted.is_empty(), map.map_id + " every painted panel has an exit")
	_check(pads == 32 and seen.size() == 88, "All warp panels, stairs, city doors and lift links")
	player.free()
	await _check_lobby()
	await _check_card_key()
	_check_patrols()
	_check_rival()
	await _check_gift_conflict()
	await _check_showdown()
	await process_frame
	await _check_z_gift()
	await _check_cabin(maps[CABIN])
	for map: Node in maps.values():
		map.free()
	print("SILPH_CO ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _check_lobby() -> void:
	var lobby: Node = maps[DIRECTORY + "silph_co_1f.tscn"]
	var service := root.get_node("OverworldPokemonMetadataService")
	var companions := lobby.get_node("Entities/Pokemon")
	for mon in companions.get_children():
		var prefix := "kanto_silph_co_1f_" + str(mon.species_id)
		_check(mon.overworld_pokemon_id == prefix + "_1" and mon.dialogue_id == prefix + "_cry",
			"Lobby companion identity " + prefix)
		service.overworld_pokemon_metadata_cache[mon.overworld_pokemon_id] = {"success": true, "metadata": {}}
	_cache_quest_npc("kanto_silph_co_1f_receptionist", [])
	root.add_child(lobby)
	for actor in lobby.get_node("Entities/NPCs").get_children() + companions.get_children():
		_check(actor.mugshot != null and actor.sprite.sprite_frames != null, "Lobby art " + str(actor.name))
	var desk := lobby.get_node("Entities/NPCs/Receptionist")
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
	player.name = "Player"
	lobby.get_node("Entities/Players").add_child(player)
	player.position = desk.position + Vector2.DOWN * 64
	player._update_sort_z()
	player.last_direction = Vector2.UP
	await physics_frame
	await physics_frame
	_check(desk.player_nearby and desk.nearby_player == player and desk._is_player_facing_npc(player),
		"Talk across the reception counter")
	player.last_direction = Vector2.DOWN
	_check(not desk._is_player_facing_npc(player), "Facing away does not start reception dialogue")
	player.free()
	root.remove_child(lobby)


func _check_card_key() -> void:
	var story := root.get_node("StoryService")
	var floor_five: Node = maps[DIRECTORY + "silph_co_5f.tscn"]
	var key := floor_five.get_node("Entities/Interactables/CardKey")
	var guard := floor_five.get_node("Entities/NPCs/Rocket")
	for number in range(2, 12):
		root.add_child(maps[DIRECTORY + "silph_co_%df.tscn" % number])
	await process_frame
	var nurse := (maps[DIRECTORY + "silph_co_9f.tscn"] as Node).get_node("Entities/NPCs/Staff")
	_check(not nurse.public_service and nurse._build_respawn_point_payload().is_empty(), "9F heal preserves respawn")
	_check(key.sync_position_before_claim and key.item_id == "card-key", "Server checks Card Key location")
	var icon := ItemIconResolver.load_icon(key.item_id)
	_check(icon != null and icon.resource_path == "res://assets/items/icons/CARDKEY.png", "Dedicated Card Key icon")
	if icon != null:
		_check(icon.get_size() == Vector2(48, 48) and icon.get_image().get_pixel(0, 0).a == 0, "Transparent 48px key")
	var steps := ["secure_key", "collect_key"]
	for phase in range(3):
		var progress := []
		for i in steps.size():
			progress.append({"stepId": steps[i], "status": "active" if phase == i else ("completed" if phase > i else "locked")})
		story.apply_story({"revision": int(story.get_revision()) + 1, "quests": [{
			"questId": "free_fighting_dojo", "status": "completed", "steps": [],
		}, {
			"questId": "silph_under_occupation", "status": "completed" if phase == 2 else "active", "steps": progress,
		}]})
		_check(guard.get_node("QuestMarker").visible == (phase == 0), "Card Key guard marker")
		_check(guard.visible == (phase == 0), "Guard before Card Key")
		_check(key.visible == (phase == 1), "Collect Card Key once")
		for number in range(2, 12):
			var level: Node = maps[DIRECTORY + "silph_co_%df.tscn" % number]
			var gate := level.get_node("Entities/Interactables/SecurityDoor")
			var patrol := level.get_node_or_null("Entities/NPCs/Rocket")
			if patrol and patrol != guard:
				_check(patrol.visible and not patrol.has_node("StoryHook"), level.map_id + " optional patrol")
			for x in gate.span.x:
				for y in gate.span.y:
					var point: Vector2 = gate.global_position + Vector2(x, y) * 32
					_check(MapCharacterBlocking.is_position_blocked_by_character(level, point) == (phase < 2 or number == 11),
						level.map_id + " security door " + str(phase))


func _check_rival() -> void:
	var story := root.get_node("StoryService")
	var level: Node = maps[DIRECTORY + "silph_co_7f.tscn"]
	var gary := level.get_node("Entities/NPCs/GaryOak")
	var employee := level.get_node("Entities/NPCs/Caretaker")
	var trigger := level.get_node("StoryTriggers/GaryChallenge")
	_check(trigger._resolve_story_host() == gary, "7F challenge uses Gary")
	for phase in range(4):
		story.apply_story({"revision": int(story.get_revision()) + 1, "quests": [
			{"questId": "free_fighting_dojo", "status": "completed", "steps": []},
			{"questId": "silph_rival", "status": "completed" if phase >= 2 else "active",
				"steps": [{"stepId": "battle_gary", "status": ["inactive", "active", "completed", "completed"][phase]}]},
			{"questId": "silph_lapras", "status": "completed" if phase == 3 else "available", "steps": []},
		]})
		_check(gary.visible == (phase < 2) and trigger._story_step_is_active() == (phase == 1), "Gary guards until defeated")
		_check(employee.visible == (phase >= 2), "Employee remains available independently")
		_check(employee.get_node("QuestMarker").visible == (phase == 2), "Optional Lapras marker after Gary")
		for x in range(1, 6):
			var tile := Vector2(32 * x + 16, 464)
			_check(MapCharacterBlocking.is_position_blocked_by_character(level, tile) == (phase < 2), "Gary guards lane " + str(x))
			var shape := trigger.get_node("CollisionShape2D") as CollisionShape2D
			_check(shape.shape.get_rect().has_point(shape.to_local(tile - Vector2(0, 32))), "Challenge covers lane " + str(x))
		for marker in ["FromPad01", "FromPad02"]:
			var spawn := level.get_node("Spawns/" + marker) as Marker2D
			_check(not MapCharacterBlocking.is_position_blocked_by_character(level, spawn.position), marker + " clear of NPCs")
	var service := root.get_node("PlayerGameStateService")
	var gift := "kanto_silph_co_7f_lapras"
	var location := {"type": "party", "partySlot": 3, "boxIndex": null, "slotIndex": null}
	var grant := {"pokemonId": 15, "level": 25, "species": "Lapras", "shiny": false, "storageLocation": location}
	var effects := [{"effectId": gift, "rewardId": gift, "alreadyGranted": false, "grants": [grant]}]
	_check(service._is_valid_story_effects(JSON.parse_string(JSON.stringify(effects))), "Party Lapras receipt")
	grant.storageLocation = {"type": "box", "partySlot": null, "boxIndex": 0, "slotIndex": 2}
	_check(service._is_valid_story_effects(effects), "PC Lapras receipt")
	grant.storageLocation.slotIndex = 30
	_check(not service._is_valid_story_effects(effects), "Reject invalid PC slot")


func _check_cabin(cabin: Node) -> void:
	root.add_child(cabin)
	var panel := cabin.get_node("Entities/Interactables/Panel")
	_check(panel.destination_floors.size() == 11 and panel.destination_exits.size() == 11, "Eleven lift buttons")
	for i in range(11):
		var floor_name := "%dF" % (i + 1)
		cabin.configure_elevator_instance("kanto_silph_co_elevator:7:" + floor_name.to_lower())
		await process_frame
		_check(panel.current_floor == floor_name and panel.destination_floors[i] == floor_name, floor_name + " selected")
		_check(panel.get_node(panel.destination_exits[i]).name == "RideTo" + floor_name, floor_name + " button")
		for candidate: String in panel.destination_floors:
			var door := cabin.get_node("Exits/To" + candidate)
			_check(door.get_node("CollisionShape2D").disabled == (candidate != floor_name), floor_name + " exclusive exit")
			_check(door.get_node("DoorTransitionHint").visible == (candidate == floor_name), floor_name + " exclusive hint")
	cabin.configure_elevator_instance("kanto_rocket_hideout_elevator:7:b1f")
	_check(panel.current_floor.is_empty(), "Reject a different building's private instance")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ", label)

class RescueTraveler extends Node2D:
	var departures := 0

	func get_feet_position() -> Vector2:
		return global_position

	func play_authorized_teleport_departure_effect() -> void:
		departures += 1
		var effect := AethernetTeleportEffect.new()
		get_parent().add_child(effect)
		effect.start(self, "depart")
		await effect.finished


func _check_showdown() -> void:
	var story := root.get_node("StoryService")
	var floor_scene: Node = maps[DIRECTORY + "silph_co_11f.tscn"]
	var actors := floor_scene.get_node("Entities/NPCs")
	var steps := ["clear_guards", "defeat_giovanni", "face_mewtwo", "escape"]
	var boss := actors.get_node("Giovanni") as Node2D
	var president := actors.get_node("President") as Node2D
	_check(boss.facing_direction == boss.position.direction_to(president.position), "Giovanni faces the president")
	for phase in range(-1, 5):
		var progress := []
		for i in range(4):
			progress.append({"stepId": steps[i], "status": "active" if i == phase else ("completed" if i < phase else "locked")})
		story.apply_story({"revision": int(story.get_revision()) + 1, "quests": [
			{"questId": "silph_under_occupation", "status": "completed", "steps": [
				{"stepId": "collect_key", "status": "completed"}]},
			{"questId": "free_fighting_dojo", "status": "completed", "steps": []},
			{"questId": "silph_showdown", "status": "locked" if phase < 0 else ("active" if phase < 4 else "completed"), "steps": progress},
		]})
		_check(floor_scene.get_node("Entities/Interactables/SecurityDoor").locked == (phase <= 0), "Guard clearance")
		for guard in ["West", "East"]:
			_check(actors.get_node(guard).visible == (phase == 0), guard + " on duty")
			var npc := actors.get_node(guard)
			_check(npc.get_node("QuestMarker").visible == (phase == 0), guard + " quest marker")
			if phase == 0:
				_check(not npc.rematch_marker.visible, "One marker per guard")
		_check(boss.get_node("QuestMarker").visible == (phase == 1), "Giovanni marker after both guards")
		_check(boss.visible == (phase <= 1), "Giovanni present throughout occupation")
		_check(boss._challenge_unlocked() == (phase == 1), "Giovanni battle requires both guards")
		_check(actors.get_node("Mewtwo").visible == (phase == 2), "Armored Mewtwo available")
		_check(floor_scene.get_node("Ambush")._story_step_is_active() == (phase == 2), "Automatic ambush")
		if phase == 2:
			var host := actors.get_node("Mewtwo")
			var camera := Camera2D.new()
			camera.zoom = Vector2(1.5, 1.5)
			camera.offset = Vector2(3, -1)
			root.add_child(camera)
			camera.make_current()
			_check(host.sprite.modulate.a == 0.0, "No premature reveal")
			await host._reveal()
			_check(host.sprite.modulate == Color.WHITE and host.sprite.self_modulate == Color.WHITE, "Armor visible")
			_check(camera.zoom == Vector2(1.5, 1.5) and camera.offset == Vector2(3, -1), "Restore camera")
			await process_frame
			host.abort_story_sequence()
			await host._reveal()
			_check(host.find_children("*", "CanvasLayer", false, false).is_empty(), "No replay on retry")
			camera.free()
		if phase == 3:
			var rescue := floor_scene.get_node("Entities/Interactables/Rescue")
			_check(rescue.owner == floor_scene and rescue.owner.has_node("Exits/SabrinaRescue"), "Rescue map")
			rescue._spawn_rescuers()
			for name in ["Stranger", "Mewtwo", "Sabrina", "Alakazam", "Giovanni"]:
				var actor := rescue.get_node(name) as AnimatedSprite2D
				_check(actor.sprite_frames.has_animation(actor.animation), name + " rescue pose")
			rescue.running = true
		if phase == 4:
			# The server has already advanced the quest when the local effect starts.
			var rescue := floor_scene.get_node("Entities/Interactables/Rescue")
			var traveler := RescueTraveler.new()
			root.add_child(traveler)
			traveler.position = Vector2(368, 592)
			await process_frame
			_check(rescue.has_node("Alakazam"), "Keep the caster until departure")
			await rescue._cast_teleport(traveler, traveler)
			_check(traveler.departures == 1 and traveler.modulate.a < 0.01, "Teleport player once")
			traveler.free()
			rescue.running = false
			rescue._refresh(0)
		_check(floor_scene.get_node("Entities/Interactables/Rescue").is_processing() == (phase == 3), "Automatic rescue")


func _check_z_gift() -> void:
	for item_id in ["z-ring", "z-ring-bound"]:
		var ring := ItemIconResolver.load_icon(item_id)
		_check(ring != null and ring.resource_path == "res://assets/items/icons/ZRING.png"
			and ring.get_size() == Vector2(48, 48), "Dedicated Z-Ring icon: " + item_id)
	var home := load("res://scenes/overworld/kanto/towns/lavender_town/mr_fuji_house.tscn").instantiate() as Node2D
	root.add_child(home)
	await process_frame
	var fuji := home.get_node("Entities/NPCs/MrFuji")
	var office: Node = maps[DIRECTORY + "silph_co_11f.tscn"]
	var mentor := office.get_node("Entities/NPCs/FutureSelf")
	var rescue := office.get_node("Entities/Interactables/Rescue")
	var story := root.get_node("StoryService")
	var service := root.get_node("PlayerGameStateService")
	_check(mentor.mugshot != null and mentor.npc_sprite_frames != null, "Masked mentor appearance")
	_check(fuji._find_story_hook().interaction_id == "kanto_lavender_fuji_flute_gift", "Original flute conversation")
	_check(service._is_valid_story_resolve_body({
		"handled": true, "interactionId": "kanto_lavender_fuji_z_gift", "revision": 8,
		"actions": [], "completionRequired": true,
		"dialogueParameters": {"starterSpeciesName": "Vaporeon", "crystalName": "Waterium Z"},
	}), "Personalized Z-Crystal dialogue")
	_check(service._is_valid_story_item_grant({
		"itemId": "waterium-z--held", "name": "Waterium Z", "quantity": 1, "quantityAfter": 1,
	}), "Held crystal grant")
	for phase in range(3):
		story.apply_story({"revision": int(story.get_revision()) + 1, "quests": [
			{"questId": "rescue_mr_fuji", "status": "completed", "steps": []},
			{"questId": "fuji_z_power", "status": "active" if phase < 2 else "completed", "steps": [
				{"stepId": "visit_fuji", "status": "active" if phase == 0 else "completed"},
				{"stepId": "return_to_silph", "status": ["locked", "active", "completed"][phase]},
			]},
		]})
		_check(fuji.visible and (fuji._find_story_hook().name == &"ZGift") == (phase == 0), "Fuji gift only once")
		_check(fuji.get_node("QuestMarker").visible == (phase < 2), "Fuji gift and return marker")
		_check(mentor.get_node("QuestMarker").visible == (phase == 1), "Return to the masked trainer marker")
		_check(mentor.visible == (phase > 0) and not rescue.is_processing(), "No second teleport")
		if phase > 0:
			_check(MapCharacterBlocking.is_position_blocked_by_character(office, Vector2(368, 560)), "Mewtwo blocks its tile")
			_check(not MapCharacterBlocking.is_position_blocked_by_character(office, Vector2(400, 592)), "Mentor reachable")
			_check(not rescue.has_node("Sabrina") and not rescue.has_node("Stranger")
				and rescue.has_node("Mewtwo") and not rescue.has_node("Alakazam"), "Office on return")
	var warp := home.get_node("Exits/SabrinaReturn")
	_check(not warp.automatic_transition and warp.target_scene_path == office.scene_file_path, "Return from Fuji")
	_check(office.get_node("Spawns/FromFuji").position == Vector2(400, 592), "Return next to mentor")
	fuji.starter_name = "Bulbasaur"
	fuji.crystal_name = "Grassium Z"
	fuji._confirm_equip()
	await process_frame
	var confirmation := fuji.find_children("*", "CanvasLayer", false, false).back() as CanvasLayer
	var dialog := confirmation.get_child(0) as AetherConfirmationDialog
	_check(dialog.message_label.text.contains("Bulbasaur") and dialog.message_label.text.contains("Grassium Z"), "Equipment offer")
	dialog._cancel()
	await _check_bond(story, mentor, rescue)
	await _check_finale(story, mentor, rescue, office.get_node("Entities/NPCs/President"))
	home.free()


func _check_patrols() -> void:
	var story := root.get_node("StoryService")
	var count := 0
	for phase in range(3):
		story.apply_story({"revision": int(story.get_revision()) + 1, "quests": [
			{"questId": "free_fighting_dojo", "status": "active" if phase == 0 else "completed", "steps": []},
			{"questId": "silph_showdown", "status": "active", "steps": [
				{"stepId": "defeat_giovanni", "status": "completed" if phase == 2 else "locked"}]},
		]})
		for floor_number in range(2, 11):
			var level: Node = maps[DIRECTORY + "silph_co_%df.tscn" % floor_number]
			var layer := level.get_node("Tiles/Collision") as TileMapLayer
			for npc: Node2D in level.get_node("Entities/NPCs").get_children():
				if not str(npc.name).begins_with("Patrol"):
					continue
				npc._apply_trainer_progress({"state": "first_encounter"}, "first_encounter")
				var label := str(npc.trainer_id)
				_check(npc.visible == (phase == 1) and npc._can_auto_challenge() == (phase == 1), label + " occupation only")
				if phase != 1:
					continue
				count += 1
				_check(npc.trainer_id == npc.npc_id and npc.sight_range_tiles == 3, label + " challenge")
				for distance in range(4):
					var point: Vector2 = npc.position + npc.facing_direction * 32 * distance
					_check(layer.get_cell_source_id(layer.local_to_map(point)) == -1, label + " clear sight")
					if distance > 0:
						_check(not MapCharacterBlocking.is_position_blocked_by_character(level, point), label + " unoccupied path")
					for marker: Node2D in level.get_node("Spawns").get_children():
						_check(marker.position != point, label + " clear arrival")
				npc.mark_trainer_completed()
				_check(not npc._can_auto_challenge() and not npc.supports_trainer_rematches(), label + " one-time")
	_check(count == 22, "All optional patrols placed")


class GiftServer extends Node:
	var calls := []
	var conflict := "story_revision_conflict"
	var revision := 8
	var available := true

	func sync_player_position_for_world_action() -> Dictionary:
		calls.append("sync")
		return {"success": true}

	func resolve_story_interaction(id, _map, _entity, _trigger) -> Dictionary:
		calls.append("resolve")
		return {"success": true, "handled": available, "completionRequired": available,
			"revision": revision, "interactionId": id, "actions": ["gift"]}

	func complete_story_interaction(_id, request, expected, _map, _entity, _trigger) -> Dictionary:
		calls.append([request, expected])
		if calls.size() == 1:
			return {"success": false, "status": 409, "body": {"detail": {"code": conflict}}}
		return {"success": expected == revision}


func _check_gift_conflict() -> void:
	var level: Node = maps[DIRECTORY + "silph_co_7f.tscn"]
	var hook := level.get_node("Entities/NPCs/Caretaker/StoryHook")
	var resolved := {"interactionId": hook.interaction_id, "revision": 7, "actions": ["gift"]}
	for scenario in ["revision", "position", "full", "claimed"]:
		var server := GiftServer.new()
		if scenario == "position":
			server.revision = 7
			server.conflict = "story_interaction_context_mismatch"
		if scenario == "full":
			server.conflict = "reward_pokemon_storage_full"
		server.available = scenario != "claimed"
		var receipt: Dictionary = await hook._complete_story_interaction(
			server, server, resolved, "first", level.map_id, "kanto_silph_co_7f_caretaker", "interact"
		)
		if scenario in ["revision", "position"]:
			_check(receipt.response.success and server.calls == [
				["first", 7], "sync", "resolve", [receipt.requestId, server.revision]
			], "Lapras conflict resolved during first conversation: " + scenario)
			_check((receipt.requestId == "first") == (scenario == "position"), "gift request identity")
		else:
			_check(not receipt.response.success and server.calls.size() == (1 if scenario == "full" else 3),
				"no duplicate gift attempt: " + scenario)
		server.free()


func _check_bond(story: Node, mentor: Node, rescue: Node) -> void:
	var team := {"starterSpeciesName": "Bulbasaur", "partnerSpeciesName": "Venusaur", "crystalName": "Grassium Z"}
	var prefix := "kanto_silph_co_11f_bond_"
	root.get_node("SettingsManager").battle_animations = false
	root.get_node("SettingsManager").battle_presentation_mode = "2d"
	var host: Node = load("res://scenes/battle/battle_screen_host.tscn").instantiate()
	var battle: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(host)
	host.mount(battle, null, WildEncounterTransition.STYLE_FULLSCREEN_FADE, true)
	var panel: Node = load("res://scripts/world/story/silph_bond.gd").new()
	_check(battle.setup_coop_battle(panel), "Native double battle")
	var stats := {"hp": 1, "maxHp": 89, "level": 35, "shiny": false, "types": ["Grass", "Poison"],
		"moves": [
			{"name": "Vine Whip", "id": "vine-whip", "type": "Grass", "category": "Physical",
				"pp": 15, "maxPp": 25, "zEligible": true},
			{"name": "Tackle", "id": "tackle", "type": "Normal", "category": "Physical",
				"pp": 35, "maxPp": 35, "zEligible": false},
		]}
	mentor.prepare_bond_battle(stats)
	mentor.encounter = panel
	panel.setup(team, stats)
	host.reveal_pending_entry()
	for phase in range(3):
		story.apply_story({"revision": int(story.get_revision()) + 1, "quests": [
			{"questId": "fuji_z_power", "status": "completed", "steps": [
				{"stepId": "visit_fuji", "status": "completed"}]},
			{"questId": "silph_bond", "status": "completed" if phase == 2 else "active", "steps": [
				{"stepId": "guard", "status": "active" if phase == 0 else "completed"},
				{"stepId": "strike", "status": ["locked", "active", "completed"][phase]}]},
		]})
		_check(mentor.get_node("QuestMarker").visible == (phase < 2), "Bond marker until armor breaks")
		if phase == 2:
			await mentor._after_story_interaction(null, {})
			_check(panel.broken and not battle.enemy_sprite_box._showing_story_armor, "Z-Move breaks armor")
			_check(rescue.get_node("Mewtwo").get_meta("freed", false), "Armor removed after server confirmation")
			break
		var id := prefix + ("guard" if phase == 0 else "strike")
		_check(mentor._find_story_hook().interaction_id == id, "Correct phase on mentor")
		_check(root.get_node("PlayerGameStateService")._is_valid_story_resolve_body({
			"handled": true, "interactionId": id, "revision": 8, "actions": [], "completionRequired": true,
			"dialogueParameters": team}), "Partner data allowed")
		var lines: Array[String] = [
			"Destijds kon ik mijn team niet beschermen. Deze keer bescherm ik dat van jou!"
			if phase == 0 else "Kijk naar je Z-Ring! Nu! Richt op het pantser!"
		]
		mentor.present_story_dialogue(id, lines, "Trainer", team)
		var trainer: Node = panel._second_trainer
		var bubble: Node = trainer.command_callout
		if phase == 0:
			await create_timer(TrainerCommandCallout.DISPLAY_SECONDS + 0.5).timeout
		_check(trainer.visible and bubble.visible and bubble.message_label.text == lines[0],
			"Partner speaks from the trainer sprite until a move is selected")
		_check(panel.embedded_hosts.prompt.message_label.text != lines[0], "Dialogue stays out of the action bar")
		_check(panel.waiting and battle.enemy_sprite_box._showing_story_armor, "Armored opponent")
		if phase == 0:
			panel._native_moves.move_selected.emit(1)
			await create_timer(2.7).timeout
			_check(not trainer.visible, "Partner leaves after the selection")
			_check(not panel.broken and panel._latest.ownTeam[0].hp == 1, "Guard protects starter")
		else:
			panel._native_moves.move_selected.emit(1)
			_check(panel.waiting, "Requires Z-Move")
			_check(battle.z_move_pulse_tween != null and panel._z_move_button.visible, "Z-Move glows before selection")
			panel._z_move_button.pressed.emit()
			panel._native_moves.move_selected.emit(2)
			_check(panel.waiting, "Incompatible move rejected")
			panel._native_moves.move_selected.emit(1)
			_check(battle.z_move_pulse_tween == null, "Glow ends when the attack is confirmed")
			_check(not panel.waiting and not panel.broken, "Wait for server approval before breaking armor")
	mentor.encounter = null
	host.release()
	host.queue_free()
	await process_frame


func _check_finale(story: Node, mentor: Node, rescue: Node, president: Node) -> void:
	for phase in range(3):
		story.apply_story({"revision": int(story.get_revision()) + 1, "quests": [
			{"questId": "fuji_z_power", "status": "completed", "steps": [
				{"stepId": "visit_fuji", "status": "completed"}]},
			{"questId": "silph_bond", "status": "completed", "steps": []},
			{"questId": "silph_finale", "status": "completed" if phase == 2 else "active", "steps": [
				{"stepId": "farewell", "status": "active" if phase == 0 else "completed"},
				{"stepId": "master_ball", "status": ["locked", "active", "completed"][phase]}]},
		]})
		await process_frame
		_check(mentor.visible == (phase == 0), "Future Self departs after farewell")
		_check(president.get_node("QuestMarker").visible == (phase == 1), "Master Ball once")
		if phase > 0:
			_check(rescue.get_child_count() == 0, "Office remains clear")
			continue
		_check(president.mugshot == root.get_node("TrainerPortraitCatalog").get_texture("showdown_gentleman_lgpe")
			and president.mugshot != null, "Silph president portrait")
		_check(mentor._find_story_hook().name == &"Farewell", "Resume after armor break")
		var previous := current_scene
		var stage := Node.new()
		root.add_child(stage)
		current_scene = stage
		var dialogue := Node.new()
		dialogue.name = "DialogueBox"
		stage.add_child(dialogue)
		var box := FinaleBox.new()
		box.name = "Box"
		dialogue.add_child(box)
		var camera := Camera2D.new()
		stage.add_child(camera)
		camera.make_current()
		var portrait: Texture2D = mentor.mugshot
		var player: Dictionary = root.get_node("PlayerSave").to_appearance_state()
		var revealed: Dictionary = mentor.FutureSelfAppearance.build_revealed_state(player)
		_check(revealed.facegear == "" and revealed.hair == player.get("hair", ""), "Player under mask")
		for beat: String in ["order", "defiance", "retreat", "mask", "moon", "past", "rift", "farewell"]:
			var lines: Array[String] = [beat]
			var ok: bool = await mentor.present_story_dialogue("kanto_silph_co_11f_finale_" + beat, lines, beat, {})
			_check(ok and box.last == beat, "Finale dialogue " + beat)
			if beat == "order":
				_check(box.face == root.get_node("TrainerPortraitCatalog").get_texture("showdown_giovanni_lgpe"), "Giovanni orders")
			if beat in ["defiance", "retreat"]:
				_check(box.face != null and box.face == PokemonAssets.load_home_sprite("Mewtwo"), "Mewtwo speaks for itself")
			if beat == "mask":
				_check(box.face == portrait, "Masked trainer speaks after Mewtwo")
			if beat == "retreat":
				_check(mentor.finale.boss.modulate.a == 0 and mentor.finale.mewtwo.modulate.a == 0, "Retreat")
			if beat == "moon":
				_check(box.face != null and box.face != portrait, "Unmasked portrait")
		_check(mentor.sprite.modulate.a == 0, "Aether departure")
		mentor.finale.finish()
		_check(mentor.mugshot == portrait and mentor.finale.boss.modulate.a == 1, "Safe retry")
		_check(camera.zoom == Vector2.ONE and camera.offset == Vector2.ZERO, "Camera restored")
		current_scene = previous
		stage.free()
		await process_frame


class FinaleBox extends Node:
	signal dialogue_finished
	var last := ""
	var face: Texture2D

	func start_dialogue(_lines: Array, speaker: String, portrait: Texture2D, _visible: bool) -> void:
		last = speaker
		face = portrait
		dialogue_finished.emit.call_deferred()
