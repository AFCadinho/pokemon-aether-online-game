extends RefCounted
## Source-level UI checks cover the full inherited overlay. Avoid loading
## the HUD or its textures in tests that only inspect the source.


static func read() -> String:
	var overlay := FileAccess.get_file_as_string("res://scripts/ui/ui_overlay.gd")
	var base := FileAccess.get_file_as_string("res://scripts/ui/ui_overlay_base.gd")
	assert(overlay.begins_with('extends "res://scripts/ui/ui_overlay_base.gd"'))
	assert(not base.is_empty())
	return base + "\n" + overlay
