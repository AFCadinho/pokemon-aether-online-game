extends SceneTree
## Exercise the same metadata used by World, without starting encounters.
const Maps := preload("res://scripts/services/web_asset_module_service.gd")
const Resolver := preload("res://scripts/battle/battle_environment_resolver.gd")
const Catalog := preload("res://scripts/battle/battle_environment_catalog.gd")
const Arenas := preload("res://scripts/battle/arenas/arena_catalog.gd")
const Orbit := preload("res://scripts/ui/orbit_camera_input.gd")
var used := {}
var checked_shapes := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(75).timeout.connect(func(): quit(2))
	var trainers := 0
	var wild := 0
	for map_id: String in Maps.SEVII_MAP_SCENES:
		var room: Node = load(Maps.scene_for_map(map_id)).instantiate()
		var base := {"map_id": room.map_id, "map_environment_id": room.get_battle_environment_id()}
		var ctx := base.merged({"battle_kind": "wild"})
		if not room.get_wild_encounter_area_id().is_empty():
			wild += 1
			if room.grass_encounter_chance > 0.0:
				_check_context(ctx.merged({"encounter_type": "grass", "player_on_tall_grass": true}))
			if room.cave_encounter_chance > 0.0:
				_check_context(ctx.merged({"encounter_type": "cave"}))
			if room.surf_encounter_chance > 0.0:
				var water := &"sevii_icefall_water" if map_id.begins_with("sevii_icefall_cave") else &"sevii_ocean"
				for method in ["surf", "old_rod", "good_rod", "super_rod"]:
					assert(_check_context(ctx.merged({"encounter_type": method})) == water, map_id)
				assert(_check_context(ctx.merged({"player_on_water": true})) == water)
		for npc in room.get_node("Entities/NPCs").get_children():
			if not "trainer_id" in npc:
				continue
			trainers += 1
			var metadata: Dictionary = npc.build_battle_trainer_metadata({})
			var result := _check_context(
				base.merged(
					{"battle_kind": "trainer", "explicit_environment_id": metadata.get("battleEnvironmentId", "")}
				)
			)
			if npc.scene_file_path.ends_with("water_bound_trainer.tscn"):
				assert(result == &"sevii_ocean", npc.trainer_id)
			if map_id.begins_with("sevii_trainer_tower_"):
				assert(result == StringName(map_id))
		assert(Resolver.resolve(base.merged({"battle_kind": "pvp"})) == &"pvp_stadium")
		assert(Resolver.resolve(ctx.merged({"explicit_environment_id": "cave"})) == &"cave")
		room.free()
	for map_id in ["sevii_mt_ember_summit", "sevii_navel_rock_summit", "sevii_navel_rock_depths", "sevii_birth_island"]:
		assert(Maps.SEVII_MAP_SCENES.has(map_id))
		_check_context({"battle_kind": "wild", "map_id": map_id})
	var designs := {}
	var floors := {}
	for id: String in Arenas.IDS:
		if not id.begins_with("sevii_"):
			continue
		assert(used.has(id), id)
		var entry := Arenas.definition(id)
		assert(Maps.SEVII_MAP_SCENES.has(entry.map_id))
		var sample := {"map_id": entry.map_id, "battle_kind": "wild", "player_on_water": entry.terrain == "water"}
		assert(Resolver.resolve(sample) == StringName(id), id)
		var profile := Catalog.get_profile(StringName(id))
		assert(profile.is_valid() and profile.background_material.shader != null)
		assert(profile.background_uses_world_lighting == Arenas.uses_outdoor_lighting(id))
		assert(profile.get_2d_profile(true) == profile and profile.get_2d_profile(false) == profile)
		designs[profile.background_texture.resource_path] = true
		if id.begins_with("sevii_trainer_tower_"):
			floors[profile.background_material.get_shader_parameter("accent")] = true
		_check_geometry(id)
	assert(designs.size() == 20 and floors.size() == 8)
	print(
		(
			"PASS Sevii arenas across %d wild maps and %d trainers, %d rendered instance bounds checked"
			% [wild, trainers, checked_shapes]
		)
	)
	quit()


func _check_context(context: Dictionary) -> StringName:
	var id := Resolver.resolve(context)
	assert(str(id).begins_with("sevii_") and Catalog.has_profile(id), str(context))
	assert(Arenas.resolve("auto", id, context.battle_kind) == str(id))
	assert(Arenas.resolve("classic", id, context.battle_kind) == "classic")
	used[str(id)] = true
	return id


func _check_geometry(id: String) -> void:
	var world := Node3D.new()
	var arena := Arenas.build(id, world)
	world.add_child(arena)
	var floor_mesh := arena.get_node_or_null("BattleFloor") as MeshInstance3D
	if floor_mesh == null:
		floor_mesh = arena.get_node("Sea")
	var floor_bounds := floor_mesh.transform * floor_mesh.get_aabb()
	assert(is_zero_approx(floor_bounds.end.y))
	for side in 2:
		assert(floor_bounds.grow(0.001).has_point(Arenas.spawn(side)))
	var response := Arenas.build(id, world, null, "ultra", true)
	assert(response != arena and response.get_child_count() == arena.get_child_count())
	response.free()
	# The dummy renderer returns identity for every MultiMesh transform.
	if DisplayServer.get_name() != "headless":
		_check_orbit(id, arena)
	world.free()


func _check_orbit(id: String, arena: Node3D) -> void:
	# A conservative envelope for all yaw angles. Use the lowest permitted
	# pitch and the widest orbit, aiming at both actors half a metre up.
	var target := Arenas.camera_target(id)
	var delta := Arenas.camera_home(id) - target
	var offset := delta.rotated(delta.cross(Vector3.UP).normalized(), -0.12) * Orbit.ZOOM_LIMITS.y
	var radius := Vector2(offset.x, offset.z).length() + 0.2
	var actor_radius := Arenas.spawn(0).length()
	var slope := (target.y + offset.y - 0.5) / (radius - actor_radius)
	for node in arena.get_children():
		if not node is MultiMeshInstance3D:
			continue
		var multi: MultiMesh = node.multimesh
		for i in multi.instance_count:
			var bounds: AABB = node.transform * multi.get_instance_transform(i) * multi.mesh.get_aabb()
			var near := bounds.get_center().abs() - bounds.size * 0.5
			var r := Vector2(maxf(near.x, 0), maxf(near.z, 0)).length()
			assert(r > radius or bounds.end.y < 0.5 + (r - actor_radius) * slope, id + " " + str(node.name))
			checked_shapes += 1
