extends RefCounted

class_name BattleEnvironmentResolver

const Sevii := preload("res://scripts/battle/sevii_environments.gd")
const Catalog := preload("res://scripts/battle/battle_environment_catalog.gd")

const WATER_ENCOUNTER_TYPES := {
	"surf": true,
	"fish": true,
	"fishing": true,
	"old_rod": true,
	"good_rod": true,
	"super_rod": true,
}


static func resolve(context: Dictionary) -> StringName:
	# These venues also host battles with a generic PvP environment.
	match str(context.get("map_id", "")).strip_edges():
		# Exhibition spectators enter through PvP with a generic stadium override.
		"kanto_celadon_battle_stadium":
			if str(context.get("explicit_environment_id", "")) in ["", "pvp_stadium"]:
				return &"celadon_battle_stadium"
		"kanto_ss_anne_b1f", "kanto_ss_anne_1f", "kanto_ss_anne_2f", "kanto_ss_anne_3f":
			return &"ss_anne"

	var explicit_id := _known_environment_id(context.get("explicit_environment_id", ""))
	var location := str(context.get("map_id", "")).strip_edges()
	var battle_kind := str(context.get("battle_kind", "")).strip_edges().to_lower()
	if location.begins_with("sevii_") and battle_kind in ["wild", "trainer"]:
		# Water-bound trainers carry the generic water override even when seen from land.
		var swimmer := battle_kind == "trainer" and explicit_id == &"water"
		if explicit_id == &"" or swimmer:
			var wet := swimmer or WATER_ENCOUNTER_TYPES.has(_normalize_key(context.get("encounter_type", ""))) or bool(context.get("player_on_water", false))
			var island := Sevii.resolve(location, wet)
			if island != &"":
				return island
	if explicit_id != &"":
		return explicit_id

	if battle_kind == "pvp":
		return Catalog.PVP_STADIUM_ENVIRONMENT_ID
	if battle_kind == "wild" and str(context.get("map_id", "")).strip_edges() == "aether_clash_lobby":
		return Catalog.PVP_STADIUM_ENVIRONMENT_ID

	if battle_kind in ["wild", "trainer"] and location in [
		"kanto_safari_1", "kanto_safari_2", "kanto_safari_3", "kanto_safari_4"
	]:
		var water := WATER_ENCOUNTER_TYPES.has(_normalize_key(context.get("encounter_type", ""))) or bool(context.get("player_on_water", false))
		return StringName(location.trim_prefix("kanto_") + ("_water" if water else ""))

	# Authored venues retain their environment on every floor. Explicit/PvP wins.
	if battle_kind in ["wild", "trainer"]:
		match location:
			"kanto_indigo_plateau_lorelei": return &"indigo_plateau_lorelei"
			"kanto_indigo_plateau_bruno": return &"indigo_plateau_bruno"
			"kanto_indigo_plateau_agatha": return &"indigo_plateau_agatha"
			"kanto_indigo_plateau_lance": return &"indigo_plateau_lance"
			"kanto_indigo_plateau_champion": return &"indigo_plateau_champion"
			"kanto_mt_moon_1f", "kanto_mt_moon_b1f", "kanto_mt_moon_b2f":
				return &"mt_moon"
			"kanto_diglett_cave_route_11_entrance", "kanto_diglett_cave_route_2_entrance", "kanto_diglett_cave_tunnel":
				return &"diglett_cave"
			"kanto_rock_tunnel_1f", "kanto_rock_tunnel_b1f":
				return &"rock_tunnel"
			"kanto_route_18_mine": return &"route_18_mine"
			"kanto_power_plant": return &"power_plant"
			"kanto_cinnabar_gym": return &"cinnabar_gym"
			"kanto_viridian_city_gym": return &"viridian_city_gym"
			"kanto_viridian_city_gym_b1f": return &"viridian_city_gym_b1f"
			"kanto_victory_road_1f", "kanto_victory_road_2f", "kanto_victory_road_3f":
				return &"victory_road"
			"kanto_pokemon_league_approach":
				return &"pokemon_league_approach"
			"kanto_seafoam_islands_1f", "kanto_seafoam_islands_b1f", "kanto_seafoam_islands_b2f", "kanto_seafoam_islands_b3f", "kanto_seafoam_islands_b4f":
				var water := WATER_ENCOUNTER_TYPES.has(_normalize_key(context.get("encounter_type", ""))) or bool(context.get("player_on_water", false))
				return &"seafoam_islands_water" if water else &"seafoam_islands"
			"kanto_pokemon_mansion_1f", "kanto_pokemon_mansion_2f", "kanto_pokemon_mansion_3f", "kanto_pokemon_mansion_b1f":
				return &"pokemon_mansion"
			"kanto_silph_co_1f", "kanto_silph_co_2f", "kanto_silph_co_3f", "kanto_silph_co_4f", \
			"kanto_silph_co_5f", "kanto_silph_co_6f", "kanto_silph_co_7f", "kanto_silph_co_8f", \
			"kanto_silph_co_9f", "kanto_silph_co_10f", "kanto_silph_co_11f", "kanto_silph_co_elevator":
				return &"silph_co"
			"kanto_celadon_game_corner": return &"celadon_game_corner"
			"kanto_vermilion_city_gym": return &"vermilion_city_gym"
			"kanto_fuchsia_gym": return &"fuchsia_gym"
			"kanto_saffron_gym": return &"saffron_gym"
			"kanto_saffron_fighting_dojo": return &"saffron_fighting_dojo"
			"kanto_celadon_gym": return &"celadon_gym"
			"kanto_lavender_town_pokemon_tower": return &"pokemon_tower"
			"kanto_rocket_hideout_b1f", "kanto_rocket_hideout_b2f", "kanto_rocket_hideout_b3f", "kanto_rocket_hideout_b4f", "kanto_rocket_hideout_elevator": return &"rocket_hideout"
			"kanto_pewter_city_gym": return &"pewter_city_gym"
			"kanto_cerulean_city_gym": return &"cerulean_city_gym"

	if battle_kind == "wild":
		var encounter_type := _normalize_key(context.get("encounter_type", ""))
		if WATER_ENCOUNTER_TYPES.has(encounter_type) or bool(context.get("player_on_water", false)):
			if str(context.get("map_id", "")).strip_edges() == "kanto_pallet_town":
				return &"pallet_town_water"
			if str(context.get("map_id", "")).strip_edges() == "kanto_viridian_city":
				return &"viridian_city_water"
			if str(context.get("map_id", "")).strip_edges() == "kanto_route_1":
				return &"route_1_water"
			if str(context.get("map_id", "")).strip_edges() == "kanto_route_22":
				return &"route_22_water"
			if str(context.get("map_id", "")).strip_edges() == "kanto_route_2":
				return &"route_2_water"
			if str(context.get("map_id", "")).strip_edges() == "kanto_route_4":
				return &"route_4_water"
			if str(context.get("map_id", "")).strip_edges() == "kanto_cerulean_city":
				return &"cerulean_city_water"
			if str(context.get("map_id", "")).strip_edges() == "kanto_route_24":
				return &"route_24_water"
			if str(context.get("map_id", "")).strip_edges() == "kanto_route_25":
				return &"route_25_water"
			return Catalog.WATER_ENVIRONMENT_ID

	# Route-specific scenery follows the battle location, including story rivals.
	# Explicit overrides, PvP and water encounters above retain their priority.
	if battle_kind in ["wild", "trainer"]:
		var map_id := str(context.get("map_id", "")).strip_edges()
		if map_id == "kanto_pallet_town":
			return &"pallet_town"
		if map_id == "kanto_viridian_city":
			return &"viridian_city"
		if map_id == "kanto_pewter_city":
			return &"pewter_city"
		if map_id == "kanto_route_1":
			return &"route_1"
		if map_id == "kanto_route_22":
			return &"route_22"
		if map_id == "kanto_route_2":
			return &"route_2"
		if map_id == "kanto_route_4":
			return &"route_4"
		if map_id == "kanto_cerulean_city":
			return &"cerulean_city"
		if map_id == "kanto_route_24":
			return &"route_24"
		if map_id == "kanto_route_25":
			return &"route_25"
		if map_id == "kanto_route_3":
			return &"route_3"

	if battle_kind == "wild":
		if bool(context.get("player_on_tall_grass", false)):
			return Catalog.DEFAULT_ENVIRONMENT_ID

	var map_environment_id := _known_environment_id(context.get("map_environment_id", ""))
	if map_environment_id != &"":
		return map_environment_id

	return Catalog.DEFAULT_ENVIRONMENT_ID


static func _known_environment_id(value: Variant) -> StringName:
	var normalized_id := StringName(_normalize_key(value))
	return normalized_id if Catalog.has_profile(normalized_id) else &""


static func _normalize_key(value: Variant) -> String:
	return str(value).strip_edges().to_lower().replace("-", "_").replace(" ", "_")
