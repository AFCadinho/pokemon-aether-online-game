extends SceneTree
## Offline component timings in microseconds. Excludes scene loading and network.
const WaterMask := preload("res://scripts/world/kanto/towns/cerulean_weather_water_mask.gd")
const MAPS := ["cerulean_city", "viridian_forest", "route_1", "pewter_city"]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("SettingsManager").battle_presentation_mode = "2d"
	var world := load("res://scripts/world/world.gd").new() as Node
	var scene := load("res://scenes/battle/battle.tscn") as PackedScene
	var cerulean := _visual("cerulean_city")
	for iteration in 6:
		var battle := scene.instantiate()
		var start := Time.get_ticks_usec()
		root.add_child(battle)
		var added := Time.get_ticks_usec()
		await process_frame
		battle.free()
		await process_frame
		var city := cerulean.instantiate()
		root.add_child(city)
		var mask_start := Time.get_ticks_usec()
		var mask := WaterMask.build(city)
		var mask_end := Time.get_ticks_usec()
		print("ENTRY warmup=", iteration < 2, " add_child_us=", added - start,
				" mask_us=", mask_end - mask_start, " wet_cells=", mask.get_used_cells().size())
		await process_frame
		city.free()
		await process_frame

	for city in MAPS:
		var visual := _visual(city)
		for iteration in 4:
			var map := visual.instantiate()
			root.add_child(map)
			world._build_tall_grass_visual_depth_rows(map)
			world._build_decorative_visual_depth_rows(map)
			var start := Time.get_ticks_usec()
			world._build_structure_top_visual_depth_groups(map)
			var elapsed := Time.get_ticks_usec() - start
			var layers := []
			for layer: TileMapLayer in map.find_children("*", "TileMapLayer", true, false):
				layers.append([str(layer.name), layer.z_index, layer.visible, hash(layer.tile_map_data)])
			print("MAP ", city, " structure_us=", elapsed, " layers=", layers.size(), " hash=", hash(layers))
			map.free()
			await process_frame
	world.free()
	quit()


func _visual(city: String) -> PackedScene:
	return load("res://generated/tiled_visuals/%s/%s.visual.tscn" % [city, city]) as PackedScene
