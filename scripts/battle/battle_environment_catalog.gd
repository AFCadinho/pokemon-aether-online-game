extends RefCounted

class_name BattleEnvironmentCatalog

const DEFAULT_ENVIRONMENT_ID := &"grass"
const WATER_ENVIRONMENT_ID := &"water"
const CAVE_ENVIRONMENT_ID := &"cave"
const PVP_STADIUM_ENVIRONMENT_ID := &"pvp_stadium"

const PROFILES: Dictionary = {
	&"celadon_battle_stadium": preload("res://resources/battle/environments/celadon_battle_stadium.tres"),
	&"celadon_game_corner": preload("res://resources/battle/environments/celadon_game_corner.tres"),
	&"vermilion_city_gym": preload("res://resources/battle/environments/vermilion_city_gym.tres"),
	&"fuchsia_gym": preload("res://resources/battle/environments/fuchsia_gym.tres"),
	&"celadon_gym": preload("res://resources/battle/environments/celadon_gym.tres"),
	&"pokemon_tower": preload("res://resources/battle/environments/pokemon_tower.tres"),
	&"rocket_hideout": preload("res://resources/battle/environments/rocket_hideout.tres"),
	&"ss_anne": preload("res://resources/battle/environments/ss_anne.tres"),
	&"pallet_town": preload("res://resources/battle/environments/pallet_town.tres"),
	&"pallet_town_water": preload("res://resources/battle/environments/pallet_town_water.tres"),
	&"viridian_city": preload("res://resources/battle/environments/viridian_city.tres"),
	&"viridian_city_water": preload("res://resources/battle/environments/viridian_city_water.tres"),
	&"pewter_city": preload("res://resources/battle/environments/pewter_city.tres"),
	&"pewter_city_gym": preload("res://resources/battle/environments/pewter_city_gym.tres"),
	&"cerulean_city_gym": preload("res://resources/battle/environments/cerulean_city_gym.tres"),
	&"cerulean_city": preload("res://resources/battle/environments/cerulean_city.tres"),
	&"cerulean_city_water": preload("res://resources/battle/environments/cerulean_city_water.tres"),
	&"route_24": preload("res://resources/battle/environments/route_24.tres"),
	&"route_24_water": preload("res://resources/battle/environments/route_24_water.tres"),
	&"safari_1": preload("res://resources/battle/environments/safari_1.tres"),
	&"safari_1_water": preload("res://resources/battle/environments/safari_1_water.tres"),
	&"safari_2": preload("res://resources/battle/environments/safari_2.tres"),
	&"safari_2_water": preload("res://resources/battle/environments/safari_2_water.tres"),
	&"safari_3": preload("res://resources/battle/environments/safari_3.tres"),
	&"safari_3_water": preload("res://resources/battle/environments/safari_3_water.tres"),
	&"safari_4": preload("res://resources/battle/environments/safari_4.tres"),
	&"safari_4_water": preload("res://resources/battle/environments/safari_4_water.tres"),
	&"route_25": preload("res://resources/battle/environments/route_25.tres"),
	&"route_25_water": preload("res://resources/battle/environments/route_25_water.tres"),

	&"route_2": preload("res://resources/battle/environments/route_2.tres"),
	&"route_2_water": preload("res://resources/battle/environments/route_2_water.tres"),
	&"route_4": preload("res://resources/battle/environments/route_4.tres"),
	&"route_4_water": preload("res://resources/battle/environments/route_4_water.tres"),
	&"route_1_water": preload("res://resources/battle/environments/route_1_water.tres"),
	&"route_1": preload("res://resources/battle/environments/route_1.tres"),
	&"route_22_water": preload("res://resources/battle/environments/route_22_water.tres"),
	&"route_22": preload("res://resources/battle/environments/route_22.tres"),
	&"route_3": preload("res://resources/battle/environments/route_3.tres"),
	DEFAULT_ENVIRONMENT_ID: preload("res://resources/battle/environments/grass.tres"),
	WATER_ENVIRONMENT_ID: preload("res://resources/battle/environments/water.tres"),
	CAVE_ENVIRONMENT_ID: preload("res://resources/battle/environments/cave.tres"),
	PVP_STADIUM_ENVIRONMENT_ID: preload("res://resources/battle/environments/pvp_stadium.tres"),
}


static func get_profile(
	environment_id: StringName,
	fallback_id: StringName = DEFAULT_ENVIRONMENT_ID
) -> BattleEnvironmentProfile:
	var normalized_id := _normalize_environment_id(environment_id)
	if PROFILES.has(normalized_id):
		return PROFILES[normalized_id] as BattleEnvironmentProfile
	var normalized_fallback_id := _normalize_environment_id(fallback_id)
	if PROFILES.has(normalized_fallback_id):
		return PROFILES[normalized_fallback_id] as BattleEnvironmentProfile
	return PROFILES[DEFAULT_ENVIRONMENT_ID] as BattleEnvironmentProfile


static func has_profile(environment_id: StringName) -> bool:
	return PROFILES.has(_normalize_environment_id(environment_id))


static func _normalize_environment_id(environment_id: StringName) -> StringName:
	return StringName(
		str(environment_id).strip_edges().to_lower().replace("-", "_").replace(" ", "_")
	)
