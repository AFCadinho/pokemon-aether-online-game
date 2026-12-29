extends RefCounted
## Location groups shared by automatic 2D and 3D selection.
const LAND := {
	"town":
	[
		"one_island",
		"two_island",
		"three_island",
		"four_island",
		"five_island",
		"six_island",
		"seven_island",
		"trainer_tower"
	],
	"beach": ["treasure_beach", "three_isle_port", "resort_gorgeous", "water_labyrinth"],
	"meadow": ["five_isle_meadow", "water_path", "green_path", "green_path_east", "outcast_island", "cape_brink"],
	"kindle": ["kindle_road", "mt_ember"],
	"berry": ["berry_forest", "bond_bridge"],
	"pattern": ["pattern_bush"],
	"canyon": ["sevault_canyon", "canyon_entrance"],
	"ruins": ["ruin_valley", "tanoby_ruins", "memorial_pillar"],
	"ember":
	[
		"mt_ember_summit_path_1f",
		"mt_ember_summit_path_2f",
		"ruby_path_1f",
		"ruby_path_b1f",
		"ruby_path_b2f",
		"ruby_path_ruby_chamber"
	],
	"icefall": ["icefall_cave_entrance", "icefall_cave_ice_shelf", "icefall_cave_basin_b1f", "icefall_cave_back_chamber"],
	"lost":
	[
		"lost_cave_1f",
		"lost_cave_crossroads",
		"lost_cave_east_gallery",
		"lost_cave_west_gallery",
		"lost_cave_inner_vaults",
		"altering_cave"
	],
	"tanoby":
	[
		"dilford_chamber",
		"liptoo_chamber",
		"monean_chamber",
		"rixy_chamber",
		"scufib_chamber",
		"viapois_chamber",
		"weepth_chamber"
	],
	"warehouse": ["rocket_warehouse"],
	"crater": ["mt_ember_summit"],
	"summit": ["navel_rock_summit"],
	"depths": ["navel_rock_depths"],
	"birth": ["birth_island"],
}


static func resolve(location: String, water: bool) -> StringName:
	var area := location.trim_prefix("sevii_")
	if (
		area
		in [
			"trainer_tower_2f",
			"trainer_tower_3f",
			"trainer_tower_4f",
			"trainer_tower_5f",
			"trainer_tower_6f",
			"trainer_tower_7f",
			"trainer_tower_8f",
			"trainer_tower_9f"
		]
	):
		return StringName(location)
	for group: String in LAND:
		if area in LAND[group]:
			if water and group == "icefall":
				return &"sevii_icefall_water"
			if water and group not in ["depths", "birth"]:
				return &"sevii_ocean"
			return StringName("sevii_" + group)
	return &""
