extends SceneTree

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var island := (load('res://scenes/overworld/kanto/towns/cinnabar_island/cinnabar_island.tscn') as PackedScene).instantiate()
	var collision := island.get_node('Tiles/Collision') as TileMapLayer
	var water := island.get_node('Tiles/Water') as TileMapLayer
	var arrival := island.get_node("Spawns/TransitArrival") as Marker2D
	var beacon := island.get_node("Entities/Interactables/AetherBeacon") as Node2D
	var keeper := island.get_node("Entities/NPCs/TransitKeeperNPC")
	var tile := collision.local_to_map(arrival.position)
	var reserved := {tile: arrival.name, collision.local_to_map(beacon.position): beacon.name}
	var speeds := {}
	var waits := {}
	var actors: Array[Node] = []
	actors.append_array(island.get_node('Entities/NPCs').get_children())
	actors.append_array(island.get_node('Entities/Pokemon').get_children())
	_check(actors.size() == 14, 'six residents, Bill, the Transit Keeper and six Pokemon')
	var doorway := island.get_node('Exits/ToPokecenter')
	for actor in actors:
		var cell := collision.local_to_map(actor.position)
		var axis := Vector2i.RIGHT if actor.movement_behavior == 'pace_horizontal' else Vector2i.DOWN
		var radius: int = 0 if actor.movement_behavior == 'idle' else actor.movement_tiles
		_check(actor.natural_ambient_movement, '%s uses independent pacing' % actor.name)
		if radius > 0:
			speeds[actor.movement_speed_pixels] = true
			waits[actor.movement_wait_seconds] = true
			_check(actor.movement_wait_jitter_seconds > 0, '%s varies its pauses' % actor.name)
		for offset in range(-radius, radius+1):
			var lane := cell + axis*offset
			_check(water.get_cell_source_id(lane) == -1, '%s stays on land at %s' % [actor.name, lane])
			_check(not reserved.has(lane), '%s has a separate lane at %s' % [actor.name,lane])
			_check(not doorway.contains_world_position(Vector2(lane*32)+Vector2(16,16)), 'doorway remains free')
			reserved[lane] = actor.name
		if actor.get("species_id") != null:
			_check(FollowerSpriteService.get_sprite_frames(actor.species_id, false) != null, '%s follower art exists' % actor.name)
		else:
			_check(actor.npc_sprite_frames != null, '%s NPC art exists' % actor.name)
	_check(speeds.size() >= 6 and waits.size() >= 6, 'varied authored speeds and pauses')
	# The entire Center approach stays free of resident patrols.
	var entrance := collision.local_to_map(doorway.position)
	var landing := collision.local_to_map(island.get_node("Spawns/FromPokecenter").position)
	for y in range(entrance.y, landing.y + 1):
		_check(not reserved.has(Vector2i(entrance.x, y)), 'Center approach is clear at row %d' % y)
	# Resolve the Keeper and check both coastal water layers in the active scene.
	for npc in island.get_node("Entities/NPCs").get_children():
		npc.npc_metadata_loaded = true
	for mon in island.get_node("Entities/Pokemon").get_children():
		mon.overworld_pokemon_id = ""
	root.add_child(island)
	_check(beacon.get("destination_id") == "kanto_cinnabar_island"
		and beacon.get("interactable_id") == "kanto_cinnabar_island_aether_beacon", "Cinnabar Beacon identity")
	_check(keeper.get("local_destination_id") == beacon.get("destination_id")
		and beacon.call("_find_local_keeper") == keeper, "Beacon finds the Cinnabar Keeper")
	_check(arrival.position == beacon.position + Vector2.DOWN * 32,
		"Transit arrival is one tile below the Beacon")
	_check(collision.get_cell_source_id(tile) == -1
		and not island.is_water_tile_for_actor(arrival.global_position, null)
		and not MapCharacterBlocking.is_position_blocked_by_character(island, arrival.global_position),
		"Transit arrival is walkable without Surf")
	for exit in island.get_node("Exits").get_children():
		_check(not exit.contains_world_position(arrival.global_position), "Arrival clear of " + str(exit.name))
	island.free()
	print('CINNABAR_POPULATION ', 'FAIL' if failed else 'PASS')
	quit(1 if failed else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
