extends SceneTree

const Catalog := preload("res://scripts/battle/battle_environment_catalog.gd")
const Resolver := preload("res://scripts/battle/battle_environment_resolver.gd")
const Arenas := preload("res://scripts/battle/arenas/arena_catalog.gd")
const CAVES := {
	"mt_moon": ["1f", "b1f", "b2f"],
	"diglett_cave": ["route_11_entrance", "route_2_entrance", "tunnel"],
	"rock_tunnel": ["1f", "b1f"],
	"route_18_mine": [""],
}
const VENUES := [
	"ss_anne", "rocket_hideout", "celadon_game_corner", "power_plant", "celadon_gym",
	"pewter_city_gym", "cerulean_city_gym", "vermilion_city_gym", "fuchsia_gym",
	"saffron_gym", "cinnabar_gym", "viridian_city_gym_b1f", "saffron_fighting_dojo",
	"silph_co", "pokemon_mansion", "pokemon_tower", "victory_road",
	"seafoam_islands", "seafoam_islands_water", "indigo_plateau_lorelei",
	"indigo_plateau_bruno", "indigo_plateau_agatha", "indigo_plateau_lance",
	"indigo_plateau_champion",
]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for id: String in CAVES:
		for floor_id: String in CAVES[id]:
			var map_id := "kanto_" + id + ("_" + floor_id if not floor_id.is_empty() else "")
			for kind in ["wild", "trainer"]:
				var ctx := {"map_id": map_id, "battle_kind": kind, "map_environment_id": "cave"}
				var resolved := Resolver.resolve(ctx)
				assert(resolved == StringName(id), map_id)
				assert(Arenas.resolve("auto", resolved, kind) == "cave")
				ctx.explicit_environment_id = "water"
				assert(Resolver.resolve(ctx) == &"water")
			assert(Resolver.resolve({"map_id": map_id, "battle_kind": "pvp"}) == &"pvp_stadium")

	root.get_node("SettingsManager").battle_presentation_mode = "2d"
	var battle = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(battle)
	var player: VideoStreamPlayer = battle.battle_background_video
	for id: String in VENUES + CAVES.keys():
		var profile := Catalog.get_profile(StringName(id))
		assert(profile.environment_id == StringName(id) and profile.is_valid(), id)
		assert(profile.indoor_video and profile.background_video == null and profile.loop_background_video, id)
		assert(profile.background_texture.resource_path.ends_with("/%s_fallback.jpg" % id))
		assert(profile.background_texture.get_size() == Vector2(1152, 648))
		assert(profile.platform_texture.resource_path == "res://resources/battle/transparent_platform.tres")
		for kind in [battle.BattleType.WILD, battle.BattleType.TRAINER]:
			battle.battle_type = kind
			battle._apply_battle_environment(profile.environment_id)
			await process_frame
			assert(player.stream is VideoStreamTheora and player.is_playing(), id)
			assert(player.stream.resource_path == "res://assets/video/battle/indoor/%s.ogv" % id)
			assert(player.get_video_texture().get_size() == profile.background_texture.get_size(), id)
			assert(battle.battle_background.texture == profile.background_texture)
			assert(battle.player_battle_platform.get_platform_texture() == profile.platform_texture)
			assert(battle.enemy_battle_platform.get_platform_texture() == profile.platform_texture)
			assert(player.self_modulate == Color.WHITE and player.material == null)
	battle.queue_free()
	await process_frame
	print("animated_indoor_background_check: PASS")
	quit()
