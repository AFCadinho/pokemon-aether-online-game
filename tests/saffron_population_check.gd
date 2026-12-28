extends SceneTree

const CITY := "res://scenes/overworld/kanto/towns/saffron_city/saffron_city.tscn"
const RESIDENT_PORTRAITS := {
	"kanto_saffron_city_black_belt_ren": "showdown_blackbelt_gen6",
	"kanto_saffron_city_cyclist_kai": "showdown_triathletebiker_gen6",
	"kanto_saffron_city_gardener_iris": "showdown_madame_gen7",
}
var failed := false

class Visitor extends Node2D:
	var last_direction := Vector2.ZERO

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var city := (load(CITY) as PackedScene).instantiate()
	var state := root.get_node("GameState")
	var previous = state.current_map
	state.current_map = city
	root.add_child(city)
	var residents := city.get_node("Entities/NPCs")
	var pokemon := city.get_node("Entities/Pokemon")
	_check(residents.get_child_count() == 16 and pokemon.get_child_count() == 10, "Saffron population")
	var catalog := root.get_node("TrainerPortraitCatalog")
	for npc in residents.get_children():
		var portrait: String = npc.portrait_id
		_check(portrait.begins_with("showdown_") and portrait != "showdown_oak", npc.npc_id + " Showdown portrait")
		_check(npc.mugshot != null and npc.mugshot == catalog.get_texture(portrait), npc.npc_id + " loaded portrait")
		if RESIDENT_PORTRAITS.has(npc.npc_id):
			_check(portrait == RESIDENT_PORTRAITS[npc.npc_id], npc.npc_id + " matching portrait")
	var beacon := city.get_node("Entities/Interactables/AetherBeacon")
	var keeper := residents.get_node("TransitKeeperNPC")
	var arrival := city.get_node("Spawns/TransitArrival") as Marker2D
	_check(beacon.get("destination_id") == "kanto_saffron_city"
		and beacon.get("interactable_id") == "kanto_saffron_city_aether_beacon", "Saffron Beacon identity")
	_check(keeper.get("local_destination_id") == beacon.get("destination_id")
		and beacon.call("_find_local_keeper") == keeper, "Beacon finds the Saffron Keeper")
	_check(arrival.position == Vector2(1840, 688) and arrival.position == beacon.position + Vector2.DOWN * 32,
		"Transit arrival faces the Beacon from the adjacent tile")
	_check(city.get_node("Tiles/Collision").get_cell_source_id(Vector2i(arrival.position / 32)) == -1
		and not MapCharacterBlocking.is_position_blocked_by_character(city, arrival.global_position),
		"Transit arrival is walkable")
	for door in city.get_node("Exits").get_children():
		_check(not door.contains_world_position(arrival.global_position), "Arrival clear of " + str(door.name))
	var visitor := Visitor.new()
	city.add_child(visitor)
	var occupied := {beacon.position: beacon.name}
	var identities := {}
	for spawn in city.get_node("Spawns").get_children():
		occupied[spawn.global_position] = spawn.name
	for actor in residents.get_children() + pokemon.get_children():
		actor.set_process(false)
		var human: bool = actor.get_parent() == residents
		var id: String = actor.npc_id if human else actor.overworld_pokemon_id
		if id.begins_with("kanto_saffron_rocket_"):
			_check(actor.movement_behavior == "idle", id + " stays at the door")
			occupied[actor.position] = id
			continue
		_check(id.begins_with("kanto_saffron_city_") and not identities.has(id), id)
		identities[id] = true
		if actor == keeper:
			_check(actor.movement_behavior == "idle" and not actor._loads_pickpocket_profile_from_npc_metadata(),
				"The Keeper stays at the station and uses the transit service")
		elif human:
			_check(actor.npc_sprite_frames != null, id + " sprite")
			_check(actor._get_npc_metadata_id() == id and actor._loads_pickpocket_profile_from_npc_metadata(), id + " Thieving metadata")
			_check(actor.movement_behavior != "idle", id + " can be approached from behind while pacing")
		else:
			_check(FollowerSpriteService.get_sprite_frames(actor.species_id, false) != null, id + " follower sprite")
			_check(not actor.pickpocket_enabled, id + " is not a Thieving target")
		var axis := Vector2.RIGHT if actor.movement_behavior == "pace_horizontal" else Vector2.DOWN
		if human and actor != keeper:
			for direction in [axis, -axis]:
				actor.facing_direction = direction
				visitor.last_direction = direction
				visitor.global_position = actor.get_feet_position() - direction * 32
				_check(actor._is_player_in_pickpocket_position(visitor), id + " approachable from behind")
		var radius: int = 0 if actor.movement_behavior == "idle" else actor.movement_tiles
		for offset in range(-radius, radius + 1):
			var point: Vector2 = actor.get_feet_position() + axis * 32 * offset
			_check(not occupied.has(point), id + " clear of other paths and arrivals at " + str(point))
			occupied[point] = id
			_check(city.get_node("Tiles/Collision").get_cell_source_id(Vector2i(point / 32)) == -1, id + " clear pavement")
			if offset != 0:
				_check(actor._can_npc_move_to(point), id + " can walk to " + str(point))
			for door in city.get_node("Exits").get_children():
				_check(not door.contains_world_position(point), id + " clear of " + str(door.name))
	state.current_map = previous
	city.free()
	print("SAFFRON_POPULATION ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
