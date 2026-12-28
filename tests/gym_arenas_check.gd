extends SceneTree
## Actual map/NPC selection plus full camera orbit clearance of indoor halls.
const Arenas = preload("res://scripts/battle/arenas/arena_catalog.gd")
const Profiles = preload("res://scripts/battle/battle_environment_catalog.gd")
const Resolver = preload("res://scripts/battle/battle_environment_resolver.gd")
const Renderer = preload("res://scripts/battle/battle_ui/experimental_battle_3d.gd")
const MAPS := {
	"indigo_plateau_lorelei": ["indigo_plateau/lorelei", []],
	"indigo_plateau_bruno": ["indigo_plateau/bruno", []],
	"indigo_plateau_agatha": ["indigo_plateau/agatha", []],
	"indigo_plateau_lance": ["indigo_plateau/lance", []],
	"indigo_plateau_champion": ["indigo_plateau/champion", []],
	"cinnabar_gym": ["cinnabar_island/cinnabar_gym", ["GymLeaderBlaine", "Nova", "Bas", "Faye", "Hugo", "Jade", "Vera"]],
	"viridian_city_gym": ["viridian_city/viridian_gym", []],
	"viridian_city_gym_b1f": ["viridian_city/viridian_gym_b1f", ["GymLeaderGiovanni"]],
	"vermilion_city_gym": ["vermilion_city/vermilion_gym", ["GymLeaderLtSurge", "WorkerDax", "ScientistMira", "GentlemanEdwin"]],
	"fuchsia_gym": ["fuchsia_city/fuchsia_gym", ["GymLeaderKoga", "JugglerNate", "JugglerKirk", "JugglerShawn", "TamerEdgar"]],
	"saffron_gym": ["saffron_city/saffron_gym", ["GymLeaderSabrina", "ChannelerLina", "PsychicElias", "ChannelerMira", "PsychicFelix", "PsychicRavi", "PsychicNoel", "ChannelerIris"]],
	"saffron_fighting_dojo": ["saffron_city/saffron_fighting_dojo", ["RocketGrunt1", "RocketGrunt2", "RocketGrunt3", "RocketGrunt4", "RocketCommander", "DailyBout1", "DailyBout2", "DailyBout3", "DailyBout4", "DailyBout5"]],
	"pewter_city_gym": ["pewter_city/pewter_gym", ["GymLeaderBrock", "HikerFlint", "YoungsterStone"]],
	"cerulean_city_gym": ["cerulean_city/cerulean_gym", ["GymLeaderMisty", "SwimmerLuis", "PicnickerDiana", "SwimmerBriana"]],
}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	create_timer(90).timeout.connect(func(): printerr("GYM_ARENAS_TIMEOUT"); quit(2))
	for id: String in MAPS:
		var map_id := "kanto_" + id
		assert(Profiles.get_profile(StringName(id)).is_valid())
		assert(Arenas.resolve("auto", StringName(id)) == id)
		if id.begins_with("indigo_plateau_"):
			assert(Arenas.resolve("auto", StringName(id), "wild") == id)
		assert(Arenas.resolve("cave", StringName(id)) == "cave")
		assert(not Arenas.uses_forest_assets(id) and not Arenas.uses_outdoor_lighting(id))
		for kind in ["trainer", "wild"]:
			for water in [false, true]:
				var context := {"map_id": map_id, "battle_kind": kind, "player_on_water": water, "map_environment_id": "grass"}
				assert(Resolver.resolve(context) == StringName(id))
				context.explicit_environment_id = "water"
				assert(Resolver.resolve(context) == &"water")
		assert(Resolver.resolve({"map_id": map_id, "battle_kind": "pvp"}) == &"pvp_stadium")
		var map: Node = load("res://scenes/overworld/kanto/towns/%s.tscn" % MAPS[id][0]).instantiate()
		assert(map.get("map_id") == map_id)
		root.add_child(map)
		await process_frame
		for npc_name: String in MAPS[id][1]:
			var npc: Node = map.get_node("Entities/NPCs/" + npc_name)
			var metadata: Dictionary = npc.build_battle_trainer_metadata({})
			assert(Resolver.resolve({"map_id": map_id, "battle_kind": "trainer", "explicit_environment_id": metadata.get("battleEnvironmentId", "")}) == StringName(id), npc_name)
		map.free()
		var world := Node3D.new()
		root.add_child(world)
		var arena := Arenas.build(id, world)
		world.add_child(arena)
		assert(arena.get_meta("source_map") == map_id)
		assert(is_zero_approx(float(arena.get_meta("surface_height"))))
		assert(arena.has_node("EnclosedHall") and not arena.has_node("OutdoorLighting"))
		match id:
			"indigo_plateau_lorelei": assert(arena.has_node("Gallery/Bay0/FrostDial"))
			"indigo_plateau_bruno": assert(arena.has_node("Gallery/Bay0/SummitDrum"))
			"indigo_plateau_agatha": assert(arena.has_node("Gallery/Bay0/VioletVeil"))
			"indigo_plateau_lance": assert(arena.has_node("Gallery/Bay0/DragonGate"))
			"indigo_plateau_champion": assert(arena.has_node("Gallery/Bay0/LaurelCrown"))
			"cinnabar_gym":
				assert(arena.has_node("LavaChannel") and arena.has_node("Gallery/Bay0/VolcanoSeal"))
				assert(arena.find_children("QuizStation", "Node3D", true, false).size() == 6)
			"viridian_city_gym":
				assert(arena.has_node("Gallery/Bay0/EarthDais"))
			"viridian_city_gym_b1f":
				assert(arena.has_node("Gallery/Bay0/RocketInsignia"))
				assert(arena.has_node("Gallery/Bay1/Containment"))
			"pewter_city_gym": assert(arena.has_node("BrockDais"))
			"cerulean_city_gym": assert(arena.has_node("MistyDais/MistyParasol"))
			"vermilion_city_gym": assert(arena.get_node("SwitchBins").get_child_count() == 15)
			"fuchsia_gym": assert(arena.has_node("MirrorMaze") and arena.has_node("MoonGate"))
			"saffron_gym", "saffron_fighting_dojo":
				if id == "saffron_gym":
					assert(arena.has_node("LotusCourt") and arena.has_node("PsychicGallery"))
					assert(Arenas.resolve("auto", &"saffron_gym", "wild") == id)
				else:
					assert(arena.has_node("Tatami") and arena.has_node("MasterDais"))
				var indoor := Profiles.get_profile(StringName(id)).get_2d_profile(false)
				var stadium := Profiles.get_profile(&"pvp_stadium")
				assert(indoor.background_texture == stadium.background_texture)
				assert(indoor.background_video == stadium.background_video)
				assert(indoor.platform_texture == stadium.platform_texture)
		var meshes: Array[MeshInstance3D] = []
		_collect(arena, meshes)
		assert(meshes.size() < 650, "Keep standalone arena passes modest")
		for side in 2:
			var contact := Arenas.spawn(side)
			var supported := false
			for mesh in meshes:
				var bounds: AABB = mesh.global_transform * mesh.get_aabb()
				if bounds.grow(0.002).has_point(contact) and absf(bounds.end.y) < 0.002:
					supported = true
			assert(supported, "Combatant must contact the y=0 floor")
		for yaw in range(0, 360, 5):
			for pitch in [-0.12, 0.0, 0.65]:
				for zoom in [Renderer.USER_CAMERA_ZOOM_MIN, 1.0, Renderer.USER_CAMERA_ZOOM_MAX]:
					var target := Arenas.camera_target(id)
					var offset := (Arenas.camera_home(id) - target).rotated(Vector3.UP, deg_to_rad(yaw))
					var camera: Vector3 = target + offset.rotated(offset.cross(Vector3.UP).normalized(), pitch) * zoom
					assert(absf(camera.x) < 25 and absf(camera.z) < 30 and camera.y < 19, "Camera stays inside the hall")
					for mesh in meshes:
						var inverse := mesh.global_transform.affine_inverse()
						var bounds := mesh.get_aabb()
						assert(not bounds.grow(0.12).has_point(inverse * camera), "Camera intersects " + str(mesh.get_path()))
						for side in 2:
							for height in [0.5, 2.0, 4.0]:
								var aim := Arenas.spawn(side) + Vector3(0, height, 0)
								assert(not bounds.intersects_segment(inverse * camera, inverse * aim), "Scenery hides combatant: " + str(mesh.get_path()))
		if id.begins_with("indigo_plateau_") or id in ["saffron_gym", "cinnabar_gym", "viridian_city_gym", "viridian_city_gym_b1f"]:
			await _check_overview(world, meshes)
			var response := Node3D.new()
			root.add_child(response)
			var copy := Arenas.build(id, response, null, "ultra", true)
			response.add_child(copy)
			assert(copy != arena and copy.get_child_count() == arena.get_child_count())
			response.free()
		world.free()
		print("GYM_ARENA_OK: ", id, " meshes=", meshes.size(), " camera samples=648")
	assert(Resolver.resolve({"map_id": "kanto_pewter_city", "battle_kind": "trainer"}) == &"pewter_city")
	assert(Resolver.resolve({"map_id": "kanto_cerulean_city", "battle_kind": "trainer"}) == &"cerulean_city")
	print("GYM_ARENAS_CHECK_OK")
	quit()

func _collect(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		result.append(node)
	for child in node.get_children():
		_collect(child, result)


# Model fitting and the doubles multiplier can take the lens above the
# standard roof or behind a gallery wall, beyond the nominal orbit above.
func _check_overview(world: Node3D, meshes: Array[MeshInstance3D]) -> void:
	var lens := Camera3D.new()
	world.add_child(lens)
	lens.current = true
	for sample: Vector3 in [Vector3(19, 29, 1), Vector3(0, 9, 36), Vector3(21, 38, -13)]:
		for yaw in range(0, 360, 15):
			lens.position = sample.rotated(Vector3.UP, deg_to_rad(yaw))
			lens.look_at(Vector3.UP)
			await process_frame
			for mesh in meshes:
				if not mesh.is_visible_in_tree():
					continue
				var inverse := mesh.global_transform.affine_inverse()
				for side in 2:
					var aim := Arenas.spawn(side) + Vector3.UP
					assert(not mesh.get_aabb().intersects_segment(inverse * lens.position, inverse * aim),
						"Gym overview obstructed by " + str(mesh.get_path()))
