extends SceneTree

const OVERWORLD_POKEMON_SCRIPT := "res://scripts/world/npcs/overworld_pokemon.gd"
const OVERWORLD_POKEMON_SCENE := "res://scenes/npcs/overworld_pokemon.tscn"
const OVERWORLD_POKEMON_METADATA_SERVICE_SCRIPT := "res://scripts/services/overworld_pokemon_metadata_service.gd"
const PROJECT_CONFIG := "res://project.godot"
const MAP_CHARACTER_BLOCKING_SCRIPT := "res://scripts/world/map_character_blocking.gd"
const ROUTE_1_SCENE := "res://scenes/overworld/kanto/routes/kanto_route_1.tscn"
const PALLET_TOWN_SCENE := "res://scenes/overworld/kanto/towns/pallet_town/pallet_town.tscn"
const VIRIDIAN_CITY_SCENE := "res://scenes/overworld/kanto/towns/viridian_city/viridian_city.tscn"
const LAVENDER_TOWN_SCENE := "res://scenes/overworld/kanto/towns/lavender_town/lavender_town.tscn"

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_metadata_service()
	_check_overworld_pokemon_script()
	_check_overworld_pokemon_scene()
	_check_runtime_home_mugshot()
	_check_armored_mewtwo()
	_check_pokemon_blocking_container()
	_check_route_1_example_placement()
	_check_town_placements()

	quit(1 if failed else 0)


func _check_metadata_service() -> void:
	var project_text := _read_text(PROJECT_CONFIG)
	_check_true(project_text.contains("OverworldPokemonMetadataService=\"*res://scripts/services/overworld_pokemon_metadata_service.gd\""), "OverworldPokemonMetadataService is autoloaded")

	var text := _read_text(OVERWORLD_POKEMON_METADATA_SERVICE_SCRIPT)
	_check_true(text.contains("func get_overworld_pokemon_metadata(overworld_pokemon_id: String) -> Dictionary:"), "OverworldPokemonMetadataService exposes fetch API")
	_check_true(text.contains("OVERWORLD_POKEMON_METADATA_ENDPOINT := \"/overworld-pokemon/%s\""), "OverworldPokemonMetadataService uses backend endpoint")
	_check_true(text.contains("pokemon_metadata[\"speciesId\"]"), "OverworldPokemonMetadataService normalizes speciesId")
	_check_true(text.contains("pokemon_metadata[\"dialogueId\"]"), "OverworldPokemonMetadataService normalizes dialogueId")


func _check_overworld_pokemon_script() -> void:
	var text := _read_text(OVERWORLD_POKEMON_SCRIPT)
	_check_true(text.contains("extends BaseNPC"), "OverworldPokemon extends BaseNPC")
	_check_true(text.contains("class_name OverworldPokemon"), "OverworldPokemon class exists")
	_check_true(text.contains("@export var overworld_pokemon_id := \"\""), "OverworldPokemon exports overworld_pokemon_id")
	_check_true(text.contains("@export var species_id := \"\""), "OverworldPokemon exports species_id")
	_check_true(text.contains("@export var level := 5"), "OverworldPokemon exports level")
	_check_true(text.contains("@export var auto_resolve_follower_sprite := true"), "OverworldPokemon auto-resolves follower sprites")
	_check_true(text.contains("OverworldPokemonMetadataService.get_overworld_pokemon_metadata(overworld_pokemon_id)"), "OverworldPokemon loads backend metadata")
	_check_true(text.contains("NpcDialogueService.resolve_lines("), "OverworldPokemon resolves backend dialogue centrally")
	_check_true(text.contains("FollowerSpriteService.get_sprite_frames(resolved_species_id, shiny)"), "OverworldPokemon uses follower sprite animations")
	_check_true(text.contains("sprite.sprite_frames = follower_sprite_frames"), "OverworldPokemon applies resolved follower sprite frames")
	_check_true(text.contains("sprite.animation != animation_name or not sprite.is_playing()"), "OverworldPokemon does not restart active walk loops")
	_check_true(text.contains("_should_keep_walk_animation_after_step(direction)"), "OverworldPokemon keeps walk loops between continuous steps")
	_check_true(text.contains("func _resolve_home_mugshot() -> void:"), "OverworldPokemon can resolve HOME mugshots")
	_check_true(text.contains("PokemonAssets.load_home_sprite(species_id, shiny)"), "OverworldPokemon uses the central HOME sprite resolver")
	_check_true(
		text.find("_ready_base_npc()") < text.find("_resolve_home_mugshot()"),
		"OverworldPokemon applies its HOME mugshot after generic NPC portrait resolution"
	)
	_check_true(text.contains("await _process_base_npc()"), "OverworldPokemon reuses BaseNPC movement")
	_check_true(text.contains("\"%s cries out!\" % _get_pokemon_display_name()"), "OverworldPokemon derives fallback cry text from Pokemon name")


func _check_overworld_pokemon_scene() -> void:
	var text := _read_text(OVERWORLD_POKEMON_SCENE)
	_check_true(text.contains("res://scripts/world/npcs/overworld_pokemon.gd"), "OverworldPokemon scene uses script")
	_check_true(text.contains("assets/followers/LILLIPUP.png"), "OverworldPokemon scene has placeholder Pokemon sprite")
	_check_true(text.contains("species_id = \"lillipup\""), "OverworldPokemon scene defines species_id")
	_check_true(text.contains("npc_sprite_frames = SubResource"), "OverworldPokemon scene defines sprite frames")


func _check_runtime_home_mugshot() -> void:
	var packed_scene := load(OVERWORLD_POKEMON_SCENE) as PackedScene
	var pokemon := packed_scene.instantiate()
	get_root().add_child(pokemon)
	var initial_mugshot := pokemon.get("mugshot") as Texture2D
	_check_true(
		initial_mugshot != null and initial_mugshot.resource_path.ends_with("/Lillipup.png"),
		"OverworldPokemon replaces the dialogue fallback with its HOME icon at runtime"
	)

	pokemon.call("_apply_overworld_pokemon_metadata", {
		"speciesId": "pikachu",
		"name": "Pikachu",
	})
	var metadata_mugshot := pokemon.get("mugshot") as Texture2D
	_check_true(
		metadata_mugshot != null and metadata_mugshot.resource_path.ends_with("/Pikachu.png"),
		"OverworldPokemon refreshes its HOME icon from authoritative species metadata"
	)
	pokemon.free()


func _check_armored_mewtwo() -> void:
	var scene := load("res://scenes/world/story/armored_mewtwo.tscn") as PackedScene
	var actor = scene.instantiate()
	root.add_child(actor)
	actor._apply_overworld_pokemon_metadata({"speciesId": "mewtwo"})
	var sheet := load("res://assets/npcs/story/armored_mewtwo.png") as Texture2D
	var sprite: AnimatedSprite2D = actor.sprite
	var frames := sprite.sprite_frames
	_check_true(sheet.get_size() == Vector2(256, 256), "Armored Mewtwo keeps the original 4x4 sheet")
	_check_true(actor.mugshot is AtlasTexture and actor.mugshot.atlas == sheet,
		"Story portrait survives a metadata refresh")
	var directions := [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]
	var names := ["down", "left", "right", "up"]
	for row in 4:
		actor._set_idle_frame(directions[row])
		var idle := frames.get_frame_texture(sprite.animation, 0) as AtlasTexture
		_check_true(sprite.animation == "idle_" + names[row] and not sprite.is_playing()
			and idle.atlas == sheet and idle.region == Rect2(0, row * 64, 64, 64),
			"Armored Mewtwo faces %s when idle" % names[row])
		actor._play_walk_animation(directions[row])
		_check_true(sprite.animation == "walk_" + names[row] and sprite.is_playing()
			and frames.get_frame_count(sprite.animation) == 4 and frames.get_animation_loop(sprite.animation),
			"Armored Mewtwo loops four frames walking %s" % names[row])
		for column in 4:
			var frame := frames.get_frame_texture(sprite.animation, column) as AtlasTexture
			_check_true(frame.atlas == sheet and frame.region == Rect2(column * 64, row * 64, 64, 64),
				"Armored Mewtwo uses the original cell %d,%d" % [column, row])
	var regular := FollowerSpriteService.get_sprite_frames("mewtwo", false)
	var front := regular.get_frame_texture("idle_down", 0) as AtlasTexture
	_check_true(front.atlas != sheet, "The player follower keeps its ordinary Mewtwo sprite")
	actor.free()


func _check_pokemon_blocking_container() -> void:
	var text := _read_text(MAP_CHARACTER_BLOCKING_SCRIPT)
	_check_true(text.contains("\"Entities/Pokemon\""), "MapCharacterBlocking includes Pokemon container")


func _check_route_1_example_placement() -> void:
	var text := _read_text(ROUTE_1_SCENE)
	_check_true(text.contains("res://scenes/npcs/overworld_pokemon.tscn"), "Route 1 references OverworldPokemon scene")
	_check_true(text.contains("parent=\"Entities/Pokemon\""), "Route 1 places OverworldPokemon under Entities/Pokemon")
	_check_true(text.contains("overworld_pokemon_id = \"kanto_route_1_lillipup_1\""), "Route 1 Lillipup uses backend metadata id")
	_check_true(text.contains("overworld_pokemon_id = \"kanto_route_1_pidgey_1\""), "Route 1 Pidgey uses backend metadata id")
	_check_true(text.contains("species_id = \"pidgey\""), "Route 1 Pidgey overrides species_id")

func _check_town_placements() -> void:
	var pallet_town_text := _read_text(PALLET_TOWN_SCENE)
	_check_true(
		pallet_town_text.contains('overworld_pokemon_id = "kanto_pallet_town_horsea_1"'),
		"Pallet Town places its Horsea metadata id"
	)
	_check_true(
		pallet_town_text.contains('overworld_pokemon_id = "kanto_pallet_town_pikachu_1"'),
		"Pallet Town places its Pikachu metadata id"
	)

	var viridian_city_text := _read_text(VIRIDIAN_CITY_SCENE)
	_check_true(
		not viridian_city_text.contains('overworld_pokemon_id = "kanto_pallet_town_'),
		"Viridian City does not reuse Pallet Town overworld Pokemon ids"
	)

	var lavender_town_text := _read_text(LAVENDER_TOWN_SCENE)
	for pokemon_id: String in [
		"kanto_lavender_town_mountain_geodude_1",
		"kanto_lavender_town_mountain_machop_1",
		"kanto_lavender_town_mountain_gligar_1",
		"kanto_lavender_town_mountain_noibat_1",
	]:
		_check_true(lavender_town_text.contains('overworld_pokemon_id = "%s"' % pokemon_id),
			"Lavender Town places mountain Pokemon %s" % pokemon_id)
	for pokemon_id: String in [
		"kanto_lavender_town_growlithe_1",
		"kanto_lavender_town_hoothoot_1",
	]:
		_check_true(lavender_town_text.contains('overworld_pokemon_id = "%s"' % pokemon_id),
			"Lavender Town places town Pokemon %s" % pokemon_id)


func _read_text(path: String) -> String:
	var file := FileAccess.open(ProjectSettings.globalize_path(path), FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _check_true(condition: bool, message: String) -> void:
	if condition:
		print("PASS %s" % message)
		return

	failed = true
	push_error("FAIL %s" % message)
