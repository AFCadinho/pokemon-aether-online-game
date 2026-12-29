extends Resource

class_name BattleEnvironmentProfile

@export var environment_id: StringName = &""
@export_enum("indigo_plateau_lorelei", "indigo_plateau_bruno", "indigo_plateau_agatha", "indigo_plateau_lance", "indigo_plateau_champion", "cinnabar_gym", "viridian_city_gym", "viridian_city_gym_b1f", "victory_road", "pokemon_league_approach", "seafoam_islands", "seafoam_islands_water", "pokemon_mansion", "pallet_town", "pallet_town_water", "viridian_city", "viridian_city_water", "pewter_city", "pewter_city_gym", "cerulean_city_gym", "vermilion_city_gym", "fuchsia_gym", "saffron_fighting_dojo", "saffron_gym", "silph_co", "classic", "forest", "cave", "sea", "stadium", "celadon_battle_stadium", "route_1", "route_1_water", "route_22", "route_22_water", "route_3", "route_2", "route_2_water", "route_4", "route_4_water", "cerulean_city", "cerulean_city_water", "route_24", "route_24_water", "route_25", "route_25_water", "safari_1", "safari_1_water", "safari_2", "safari_2_water", "safari_3", "safari_3_water", "safari_4", "safari_4_water", "sevii_town", "sevii_beach", "sevii_ocean", "sevii_meadow", "sevii_kindle", "sevii_berry", "sevii_pattern", "sevii_canyon", "sevii_ruins", "sevii_ember", "sevii_icefall", "sevii_icefall_water", "sevii_lost", "sevii_tanoby", "sevii_warehouse", "sevii_trainer_tower_2f", "sevii_trainer_tower_3f", "sevii_trainer_tower_4f", "sevii_trainer_tower_5f", "sevii_trainer_tower_6f", "sevii_trainer_tower_7f", "sevii_trainer_tower_8f", "sevii_trainer_tower_9f", "sevii_crater", "sevii_summit", "sevii_depths", "sevii_birth") var arena_3d_id := "classic"
@export var background_texture: Texture2D
@export var background_video: VideoStream
## Loaded by environment ID so mobile and web packs only depend on the still.
@export var indoor_video := false
@export var loop_background_video := true
## Apply the shared outdoor clock tint to this 2D background and its fallback.
@export var background_uses_world_lighting := false
## Optional background effect with a night_amount uniform driven by the world clock.
@export var background_shader: Shader
## Optional layered artwork. Each active battle owns a material instance.
@export var background_material: ShaderMaterial
@export var platform_texture: Texture2D
## Optional 2D art override; encounter location and 3D arena remain on this profile.
@export var wild_2d_background: BattleEnvironmentProfile


func is_valid() -> bool:
	return environment_id != &"" and background_texture != null and platform_texture != null


func get_2d_profile(is_wild: bool) -> BattleEnvironmentProfile:
	return wild_2d_background if is_wild and wild_2d_background != null else self
