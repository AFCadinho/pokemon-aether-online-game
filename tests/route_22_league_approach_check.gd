extends SceneTree

const ROUTE := "res://scenes/overworld/kanto/routes/kanto_route_22.tscn"
const GATE := "kanto_route_22_league_gate"
const APPROACH := "kanto_pokemon_league_approach"
const CATALOG := "res://generated/world_access_catalog.json"

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var probe = load("res://tests/fixtures/league_official_probe.gd").new()
	await probe.show_gate_dialogue()
	_check(probe.prompts == 0 and not probe.pending_admission, "Missing badges never offer admission")
	probe.reason = "LEAGUE_CONFIRMATION_REQUIRED"
	await probe.show_gate_dialogue()
	_check(probe.prompts == 1 and not probe.pending_admission, "Declining leaves the challenger in the lobby")
	probe.accept = true
	await probe.show_gate_dialogue()
	_check(probe.prompts == 2 and probe.pending_admission, "Only confirmation requests Kanto entry")
	probe.pending_admission = false
	probe.johto = true
	await probe.show_gate_dialogue()
	_check(probe.lines_shown == 2 and not probe.pending_admission, "Kanto badges do not count in Johto")
	probe.badge_region = "johto"
	await probe.show_gate_dialogue()
	_check(probe.lines_shown == 1 and not probe.pending_admission, "Johto remains closed with all badges")
	probe.free()
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var route := (load(ROUTE) as PackedScene).instantiate()
	var league_gary := route.get_node_or_null("Entities/NPCs/LeagueGary")
	var league_hook := route.get_node_or_null("Entities/NPCs/LeagueGary/StoryHook")
	_check(league_gary != null and league_gary.get("visibility_required_quest_id") == "route_22_league_rival"
		and league_gary.get("visibility_required_quest_status") == "active",
		"Gary returns only while the League duel is active")
	_check(league_gary != null and league_hook != null and league_hook.get("interaction_id") == "kanto_route_22_league_gary_challenge"
		and league_hook.get("entity_id") == league_gary.get("npc_id") and league_hook.get("sync_position_before_interaction"),
		"The League duel uses a separate interaction at Gary's location")
	var gate := (load(loader.scene_for_map(GATE)) as PackedScene).instantiate()
	var approach := (load(loader.scene_for_map(APPROACH)) as PackedScene).instantiate()
	for visitor in ["Bram", "Noor", "Felix"]:
		var person := approach.get_node("Entities/NPCs/" + visitor)
		_check(person.get("npc_id") == "kanto_pokemon_league_approach_" + visitor.to_lower()
			and person.get("npc_sprite_frames") != null, visitor + " has a dialogue and sprite on the plaza")
	for partner in ["Sandslash", "Lucario", "Growlithe", "Geodude", "Graveler", "Fearow"]:
		var mon := approach.get_node("Entities/Pokemon/" + partner)
		_check(mon.get("overworld_pokemon_id") == "kanto_pokemon_league_approach_" + partner.to_lower()
			and mon.get("species_id") == partner.to_lower(), partner + " has a matching overworld identity")
	var dad := approach.get_node_or_null("Entities/NPCs/Dadinho")
	var dad_hook := approach.get_node_or_null("Entities/NPCs/Dadinho/StoryHook")
	_check(dad != null and dad.get("visibility_required_quest_id") == "dadinho_final_test"
		and dad.get("visibility_required_quest_status") == "active" and dad.get("mugshot") != null
		and dad.get("npc_sprite_frames") != null, "Dadinho waits outside during his final test")
	_check(dad != null and dad_hook != null and dad_hook.get("entity_id") == dad.get("npc_id")
		and dad_hook.get("interaction_id") == "kanto_pokemon_league_approach_dadinho_challenge"
		and dad_hook.get("sync_position_before_interaction"), "Talking to Dadinho starts his own challenge")
	for challenger in [league_gary, dad]:
		_check(challenger.has_method("on_route_gate_blocked"), "League challengers guard the path")
	_check_challenger_lanes()
	_check(not route.has_node("Entities/Interactables/VictoryRoadPostLock"), "Route 22 gate opened")
	_check(gate.map_id == GATE and approach.map_id == APPROACH, "League map registrations")
	_check_link(route, "ToVictoryRoadPost", gate, "FromSouth", "up", catalog)
	_check_link(gate, "ToNorth", approach, "FromRoute22Gate", "up", catalog)
	_check_link(approach, "ToRoute22Gate", gate, "FromNorth", "down", catalog)
	_check_link(gate, "ToSouth", route, "FromVictoryRoadPost", "down", catalog)
	_check(not approach.has_node("Entities/Interactables/ReceptionGateLock"), "Reception open")
	var previous = approach
	for step in [
		["kanto_pokemon_league_reception_gate", "ReceptionGate", "Approach", "left", "right"],
		["kanto_victory_road_1f", "VictoryRoad1F", "ReceptionGate", "up", "down"],
		["kanto_victory_road_2f", "UpperFloor", "LowerFloor", "down", "right"],
		["kanto_victory_road_3f", "UpperFloor", "LowerFloor", "down", "left"],
		["kanto_indigo_plateau", "IndigoPlateau", "VictoryRoad3F", "up", "down"],
		["kanto_indigo_plateau_league_hall", "KantoLeagueHall", "IndigoPlateau", "up", "down"],
		["kanto_indigo_plateau_lorelei", "Lorelei", "KantoLeagueHall", "up", "down"],
		["kanto_indigo_plateau_bruno", "Bruno", "Lorelei", "up", "down"],
		["kanto_indigo_plateau_agatha", "Agatha", "Bruno", "up", "down"],
		["kanto_indigo_plateau_lance", "Lance", "Agatha", "up", "down"],
		["kanto_indigo_plateau_champion", "Champion", "Lance", "up", "down"],
		["kanto_indigo_plateau_hall_of_fame", "HallOfFame", "Champion", "up", "down"],
	]:
		var next := (load(loader.scene_for_map(step[0])) as PackedScene).instantiate()
		_check(next.map_id == step[0] and next.has_node("Visual"), step[0] + " map")
		_check_link(previous, "To" + step[1], next, "From" + step[2], step[3], catalog)
		_check_link(next, "To" + step[2], previous, "From" + step[1], step[4], catalog)
		if step[1] in ["Lorelei", "Bruno", "Agatha", "Lance", "Champion"]:
			var trainer = next.get_node("Entities/NPCs").get_child(0)
			_check(trainer.npc_id == next.map_id and trainer.sight_range_tiles == 1
				and trainer.npc_sprite_frames.has_animation("idle_down"), step[1] + " trainer")
			if step[1] == "Champion":
				_check(trainer.rival_encounter_id == next.map_id + "_gary" and trainer.trainer_id.is_empty(),
					"Champion uses the saved rival starter")
			else:
				_check(trainer.trainer_id == next.map_id, step[1] + " battle identity")
		if next.map_id == "kanto_indigo_plateau_league_hall":
			var official = next.get_node("Entities/NPCs/LeagueOfficial")
			var entrance = next.get_node("Exits/ToLorelei")
			_check(not official.johto and official.handles_world_transition(entrance.transition_id),
				"Kanto official checks the Lorelei entrance")
			official.feet_marker = official.get_node("FeetMarker")
			official.transition_access_resolved = true
			official.transition_access = {"allowed": true}
			_check(not entrance.can_trigger_automatically() and official.guards_world_position(entrance.position), "Kanto always requires fresh confirmation")
			_check(not official.blocks_world_position(next.get_node("Spawns/FromLorelei").position),
				"Returning players have room to stand")
		if next.map_id == "kanto_indigo_plateau":
			var beacon = next.get_node("Entities/Interactables/AetherBeacon")
			var keeper = next.get_node("Entities/NPCs/TransitKeeperNPC")
			var spawn = next.get_node("Spawns/TransitArrival")
			var point: Dictionary = catalog.areas[next.map_id].spawnPoints.transit_arrival
			keeper.npc_metadata_loaded = true
			root.add_child(next)
			_check(beacon.destination_id == next.map_id and keeper.local_destination_id == next.map_id
				and beacon._find_local_keeper() == keeper, "Plateau Beacon finds its Keeper")
			_check(point.spawnMarker == spawn.name and spawn.position == beacon.position + Vector2.DOWN * 32
				and spawn.position == Vector2(point.tile.x, point.tile.y) * 32 + Vector2(16, 16),
				"Aethernet arrival matches the catalog and faces the Beacon")
			for portal in next.get_node("Exits").get_children():
				_check(not portal.contains_world_position(spawn.position), "Transit arrival outside " + portal.name)
			var johto_id := "johto_indigo_plateau_league_hall"
			var johto := (load(loader.scene_for_map(johto_id)) as PackedScene).instantiate()
			_check(johto.map_id == johto_id and johto.has_node("Visual"), "Johto League Hall map")
			_check_link(next, "ToJohtoLeagueHall", johto, "FromIndigoPlateau", "up", catalog)
			_check_link(johto, "ToIndigoPlateau", next, "FromJohtoLeagueHall", "down", catalog)
			_check(not next.has_node("Exits/ToLorelei"), "League entrance goes through Kanto Hall")
			_check(not next.has_node("Entities/Interactables/WestCastleLock"), "West castle open")
			for hall in ["JohtoLeagueHall", "KantoLeagueHall"]:
				var door = next.get_node("Exits/To" + hall)
				var arrival = next.get_node("Spawns/From" + hall)
				_check(door.position.x == arrival.position.x, hall + " returns to its own door")
			_check(next.get_node("Exits/ToJohtoLeagueHall").position.x < 30 * 32, "West castle to Johto")
			_check(next.get_node("Exits/ToKantoLeagueHall").position.x > 30 * 32, "East castle to Kanto")
			_check(johto.get_node("Exits").get_child_count() == 1, "Johto has no onward exit yet")
			var guard = johto.get_node("Entities/NPCs/LeagueOfficial")
			_check(guard.johto and guard.passage_closed and guard.guards_world_position(guard.position), "Johto official guards closed door")
			johto.free()
		if previous != approach:
			previous.free()
		previous = next
	_check(previous.has_node("HallStation"), "Hall of Fame station")
	previous.free()
	var validator = load("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
	var tileset := "res://generated/tiled_visuals/pokemon_league_approach/pokemon_league_approach.visual.tileset.tres"
	_check(validator.validate(approach.get_node("Visual"), tileset).is_empty(), "Approach visual atlas")
	for scene in [route, gate, approach]:
		scene.free()
	quit(1 if failed else 0)


func _check_challenger_lanes() -> void:
	var guard = load("res://scripts/world/npcs/league_challenger.gd").new()
	guard.feet_marker = Marker2D.new()
	guard.add_child(guard.feet_marker)
	guard.position = Vector2(144, 208)
	for lane in range(-2, 4):
		var point: Vector2 = guard.position + Vector2(32 * lane, 0)
		guard.story_visibility_active = true
		_check(guard.blocks_world_position(point), "Challenger guards lane %d" % lane)
		_check(not guard.blocks_world_position(point + Vector2.DOWN * 32), "Room to approach or turn back")
		guard.story_visibility_active = false
		_check(guard.is_gate_open() and not guard.blocks_world_position(point), "Victory frees lane %d" % lane)
	guard.free()


func _check_link(source, exit_name: String, destination, marker: String, facing: String, catalog: Dictionary) -> void:
	var portal = source.get_node("Exits/" + exit_name)
	var spawn = destination.get_node("Spawns/" + marker)
	for other in destination.get_node("Exits").get_children():
		_check(not other.contains_world_position(spawn.global_position), marker + " outside " + other.name)
	var entry: Dictionary = catalog.transitions[portal.transition_id]
	var label: String = portal.transition_id
	_check(portal.body_entered.is_connected(portal._on_body_entered), label + " signal")
	_check(portal.target_scene_path == destination.scene_file_path and portal.target_spawn_name == marker,
		label + " destination")
	_check(portal.transition_facing_direction == facing, label + " direction")
	_check(entry.sourceMapId == source.map_id and entry.destinationAreaId == destination.map_id,
		label + " catalog")
	_check(entry.destination.spawnMarker == marker and
		Vector2(entry.destination.position.x, entry.destination.position.y) == spawn.position,
		label + " arrival")


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
	else:
		failed = true
		printerr("FAIL ", label)
