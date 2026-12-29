extends RefCounted

class_name BattleEnvironmentCatalog

const DEFAULT_ENVIRONMENT_ID := &"grass"
const WATER_ENVIRONMENT_ID := &"water"
const CAVE_ENVIRONMENT_ID := &"cave"
const PVP_STADIUM_ENVIRONMENT_ID := &"pvp_stadium"

const PROFILES: Dictionary = {
	&"sevii_town": "res://resources/battle/environments/sevii/sevii_town.tres",
	&"sevii_beach": "res://resources/battle/environments/sevii/sevii_beach.tres",
	&"sevii_ocean": "res://resources/battle/environments/sevii/sevii_ocean.tres",
	&"sevii_meadow": "res://resources/battle/environments/sevii/sevii_meadow.tres",
	&"sevii_kindle": "res://resources/battle/environments/sevii/sevii_kindle.tres",
	&"sevii_berry": "res://resources/battle/environments/sevii/sevii_berry.tres",
	&"sevii_pattern": "res://resources/battle/environments/sevii/sevii_pattern.tres",
	&"sevii_canyon": "res://resources/battle/environments/sevii/sevii_canyon.tres",
	&"sevii_ruins": "res://resources/battle/environments/sevii/sevii_ruins.tres",
	&"sevii_ember": "res://resources/battle/environments/sevii/sevii_ember.tres",
	&"sevii_icefall": "res://resources/battle/environments/sevii/sevii_icefall.tres",
	&"sevii_icefall_water": "res://resources/battle/environments/sevii/sevii_icefall_water.tres",
	&"sevii_lost": "res://resources/battle/environments/sevii/sevii_lost.tres",
	&"sevii_tanoby": "res://resources/battle/environments/sevii/sevii_tanoby.tres",
	&"sevii_warehouse": "res://resources/battle/environments/sevii/sevii_warehouse.tres",
	&"sevii_trainer_tower_2f": "res://resources/battle/environments/sevii/sevii_trainer_tower_2f.tres",
	&"sevii_trainer_tower_3f": "res://resources/battle/environments/sevii/sevii_trainer_tower_3f.tres",
	&"sevii_trainer_tower_4f": "res://resources/battle/environments/sevii/sevii_trainer_tower_4f.tres",
	&"sevii_trainer_tower_5f": "res://resources/battle/environments/sevii/sevii_trainer_tower_5f.tres",
	&"sevii_trainer_tower_6f": "res://resources/battle/environments/sevii/sevii_trainer_tower_6f.tres",
	&"sevii_trainer_tower_7f": "res://resources/battle/environments/sevii/sevii_trainer_tower_7f.tres",
	&"sevii_trainer_tower_8f": "res://resources/battle/environments/sevii/sevii_trainer_tower_8f.tres",
	&"sevii_trainer_tower_9f": "res://resources/battle/environments/sevii/sevii_trainer_tower_9f.tres",
	&"sevii_crater": "res://resources/battle/environments/sevii/sevii_crater.tres",
	&"sevii_summit": "res://resources/battle/environments/sevii/sevii_summit.tres",
	&"sevii_depths": "res://resources/battle/environments/sevii/sevii_depths.tres",
	&"sevii_birth": "res://resources/battle/environments/sevii/sevii_birth.tres",
	&"celadon_battle_stadium": "res://resources/battle/environments/celadon_battle_stadium.tres",
	&"celadon_game_corner": "res://resources/battle/environments/celadon_game_corner.tres",
	&"vermilion_city_gym": "res://resources/battle/environments/vermilion_city_gym.tres",
	&"fuchsia_gym": "res://resources/battle/environments/fuchsia_gym.tres",
	&"saffron_gym": "res://resources/battle/environments/saffron_gym.tres",
	&"saffron_fighting_dojo": "res://resources/battle/environments/saffron_fighting_dojo.tres",
	&"indigo_plateau_lorelei": "res://resources/battle/environments/indigo_plateau_lorelei.tres",
	&"indigo_plateau_bruno": "res://resources/battle/environments/indigo_plateau_bruno.tres",
	&"indigo_plateau_agatha": "res://resources/battle/environments/indigo_plateau_agatha.tres",
	&"indigo_plateau_lance": "res://resources/battle/environments/indigo_plateau_lance.tres",
	&"indigo_plateau_champion": "res://resources/battle/environments/indigo_plateau_champion.tres",
	&"cinnabar_gym": "res://resources/battle/environments/cinnabar_gym.tres",
	&"viridian_city_gym": "res://resources/battle/environments/viridian_city_gym.tres",
	&"viridian_city_gym_b1f": "res://resources/battle/environments/viridian_city_gym_b1f.tres",
	&"victory_road": "res://resources/battle/environments/victory_road.tres",
	&"pokemon_league_approach": "res://resources/battle/environments/pokemon_league_approach.tres",
	&"seafoam_islands": "res://resources/battle/environments/seafoam_islands.tres",
	&"seafoam_islands_water": "res://resources/battle/environments/seafoam_islands_water.tres",
	&"mt_moon": "res://resources/battle/environments/mt_moon.tres",
	&"diglett_cave": "res://resources/battle/environments/diglett_cave.tres",
	&"rock_tunnel": "res://resources/battle/environments/rock_tunnel.tres",
	&"route_18_mine": "res://resources/battle/environments/route_18_mine.tres",
	&"power_plant": "res://resources/battle/environments/power_plant.tres",
	&"pokemon_mansion": "res://resources/battle/environments/pokemon_mansion.tres",
	&"silph_co": "res://resources/battle/environments/silph_co.tres",
	&"celadon_gym": "res://resources/battle/environments/celadon_gym.tres",
	&"pokemon_tower": "res://resources/battle/environments/pokemon_tower.tres",
	&"rocket_hideout": "res://resources/battle/environments/rocket_hideout.tres",
	&"ss_anne": "res://resources/battle/environments/ss_anne.tres",
	&"pallet_town": "res://resources/battle/environments/pallet_town.tres",
	&"pallet_town_water": "res://resources/battle/environments/pallet_town_water.tres",
	&"viridian_city": "res://resources/battle/environments/viridian_city.tres",
	&"viridian_city_water": "res://resources/battle/environments/viridian_city_water.tres",
	&"pewter_city": "res://resources/battle/environments/pewter_city.tres",
	&"pewter_city_gym": "res://resources/battle/environments/pewter_city_gym.tres",
	&"cerulean_city_gym": "res://resources/battle/environments/cerulean_city_gym.tres",
	&"cerulean_city": "res://resources/battle/environments/cerulean_city.tres",
	&"cerulean_city_water": "res://resources/battle/environments/cerulean_city_water.tres",
	&"route_24": "res://resources/battle/environments/route_24.tres",
	&"route_24_water": "res://resources/battle/environments/route_24_water.tres",
	&"safari_1": "res://resources/battle/environments/safari_1.tres",
	&"safari_1_water": "res://resources/battle/environments/safari_1_water.tres",
	&"safari_2": "res://resources/battle/environments/safari_2.tres",
	&"safari_2_water": "res://resources/battle/environments/safari_2_water.tres",
	&"safari_3": "res://resources/battle/environments/safari_3.tres",
	&"safari_3_water": "res://resources/battle/environments/safari_3_water.tres",
	&"safari_4": "res://resources/battle/environments/safari_4.tres",
	&"safari_4_water": "res://resources/battle/environments/safari_4_water.tres",
	&"route_25": "res://resources/battle/environments/route_25.tres",
	&"route_25_water": "res://resources/battle/environments/route_25_water.tres",

	&"route_2": "res://resources/battle/environments/route_2.tres",
	&"route_2_water": "res://resources/battle/environments/route_2_water.tres",
	&"route_4": "res://resources/battle/environments/route_4.tres",
	&"route_4_water": "res://resources/battle/environments/route_4_water.tres",
	&"route_1_water": "res://resources/battle/environments/route_1_water.tres",
	&"route_1": "res://resources/battle/environments/route_1.tres",
	&"route_22_water": "res://resources/battle/environments/route_22_water.tres",
	&"route_22": "res://resources/battle/environments/route_22.tres",
	&"route_3": "res://resources/battle/environments/route_3.tres",
	DEFAULT_ENVIRONMENT_ID: "res://resources/battle/environments/grass.tres",
	WATER_ENVIRONMENT_ID: "res://resources/battle/environments/water.tres",
	CAVE_ENVIRONMENT_ID: "res://resources/battle/environments/cave.tres",
	PVP_STADIUM_ENVIRONMENT_ID: "res://resources/battle/environments/pvp_stadium.tres",
}


# Keep the latest environment warm. The active battle owns its textures.
static var _prepared := {}

static func replay_id(recording: Dictionary) -> StringName:
	var frames: Array = recording.get("frames", [])
	if frames.is_empty():
		return &""
	var kind := str(frames[0].get("replayKind", "ai_sparring")).strip_edges().to_lower()
	return PVP_STADIUM_ENVIRONMENT_ID if kind == "ai_sparring" else DEFAULT_ENVIRONMENT_ID


# Begin only when the environment is known. Every successful request must
# be collected once, even if mounting the battle UI fails.
static func request_profile(id: StringName) -> StringName:
	if not OS.has_feature("web") and PROFILES.has(id) and not _prepared.has(id):
		if ResourceLoader.load_threaded_request(PROFILES[id]) == OK:
			return id
	return &""


static func collect_profile(ticket: StringName) -> void:
	if ticket == &"":
		return
	var profile := ResourceLoader.load_threaded_get(PROFILES[ticket]) as BattleEnvironmentProfile
	if profile != null:
		_prepared.clear()
		_prepared[ticket] = profile


static func get_profile(
	environment_id: StringName,
	fallback_id: StringName = DEFAULT_ENVIRONMENT_ID
) -> BattleEnvironmentProfile:
	var id := _normalize_environment_id(environment_id)
	if not PROFILES.has(id):
		id = _normalize_environment_id(fallback_id)
	if not PROFILES.has(id):
		id = DEFAULT_ENVIRONMENT_ID
	if _prepared.has(id):
		return _prepared[id] as BattleEnvironmentProfile
	var profile := load(PROFILES[id]) as BattleEnvironmentProfile
	if profile != null:
		_prepared.clear()
		_prepared[id] = profile
	return profile


static func has_profile(environment_id: StringName) -> bool:
	return PROFILES.has(_normalize_environment_id(environment_id))


static func _normalize_environment_id(environment_id: StringName) -> StringName:
	return StringName(
		str(environment_id).strip_edges().to_lower().replace("-", "_").replace(" ", "_")
	)
