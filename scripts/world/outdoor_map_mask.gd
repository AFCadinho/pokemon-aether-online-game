extends RefCounted

const FloorMaskScript := preload("res://scripts/world/floor_visibility_mask.gd")
const OUTDOOR_MASK := "OutdoorMapMask"
const INDOOR_MASK := "IndoorMapMask"


static func _mask_name_for(map: Node) -> String:
	var path := map.scene_file_path
	if not path.begins_with("res://scenes/overworld/"):
		return ""
	# Sevii caves use wilderness access, even though their visuals end at a black border.
	if path.begins_with("res://scenes/overworld/sevii/") and ("/interiors/" in path or "/dungeons/" in path):
		return "" if map.has_node("FloorVisibilityMask") else INDOOR_MASK
	if ("/towns/" in path or "/routes/" in path) and str(map.get("world_access_area_type")) in ["exterior", "route"]:
		return OUTDOOR_MASK
	return ""


static func apply(map: Node, world_bounds: Rect2) -> void:
	if not map is Node2D or not world_bounds.has_area():
		return
	var mask_name := _mask_name_for(map)
	if mask_name.is_empty() or map.has_node(NodePath(mask_name)):
		return
	var mask := Node2D.new()
	mask.name = mask_name
	mask.set_script(FloorMaskScript)
	mask.set("follow_player_floor", false)
	# Use the same visual bounds as the camera, without changing its zoom/limits.
	var local_bounds := Rect2(
		(map as Node2D).to_local(world_bounds.position),
		(map as Node2D).to_local(world_bounds.end) - (map as Node2D).to_local(world_bounds.position)
	).abs()
	mask.set("floor_regions", {&"ground_floor": local_bounds})
	mask.z_as_relative = false
	mask.z_index = 4096
	# Keep world lights from illuminating the black border.
	mask.light_mask = 0
	for side: String in ["Top", "Bottom", "Left", "Right"]:
		var polygon := Polygon2D.new()
		polygon.name = side
		polygon.light_mask = 0
		mask.add_child(polygon)
	map.add_child(mask)
