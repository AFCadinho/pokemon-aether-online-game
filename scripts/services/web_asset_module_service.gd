extends Node

## Downloads and mounts optional, immutable map packs before web-only entry.
## Desktop already has these resources in its normal PCK.

const MODULE_NAME := "aether-clash-maps"
const MAX_PACK_BYTES := 64 * 1024 * 1024
const MANIFEST_PATH := "/modules/manifest.json"
const MODULE_SCENE := "res://scenes/overworld/aether_clash/aether_clash_duel.tscn"
const MISTY_MODULE_NAME := "kanto-through-misty-maps"
const SEVII_MODULE_NAME := "sevii-maps"
const EXTENDED_MODULE_NAME := "kanto-extended-maps"
const MISTY_MODULE_SCENE := "res://scenes/overworld/kanto/routes/kanto_route_3.tscn"
const MISTY_MAP_SCENES := {
	"kanto_route_3": MISTY_MODULE_SCENE,
	"kanto_route_3_pokemon_center": "res://scenes/overworld/kanto/routes/route_3_pokemon_center.tscn",
	"kanto_mt_moon_1f": "res://scenes/overworld/kanto/caves/mt_moon/1f.tscn",
	"kanto_mt_moon_b1f": "res://scenes/overworld/kanto/caves/mt_moon/b1f.tscn",
	"kanto_mt_moon_b2f": "res://scenes/overworld/kanto/caves/mt_moon/b2f.tscn",
	"kanto_route_4": "res://scenes/overworld/kanto/routes/kanto_route_4.tscn",
	"kanto_cerulean_city": "res://scenes/overworld/kanto/towns/cerulean_city/cerulean_city.tscn",
	"kanto_cerulean_city_pokemon_center": "res://scenes/overworld/kanto/towns/cerulean_city/pokemon_center.tscn",
	"kanto_cerulean_city_house_1": "res://scenes/overworld/kanto/towns/cerulean_city/house1.tscn",
	"kanto_cerulean_city_house_2": "res://scenes/overworld/kanto/towns/cerulean_city/house2.tscn",
	"kanto_cerulean_city_house_3": "res://scenes/overworld/kanto/towns/cerulean_city/house3.tscn",
	"kanto_cerulean_city_bike_store": "res://scenes/overworld/kanto/towns/cerulean_city/bike_store.tscn",
	"kanto_cerulean_city_gym": "res://scenes/overworld/kanto/towns/cerulean_city/cerulean_gym.tscn",
	"kanto_route_24": "res://scenes/overworld/kanto/routes/kanto_route_24.tscn",
	"kanto_route_25": "res://scenes/overworld/kanto/routes/route25/kanto_route_25.tscn",
	"kanto_route_25_bills_house": "res://scenes/overworld/kanto/routes/route25/bills_house.tscn",
}
const SEVII_MAP_SCENES := {
	"sevii_one_island": "res://scenes/overworld/sevii/towns/one_island.tscn",
	"sevii_two_island": "res://scenes/overworld/sevii/towns/two_island.tscn",
	"sevii_three_island": "res://scenes/overworld/sevii/towns/three_island.tscn",
	"sevii_four_island": "res://scenes/overworld/sevii/towns/four_island.tscn",
	"sevii_five_island": "res://scenes/overworld/sevii/towns/five_island.tscn",
	"sevii_six_island": "res://scenes/overworld/sevii/towns/six_island.tscn",
	"sevii_seven_island": "res://scenes/overworld/sevii/towns/seven_island.tscn",
	"sevii_kindle_road": "res://scenes/overworld/sevii/routes/kindle_road.tscn",
	"sevii_mt_ember": "res://scenes/overworld/sevii/routes/mt_ember.tscn",
	"sevii_mt_ember_summit": "res://scenes/overworld/sevii/routes/mt_ember_summit.tscn",
	"sevii_treasure_beach": "res://scenes/overworld/sevii/routes/treasure_beach.tscn",
	"sevii_cape_brink": "res://scenes/overworld/sevii/routes/cape_brink.tscn",
	"sevii_bond_bridge": "res://scenes/overworld/sevii/routes/bond_bridge.tscn",
	"sevii_berry_forest": "res://scenes/overworld/sevii/routes/berry_forest.tscn",
	"sevii_three_isle_port": "res://scenes/overworld/sevii/routes/three_isle_port.tscn",
	"sevii_water_labyrinth": "res://scenes/overworld/sevii/routes/water_labyrinth.tscn",
	"sevii_resort_gorgeous": "res://scenes/overworld/sevii/routes/resort_gorgeous.tscn",
	"sevii_five_isle_meadow": "res://scenes/overworld/sevii/routes/five_isle_meadow.tscn",
	"sevii_memorial_pillar": "res://scenes/overworld/sevii/routes/memorial_pillar.tscn",
	"sevii_water_path": "res://scenes/overworld/sevii/routes/water_path.tscn",
	"sevii_green_path_east": "res://scenes/overworld/sevii/routes/green_path_east.tscn",
	"sevii_pattern_bush": "res://scenes/overworld/sevii/routes/pattern_bush.tscn",
	"sevii_green_path": "res://scenes/overworld/sevii/routes/green_path.tscn",
	"sevii_outcast_island": "res://scenes/overworld/sevii/routes/outcast_island.tscn",
	"sevii_ruin_valley": "res://scenes/overworld/sevii/routes/ruin_valley.tscn",
	"sevii_trainer_tower": "res://scenes/overworld/sevii/routes/trainer_tower.tscn",
	"sevii_trainer_tower_roof": "res://scenes/overworld/sevii/routes/trainer_tower_roof.tscn",
	"sevii_canyon_entrance": "res://scenes/overworld/sevii/routes/canyon_entrance.tscn",
	"sevii_sevault_canyon": "res://scenes/overworld/sevii/routes/sevault_canyon.tscn",
	"sevii_tanoby_ruins": "res://scenes/overworld/sevii/routes/tanoby_ruins.tscn",
	"sevii_navel_rock": "res://scenes/overworld/sevii/routes/navel_rock.tscn",
	"sevii_navel_rock_summit": "res://scenes/overworld/sevii/routes/navel_rock_summit.tscn",
	"sevii_birth_island": "res://scenes/overworld/sevii/routes/birth_island.tscn",
	"sevii_ember_spa": "res://scenes/overworld/sevii/dungeons/ember_spa.tscn",
	"sevii_mt_ember_summit_path_1f": "res://scenes/overworld/sevii/dungeons/mt_ember_summit_path_1f.tscn",
	"sevii_mt_ember_summit_path_2f": "res://scenes/overworld/sevii/dungeons/mt_ember_summit_path_2f.tscn",
	"sevii_ruby_path_1f": "res://scenes/overworld/sevii/dungeons/ruby_path_1f.tscn",
	"sevii_ruby_path_b1f": "res://scenes/overworld/sevii/dungeons/ruby_path_b1f.tscn",
	"sevii_ruby_path_b2f": "res://scenes/overworld/sevii/dungeons/ruby_path_b2f.tscn",
	"sevii_ruby_path_ruby_chamber": "res://scenes/overworld/sevii/dungeons/ruby_path_ruby_chamber.tscn",
	"sevii_three_isle_path": "res://scenes/overworld/sevii/dungeons/three_isle_path.tscn",
	"sevii_icefall_cave_entrance": "res://scenes/overworld/sevii/dungeons/icefall_cave_entrance.tscn",
	"sevii_icefall_cave_ice_shelf": "res://scenes/overworld/sevii/dungeons/icefall_cave_ice_shelf.tscn",
	"sevii_icefall_cave_basin_b1f": "res://scenes/overworld/sevii/dungeons/icefall_cave_basin_b1f.tscn",
	"sevii_icefall_cave_back_chamber": "res://scenes/overworld/sevii/dungeons/icefall_cave_back_chamber.tscn",
	"sevii_rocket_warehouse": "res://scenes/overworld/sevii/dungeons/rocket_warehouse.tscn",
	"sevii_lost_cave_1f": "res://scenes/overworld/sevii/dungeons/lost_cave_1f.tscn",
	"sevii_lost_cave_west_gallery": "res://scenes/overworld/sevii/dungeons/lost_cave_west_gallery.tscn",
	"sevii_lost_cave_crossroads": "res://scenes/overworld/sevii/dungeons/lost_cave_crossroads.tscn",
	"sevii_lost_cave_east_gallery": "res://scenes/overworld/sevii/dungeons/lost_cave_east_gallery.tscn",
	"sevii_lost_cave_inner_vaults": "res://scenes/overworld/sevii/dungeons/lost_cave_inner_vaults.tscn",
	"sevii_altering_cave": "res://scenes/overworld/sevii/dungeons/altering_cave.tscn",
	"sevii_dotted_hole_1f": "res://scenes/overworld/sevii/dungeons/dotted_hole_1f.tscn",
	"sevii_dotted_hole_b1f": "res://scenes/overworld/sevii/dungeons/dotted_hole_b1f.tscn",
	"sevii_dotted_hole_b2f": "res://scenes/overworld/sevii/dungeons/dotted_hole_b2f.tscn",
	"sevii_dotted_hole_b3f": "res://scenes/overworld/sevii/dungeons/dotted_hole_b3f.tscn",
	"sevii_dotted_hole_b4f": "res://scenes/overworld/sevii/dungeons/dotted_hole_b4f.tscn",
	"sevii_dotted_hole_sapphire_chamber": "res://scenes/overworld/sevii/dungeons/dotted_hole_sapphire_chamber.tscn",
	"sevii_tanoby_key": "res://scenes/overworld/sevii/dungeons/tanoby_key.tscn",
	"sevii_viapois_chamber": "res://scenes/overworld/sevii/dungeons/viapois_chamber.tscn",
	"sevii_rixy_chamber": "res://scenes/overworld/sevii/dungeons/rixy_chamber.tscn",
	"sevii_scufib_chamber": "res://scenes/overworld/sevii/dungeons/scufib_chamber.tscn",
	"sevii_dilford_chamber": "res://scenes/overworld/sevii/dungeons/dilford_chamber.tscn",
	"sevii_weepth_chamber": "res://scenes/overworld/sevii/dungeons/weepth_chamber.tscn",
	"sevii_liptoo_chamber": "res://scenes/overworld/sevii/dungeons/liptoo_chamber.tscn",
	"sevii_monean_chamber": "res://scenes/overworld/sevii/dungeons/monean_chamber.tscn",
	"sevii_navel_rock_1f": "res://scenes/overworld/sevii/dungeons/navel_rock_1f.tscn",
	"sevii_navel_rock_2f": "res://scenes/overworld/sevii/dungeons/navel_rock_2f.tscn",
	"sevii_navel_rock_upper_passage": "res://scenes/overworld/sevii/dungeons/navel_rock_upper_passage.tscn",
	"sevii_navel_rock_b1f": "res://scenes/overworld/sevii/dungeons/navel_rock_b1f.tscn",
	"sevii_navel_rock_b2f": "res://scenes/overworld/sevii/dungeons/navel_rock_b2f.tscn",
	"sevii_navel_rock_depths": "res://scenes/overworld/sevii/dungeons/navel_rock_depths.tscn",
	"sevii_one_island_pokemon_network_center": "res://scenes/overworld/sevii/interiors/one_island_pokemon_network_center.tscn",
	"sevii_one_island_havenhuis": "res://scenes/overworld/sevii/interiors/one_island_havenhuis.tscn",
	"sevii_one_island_woonhuis": "res://scenes/overworld/sevii/interiors/one_island_woonhuis.tscn",
	"sevii_one_island_lichtbaken": "res://scenes/overworld/sevii/interiors/one_island_lichtbaken.tscn",
	"sevii_two_island_pokemon_center": "res://scenes/overworld/sevii/interiors/two_island_pokemon_center.tscn",
	"sevii_two_island_joyful_game_corner": "res://scenes/overworld/sevii/interiors/two_island_joyful_game_corner.tscn",
	"sevii_two_island_move_maniac": "res://scenes/overworld/sevii/interiors/two_island_move_maniac.tscn",
	"sevii_cape_brink_move_tutor": "res://scenes/overworld/sevii/interiors/cape_brink_move_tutor.tscn",
	"sevii_three_island_pokemon_center": "res://scenes/overworld/sevii/interiors/three_island_pokemon_center.tscn",
	"sevii_three_island_kusthuis": "res://scenes/overworld/sevii/interiors/three_island_kusthuis.tscn",
	"sevii_three_island_tuinhuis": "res://scenes/overworld/sevii/interiors/three_island_tuinhuis.tscn",
	"sevii_three_island_boomgaardhuis": "res://scenes/overworld/sevii/interiors/three_island_boomgaardhuis.tscn",
	"sevii_three_island_brughuis": "res://scenes/overworld/sevii/interiors/three_island_brughuis.tscn",
	"sevii_three_island_oeverhuis": "res://scenes/overworld/sevii/interiors/three_island_oeverhuis.tscn",
	"sevii_three_island_westhuis": "res://scenes/overworld/sevii/interiors/three_island_westhuis.tscn",
	"sevii_four_island_pokemon_center": "res://scenes/overworld/sevii/interiors/four_island_pokemon_center.tscn",
	"sevii_four_island_familiehuis": "res://scenes/overworld/sevii/interiors/four_island_familiehuis.tscn",
	"sevii_four_island_day_care": "res://scenes/overworld/sevii/interiors/four_island_day_care.tscn",
	"sevii_four_island_huis_van_de_verzamelaar": "res://scenes/overworld/sevii/interiors/four_island_huis_van_de_verzamelaar.tscn",
	"sevii_four_island_huis_van_lorelei": "res://scenes/overworld/sevii/interiors/four_island_huis_van_lorelei.tscn",
	"sevii_five_island_pokemon_center": "res://scenes/overworld/sevii/interiors/five_island_pokemon_center.tscn",
	"sevii_five_island_kwekershuis": "res://scenes/overworld/sevii/interiors/five_island_kwekershuis.tscn",
	"sevii_five_island_weidehuis": "res://scenes/overworld/sevii/interiors/five_island_weidehuis.tscn",
	"sevii_resort_gorgeous_villa": "res://scenes/overworld/sevii/interiors/resort_gorgeous_villa.tscn",
	"sevii_six_island_pokemon_center": "res://scenes/overworld/sevii/interiors/six_island_pokemon_center.tscn",
	"sevii_six_island_boshuis": "res://scenes/overworld/sevii/interiors/six_island_boshuis.tscn",
	"sevii_six_island_sterrenhuis": "res://scenes/overworld/sevii/interiors/six_island_sterrenhuis.tscn",
	"sevii_six_island_woonhuis": "res://scenes/overworld/sevii/interiors/six_island_woonhuis.tscn",
	"sevii_water_path_oeverwoning": "res://scenes/overworld/sevii/interiors/water_path_oeverwoning.tscn",
	"sevii_seven_island_pokemon_center": "res://scenes/overworld/sevii/interiors/seven_island_pokemon_center.tscn",
	"sevii_seven_island_trainershuis": "res://scenes/overworld/sevii/interiors/seven_island_trainershuis.tscn",
	"sevii_seven_island_huis_met_achterkamer": "res://scenes/overworld/sevii/interiors/seven_island_huis_met_achterkamer.tscn",
	"sevii_seven_island_achterkamer": "res://scenes/overworld/sevii/interiors/seven_island_achterkamer.tscn",
	"sevii_sevault_canyon_rusthuis": "res://scenes/overworld/sevii/interiors/sevault_canyon_rusthuis.tscn",
	"sevii_trainer_tower_lobby": "res://scenes/overworld/sevii/interiors/trainer_tower_lobby.tscn",
	"sevii_trainer_tower_2f": "res://scenes/overworld/sevii/interiors/trainer_tower_2f.tscn",
	"sevii_trainer_tower_3f": "res://scenes/overworld/sevii/interiors/trainer_tower_3f.tscn",
	"sevii_trainer_tower_4f": "res://scenes/overworld/sevii/interiors/trainer_tower_4f.tscn",
	"sevii_trainer_tower_5f": "res://scenes/overworld/sevii/interiors/trainer_tower_5f.tscn",
	"sevii_trainer_tower_6f": "res://scenes/overworld/sevii/interiors/trainer_tower_6f.tscn",
	"sevii_trainer_tower_7f": "res://scenes/overworld/sevii/interiors/trainer_tower_7f.tscn",
	"sevii_trainer_tower_8f": "res://scenes/overworld/sevii/interiors/trainer_tower_8f.tscn",
	"sevii_trainer_tower_9f": "res://scenes/overworld/sevii/interiors/trainer_tower_9f.tscn"
}
const EXTENDED_MAP_SCENES := {
	"kanto_route_22_league_gate": "res://scenes/overworld/kanto/transition_buildings/route_22_league_gate.tscn",
	"kanto_pokemon_league_approach": "res://scenes/overworld/kanto/routes/pokemon_league_approach.tscn",
	"kanto_pokemon_league_reception_gate": "res://scenes/overworld/kanto/transition_buildings/pokemon_league_reception_gate.tscn",
	"kanto_victory_road_1f": "res://scenes/overworld/kanto/caves/victory_road/1f.tscn",
	"kanto_victory_road_2f": "res://scenes/overworld/kanto/caves/victory_road/2f.tscn",
	"kanto_victory_road_3f": "res://scenes/overworld/kanto/caves/victory_road/3f.tscn",
	"kanto_indigo_plateau": "res://scenes/overworld/kanto/towns/indigo_plateau/indigo_plateau.tscn",
	"kanto_indigo_plateau_league_hall": "res://scenes/overworld/kanto/towns/indigo_plateau/kanto_league_hall.tscn",
	"johto_indigo_plateau_league_hall": "res://scenes/overworld/kanto/towns/indigo_plateau/johto_league_hall.tscn",
	"kanto_indigo_plateau_lorelei": "res://scenes/overworld/kanto/towns/indigo_plateau/lorelei.tscn",
	"kanto_indigo_plateau_bruno": "res://scenes/overworld/kanto/towns/indigo_plateau/bruno.tscn",
	"kanto_indigo_plateau_agatha": "res://scenes/overworld/kanto/towns/indigo_plateau/agatha.tscn",
	"kanto_indigo_plateau_lance": "res://scenes/overworld/kanto/towns/indigo_plateau/lance.tscn",
	"kanto_indigo_plateau_champion": "res://scenes/overworld/kanto/towns/indigo_plateau/champion.tscn",
	"kanto_indigo_plateau_hall_of_fame": "res://scenes/overworld/kanto/towns/indigo_plateau/hall_of_fame.tscn",
	"kanto_seafoam_islands_1f": "res://scenes/overworld/kanto/caves/seafoam_islands/1f.tscn",
	"kanto_seafoam_islands_b1f": "res://scenes/overworld/kanto/caves/seafoam_islands/b1f.tscn",
	"kanto_seafoam_islands_b2f": "res://scenes/overworld/kanto/caves/seafoam_islands/b2f.tscn",
	"kanto_seafoam_islands_b3f": "res://scenes/overworld/kanto/caves/seafoam_islands/b3f.tscn",
	"kanto_seafoam_islands_b4f": "res://scenes/overworld/kanto/caves/seafoam_islands/b4f.tscn",
	"kanto_safari_1": "res://scenes/overworld/kanto/safari_zone/safari_1.tscn",
	"kanto_safari_1_rest_house": "res://scenes/overworld/kanto/safari_zone/safari_1_rest_house.tscn",
	"kanto_safari_2": "res://scenes/overworld/kanto/safari_zone/safari_2.tscn",
	"kanto_safari_2_rest_house": "res://scenes/overworld/kanto/safari_zone/safari_2_rest_house.tscn",
	"kanto_safari_3": "res://scenes/overworld/kanto/safari_zone/safari_3.tscn",
	"kanto_safari_3_rest_house": "res://scenes/overworld/kanto/safari_zone/safari_3_rest_house.tscn",
	"kanto_safari_4": "res://scenes/overworld/kanto/safari_zone/safari_4.tscn",
	"kanto_safari_4_secret_house": "res://scenes/overworld/kanto/safari_zone/safari_4_secret_house.tscn",

	"kanto_route_18_mine": "res://scenes/overworld/kanto/caves/route_18_mine/route_18_mine.tscn",
	"kanto_route_18": "res://scenes/overworld/kanto/routes/kanto_route_18.tscn",
	"kanto_route_17_18_gate": "res://scenes/overworld/kanto/transition_buildings/route_17_18_gate.tscn",
	"kanto_route_17": "res://scenes/overworld/kanto/routes/kanto_route_17.tscn",
	"kanto_route_16": "res://scenes/overworld/kanto/routes/kanto_route_16.tscn",
	"kanto_route_16_gate": "res://scenes/overworld/kanto/transition_buildings/route_16_gate.tscn",
	"kanto_route_16_east_house": "res://scenes/overworld/kanto/routes/route_16_east_house.tscn",
	"kanto_route_16_east": "res://scenes/overworld/kanto/routes/kanto_route_16_east.tscn",
	"kanto_rocket_hideout_elevator": "res://scenes/overworld/kanto/towns/celadon_city/rocket_hideout_elevator.tscn",
	"kanto_celadon_prize_corner": "res://scenes/overworld/kanto/towns/celadon_city/celadon_prize_corner.tscn",
	"kanto_celadon_department_store": "res://scenes/overworld/kanto/towns/celadon_city/celadon_department_store.tscn",
	"kanto_route_7_saffron_gate": "res://scenes/overworld/kanto/transition_buildings/route_7_saffron_gate.tscn",
	"kanto_cinnabar_island_pokemon_center": "res://scenes/overworld/kanto/towns/cinnabar_island/pokemon_center.tscn",
	"kanto_celadon_city_pokemon_center": "res://scenes/overworld/kanto/towns/celadon_city/pokemon_center.tscn",
	"kanto_celadon_condominiums_1f": "res://scenes/overworld/kanto/towns/celadon_city/celadon_condominiums_1f.tscn",
	"kanto_celadon_condominiums_2f": "res://scenes/overworld/kanto/towns/celadon_city/celadon_condominiums_2f.tscn",
	"kanto_celadon_condominiums_3f": "res://scenes/overworld/kanto/towns/celadon_city/celadon_condominiums_3f.tscn",
	"kanto_celadon_condominiums_roof": "res://scenes/overworld/kanto/towns/celadon_city/celadon_condominiums_roof.tscn",
	"kanto_celadon_condominiums_roof_room": "res://scenes/overworld/kanto/towns/celadon_city/celadon_condominiums_roof_room.tscn",
	"kanto_rocket_hideout_b1f": "res://scenes/overworld/kanto/towns/celadon_city/rocket_hideout_b1f.tscn",
	"kanto_rocket_hideout_b2f": "res://scenes/overworld/kanto/towns/celadon_city/rocket_hideout_b2f.tscn",
	"kanto_rocket_hideout_b3f": "res://scenes/overworld/kanto/towns/celadon_city/rocket_hideout_b3f.tscn",
	"kanto_rocket_hideout_b4f": "res://scenes/overworld/kanto/towns/celadon_city/rocket_hideout_b4f.tscn",
	"kanto_celadon_gym": "res://scenes/overworld/kanto/towns/celadon_city/celadon_gym.tscn",
	"kanto_celadon_game_corner": "res://scenes/overworld/kanto/towns/celadon_city/game_corner.tscn",
	"kanto_celadon_battle_stadium": "res://scenes/overworld/kanto/towns/celadon_city/celadon_battle_stadium.tscn",
	"kanto_celadon_city": "res://scenes/overworld/kanto/towns/celadon_city/celadon_city.tscn",
	"kanto_route_19": "res://scenes/overworld/kanto/routes/kanto_route_19.tscn",
	"kanto_route_20": "res://scenes/overworld/kanto/routes/kanto_route_20.tscn",
	"kanto_route_19_fuchsia_gate": "res://scenes/overworld/kanto/transition_buildings/route_19_fuchsia_gate.tscn",
	"kanto_fuchsia_safari_zone_gate": "res://scenes/overworld/kanto/transition_buildings/safari_zone_gate.tscn",
	"kanto_fuchsia_city": "res://scenes/overworld/kanto/towns/fuchsia_city/fuchsia_city.tscn",
	"kanto_fuchsia_gym": "res://scenes/overworld/kanto/towns/fuchsia_city/fuchsia_gym.tscn",
	"kanto_fuchsia_city_red_roof_house": "res://scenes/overworld/kanto/towns/fuchsia_city/red_roof_house.tscn",
	"kanto_fuchsia_city_tall_house": "res://scenes/overworld/kanto/towns/fuchsia_city/tall_house.tscn",
	"kanto_fuchsia_city_pokemon_center": "res://scenes/overworld/kanto/towns/fuchsia_city/pokemon_center.tscn",
	"kanto_lavender_town_pokemon_tower": "res://scenes/overworld/kanto/towns/lavender_town/pokemon_tower.tscn",
	"kanto_lavender_town_house_1": "res://scenes/overworld/kanto/towns/lavender_town/house1.tscn",
	"kanto_lavender_town_house_2": "res://scenes/overworld/kanto/towns/lavender_town/house2.tscn",
	"kanto_lavender_town_house_3": "res://scenes/overworld/kanto/towns/lavender_town/house3.tscn",
	"kanto_lavender_town_mr_fuji_house": "res://scenes/overworld/kanto/towns/lavender_town/mr_fuji_house.tscn",
	"kanto_lavender_town_pokemon_center": "res://scenes/overworld/kanto/towns/lavender_town/pokemon_center.tscn",
	"kanto_cerulean_cave": "res://scenes/overworld/kanto/caves/cerulean_cave/cerulean_cave.tscn",
	"kanto_cerulean_cave_2f": "res://scenes/overworld/kanto/caves/cerulean_cave/2f.tscn",
	"kanto_cerulean_cave_b1f": "res://scenes/overworld/kanto/caves/cerulean_cave/b1f.tscn",
	"kanto_pokemon_mansion_1f": "res://scenes/overworld/kanto/towns/cinnabar_island/pokemon_mansion_1f.tscn",
	"kanto_pokemon_mansion_2f": "res://scenes/overworld/kanto/towns/cinnabar_island/pokemon_mansion_2f.tscn",
	"kanto_pokemon_mansion_3f": "res://scenes/overworld/kanto/towns/cinnabar_island/pokemon_mansion_3f.tscn",
	"kanto_pokemon_mansion_b1f": "res://scenes/overworld/kanto/towns/cinnabar_island/pokemon_mansion_b1f.tscn",
	"kanto_cinnabar_gym": "res://scenes/overworld/kanto/towns/cinnabar_island/cinnabar_gym.tscn",
	"kanto_cinnabar_lab": "res://scenes/overworld/kanto/towns/cinnabar_island/cinnabar_lab.tscn",
	"kanto_cinnabar_island": "res://scenes/overworld/kanto/towns/cinnabar_island/cinnabar_island.tscn",
	"kanto_diglett_cave_route_11_entrance": "res://scenes/overworld/kanto/caves/diglett_cave/route_11_entrance.tscn",
	"kanto_diglett_cave_route_2_entrance": "res://scenes/overworld/kanto/caves/diglett_cave/route_2_entrance.tscn",
	"kanto_diglett_cave_tunnel": "res://scenes/overworld/kanto/caves/diglett_cave/tunnel.tscn",
	"kanto_lavender_town": "res://scenes/overworld/kanto/towns/lavender_town/lavender_town.tscn",
	"kanto_power_plant": "res://scenes/overworld/kanto/interiors/power_plant.tscn",
	"kanto_rock_tunnel_1f": "res://scenes/overworld/kanto/caves/rock_tunnel/1f.tscn",
	"kanto_rock_tunnel_b1f": "res://scenes/overworld/kanto/caves/rock_tunnel/b1f.tscn",
	"kanto_route_10": "res://scenes/overworld/kanto/routes/kanto_route_10.tscn",
	"kanto_route_10_pokemon_center": "res://scenes/overworld/kanto/routes/route_10_pokemon_center.tscn",
	"kanto_route_11": "res://scenes/overworld/kanto/routes/kanto_route_11.tscn",
	"kanto_route_12": "res://scenes/overworld/kanto/routes/kanto_route_12.tscn",
	"kanto_route_12_fishing_brother_house": "res://scenes/overworld/kanto/routes/route_12_fishing_brother_house.tscn",
	"kanto_route_13": "res://scenes/overworld/kanto/routes/kanto_route_13.tscn",
	"kanto_route_14": "res://scenes/overworld/kanto/routes/kanto_route_14.tscn",
	"kanto_route_15": "res://scenes/overworld/kanto/routes/kanto_route_15.tscn",
	"kanto_route_15_fuchsia_gate": "res://scenes/overworld/kanto/transition_buildings/route_15_fuchsia_gate.tscn",
	"kanto_route_12_west": "res://scenes/overworld/kanto/routes/connections/route_12_west.tscn",
	"kanto_route_21": "res://scenes/overworld/kanto/routes/kanto_route_21.tscn",
	"kanto_route_5": "res://scenes/overworld/kanto/routes/kanto_route_5.tscn",
	"kanto_route_5_daycare": "res://scenes/overworld/kanto/routes/route5/daycare.tscn",
	"kanto_route_5_saffron_gate": "res://scenes/overworld/kanto/transition_buildings/route_5_saffron_gate.tscn",
	"kanto_route_6": "res://scenes/overworld/kanto/routes/kanto_route_6.tscn",
	"kanto_route_6_saffron_gate": "res://scenes/overworld/kanto/transition_buildings/route_6_saffron_gate.tscn",
	"kanto_route_7": "res://scenes/overworld/kanto/routes/kanto_route_7.tscn",
	"kanto_route_8": "res://scenes/overworld/kanto/routes/kanto_route_8.tscn",
	"kanto_route_8_saffron_gate": "res://scenes/overworld/kanto/transition_buildings/route_8_saffron_gate.tscn",
	"kanto_route_9": "res://scenes/overworld/kanto/routes/kanto_route_9.tscn",
	"kanto_saffron_city": "res://scenes/overworld/kanto/towns/saffron_city/saffron_city.tscn",
	"kanto_saffron_city_pokemon_center": "res://scenes/overworld/kanto/towns/saffron_city/pokemon_center.tscn",
	"kanto_saffron_gym": "res://scenes/overworld/kanto/towns/saffron_city/saffron_gym.tscn",
	"kanto_saffron_fighting_dojo": "res://scenes/overworld/kanto/towns/saffron_city/saffron_fighting_dojo.tscn",
	"kanto_silph_co_1f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_1f.tscn",
	"kanto_silph_co_2f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_2f.tscn",
	"kanto_silph_co_3f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_3f.tscn",
	"kanto_silph_co_4f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_4f.tscn",
	"kanto_silph_co_5f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_5f.tscn",
	"kanto_silph_co_6f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_6f.tscn",
	"kanto_silph_co_7f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_7f.tscn",
	"kanto_silph_co_8f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_8f.tscn",
	"kanto_silph_co_9f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_9f.tscn",
	"kanto_silph_co_10f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_10f.tscn",
	"kanto_silph_co_11f": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_11f.tscn",
	"kanto_silph_co_elevator": "res://scenes/overworld/kanto/towns/saffron_city/silph_co_elevator.tscn",
	"kanto_saffron_city_north": "res://scenes/overworld/kanto/routes/connections/saffron_city_north.tscn",
	"kanto_saffron_city_south": "res://scenes/overworld/kanto/routes/connections/saffron_city_south.tscn",
	"kanto_underground_path_route_5_entrance": "res://scenes/overworld/kanto/interiors/underground_path/route_5_entrance.tscn",
	"kanto_underground_path_route_6_entrance": "res://scenes/overworld/kanto/interiors/underground_path/route_6_entrance.tscn",
	"kanto_underground_path_route_7_entrance": "res://scenes/overworld/kanto/interiors/underground_path/route_7_entrance.tscn",
	"kanto_underground_path_route_8_entrance": "res://scenes/overworld/kanto/interiors/underground_path/route_8_entrance.tscn",
	"kanto_underground_path_tunnel": "res://scenes/overworld/kanto/interiors/underground_path/tunnel.tscn",
	"kanto_underground_path_horizontal": "res://scenes/overworld/kanto/interiors/underground_path/tunnel_horizontal.tscn",
	"kanto_vermilion_city_pokemon_fan_club": "res://scenes/overworld/kanto/towns/vermilion_city/pokemon_fan_club.tscn",
	"kanto_vermilion_city_port_interior": "res://scenes/overworld/kanto/towns/vermilion_city/port_interior.tscn",
	"kanto_vermilion_city_house_1": "res://scenes/overworld/kanto/towns/vermilion_city/house1.tscn",
	"kanto_vermilion_city_house_2": "res://scenes/overworld/kanto/towns/vermilion_city/house2.tscn",
	"kanto_vermilion_city_house_3": "res://scenes/overworld/kanto/towns/vermilion_city/house3.tscn",
	"kanto_vermilion_city_gym": "res://scenes/overworld/kanto/towns/vermilion_city/vermilion_gym.tscn",
	"kanto_vermilion_city_pokemon_center": "res://scenes/overworld/kanto/towns/vermilion_city/pokemon_center.tscn",
	"kanto_vermilion_city": "res://scenes/overworld/kanto/towns/vermilion_city/vermilion_city.tscn",
	"kanto_ss_anne_1f": "res://scenes/overworld/kanto/towns/ss_anne/ss_anne_1f.tscn",
	"kanto_ss_anne_2f": "res://scenes/overworld/kanto/towns/ss_anne/ss_anne_2f.tscn",
	"kanto_ss_anne_b1f": "res://scenes/overworld/kanto/towns/ss_anne/ss_anne_b1f.tscn",
	"kanto_ss_anne_3f": "res://scenes/overworld/kanto/towns/ss_anne/ss_anne_3f.tscn",
	"kanto_vermilion_docks": "res://scenes/overworld/kanto/towns/vermilion_docks/vermilion_docks.tscn",
}

const REQUEST_TIMEOUT_SECONDS := 60.0

var _loaded_modules: Dictionary = {}
var _loading_modules: Dictionary = {}
var _module_results: Dictionary = {}


static func scene_for_map(map_id: String) -> String:
	if SEVII_MAP_SCENES.has(map_id):
		return SEVII_MAP_SCENES[map_id]
	return str(MISTY_MAP_SCENES.get(map_id, EXTENDED_MAP_SCENES.get(map_id, "")))


static func module_for_scene(scene_path: String) -> String:
	if scene_path in [
		MODULE_SCENE,
		"res://scenes/overworld/aether_clash/waiting_area.tscn",
		"res://scenes/overworld/aether_clash/aether_clash_battle_royale.tscn",
		"res://scenes/overworld/aether_clash/aether_clash_battle_royale_preview.tscn",
		"res://scenes/overworld/aether_clash/aether_clash_duel_preview.tscn",
		"res://scenes/overworld/aether_clash/waiting_area_preview.tscn",
	]:
		return MODULE_NAME
	if scene_path in SEVII_MAP_SCENES.values():
		return SEVII_MODULE_NAME
	if scene_path in MISTY_MAP_SCENES.values():
		return MISTY_MODULE_NAME
	if scene_path in EXTENDED_MAP_SCENES.values():
		return EXTENDED_MODULE_NAME
	return ""


func ensure_scene_available(scene_path: String) -> Dictionary:
	if not _is_browser() or _scene_exists(scene_path):
		return {"success": true, "alreadyAvailable": true}
	var module := module_for_scene(scene_path)
	if module.is_empty():
		return _failure("This map is unavailable in the browser.")
	var result := await _ensure_module(module, scene_path)
	return result


func ensure_aether_clash_maps() -> Dictionary:
	return await _ensure_module(MODULE_NAME, MODULE_SCENE)


func _ensure_module(module_name: String, scene_path: String) -> Dictionary:
	if not _is_browser():
		return {"success": true, "alreadyAvailable": true}
	if _loaded_modules.has(module_name) and _scene_exists(scene_path):
		return {"success": true, "alreadyAvailable": true}
	while _loading_modules.has(module_name):
		await get_tree().process_frame
		if not _loading_modules.has(module_name):
			if bool((_module_results.get(module_name, {}) as Dictionary).get("success", false)) and not _scene_exists(scene_path):
				return _failure("The downloaded module is missing the requested map.")
			return (_module_results.get(module_name, {}) as Dictionary).duplicate(true)
	_loading_modules[module_name] = true
	var result := await _download_and_mount(module_name, scene_path)
	_module_results[module_name] = result.duplicate(true)
	_loading_modules.erase(module_name)
	if bool(result.get("success", false)):
		_loaded_modules[module_name] = true
	return result


func _download_and_mount(module_name: String, required_scene: String) -> Dictionary:
	var origin := str(JavaScriptBridge.eval("window.location.origin", true)).strip_edges()
	if origin.is_empty():
		return _failure("Could not resolve the browser asset origin.")
	var manifest_response := await _request_bytes(origin + MANIFEST_PATH)
	if not bool(manifest_response.get("success", false)):
		return manifest_response
	var validated := validate_module_manifest((manifest_response.get("bytes", PackedByteArray()) as PackedByteArray).get_string_from_utf8(), module_name)
	if not bool(validated.get("success", false)):
		return validated
	var module: Dictionary = validated.get("module", {}) as Dictionary
	var file_name := str(module.get("file", "")).strip_edges()
	var expected_hash := str(module.get("sha256", "")).strip_edges().to_lower()
	var version := str(module.get("version", "")).strip_edges()
	if file_name.get_file() != file_name or not file_name.ends_with(".pck") or expected_hash.length() != 64 or version.is_empty():
		return _failure("The map module manifest is incomplete.")
	var module_dir := "user://web_modules"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(module_dir)) != OK:
		return _failure("Could not prepare browser module storage.")
	var pack_path := "%s/%s-%s.pck" % [module_dir, module_name, expected_hash]
	var prepared := await _prepare_pack(origin + str(validated.download_path), pack_path, expected_hash)
	if not prepared.success:
		return prepared
	var file := FileAccess.open(pack_path, FileAccess.READ)
	if file == null:
		return _failure("Could not read the downloaded map module.")
	var pack_size := file.get_length()
	file.close()
	if not ProjectSettings.load_resource_pack(pack_path, false):
		return _failure("Could not mount the map module.")
	if not ResourceLoader.exists(required_scene):
		return _failure("The map module is missing the requested scene.")
	_retire_previous_packs(module_dir, module_name, pack_path.get_file())
	return {"success": true, "bytes": pack_size, "version": version, "cached": prepared.cached}


func _prepare_pack(url: String, pack_path: String, expected_hash: String) -> Dictionary:
	var cached := await _verified_pack(pack_path, expected_hash)
	if not cached:
		var download := await _download_pack(url, pack_path)
		if not download.success:
			return download
		if not await _verified_pack(pack_path, expected_hash):
			return _failure("The map module failed its integrity check.")
	return {"success": true, "cached": cached}


# Always use the hash from the requested manifest. Even a matching filename is untrusted until
# verified. Bound the work per frame on the single-threaded web runtime.
func _verified_pack(pack_path: String, expected_hash: String) -> bool:
	if not FileAccess.file_exists(pack_path):
		return false
	var file := FileAccess.open(pack_path, FileAccess.READ)
	if file == null:
		return false
	var remaining := file.get_length()
	if remaining <= 0 or remaining > MAX_PACK_BYTES:
		return false
	var digest := HashingContext.new()
	if digest.start(HashingContext.HASH_SHA256) != OK:
		return false
	var deadline := Time.get_ticks_usec() + 4000
	while remaining > 0:
		var size := mini(256 * 1024, remaining)
		var chunk := file.get_buffer(size)
		if chunk.size() != size or digest.update(chunk) != OK:
			return false
		remaining -= size
		if remaining > 0 and Time.get_ticks_usec() >= deadline:
			await get_tree().process_frame
			deadline = Time.get_ticks_usec() + 4000
	return digest.finish().hex_encode() == expected_hash


func _retire_previous_packs(directory: String, module_name: String, current: String) -> void:
	var prefix := module_name + "-"
	var cache := DirAccess.open(directory)
	if cache == null:
		return
	for name in cache.get_files():
		if name == current or not name.begins_with(prefix) or not name.ends_with(".pck"):
			continue
		var digest := name.trim_prefix(prefix).trim_suffix(".pck")
		if digest.length() == 64 and digest.is_valid_hex_number(false):
			cache.remove(name)


func _download_pack(url: String, pack_path: String) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = REQUEST_TIMEOUT_SECONDS
	request.body_size_limit = MAX_PACK_BYTES
	request.download_file = pack_path
	add_child(request)
	var start_error := request.request(url)
	if start_error != OK:
		request.queue_free()
		return _failure("Could not start the map download. Please try again.")
	var completed: Array = await request.request_completed
	request.queue_free()
	if int(completed[0]) != HTTPRequest.RESULT_SUCCESS or int(completed[1]) != 200:
		return _failure("Could not download the map module. Please try again.")
	return {"success": true}


func _request_bytes(url: String) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = REQUEST_TIMEOUT_SECONDS
	request.body_size_limit = 1024 * 1024
	add_child(request)
	var start_error := request.request(url, PackedStringArray(["Accept: application/octet-stream"]))
	if start_error != OK:
		request.queue_free()
		return _failure("Could not start the Aether Clash module download.")
	var completed: Array = await request.request_completed
	request.queue_free()
	if int(completed[0]) != HTTPRequest.RESULT_SUCCESS or int(completed[1]) < 200 or int(completed[1]) >= 300:
		return _failure("Could not download the Aether Clash module.")
	return {"success": true, "bytes": completed[3] as PackedByteArray}


func _failure(message: String) -> Dictionary:
	return {"success": false, "error": message}


func _is_browser() -> bool:
	return OS.has_feature("web")


func _scene_exists(scene_path: String) -> bool:
	return ResourceLoader.exists(scene_path)


static func validate_module_manifest(raw: String, module_name: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(raw)
	if not parsed is Dictionary or not parsed.get("modules") is Dictionary:
		return {"success": false, "error": "The map module manifest is invalid."}
	var module: Variant = parsed.modules.get(module_name)
	if not module is Dictionary:
		return {"success": false, "error": "This map module is not available yet."}
	var file_name := str(module.get("file", ""))
	var hash := str(module.get("sha256", "")).to_lower()
	if file_name.get_file() != file_name or not file_name.ends_with(".pck") or hash.length() != 64 or not hash.is_valid_hex_number(false) or str(module.get("version", "")).is_empty():
		return {"success": false, "error": "The map module manifest is incomplete."}
	var download_path := "/modules/" + file_name.uri_encode()
	var build_id := str(parsed.get("buildId", ""))
	if not build_id.is_empty():
		download_path = "/web/releases/" + build_id.uri_encode() + download_path
	return {"success": true, "module": module, "download_path": download_path}
