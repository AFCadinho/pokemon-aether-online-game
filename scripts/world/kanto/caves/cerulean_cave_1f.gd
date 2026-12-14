extends "res://scripts/world/map_metadata.gd"

const TILE_SIZE := 32.0
const BRIDGE_Z := 2053
const ACTOR_ON_BRIDGE_Z := 2054
const LANDINGS := [Vector2i(67, 11), Vector2i(33, 23), Vector2i(84, 33), Vector2i(67, 56)]
# The artwork includes railings. Only the marked deck connects the landings.
@onready var deck: TileMapLayer = $Tiles/BridgeDeck
@onready var water: TileMapLayer = $Tiles/Water
@onready var bridge_layer: TileMapLayer = $"Visual/Bridges - Upper Level"
@onready var junctions: TileMapLayer = $"Visual/Bridges - Junctions"


func _ready() -> void:
	# Keep Tiled's draw order for the junctions above the continuous span.
	for layer: TileMapLayer in [bridge_layer, junctions]:
		layer.z_as_relative = false
		layer.z_index = BRIDGE_Z
	super._ready()


func is_water_tile_for_actor(world_position: Vector2, actor: Node) -> bool:
	var tile := _tile_at(world_position)
	return _has_water(tile) and (_is_surfing(actor) or not _on_deck(tile))


func is_actor_bridge_step_blocked(from_position: Vector2, to_position: Vector2, actor: Node) -> bool:
	var start := _tile_at(from_position)
	var target := _tile_at(to_position)
	if _is_surfing(actor):
		return _on_deck(target) and not _has_water(target) and not LANDINGS.has(target)
	if _on_deck(start) and not LANDINGS.has(start):
		return not _on_deck(target)
	return _on_deck(target) and not _on_deck(start) and not LANDINGS.has(target)


func get_actor_sort_z_floor_for_actor(world_position: Vector2, actor: Node) -> int:
	if not _is_surfing(actor) and _on_deck(_tile_at(world_position)):
		return ACTOR_ON_BRIDGE_Z
	return super.get_actor_sort_z_floor(world_position)


func get_safe_saved_position_for_actor(world_position: Vector2, actor: Node) -> Vector2:
	# The account position record has no bridge level. Save a walker at a bridge
	# landing and a surfer on exposed water, so login can infer the right level.
	if not _on_deck(_tile_at(world_position)):
		return world_position
	if _is_surfing(actor):
		return _nearest_exposed_water(world_position)
	var best_tile: Vector2i = LANDINGS[0]
	var shortest_distance := INF
	for landing: Vector2i in LANDINGS:
		var landing_position := to_global(Vector2(landing) * TILE_SIZE + Vector2.ONE * TILE_SIZE * 0.5)
		var distance := world_position.distance_squared_to(landing_position)
		if distance < shortest_distance:
			shortest_distance = distance
			best_tile = landing
	return to_global(Vector2(best_tile) * TILE_SIZE + Vector2.ONE * TILE_SIZE * 0.5)


func _nearest_exposed_water(world_position: Vector2) -> Vector2:
	var queue: Array[Vector2i] = [_tile_at(world_position)]
	var visited := {queue[0]: true}
	var next_index := 0
	while next_index < queue.size():
		var tile: Vector2i = queue[next_index]
		next_index += 1
		var center := to_global(Vector2(tile) * TILE_SIZE + Vector2.ONE * TILE_SIZE * 0.5)
		if bridge_layer.get_cell_source_id(tile) == -1 and junctions.get_cell_source_id(tile) == -1:
			return center
		for direction in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var neighbor: Vector2i = tile + direction
			if not visited.has(neighbor) and _has_water(neighbor):
				visited[neighbor] = true
				queue.append(neighbor)
	return world_position


func _tile_at(world_position: Vector2) -> Vector2i:
	var local_position := to_local(world_position)
	return Vector2i(floori(local_position.x / TILE_SIZE), floori(local_position.y / TILE_SIZE))


func _has_water(tile: Vector2i) -> bool:
	return water.get_cell_source_id(tile) != -1


func _on_deck(tile: Vector2i) -> bool:
	return deck.get_cell_source_id(tile) != -1


func _is_surfing(actor: Node) -> bool:
	return actor != null and actor.has_method("is_surfing_activity_active") \
		and bool(actor.call("is_surfing_activity_active"))
