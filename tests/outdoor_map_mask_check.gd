extends SceneTree

const MapBorder := preload("res://scripts/world/outdoor_map_mask.gd")
const MapMetadata := preload("res://scripts/world/map_metadata.gd")
var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for fixture: Array in [
		["kanto/towns/test/test.tscn", "exterior", "OutdoorMapMask"],
		["kanto/routes/test.tscn", "route", "OutdoorMapMask"],
		["kanto/towns/test/house.tscn", "interior", ""],
		["kanto/routes/gate.tscn", "transition", ""],
		["kanto/caves/test.tscn", "exterior", ""],
		["kanto/guild_base/test.tscn", "exterior", ""],
		["sevii/interiors/house.tscn", "interior", "IndoorMapMask"],
		["sevii/dungeons/cave.tscn", "wilderness", "IndoorMapMask"],
		["sevii/dungeons/warehouse.tscn", "interior", "IndoorMapMask"],
	]:
		var map := Node2D.new()
		map.set_script(MapMetadata)
		map.scene_file_path = "res://scenes/overworld/" + str(fixture[0])
		map.set("world_access_area_type", fixture[1])
		map.position = Vector2(96, -64)
		root.add_child(map)
		var bounds := Rect2(128, 0, 320, 256)
		MapBorder.apply(map, bounds)
		var mask := map.get_child(0) if map.get_child_count() > 0 else null
		_check((str(mask.name) if mask != null else "") == fixture[2], str(fixture[0]) + " scope")
		if mask != null:
			_check(mask.get_active_floor_region() == Rect2(32, 64, 320, 256), "Map offset is respected")
			_check(not mask.follow_player_floor and not mask.constrain_camera_to_active_floor, "Map mask leaves camera and floors alone")
			_check(mask.z_index == 4096 and not mask.z_as_relative, "Border covers world actors")
			for side: String in ["Top", "Bottom", "Left", "Right"]:
				var polygon: Polygon2D = mask.get_node(side)
				_check(polygon.color == Color.BLACK, side + " is black")
				for point: Vector2 in polygon.polygon:
					_check(not Rect2(32.01, 64.01, 319.98, 255.98).has_point(point), "Mask preserves map interior")
			# Simulate viewport corners at the supported zooms and aspect ratios.
			for viewport_size: Vector2 in [Vector2(1280, 720), Vector2(2560, 1080), Vector2(720, 1280)]:
				for zoom: float in [0.5, 1.0, 1.5, 2.0]:
					for direction: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
						var point := Vector2(192, 192) + direction * viewport_size / (2.0 * zoom)
						var covered := false
						for side: String in ["Top", "Bottom", "Left", "Right"]:
							var polygon: Polygon2D = mask.get_node(side)
							covered = covered or Geometry2D.is_point_in_polygon(point, polygon.polygon)
						_check(covered == not Rect2(32, 64, 320, 256).has_point(point), "Zoom/aspect corners outside map are masked")
			MapBorder.apply(map, bounds)
			_check(map.get_child_count() == 1 and map.get_child(0) == mask, "Repeated camera setup reuses mask")
		map.free()
	var cave := Node2D.new()
	cave.scene_file_path = "res://scenes/overworld/sevii/dungeons/multiple_floors.tscn"
	var floor_mask := Node2D.new()
	floor_mask.name = "FloorVisibilityMask"
	cave.add_child(floor_mask)
	MapBorder.apply(cave, Rect2(0, 0, 320, 256))
	_check(cave.get_child_count() == 1 and cave.get_child(0) == floor_mask, "Keep authored floor masks")
	cave.free()
	print("OUTDOOR_MAP_MASK ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)
