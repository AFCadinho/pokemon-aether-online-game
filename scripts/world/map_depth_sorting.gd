extends RefCounted

const TallGrassDepthSortingScript := preload("res://scripts/world/tall_grass_depth_sorting.gd")


# Rows on a shared grid can be searched by cell for this construction pass.
# Keep the first match, including hidden rows, just like the live lookup.
static func index_grass_depths(rows: Array[TileMapLayer]) -> Dictionary:
	var depths := {}
	for row in rows:
		if row.tile_set != rows[0].tile_set or row.global_transform != rows[0].global_transform:
			return {}
		for cell in row.get_used_cells():
			if not depths.has(cell):
				depths[cell] = row.z_index
	return depths


static func get_tall_grass_overlap_z_floor(
	grass_rows: Array[TileMapLayer],
	layer: TileMapLayer,
	group: Array[Vector2i],
	minimum_z: int,
	maximum_z: int,
	grass_depths: Dictionary = {}
) -> int:
	if grass_rows.is_empty() or layer == null:
		return minimum_z

	var sort_z_floor := minimum_z
	for cell: Vector2i in group:
		var cell_center_position := layer.to_global(layer.map_to_local(cell))
		if not grass_depths.is_empty():
			var tile := grass_rows[0].local_to_map(grass_rows[0].to_local(cell_center_position))
			if grass_depths.has(tile):
				sort_z_floor = maxi(sort_z_floor, grass_depths[tile] + 1)
			continue
		var grass_match := TallGrassDepthSortingScript.find_depth_row_in_layers(
			grass_rows,
			cell_center_position
		)
		var grass_row := grass_match.get("layer") as TileMapLayer
		if grass_row == null:
			continue
		sort_z_floor = maxi(sort_z_floor, grass_row.z_index + 1)
	return clampi(sort_z_floor, minimum_z, maximum_z)


static func get_structure_top_group_z_floor(
	map: Node,
	layer: TileMapLayer,
	group: Array[Vector2i],
	minimum_z: int,
	maximum_z: int
) -> int:
	if map == null or not map.has_method("get_structure_top_sort_z_floor"):
		return minimum_z

	var tile_size := Vector2(32.0, 32.0)
	if layer.tile_set != null:
		tile_size = Vector2(layer.tile_set.tile_size)

	var sort_z_floor := minimum_z
	for cell: Vector2i in group:
		var cell_bottom_position := layer.to_global(
			layer.map_to_local(cell) + Vector2(0.0, tile_size.y * 0.5)
		)
		sort_z_floor = maxi(
			sort_z_floor,
			int(map.call("get_structure_top_sort_z_floor", cell_bottom_position))
		)
	return clampi(sort_z_floor, minimum_z, maximum_z)
