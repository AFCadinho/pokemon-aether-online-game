extends SceneTree
## Offline diagnostic, pass local reviewed .scn paths after --.
const Budget := preload("res://scripts/battle/battle_ui/model_texture_budget.gd")

func _init() -> void:
	assert(DisplayServer.get_name() == "headless", "CPU texture audit requires --headless")
	var paths := OS.get_cmdline_user_args()
	if paths.is_empty():
		push_error("Pass reviewed model .scn paths after --")
		quit(1)
		return
	for path in paths:
		_sample(path)
	quit()

func _sample(path: String) -> void:
	var scene := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	assert(scene != null, path)
	var start := Time.get_ticks_usec()
	var textures := Budget.inspect(scene)
	var elapsed := Time.get_ticks_usec() - start
	var state := scene.get_state()
	var vertices := 0
	var triangles := 0
	for index in state.get_node_count():
		for prop in state.get_node_property_count(index):
			var value: Variant = state.get_node_property_value(index, prop)
			if not value is ArrayMesh:
				continue
			var mesh: ArrayMesh = value
			for surface in mesh.get_surface_count():
				var count := mesh.surface_get_array_len(surface)
				vertices += count
				if mesh.surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES:
					var indices := mesh.surface_get_array_index_len(surface)
					triangles += (indices if indices > 0 else count) / 3
	# Compare the fast estimate to the full offline walk, outside the timed section.
	var audit := preload("res://tools/sprite_factory/model_texture_audit.gd").new()
	audit.inspect(scene)
	var summary := audit.summary()
	assert(summary.texture_objects == textures.size(), path + " missing textures")
	var file := FileAccess.open(path, FileAccess.READ)
	print("MODEL_BUDGET ", JSON.stringify({"model": path.get_file(), "source": file.get_length(),
		"textures": textures.size(), "image_bytes": summary.image_bytes,
		"duplicates": summary.strict_shareable_duplicate_bytes, "estimate": Budget.total(textures), "scan_us": elapsed,
		"vertices": vertices, "triangles": triangles}))
