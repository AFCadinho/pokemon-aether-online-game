extends Node2D

const STAIR_AREAS: Array[Rect2i] = [
	Rect2i(2, 2, 3, 4), Rect2i(8, 3, 2, 3),
	Rect2i(12, 2, 3, 4), Rect2i(18, 3, 2, 3),
]


func _ready() -> void:
	var foreground: TileMapLayer = $ObjectsTop
	var scenery: TileMapLayer = $Objects
	# The imported stair art includes walkable steps. Move only the four
	# stair assemblies below actors before the world sorts the foreground.
	for area in STAIR_AREAS:
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var cell := Vector2i(x, y)
				var source_id := foreground.get_cell_source_id(cell)
				if source_id == -1:
					continue
				scenery.set_cell(
					cell, source_id, foreground.get_cell_atlas_coords(cell),
					foreground.get_cell_alternative_tile(cell)
				)
				foreground.erase_cell(cell)
