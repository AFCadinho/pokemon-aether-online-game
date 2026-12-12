extends SceneTree

const DIRECTORY := "res://scenes/overworld/kanto/towns/celadon_city/"
const SCENE_PATH := DIRECTORY + "game_corner.tscn"
const STADIUM_PATH := DIRECTORY + "celadon_battle_stadium.tscn"
const STADIUM_TILESET := "res://generated/tiled_visuals/celadon_battle_stadium/celadon_battle_stadium.visual.tileset.tres"
const MAP_ID := "kanto_celadon_game_corner"
const LOADER := preload("res://scripts/services/web_asset_module_service.gd")
const VALIDATOR := preload("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd")
var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var corner := (load(SCENE_PATH) as PackedScene).instantiate()
	var city := (load(DIRECTORY + "celadon_city.tscn") as PackedScene).instantiate()
	var stadium := (load(STADIUM_PATH) as PackedScene).instantiate()
	var spawn := corner.get_node("Spawns/FromOutside") as Marker2D
	_check(corner.map_id == MAP_ID and corner.world_access_group_id == city.map_id, "Game Corner shares Celadon access settings")
	_check(corner.world_access_area_type == "interior" and corner.lighting_profile == "indoor" and corner.weather_profile == "disabled", "Indoor lighting and weather")
	await _check_casino_seats(corner)
	_check(corner.get_node("Visual/Objects").z_index < corner.get_node("Entities").z_index, "Cushions draw below the player")
	var entrance := city.get_node("Exits/ToGameCorner")
	var exit_node := corner.get_node("Exits/ToOutside")
	var city_spawn := city.get_node("Spawns/FromGameCorner") as Marker2D
	_check(entrance.target_scene_path == SCENE_PATH and entrance.target_spawn_name == "FromOutside", "City door enters Game Corner")
	_check(exit_node.target_scene_path == city.scene_file_path and exit_node.target_spawn_name == "FromGameCorner", "Game Corner returns to its own city door")
	_check(entrance.transition_facing_direction == "up" and exit_node.transition_facing_direction == "down", "Arrivals face away from their return triggers")
	_check(not entrance.contains_world_position(city_spawn.position) and not exit_node.contains_world_position(spawn.position), "Arrivals avoid immediate bounce-back")
	_check(entrance.contains_world_position(Vector2(1264, 864)), "Entry covers the upper half of the visible city doorway at (39,27)")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	_check(catalog.areas.has(MAP_ID) and catalog.areas[MAP_ID].locationGroupId == city.map_id, "Server knows this city interior")
	var to_stadium := corner.get_node("Exits/ToBattleStadium")
	var to_corner := stadium.get_node("Exits/ToGameCorner")
	var stadium_arrival := stadium.get_node("Spawns/FromGameCorner") as Marker2D
	var corner_arrival := corner.get_node("Spawns/FromBattleStadium") as Marker2D
	_check(stadium.world_access_group_id == city.map_id, "Stadium shares Celadon access settings")
	_check(to_stadium.target_scene_path == STADIUM_PATH and to_corner.target_scene_path == SCENE_PATH, "The staircase connects both scenes")
	_check(not to_stadium.contains_world_position(corner_arrival.position), "The Game Corner arrival clears the return trigger")
	_check(not to_corner.contains_world_position(stadium_arrival.position), "The stadium arrival clears the return trigger")
	for pair: Array in [[entrance, corner, spawn], [exit_node, city, city_spawn],
			[to_stadium, stadium, stadium_arrival], [to_corner, corner, corner_arrival]]:
		var transition: Area2D = pair[0]
		_check(transition.is_connected("body_entered", Callable(transition, "_on_body_entered")), "Player entry signal is connected")
		_check(catalog.transitions.has(transition.transition_id), "Transition is registered on the server")
		var destination: Dictionary = catalog.transitions[transition.transition_id].destination
		_check(destination.mapId == pair[1].map_id and destination.spawnMarker == str(pair[2].name), "Canonical server arrival marker")
		_check(destination.position == {"x": pair[2].position.x, "y": pair[2].position.y}, "Server arrival matches scene coordinates")
	_check(corner.has_node("Exits/ToRocketHideout"), "Rocket Hideout remains connected")
	_check(LOADER.module_for_scene(SCENE_PATH) == LOADER.EXTENDED_MODULE_NAME, "Browser can load Game Corner")
	_check(LOADER.module_for_scene(STADIUM_PATH) == LOADER.EXTENDED_MODULE_NAME, "Browser can load Battle Stadium")
	await _check_stadium_npcs(stadium)
	_check_stadium_population(stadium)
	var errors: Array[String] = VALIDATOR.new().validate(corner.get_node("Visual"), "res://generated/tiled_visuals/celadon_game_corner/celadon_game_corner.visual.tileset.tres")
	_check(errors.is_empty(), "Imported atlas layout: " + str(errors))
	errors = VALIDATOR.new().validate(stadium.get_node("Visual"), STADIUM_TILESET)
	_check(errors.is_empty(), "Stadium atlas layout: " + str(errors))
	corner.free()
	city.free()
	stadium.free()
	print("CELADON_GAME_CORNER ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _check_stadium_npcs(stadium: Node) -> void:
	root.add_child(stadium)
	await process_frame
	var attendant := stadium.get_node("Entities/NPCs/StakeAttendant")
	var red := stadium.get_node("Entities/NPCs/CeladonRed") as BaseNPC
	var blue := stadium.get_node("Entities/NPCs/CeladonBlue") as BaseNPC
	var exhibition := stadium.get_node("Entities/Exhibition")
	var red_indicator := red.get_node("BattleIndicator")
	var blue_indicator := blue.get_node("BattleIndicator")
	_check(attendant.team_side.is_empty() and red.get("team_side") == "p1" and blue.get("team_side") == "p2",
		"The attendant and two contestant NPCs have separate roles.")
	_check(red.facing_direction == Vector2.RIGHT and blue.facing_direction == Vector2.LEFT,
		"The two contestants face each other.")
	for npc: BaseNPC in [attendant, red, blue]:
		_check(MapCharacterBlocking.is_position_blocked_by_character(stadium, npc.get_feet_position()),
			"The player movement check blocks the tile occupied by " + str(npc.name) + ".")
		_check(npc._get_npc_metadata_id().is_empty(), str(npc.name) + " uses its scene and exhibition data.")
		_check(npc.get("exhibition") == exhibition, str(npc.name) + " can reach the round controller.")
	var round_data := {"roundId": "fixture-round", "status": "preview", "startsAtMs": 60_000}
	var presence := {"success": true, "serverNowMs": 10_000, "round": round_data}
	exhibition._apply_presence(presence)
	_check(exhibition.contestants_can_talk() and not red_indicator.visible and not blue_indicator.visible,
		"The contestants can show their teams during preview.")
	round_data.status = "starting"
	exhibition._apply_presence(presence)
	_check(not exhibition.contestants_can_talk() and not red_indicator.visible and not blue_indicator.visible,
		"Team interactions stop when dispatch starts.")
	round_data.status = "running"
	exhibition._apply_presence(presence)
	_check(not exhibition.contestants_can_talk() and red_indicator.visible and blue_indicator.visible,
		"Both contestants show the live indicator while their teams are locked.")
	var spectated: Array[String] = []
	red_indicator.exhibition_spectate_requested.connect(func(id: String) -> void: spectated.append(id))
	var screen_position: Vector2 = red_indicator.get_canvas_transform() * red_indicator.get_click_world_position()
	_check(red_indicator.try_spectate_at_screen_position(screen_position, "test") and spectated == ["fixture-round"],
		"Clicking the live indicator requests the official exhibition round.")
	round_data.status = "finished"
	exhibition._apply_presence(presence)
	_check(exhibition.contestants_can_talk() and not red_indicator.visible and not blue_indicator.visible,
		"The battle indicators disappear at the end of the round.")
	_check(not red_indicator.try_spectate_at_screen_position(screen_position, "test"),
		"An ended battle cannot be selected.")


func _check_stadium_population(stadium: Node) -> void:
	var visitor_count := 0
	for visitor: BaseNPC in stadium.get_node("Entities/NPCs").get_children():
		if not visitor.npc_id.begins_with("kanto_celadon_battle_stadium_"):
			continue
		visitor_count += 1
		_check(visitor.mugshot != null and visitor.dialogue_portrait_visible, str(visitor.name) + " has a dialogue portrait.")
		_check(visitor.sprite.sprite_frames.has_animation(&"idle_down"), str(visitor.name) + " has an overworld sprite.")
	_check(visitor_count == 5, "The stadium has five ambient visitors.")
	var species: Array[String] = []
	for pokemon: BaseNPC in stadium.get_node("Entities/Pokemon").get_children():
		species.append(str(pokemon.get("species_id")))
		_check(pokemon.mugshot != null and pokemon.mugshot != PokemonAssets.load_unknown_icon(),
			str(pokemon.name) + " has a species portrait.")
		_check(pokemon.sprite.sprite_frames.has_animation(&"walk_right"),
			str(pokemon.name) + " has directional movement frames.")
	_check(species.has("growlithe") and species.has("machop"), "Growlithe and Machop are present in the stadium.")


func _check_casino_seats(corner: Node) -> void:
	const SEAT_SCENE := "res://scenes/world/interactables/casino_machine.tscn"
	var interactables := corner.get_node("Entities/Interactables")
	var seat_count := 0
	for child in interactables.get_children():
		if child.scene_file_path == SEAT_SCENE:
			seat_count += 1
	_check(seat_count == 40, "All forty blue seats use one shared scene")

	for bank: Vector3i in [Vector3i(3, 8, 3), Vector3i(9, 9, 3), Vector3i(17, 9, 3), Vector3i(23, 8, 3), Vector3i(6, 13, 4), Vector3i(20, 13, 4)]:
		for y in range(bank.y, bank.y + bank.z):
			for side in 2:
				var x: int = bank.x - 1 if side == 0 else bank.x + 2
				var seat := interactables.get_node_or_null("CasinoSeat_%d_%d" % [x, y])
				_check(seat != null and seat.scene_file_path == SEAT_SCENE, "Blue seat at %d,%d uses the shared scene" % [x, y])
				if seat != null:
					_check(seat.position == Vector2(x * 32 + 16, y * 32 + 16) and seat.cabinet_facing == side,
						"Blue seat at %d,%d is centered and faces its machine bank" % [x, y])

	var seat := (load(SEAT_SCENE) as PackedScene).instantiate()
	var player := Node2D.new()
	root.add_child(seat)
	seat.set_process(false)
	root.add_child(player)
	seat.position = Vector2(80, 272)
	player.position = seat.position
	seat.player_nearby = true
	seat.nearby_player = player
	Input.action_press("interact")
	if not Input.is_action_just_pressed("interact"):
		await process_frame
	_check(seat._can_start_manual_interaction(), "Interact selects the chair the player stands on")
	player.position += Vector2.DOWN * 32
	_check(not seat._can_start_manual_interaction(), "The neighboring chair cannot open this machine")
	Input.action_release("interact")
	seat.free()
	player.free()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		push_error(description)
