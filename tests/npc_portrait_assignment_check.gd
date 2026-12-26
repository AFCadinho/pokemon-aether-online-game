extends SceneTree

const PortraitCatalogScript := preload("res://scripts/services/trainer_portrait_catalog.gd")
const ASSIGNMENTS_PATH := "res://data/npc_portraits/npc_portrait_assignments.json"
const REQUIRED_NPC_IDS: Array[String] = [
	"kanto_saffron_dojo_guide",
	"kanto_silph_co_11f_president",
	"kanto_route_12_fisherman_andrew",
	"kanto_route_13_picnicker_gwen",
	"kanto_route_14_bird_keeper_mitch",
	"kanto_ss_anne_chef",
	"kanto_alpha_gym_brock",
	"kanto_alpha_gym_lt_surge",
	"kanto_alpha_gym_misty",
	"kanto_cerulean_city_gym_attendant",
	"kanto_cerulean_city_gym_picnicker_diana",
	"kanto_cerulean_city_gym_swimmer_briana",
	"kanto_cerulean_city_gym_swimmer_luis",
	"kanto_cerulean_city_patrol_officer",
	"kanto_lavender_town_resident",
	"kanto_oaklab_oak_1",
	"kanto_oaks_lab_gary",
	"kanto_pallet_town_fishing_guru",
	"kanto_pallet_town_north_guard",
	"kanto_pewter_city_pokemon_center_clerk",
	"kanto_pewter_city_pokemon_center_clerk_2",
	"kanto_pewter_city_pokemon_center_nurse_joy",
	"kanto_players_house_father",
	"kanto_players_house_mom",
	"kanto_route_1_dadinho",
	"kanto_rivals_house_daisy",
	"kanto_route_1_north_guard",
	"kanto_route_3_pokemon_center_clerk",
	"kanto_route_3_pokemon_center_clerk_2",
	"kanto_route_3_pokemon_center_magikarp_salesman",
	"kanto_viridian_city_ace_trainer_victor",
	"kanto_viridian_city_gardener_mabel",
	"kanto_viridian_city_north_route_guard",
	"kanto_viridian_city_pokemon_center_clerk",
	"kanto_viridian_city_pokemon_center_clerk_2",
	"kanto_viridian_city_pokemon_center_nurse_joy",
	"kanto_viridian_city_rocket_grunt_rook",
	"kanto_viridian_city_south_route_guard",
	"kanto_viridian_city_west_route_guard",
]

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog := PortraitCatalogScript.new()
	root.add_child(catalog)
	var assignments := catalog.get_assignments()
	var npc_ids := assignments.get("npc_ids", {}) as Dictionary
	var definition_ids := assignments.get("npc_definition_ids", {}) as Dictionary
	var preserved := assignments.get("preserve_existing", []) as Array

	for npc_id: String in REQUIRED_NPC_IDS:
		_check_true(
			npc_ids.has(npc_id) or preserved.has(npc_id),
			"Existing NPC has a portrait assignment or explicit custom portrait: %s" % npc_id
		)
	for portrait_id: Variant in npc_ids.values():
		_check_true(catalog.has_portrait(str(portrait_id)), "NPC portrait exists: %s" % portrait_id)
	for portrait_id: Variant in definition_ids.values():
		_check_true(catalog.has_portrait(str(portrait_id)), "Profile portrait exists: %s" % portrait_id)

	_check_equal(
		catalog.resolve_portrait_id("", "kanto_oaklab_oak_1", ""),
		"showdown_oak",
		"Named NPC resolves its exact portrait"
	)
	var lavender := (load("res://scenes/overworld/kanto/towns/lavender_town/lavender_town.tscn") as PackedScene).instantiate()
	var resident := lavender.get_node("Entities/NPCs/LavenderResident")
	_check_equal(
		catalog.resolve_portrait_id(resident.get("portrait_id"), resident.get("npc_id"), resident.get("npc_definition_id")),
		"showdown_madame_gen6",
		"Lavender Resident resolves the elderly female Madame portrait"
	)
	_check_true(
		lavender.get_node("StoryTriggers/LavenderArrival").call("_resolve_story_host") == resident,
		"Lavender arrival quest uses the Resident and her assigned portrait"
	)
	var resident_texture := catalog.get_texture("showdown_madame_gen6")
	_check_true(
		resident_texture != null and resident_texture.get_size() == Vector2(80, 80),
		"Lavender Resident portrait loads at its catalog dimensions"
	)
	lavender.free()
	_check_equal(
		catalog.resolve_portrait_id("", "", "pokemon_center_move_mentor"),
		"showdown_pokemaniac_gen6",
		"Move Maniac resolves its matching Showdown portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "", "pokemon_center_move_deleter"),
		"showdown_gentleman_gen6",
		"Move Deleter resolves its matching Showdown portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "kanto_alpha_gym_lt_surge", ""),
		"showdown_ltsurge",
		"Lt. Surge resolves his exact Showdown portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "kanto_cerulean_city_gym_attendant", ""),
		"showdown_trialguide",
		"Cerulean Gym attendant resolves the matching Showdown guide portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "kanto_pallet_town_north_guard", ""),
		"showdown_policeman_gen7",
		"Pallet Town route guard resolves the shared police portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "kanto_route_1_north_guard", ""),
		"showdown_policeman_gen7",
		"Route 1 route guard resolves the shared police portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id(
			"",
			"kanto_route_3_pokemon_center_clerk",
			"kanto_route_3_pokemon_center_clerk"
		),
		"showdown_pokemonbreeder_gen4",
		"Route 3 market seller resolves its clerk portrait instead of the dialogue fallback"
	)
	_check_equal(
		catalog.resolve_portrait_id(
			"",
			"kanto_route_3_pokemon_center_magikarp_salesman",
			""
		),
		"showdown_pokefan_gen6",
		"Magikarp Salesman uses the male Poke Fan portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "kanto_viridian_city_rocket_grunt_rook", ""),
		"showdown_rainbowrocketgrunt",
		"Master Thief Rook resolves the male Team Rocket portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "kanto_viridian_city_gardener_mabel", "trainer_class_elder"),
		"showdown_agatha_lgpe",
		"Gardener Mabel resolves her elderly female portrait instead of the generic elder portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "kanto_viridian_city_ace_trainer_victor", "trainer_class_ace_trainer_m"),
		"showdown_acetrainer_gen6",
		"Ace Trainer Victor resolves his Showdown Ace Trainer portrait instead of the default portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id(
			"",
			"kanto_cerulean_city_ace_trainer_lila",
			"trainer_class_ace_trainer_f"
		),
		"showdown_acetrainerf_gen6",
		"Ace Trainer Lila resolves her female Showdown Ace Trainer portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id(
			"",
			"kanto_cerulean_city_ace_trainer_bram",
			"trainer_class_ace_trainer_m"
		),
		"showdown_acetrainer_gen6",
		"Ace Trainer Bram resolves his male Showdown Ace Trainer portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "unlisted_nurse", "pokemon_center_nurse"),
		"showdown_pokemoncenterlady",
		"Reusable NPC resolves its profile portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "unlisted_seller", "pokemart_seller"),
		"showdown_pokemonbreeder_gen4",
		"Poké Mart item sellers use the Gen 4 Pokémon Breeder portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "unlisted_buyer", "pokemart_buyer"),
		"showdown_pokemonbreeder_gen4",
		"Poké Mart item buyers use the Gen 4 Pokémon Breeder portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id(
			"",
			"kanto_viridian_city_pokemon_center_clerk_2",
			"pokemart_buyer"
		),
		"showdown_pokemonbreeder_gen4",
		"Placed Poké Mart buyers keep the shared breeder portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("showdown_red_lgpe", "kanto_oaklab_oak_1", ""),
		"showdown_red_lgpe",
		"Scene/profile override takes precedence"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "kanto_cerulean_city_patrol_officer", "trainer_class_policeman"),
		"",
		"Officer Jenny preserves her scene-assigned custom portrait"
	)
	_check_equal(
		catalog.resolve_portrait_id("", "kanto_players_house_father", "pokemart_seller"),
		"",
		"Dadinho preserves his custom portrait"
	)
	var oak_texture := catalog.get_texture("showdown_oak")
	_check_true(oak_texture != null, "Assigned portrait texture loads on demand")
	_check_true(catalog.get_texture("showdown_oak") == oak_texture, "Loaded portrait texture is cached")
	var breeder_texture := catalog.get_texture("showdown_pokemonbreeder_gen4")
	_check_true(breeder_texture != null, "Gen 4 Pokémon Breeder portrait texture loads on demand")
	_check_true(
		breeder_texture != null and breeder_texture.get_size() == Vector2(80, 80),
		"Gen 4 Pokémon Breeder portrait keeps its catalog dimensions"
	)

	catalog.queue_free()
	quit(1 if failed else 0)


func _check_equal(actual: Variant, expected: Variant, label: String) -> void:
	_check_true(actual == expected, "%s (expected %s, got %s)" % [label, expected, actual])


func _check_true(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
		return
	failed = true
	push_error("FAIL %s" % label)
