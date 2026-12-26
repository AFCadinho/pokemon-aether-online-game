extends "res://scripts/world/map_metadata.gd"

const TILE_SIZE := 32.0
const BRIDGE_Z := 2053

# Include both landings and the rails in the artwork. Only the central lane
# carries walkers between the landings. Lower corridors can cross its full width.
@export var bridges: Array[Rect2i] = []
@export var underpasses: Array[Rect2i] = []


func _ready() -> void:
	var stairs: TileMapLayer = $Visual/stairs
	var overlay := TileMapLayer.new()
	overlay.name = "BridgeDeck"
	overlay.tile_set = stairs.tile_set
	overlay.z_as_relative = false
	overlay.z_index = BRIDGE_Z
	stairs.add_sibling(overlay)
	for bridge in bridges:
		for x in range(bridge.position.x, bridge.end.x):
			for y in range(bridge.position.y, bridge.end.y):
				var tile := Vector2i(x, y)
				overlay.set_cell(tile, stairs.get_cell_source_id(tile),
					stairs.get_cell_atlas_coords(tile), stairs.get_cell_alternative_tile(tile))
				stairs.erase_cell(tile)
	super._ready()


func _tile(world_position: Vector2) -> Vector2i:
	return Vector2i((to_local(world_position) / TILE_SIZE).floor())


func _is_underpass(tile: Vector2i) -> bool:
	for corridor in underpasses:
		if corridor.has_point(tile):
			return true
	return false


# The same coordinates can mean either a deck or a tunnel. Entering between
# landings from the side selects the tunnel until the actor leaves the span.
func bridge_step_level(from_position: Vector2, to_position: Vector2, below: bool) -> int:
	var start := _tile(from_position)
	var target := _tile(to_position)
	for bridge in bridges:
		var vertical := bridge.size.y > bridge.size.x
		var span := bridge.grow_individual(0, -1, 0, -1) if vertical else bridge.grow_individual(-1, 0, -1, 0)
		if span.has_point(start):
			if below:
				if not span.has_point(target):
					return 0
				return 1 if _is_underpass(target) else -1
			var sideways := start.x != target.x if vertical else start.y != target.y
			return -1 if sideways else 0
		if span.has_point(target):
			if bridge.has_point(start):
				var center := bridge.get_center()
				var in_lane := target.x == center.x if vertical else target.y == center.y
				return 0 if in_lane else -1
			return 1 if _is_underpass(target) else -1
	return 0


func get_actor_sort_z_floor_for_actor(world_position: Vector2, actor: Node) -> int:
	var tile := _tile(world_position)
	for bridge in bridges:
		if not bridge.has_point(tile):
			continue
		if _is_underpass(tile):
			var center := bridge.get_center()
			var in_lane := tile.x == center.x if bridge.size.y > bridge.size.x else tile.y == center.y
			if not in_lane or (actor.has_method("is_under_bridge") and actor.is_under_bridge()):
				break
		return BRIDGE_Z + 1
	return super.get_actor_sort_z_floor(world_position)


func get_safe_saved_position_for_actor(world_position: Vector2, actor: Node) -> Vector2:
	# A saved position has no height. Keep the deck at its exact coordinates,
	# and resume a lower crossing just outside the nearest unobstructed edge.
	if not actor.is_under_bridge():
		return world_position
	var tile := _tile(world_position)
	for bridge in bridges:
		if not bridge.has_point(tile) or not _is_underpass(tile):
			continue
		var axis := Vector2i.RIGHT if bridge.size.y > bridge.size.x else Vector2i.DOWN
		var center := bridge.get_center()
		var middle := tile + axis * (center - tile)
		var offset := axis * 2
		if tile.x < middle.x or tile.y < middle.y:
			offset = -offset
		for candidate: Vector2i in [middle + offset, middle - offset]:
			if $Collision.get_cell_source_id(candidate) == -1:
				return to_global((Vector2(candidate) + Vector2.ONE * 0.5) * TILE_SIZE)
	return world_position
