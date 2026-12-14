extends SceneTree
## Offline probes. Compare work intervals, including frames until the last
## item/sprite is ready. No login, live inventory or network requests.
const Cache = preload("res://scripts/services/mobile_asset_cache.gd")
const FRONT := "res://assets/sprites/pokemon/front/"
const COUNT := 120

class LocalSprites extends "res://scripts/services/web_pokemon_sprite_service.gd":
	var files := {}
	func _download(url: String) -> Dictionary:
		return {"body": files[url]}

var report := {}
var done := 0
var last_sprite_frame := -1
var failed := false
var previous := 0
var gaps: Array[int] = []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	root.get_node("SettingsManager").battle_presentation_mode = "2d"
	report = {"platform": OS.get_name(), "renderer": RenderingServer.get_current_rendering_method()}
	if FileAccess.file_exists("user://validation-fps.txt"):
		var limit := int(FileAccess.get_file_as_string("user://validation-fps.txt"))
		if limit in [30, 60]:
			Engine.max_fps = limit
	report.fps_limit = Engine.max_fps
	var world: Node = load("res://scripts/world/world.gd").new()
	await process_frame
	for city in ["cerulean_city", "pewter_city"]:
		var scene = load("res://scenes/overworld/kanto/towns/%s/%s.tscn" % [city, city])
		var builds := []
		var depths := []
		for i in 3:
			await process_frame
			var start := Time.get_ticks_usec()
			var map: Node = scene.instantiate()
			builds.append(Time.get_ticks_usec() - start)
			start = Time.get_ticks_usec()
			world._normalize_map_depth_layer_z_indices(map)
			depths.append(Time.get_ticks_usec() - start)
			map.free()
		report[city] = {"instantiate_us": builds, "depth_us": depths}
		print("STALL ", city, " ", report[city])
	world.free()
	var battle_scene := load("res://scenes/battle/battle.tscn") as PackedScene
	var mounts := []
	for i in 3:
		await process_frame
		var start := Time.get_ticks_usec()
		var battle := battle_scene.instantiate()
		root.add_child(battle)
		mounts.append(Time.get_ticks_usec() - start)
		# Measure time to attach separately from readiness for immediate playback.
		var sheet = battle.capture_ball_animation_player.sheet
		if sheet.loading:
			await sheet.completed
		if sheet.texture == null or sheet.texture != battle.pokeball_summon_animation_player.sheet.texture:
			failed = true
		if not report.has("battle_sheet_ready_us"):
			report.battle_sheet_ready_us = []
		report.battle_sheet_ready_us.append(Time.get_ticks_usec() - start)
		await process_frame
		battle.free()
	report.battle_mount_us = mounts
	print("STALL battle ", mounts)
	await _bag()
	await _commits()
	await _sprites()
	if Engine.max_fps != report.fps_limit:
		failed = true
	var output := FileAccess.open("user://android-stalls-details.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "  "))
	output.close()
	print("STALL_RESULT ", JSON.stringify(report))
	quit(1 if failed else 0)

func _start() -> void:
	gaps.clear()
	previous = Time.get_ticks_usec()

func _sample() -> void:
	var now := Time.get_ticks_usec()
	gaps.append(now - previous)
	previous = now

func _finish(key: String) -> void:
	gaps.sort()
	report[key] = {"frames": gaps.size(), "total_us": gaps.reduce(func(a, b): return a + b, 0),
		"p95_us": gaps[ceili(gaps.size() * .95) - 1], "max_us": gaps.back(),
		"over_50ms": gaps.filter(func(t): return t > 50000).size()}
	print("STALL ", key, " ", report[key])

func _bag() -> void:
	var overlay: Node = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	var grid := GridContainer.new()
	grid.columns = 5
	root.add_child(grid)
	overlay.bag_item_grid = grid
	overlay.bag_inventory_loaded = true
	overlay.bag_build_budget_usec = overlay.ANDROID_BAG_BUILD_USEC
	var icons := ResourceLoader.list_directory("res://assets/items/icons")
	icons.sort()
	for file in icons:
		if file.ends_with(".png"):
			var id := file.get_basename().to_lower()
			overlay.bag_inventory_items.append({"id": id, "name": id, "category": "general", "quantity": 2})
			if overlay.bag_inventory_items.size() == COUNT:
				break
	report.items = overlay.bag_inventory_items.size()
	# Keep the same icon cohort. Different names invalidate every binding
	# even when the new client can reorder the same set of controls.
	for i in 3:
		if i > 0:
			overlay.bag_inventory_items.append(overlay.bag_inventory_items.pop_front())
			for item: Dictionary in overlay.bag_inventory_items:
				item.name = item.id.to_upper() if i == 1 else item.id
		await process_frame
		_start()
		var start := previous
		var first_rows := 0
		overlay._refresh_bag_items()
		for tick in 180:
			await process_frame
			_sample()
			if first_rows == 0 and overlay.bag_item_slots.size() >= 15:
				first_rows = previous - start
			if overlay.bag_item_slots.size() == COUNT and grid.get_child_count() == COUNT:
				break
		_finish("bag_%d" % i)
		report["bag_%d" % i].first_15_us = first_rows
		if grid.get_child_count() != COUNT or overlay.bag_item_slots.size() != COUNT:
			failed = true
			grid.free()
			overlay.free()
			return
	var first := grid.get_child(0)
	var refresh := Time.get_ticks_usec()
	overlay._refresh_bag_items()
	report.unchanged_bag_us = Time.get_ticks_usec() - refresh
	if grid.get_child_count() != COUNT or grid.get_child(0) != first:
		failed = true
	overlay.bag_inventory_items[0].quantity = 8
	refresh = Time.get_ticks_usec()
	overlay._refresh_bag_items()
	report.quantity_bag_us = Time.get_ticks_usec() - refresh
	if grid.get_child(0) != first or first.hotbar_item.quantity != 8 or first.quantity_label.text != overlay._bag_item_quantity_marker(first.hotbar_item):
		failed = true
	overlay.bag_inventory_items.append(overlay.bag_inventory_items.pop_front())
	refresh = Time.get_ticks_usec()
	overlay._refresh_bag_items()
	report.reorder_bag_us = Time.get_ticks_usec() - refresh
	if grid.get_child(COUNT - 1) != first:
		failed = true
	for index in COUNT:
		if grid.get_child(index).hotbar_item != overlay.bag_inventory_items[index]:
			failed = true
	grid.free()
	overlay.free()

func _commits() -> void:
	var folder := "user://tests/stalls-" + str(Time.get_ticks_usec())
	var cache := Cache.new(folder)
	for i in 192:
		var path := cache.path_for(str(i))
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("data")
		file.close()
		cache._write_receipt(path, 4, "data".sha256_text())
		if i % 8 == 0:
			await process_frame
	cache = Cache.new(folder)
	var times := []
	for i in 12:
		await process_frame
		var url := "new-" + str(i)
		var path := cache.path_for(url) + ".partial"
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("test")
		file.close()
		var start := Time.get_ticks_usec()
		if cache.commit(url, path, "test".sha256_text(), 64).is_empty():
			failed = true
		times.append(Time.get_ticks_usec() - start)
	report.commit_us = times
	print("STALL commits ", times)
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))

func _request(service: Node, id: String) -> void:
	var result: Dictionary = await service._load_candidate_frames("local", id, "front", "animated", id)
	if result.get("frames") == null or not result.visual_bounds.has_area():
		failed = true
	if last_sprite_frame == Engine.get_process_frames():
		failed = true
	last_sprite_frame = Engine.get_process_frames()
	done += 1

func _sprites() -> void:
	var service := LocalSprites.new()
	root.add_child(service)
	service.memory_budget_bytes = service.ANDROID_CACHE_BYTES
	var archive := preload("res://tests/fixtures/android_benchmark_sheets.gd").new()
	var ids: Array[String] = []
	if OS.has_feature("android"):
		if archive.open_fixture() == OK:
			for file in archive.get_files():
				if file.ends_with("/sheet.png"):
					ids.append(file.get_base_dir())
	else:
		for id in DirAccess.get_directories_at(FRONT):
			if FileAccess.file_exists(FRONT + id + "/sheet.png") and FileAccess.file_exists(FRONT + id + "/animation.json"):
				ids.append(id)
	ids.sort()
	if ids.size() < 96:
		failed = true
		service.free()
		return
	var selected: Array[String] = []
	for i in range(0, 96, 4):
		var id := ids[int((i + .5) * ids.size() / 96)]
		selected.append(id)
		for file in ["sheet.png", "animation.json"]:
			var path: String = id + "/" + file
			service.files["local/" + path] = archive.read_file(path) if OS.has_feature("android") else FileAccess.get_file_as_bytes(FRONT + path)
	if OS.has_feature("android"):
		archive.close_fixture()
	report.cohort = ",".join(selected).sha256_text()
	var peaks := []
	var totals := []
	for i in range(0, selected.size(), 4):
		await process_frame
		_start()
		for index in range(i, i + 4):
			_request(service, selected[index])
		for tick in 300:
			await process_frame
			_sample()
			if done == i + 4:
				break
		peaks.append(gaps.max())
		totals.append(gaps.reduce(func(a, b): return a + b, 0))
		if done != i + 4:
			failed = true
			break
	report.sprite_peak_us = peaks
	report.sprite_total_us = totals
	report.sheets = done
	print("STALL sprites ", peaks)
	service.free()
