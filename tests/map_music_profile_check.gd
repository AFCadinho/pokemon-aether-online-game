extends SceneTree

const MapMetadataScript := preload("res://scripts/world/map_metadata.gd")
const MUSIC_CATALOG_PATH := "res://data/music_catalog.json"
const POKEMON_TOWER_SCENE_PATH := "res://scenes/overworld/kanto/towns/lavender_town/pokemon_tower.tscn"
const POKEMON_TOWER_TRACK_ID := "overworld.kanto.interior.pokemon_tower_remastered_zame"
const POKEMON_TOWER_TRACK := "res://assets/music/overworld/kanto/interiors/pokemon_tower_remastered_zame.ogg"
const PLAYERS_HOUSE_SCENE_PATH := "res://scenes/overworld/kanto/towns/pallet_town/players_house.tscn"
const OAKS_LAB_SCENE_PATH := "res://scenes/overworld/kanto/towns/pallet_town/oaks_lab.tscn"
const POKEMON_CENTER_TEMPLATE_PATH := "res://scenes/overworld/kanto/reusable_interiors/pokemon_center_template.tscn"
const ROUTE_3_SCENE_PATH := "res://scenes/overworld/kanto/routes/kanto_route_3.tscn"
const ROUTE_22_SCENE_PATH := "res://scenes/overworld/kanto/routes/kanto_route_22.tscn"
const ROUTE_11_SCENE_PATH := "res://scenes/overworld/kanto/routes/kanto_route_11.tscn"
const ROUTE_12_WEST_SCENE_PATH := "res://scenes/overworld/kanto/routes/connections/route_12_west.tscn"
const VERMILION_CITY_SCENE_PATH := "res://scenes/overworld/kanto/towns/vermilion_city/vermilion_city.tscn"
const SS_ANNE_SCENE_PATHS := [
	"res://scenes/overworld/kanto/towns/ss_anne/ss_anne_b1f.tscn",
	"res://scenes/overworld/kanto/towns/ss_anne/ss_anne_1f.tscn",
	"res://scenes/overworld/kanto/towns/ss_anne/ss_anne_2f.tscn",
	"res://scenes/overworld/kanto/towns/ss_anne/ss_anne_3f.tscn",
]
const CERULEAN_CITY_SCENE_PATH := "res://scenes/overworld/kanto/towns/cerulean_city/cerulean_city.tscn"
const SAFFRON_CITY_SCENE_PATH := "res://scenes/overworld/kanto/towns/saffron_city/saffron_city.tscn"
const PEWTER_GYM_SCENE_PATH := "res://scenes/overworld/kanto/towns/pewter_city/pewter_gym.tscn"
const CERULEAN_GYM_SCENE_PATH := "res://scenes/overworld/kanto/towns/cerulean_city/cerulean_gym.tscn"
const MT_MOON_SCENE_PATHS := [
	"res://scenes/overworld/kanto/caves/mt_moon/1f.tscn",
	"res://scenes/overworld/kanto/caves/mt_moon/b1f.tscn",
	"res://scenes/overworld/kanto/caves/mt_moon/b2f.tscn",
]
const PALLET_TOWN_TRACK_ID := "overworld.kanto.pallet_town"
const OAKS_LAB_TRACK_ID := "overworld.kanto.interior.oaks_lab"
const POKEMON_CENTER_TRACK_ID := "overworld.kanto.interior.pokemon_center"
const KANTO_ROUTE_GROUP_PROFILE_ID := "kanto.routes_3_10_16_22"
const KANTO_ROUTE_GROUP_TRACK_ID := "overworld.kanto.routes_3_10_16_22"
const MT_MOON_TRACK_ID := "overworld.kanto.cave.mt_moon"
const CERULEAN_CITY_TRACK_ID := "overworld.kanto.cerulean_city"
const CELADON_CITY_TRACK_ID := "overworld.kanto.celadon_city_remastered_zame"
const CELADON_GAME_CORNER_TRACK_ID := "overworld.kanto.interior.celadon_game_corner_remastered_zame"
const GYM_PROFILE_ID := "gym.interior"
const GYM_TRACK_ID := "overworld.gym.black_white_remastered_zame"
const PALLET_TOWN_TRACK := "res://assets/music/overworld/kanto/towns/pallet_town.ogg"
const OAKS_LAB_TRACK := "res://assets/music/overworld/kanto/interiors/oaks_lab.ogg"
const POKEMON_CENTER_TRACK := "res://assets/music/overworld/kanto/interiors/pokemon_center.ogg"
const KANTO_ROUTE_GROUP_TRACK := "res://assets/music/overworld/kanto/routes/kanto_routes_3_10_16_22.ogg"
const KANTO_ROUTES_11_15_PROFILE_ID := "kanto.routes_11_15"
const KANTO_ROUTES_11_15_TRACK_ID := "overworld.kanto.routes_11_15_zame"
const KANTO_ROUTES_11_15_TRACK := "res://assets/music/overworld/kanto/routes/kanto_routes_11_15.ogg"
const VERMILION_CITY_PROFILE_ID := "kanto.vermilion_city"
const VERMILION_CITY_TRACK_ID := "overworld.kanto.vermilion_city_remastered_zame"
const VERMILION_CITY_TRACK := "res://assets/music/overworld/kanto/towns/vermilion_city_remastered_zame.ogg"
const SS_ANNE_PROFILE_ID := "kanto.ss_anne"
const SS_ANNE_TRACK_ID := "overworld.kanto.ss_anne_zame"
const SS_ANNE_TRACK := "res://assets/music/overworld/kanto/towns/ss_anne.ogg"
const MT_MOON_TRACK := "res://assets/music/overworld/kanto/caves/mt_moon.ogg"
const CERULEAN_CITY_TRACK := "res://assets/music/overworld/kanto/towns/cerulean_city.ogg"
const CELADON_CITY_TRACK := "res://assets/music/overworld/kanto/towns/celadon_city_remastered_zame.ogg"
const CELADON_GAME_CORNER_TRACK := "res://assets/music/overworld/kanto/interiors/celadon_game_corner_remastered_zame.ogg"
const GYM_TRACK := "res://assets/music/overworld/gyms/black_white_gym_theme_remastered_zame.ogg"
const AETHER_CLASH_DUEL_TRACK_ID := "overworld.aether_clash.duel"
const AETHER_CLASH_DUEL_TRACK := "res://assets/music/overworld/aether_clash/aether_clash_duel.ogg"

var failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var inherited_interior := MapMetadataScript.new()
	inherited_interior.music_profile_id = "kanto.pallet_town"
	_check_equal(inherited_interior.get_music_profile_id(), "kanto.pallet_town", "Map metadata exposes its music profile")
	_check_equal(inherited_interior.get_music_track_id(), "", "A regular interior has no explicit music override")

	var catalog := JSON.parse_string(FileAccess.get_file_as_string(MUSIC_CATALOG_PATH)) as Dictionary
	var tracks: Dictionary = catalog.get("tracks", {}) as Dictionary
	var profiles: Dictionary = catalog.get("map_profiles", {}) as Dictionary
	_check_equal(str(profiles.get("kanto.pallet_town", "")), PALLET_TOWN_TRACK_ID, "Pallet Town profile resolves to its catalog track")
	_check_equal(str((tracks.get(PALLET_TOWN_TRACK_ID, {}) as Dictionary).get("path", "")), PALLET_TOWN_TRACK, "Pallet Town catalog track has the expected path")
	_check_equal(str(profiles.get(KANTO_ROUTE_GROUP_PROFILE_ID, "")), KANTO_ROUTE_GROUP_TRACK_ID, "Kanto route group profile resolves to its catalog track")
	_check_equal(str((tracks.get(KANTO_ROUTE_GROUP_TRACK_ID, {}) as Dictionary).get("path", "")), KANTO_ROUTE_GROUP_TRACK, "Kanto route group catalog track has the expected path")
	_check_equal(str(profiles.get(KANTO_ROUTES_11_15_PROFILE_ID, "")), KANTO_ROUTES_11_15_TRACK_ID, "Routes 11–15 profile resolves to its catalog track")
	_check_equal(str((tracks.get(KANTO_ROUTES_11_15_TRACK_ID, {}) as Dictionary).get("path", "")), KANTO_ROUTES_11_15_TRACK, "Routes 11–15 catalog track has the expected path")
	_check_equal(str(profiles.get(VERMILION_CITY_PROFILE_ID, "")), VERMILION_CITY_TRACK_ID, "Vermilion City profile resolves to its catalog track")
	_check_equal(str((tracks.get(VERMILION_CITY_TRACK_ID, {}) as Dictionary).get("path", "")), VERMILION_CITY_TRACK, "Vermilion City catalog track has the expected path")
	_check_equal(str(profiles.get(SS_ANNE_PROFILE_ID, "")), SS_ANNE_TRACK_ID, "S.S. Anne profile resolves to its catalog track")
	_check_equal(str((tracks.get(SS_ANNE_TRACK_ID, {}) as Dictionary).get("path", "")), SS_ANNE_TRACK, "S.S. Anne catalog track has the expected path")
	inherited_interior.music_track_id = OAKS_LAB_TRACK_ID
	_check_equal(inherited_interior.get_music_track_id(), OAKS_LAB_TRACK_ID, "An explicit interior catalog track is exposed")

	_check_scene_track(PLAYERS_HOUSE_SCENE_PATH, 'music_profile_id = "kanto.pallet_town"', "Player's House inherits Pallet Town music")
	_check_scene_track(OAKS_LAB_SCENE_PATH, 'music_track_id = "%s"' % OAKS_LAB_TRACK_ID, "Oak's Lab uses its dedicated catalog track")
	_check_scene_track(POKEMON_CENTER_TEMPLATE_PATH, 'music_track_id = "%s"' % POKEMON_CENTER_TRACK_ID, "Pokémon Centers use their dedicated catalog track")
	_check_scene_track(ROUTE_3_SCENE_PATH, 'music_profile_id = "%s"' % KANTO_ROUTE_GROUP_PROFILE_ID, "Route 3 uses the shared Kanto route group profile")
	_check_scene_track(ROUTE_22_SCENE_PATH, 'music_profile_id = "%s"' % KANTO_ROUTE_GROUP_PROFILE_ID, "Route 22 uses the shared Kanto route group profile")
	_check_scene_track(ROUTE_11_SCENE_PATH, 'music_profile_id = "%s"' % KANTO_ROUTES_11_15_PROFILE_ID, "Route 11 uses the Routes 11–15 profile")
	_check_scene_track(ROUTE_12_WEST_SCENE_PATH, 'music_profile_id = "%s"' % KANTO_ROUTES_11_15_PROFILE_ID, "Route 12 West uses the Routes 11–15 profile")
	_check_scene_track(VERMILION_CITY_SCENE_PATH, 'music_profile_id = "%s"' % VERMILION_CITY_PROFILE_ID, "Vermilion City uses its remastered profile")
	for scene_path: String in SS_ANNE_SCENE_PATHS:
		_check_scene_track(scene_path, 'music_profile_id = "%s"' % SS_ANNE_PROFILE_ID, "%s uses the S.S. Anne profile" % scene_path)
	_check_equal(str((tracks.get(MT_MOON_TRACK_ID, {}) as Dictionary).get("path", "")), MT_MOON_TRACK, "Mt. Moon catalog track has the expected path")
	for scene_path: String in MT_MOON_SCENE_PATHS:
		_check_scene_track(scene_path, 'music_track_id = "%s"' % MT_MOON_TRACK_ID, "%s uses the dedicated Mt. Moon track" % scene_path)
	_check_equal(str((tracks.get(CERULEAN_CITY_TRACK_ID, {}) as Dictionary).get("path", "")), CERULEAN_CITY_TRACK, "Cerulean City catalog track has the expected path")
	_check_scene_track(CERULEAN_CITY_SCENE_PATH, 'music_profile_id = "kanto.cerulean_city"', "Cerulean City uses its shared music profile")
	_check_equal(str((tracks.get(CELADON_CITY_TRACK_ID, {}) as Dictionary).get("path", "")), CELADON_CITY_TRACK, "Celadon City catalog track has the expected path")
	_check_scene_track("res://scenes/overworld/kanto/towns/celadon_city/celadon_city.tscn", 'music_profile_id = "kanto.celadon_city"', "Celadon City uses its shared music profile")
	_check_equal(str((tracks.get(CELADON_GAME_CORNER_TRACK_ID, {}) as Dictionary).get("path", "")), CELADON_GAME_CORNER_TRACK, "Celadon Game Corner catalog track has the expected path")
	_check_scene_track("res://scenes/overworld/kanto/towns/celadon_city/game_corner.tscn", 'music_track_id = "%s"' % CELADON_GAME_CORNER_TRACK_ID, "Celadon Game Corner uses its dedicated catalog track")
	_check_equal(str(profiles.get(GYM_PROFILE_ID, "")), GYM_TRACK_ID, "Gym interior profile resolves to its catalog track")
	_check_equal(str((tracks.get(GYM_TRACK_ID, {}) as Dictionary).get("path", "")), GYM_TRACK, "Gym catalog track has the expected path")
	_check_equal(str(profiles.get("aether_clash.duel", "")), AETHER_CLASH_DUEL_TRACK_ID, "Aether Clash Duel profile resolves to its dedicated track")
	_check_equal(str((tracks.get(AETHER_CLASH_DUEL_TRACK_ID, {}) as Dictionary).get("path", "")), AETHER_CLASH_DUEL_TRACK, "Aether Clash Duel catalog track has the expected path")
	_check_scene_track(SAFFRON_CITY_SCENE_PATH, 'music_profile_id = "kanto.pewter_city"', "Saffron City plays the Pewter City theme")
	_check_scene_track(PEWTER_GYM_SCENE_PATH, 'music_profile_id = "%s"' % GYM_PROFILE_ID, "Pewter Gym uses the shared gym interior profile")
	_check_scene_track(CERULEAN_GYM_SCENE_PATH, 'music_profile_id = "%s"' % GYM_PROFILE_ID, "Cerulean Gym uses the shared gym interior profile")
	_check(FileAccess.file_exists(OAKS_LAB_TRACK), "Oak's Lab OGG is included in the project")
	_check(FileAccess.file_exists(POKEMON_CENTER_TRACK), "Pokémon Center OGG is included in the project")
	_check(FileAccess.file_exists(MT_MOON_TRACK), "Mt. Moon OGG is included in the project")
	_check(FileAccess.file_exists(CERULEAN_CITY_TRACK), "Cerulean City OGG is included in the project")
	_check(FileAccess.file_exists(CELADON_CITY_TRACK), "Celadon City OGG is included in the project")
	_check(FileAccess.file_exists(CELADON_GAME_CORNER_TRACK), "Celadon Game Corner OGG is included in the project")
	_check(FileAccess.file_exists(KANTO_ROUTES_11_15_TRACK), "Routes 11–15 OGG is included in the project")
	_check(FileAccess.file_exists(VERMILION_CITY_TRACK), "Vermilion City OGG is included in the project")
	_check(FileAccess.file_exists(SS_ANNE_TRACK), "S.S. Anne OGG is included in the project")
	_check(FileAccess.file_exists(GYM_TRACK), "Gym OGG is included in the project")
	_check(FileAccess.file_exists(AETHER_CLASH_DUEL_TRACK), "Aether Clash Duel OGG is included in the project")
	_check(ResourceLoader.exists(CERULEAN_CITY_TRACK), "Godot recognizes the Cerulean City OGG resource")
	var cerulean_stream := load(CERULEAN_CITY_TRACK) as AudioStream
	_check(cerulean_stream != null and cerulean_stream.get_length() > 130.0, "Cerulean City OGG decodes as a complete audio stream")
	_check(ResourceLoader.exists(GYM_TRACK), "Godot recognizes the gym OGG resource")
	var gym_stream := load(GYM_TRACK) as AudioStream
	_check(gym_stream != null and gym_stream.get_length() > 70.0, "Gym OGG decodes as a complete audio stream")
	for track_path: String in [KANTO_ROUTES_11_15_TRACK, VERMILION_CITY_TRACK, SS_ANNE_TRACK]:
		_check(ResourceLoader.exists(track_path), "%s is recognized as a Godot resource" % track_path)
		var music_stream := load(track_path) as AudioStream
		_check(music_stream != null and music_stream.get_length() > 120.0, "%s decodes as a complete audio stream" % track_path)

	var lavender_track := "res://assets/music/overworld/kanto/towns/lavender_town_remastered_zame.ogg"
	var lavender_stream := load(lavender_track) as AudioStreamOggVorbis
	_check(lavender_stream != null and absf(lavender_stream.get_length() - 160.04) < 1.0,
		"Lavender Town OGG decodes with the complete source duration")
	var music_manager := load("res://scripts/services/music_manager.gd").new() as Node
	var fuchsia_scene := load("res://scenes/overworld/kanto/towns/fuchsia_city/fuchsia_city.tscn") as PackedScene
	var fuchsia_map := fuchsia_scene.instantiate()
	_check_equal(music_manager.call("get_map_music_path", fuchsia_map), CERULEAN_CITY_TRACK,
		"Fuchsia City resolves the shared Cerulean City track")
	fuchsia_map.free()
	var saffron := (load(SAFFRON_CITY_SCENE_PATH) as PackedScene).instantiate()
	var saffron_track: String = music_manager.call("get_map_music_path", saffron)
	_check_equal(saffron_track, music_manager.call("get_music_profile_track_path", "kanto.pewter_city"),
		"Saffron City resolves its shared Pewter theme")
	saffron.free()
	var expected_tracks := {
		"towns/saffron_city/saffron_fighting_dojo.tscn": saffron_track,
		"towns/saffron_city/saffron_gym.tscn": GYM_TRACK,
		"towns/saffron_city/pokemon_center.tscn": POKEMON_CENTER_TRACK,
		"towns/celadon_city/celadon_prize_corner.tscn": CELADON_CITY_TRACK,
		"towns/cerulean_city/bike_store.tscn": CERULEAN_CITY_TRACK,
		"transition_buildings/safari_zone_gate.tscn": CERULEAN_CITY_TRACK,
	}
	for route in [5, 6, 7, 8]:
		expected_tracks["transition_buildings/route_%d_saffron_gate.tscn" % route] = music_manager.call("get_music_track_path", "overworld.kanto.route.1")
	for relative_path: String in expected_tracks:
		var map := (load("res://scenes/overworld/kanto/" + relative_path) as PackedScene).instantiate()
		_check_equal(music_manager.call("get_map_music_path", map), expected_tracks[relative_path],
			"%s resolves the expected map theme" % relative_path)
		map.free()
	for scene_path: String in [
		"res://scenes/overworld/kanto/towns/celadon_city/celadon_city.tscn",
		"res://scenes/overworld/kanto/towns/celadon_city/game_corner.tscn",
	]:
		var celadon_map := (load(scene_path) as PackedScene).instantiate()
		var expected_track := CELADON_CITY_TRACK if scene_path.ends_with("/celadon_city.tscn") else CELADON_GAME_CORNER_TRACK
		_check_equal(music_manager.call("get_map_music_path", celadon_map), expected_track,
			"%s resolves its Celadon soundtrack through the runtime manager" % scene_path)
		celadon_map.free()
		var celadon_stream := load(expected_track) as AudioStreamOggVorbis
		_check(celadon_stream != null and celadon_stream.get_length() > 0,
			"%s decodes as a complete music stream" % expected_track)
	for scene_path: String in [
		"res://scenes/overworld/kanto/towns/lavender_town/lavender_town.tscn",
	]:
		var map := (load(scene_path) as PackedScene).instantiate()
		_check_equal(music_manager.call("get_map_music_path", map), lavender_track,
			"%s resolves Lavender Town music through the runtime manager" % scene_path)
		map.free()
	_check_equal(str((tracks.get(POKEMON_TOWER_TRACK_ID, {}) as Dictionary).get("path", "")),
		POKEMON_TOWER_TRACK, "Pokémon Tower catalog entry resolves to its own soundtrack")
	_check_scene_track(POKEMON_TOWER_SCENE_PATH, 'music_track_id = "%s"' % POKEMON_TOWER_TRACK_ID,
		"Pokémon Tower uses its dedicated catalog track")
	var tower := (load(POKEMON_TOWER_SCENE_PATH) as PackedScene).instantiate()
	_check_equal(music_manager.call("get_map_music_path", tower), POKEMON_TOWER_TRACK,
		"Pokémon Tower resolves its dedicated soundtrack through the runtime manager")
	tower.free()
	var tower_stream := load(POKEMON_TOWER_TRACK) as AudioStreamOggVorbis
	_check(tower_stream != null and absf(tower_stream.get_length() - 181.866667) < 1.0,
		"Pokémon Tower OGG decodes with the complete source duration")
	for cave_name: String in ["diglett_cave", "rock_tunnel"]:
		var expected_track := (
			"res://assets/music/overworld/kanto/routes/viridian_forest.ogg"
			if cave_name == "diglett_cave" else MT_MOON_TRACK
		)
		var cave_directory := "res://scenes/overworld/kanto/caves/" + cave_name
		for scene_file: String in DirAccess.get_files_at(cave_directory):
			if not scene_file.ends_with(".tscn"):
				continue
			var map := (load(cave_directory.path_join(scene_file)) as PackedScene).instantiate()
			_check_equal(music_manager.call("get_map_music_path", map), expected_track,
				"%s/%s selects the requested cave theme at runtime" % [cave_name, scene_file])
			map.free()
		var stream := load(expected_track) as AudioStream
		_check(stream != null and stream.get_length() > 0, "%s theme decodes successfully" % cave_name)
	var hideout_track := "res://assets/music/overworld/kanto/interiors/rocket_hideout_remastered_zame.ogg"
	var hideout_stream := load(hideout_track) as AudioStreamOggVorbis
	_check(hideout_stream != null and absf(hideout_stream.get_length() - 161.0) < 1.0,
		"Rocket Hideout OGG decodes with the complete source duration")
	for floor_id: String in ["b1f", "b2f", "b3f", "b4f", "elevator"]:
		var scene_path := "res://scenes/overworld/kanto/towns/celadon_city/rocket_hideout_%s.tscn" % floor_id
		var map := (load(scene_path) as PackedScene).instantiate()
		_check_equal(music_manager.call("get_map_music_path", map), hideout_track,
			"%s selects the shared Rocket Hideout soundtrack at runtime" % floor_id)
		map.free()
	var silph_track := "res://assets/music/overworld/kanto/interiors/silph_co_remix_glitchxcity.ogg"
	var silph_stream := load(silph_track) as AudioStreamOggVorbis
	_check(silph_stream != null and absf(silph_stream.get_length() - 350.928) < 0.1,
		"GlitchxCity's full Silph Co. remix decodes as Ogg Vorbis")
	for floor_id: String in ["1f", "2f", "3f", "4f", "5f", "6f", "7f", "8f", "9f", "10f", "11f", "elevator"]:
		var scene_path := "res://scenes/overworld/kanto/towns/saffron_city/silph_co_%s.tscn" % floor_id
		var map := (load(scene_path) as PackedScene).instantiate()
		_check_equal(music_manager.call("get_map_music_path", map), silph_track,
			"Silph Co. %s shares the building's soundtrack" % floor_id)
		map.free()
	var safari_track := "res://assets/music/overworld/kanto/safari_zone/safari_zone_field_remastered_zame.ogg"
	var safari_stream := load(safari_track) as AudioStreamOggVorbis
	_check(safari_stream != null and absf(safari_stream.get_length() - 132.2) < 1.0,
		"Safari Zone OGG decodes with the complete source duration")
	var safari_directory := "res://scenes/overworld/kanto/safari_zone"
	for scene_file: String in DirAccess.get_files_at(safari_directory):
		if not scene_file.ends_with(".tscn"):
			continue
		var map := (load(safari_directory.path_join(scene_file)) as PackedScene).instantiate()
		_check_equal(music_manager.call("get_map_music_path", map), safari_track,
			"%s selects the shared Safari Zone soundtrack at runtime" % scene_file)
		map.free()
	music_manager.free()
	inherited_interior.free()
	print("map_music_profile_check: %s" % ("FAIL" if failed else "PASS"))
	quit(1 if failed else 0)


func _check_scene_track(scene_path: String, expected_setting: String, label: String) -> void:
	var scene_source := FileAccess.get_file_as_string(scene_path)
	_check(scene_source.contains(expected_setting), label)


func _check(condition: bool, label: String) -> void:
	if condition:
		return
	failed = true
	push_error(label)


func _check_equal(actual: Variant, expected: Variant, label: String) -> void:
	_check(actual == expected, "%s (expected %s, got %s)" % [label, str(expected), str(actual)])
