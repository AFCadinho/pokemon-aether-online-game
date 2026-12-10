extends Node2D

@export var stair_areas: Array[Rect2i] = []


func _ready() -> void:
	var foreground: TileMapLayer = $ObjectsTop
	var scenery: TileMapLayer = $Objects
	# Move the specified stair art below actors before sorting the foreground.
	for area in stair_areas:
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
