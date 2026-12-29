extends SceneTree

const WebMaps := preload("res://scripts/services/web_asset_module_service.gd")
const TRAINERS := "res://generated/coop_trainer_catalog.json"
const CATALOG := "res://generated/world_access_catalog.json"
var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var seen := {}
	var activities: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRAINERS)).activities
	var actors := {}
	var encounters := 0
	var harbors := 0
	var centers := 0
	_check(WebMaps.SEVII_MAP_SCENES.size() == 115, "Missing Sevii scene")
	for id: String in WebMaps.SEVII_MAP_SCENES:
		var path := WebMaps.scene_for_map(id)
		_check(WebMaps.module_for_scene(path) == "sevii-maps", path)
		var packed := load(path) as PackedScene
		if packed == null:
			_check(false, path)
			continue
		var room := packed.instantiate()
		_check_population(room, activities, actors)
		if not room.get_wild_encounter_area_id().is_empty():
			encounters += 1
		var area: Dictionary = catalog.areas[id]
		if id.ends_with("_pokemon_center") or id == "sevii_one_island_pokemon_network_center":
			_check_center(room, area)
			centers += 1
		_check(room.map_id == id and area.scenePath == path, path)
		var visual := room.get_node("Visual")
		_check(visual.get_meta("pao_generated_visual", false), id + " visual")
		_check(visual.scene_file_path.ends_with("/%s.visual.tscn" % id), id + " source")
		for marker in area.spawnPoints.values():
			var spawn := room.get_node("Spawns/" + marker.spawnMarker) as Marker2D
			_check(spawn.position == Vector2(marker.tile.x, marker.tile.y) * 32 + Vector2(16, 16), id + " spawn")
			for portal in room.get_node("Exits").get_children():
				_check(not portal.contains_world_position(spawn.position), id + " arrival triggers an exit")
		var boats := 0
		var active_boats := 0
		for portal in room.get_node("Exits").get_children():
			var key: String = portal.transition_id
			_check(not seen.has(key), "Duplicate " + key)
			seen[key] = true
			var route: Dictionary = catalog.transitions[key]
			var target: Dictionary = catalog.areas[route.destinationAreaId]
			var returning := key == "sevii_one_island__ferry_to_cinnabar_island"
			_check(route.sourceMapId == id, key)
			if returning:
				_check(route.destinationAreaId == "kanto_cinnabar_island", key)
			else:
				_check(WebMaps.SEVII_MAP_SCENES.has(route.destinationAreaId), key)
			_check(portal.target_scene_path == target.scenePath, key + " scene")
			_check(portal.target_spawn_name == route.destination.spawnMarker, key + " marker")
			var facing_matches := false
			for point in target.spawnPoints.values():
				if point.spawnMarker == portal.target_spawn_name:
					facing_matches = point.facingDirection == portal.transition_facing_direction
			_check(facing_matches, key + " facing")
			_check(portal.contains_world_position(portal.position), key + " opening")
			if key.contains("__ferry_to_"):
				boats += 1
				active_boats += int(portal.can_trigger_automatically())
				_check(portal.target_spawn_name == ("FromSevii" if returning else "FromFerry") and not portal.monitoring, key)
			else:
				_check(portal.body_entered.is_connected(portal._on_body_entered), key + " signal")
		if boats > 0:
			harbors += 1
			_check(boats == (9 if id == "sevii_one_island" else 8) and active_boats == 1, id + " ferry routes")
		room.free()
	_check(encounters == 51, "Incomplete Sevii encounter coverage")
	_check(centers == 7, "Expected one Pokémon Center on each of the seven islands")
	_check(harbors == 9 and seen.size() == 305, "Incomplete Sevii route set")
	if failures.is_empty():
		print("PASS Sevii Islands: 115 populated scenes, 51 wild areas, 305 exits, seven centers and nine ferry selectors")
	quit(int(not failures.is_empty()))


func _check_center(room: Node, area: Dictionary) -> void:
	var id: String = room.map_id
	var staff := room.get_node("Entities/NPCs")
	var services := {
		"NurseJoy": "pokemon_center_nurse",
		"Banker": "pokemon_center_banker",
		"Clerk": "pokemart_seller",
		"Clerk2": "pokemart_buyer",
		"MoveManiac": "pokemon_center_move_mentor",
		"MoveDeleter": "pokemon_center_move_deleter",
		"AetherAtelier": "aether_atelier_tailor",
	}
	for role: String in services:
		var npc := staff.get_node_or_null(role)
		_check(npc != null and npc.npc_definition_id == services[role], id + " " + role)
	var pc := room.get_node_or_null("Entities/Interactables/PokemonPC")
	_check(pc != null and pc.interactable_kind == "pokemon_pc", id + " PC")
	var nurse := staff.get_node_or_null("NurseJoy")
	if nurse == null:
		return
	var machine := staff.get_node_or_null("HealMachineEffect")
	_check(machine != null and nurse.is_connected("heal_sequence_started", Callable(machine, "play_heal_sequence")), id + " healing machine")
	var spawn := room.get_node_or_null("Spawns/HealNPC") as Marker2D
	_check(spawn != null and nurse.get_node_or_null(nurse.respawn_marker_path) == spawn, id + " respawn")
	_check(nurse.respawn_point_id == id and nurse.respawn_spawn_marker == "HealNPC", id + " nurse destination")
	_check(area.spawnPoints.get("heal_npc", {}).get("spawnMarker") == "HealNPC", id + " catalog destination")


func _check_population(room: Node, activities: Dictionary, ids: Dictionary) -> void:
	var id: String = room.map_id
	var residents := 0
	var water := room.get_node_or_null("Water") as TileMapLayer
	var pokemon := room.get_node("Entities/Pokemon")
	_check(pokemon.get_child_count() > 0, id + " has no overworld Pokémon")
	for actor in room.get_node("Entities/NPCs").get_children() + pokemon.get_children():
		var key: String
		if "overworld_pokemon_id" in actor:
			key = actor.overworld_pokemon_id
			_check(not actor.species_id.is_empty() and actor.level > 0, key + " species")
		elif "npc_id" in actor and actor.npc_id.begins_with(id + "_"):
			key = actor.npc_id
			_check(actor.npc_sprite_frames != null and not actor.dialogue_id.is_empty(), key + " NPC")
			if "trainer_id" in actor:
				var entry: Dictionary = activities.get(actor.trainer_id, {})
				_check(actor.trainer_id == key and entry.get("mapId") == id, key + " battle")
				_check(actor.sight_range_tiles > 0, key + " sight")
				var swimmer: bool = actor.scene_file_path.ends_with("/water_bound_trainer.tscn")
				var tile := Vector2i(actor.position / 32.0)
				var in_water := water != null and water.get_cell_source_id(tile) != -1
				_check(in_water == swimmer, key + " terrain")
			else:
				residents += 1
		else:
			continue
		_check(not key.is_empty() and not ids.has(key), "Invalid or duplicate actor " + key)
		ids[key] = true
	_check(residents > 0, id + " has no residents")
	var grass := room.get_node_or_null("TallGrass") as TileMapLayer
	_check((grass != null and not grass.get_used_cells().is_empty()) == (room.grass_encounter_chance > 0), id + " grass")
	# Every tile on Grass is drawn in front of actors on that row.
	var visual := room.get_node_or_null("Visual/Grass") as TileMapLayer
	var grass_cells: Array[Vector2i] = []
	if grass != null:
		grass_cells = grass.get_used_cells()
	var visual_count := visual.get_used_cells().size() if visual != null else 0
	_check(visual_count == grass_cells.size(), id + " foreground grass must match TallGrass")
	if visual != null:
		for cell in grass_cells:
			_check(visual.get_cell_source_id(cell) != -1, id + " invisible grass " + str(cell))
	if room.surf_encounter_chance > 0:
		_check(water != null and not water.get_used_cells().is_empty(), id + " water")
	_check((room.get_step_encounter_type() == "cave") == (room.cave_encounter_chance > 0), id + " cave")
	if room.grass_encounter_chance + room.cave_encounter_chance + room.surf_encounter_chance > 0:
		_check(room.get_wild_encounter_area_id() == id, id + " encounters")
