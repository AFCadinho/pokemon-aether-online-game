extends SceneTree
## Offline desktop/web smoke and timings. No inventory or account requests.
const COUNT := 120
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _run() -> void:
	if OS.has_feature("web"):
		var metadata := preload("res://scripts/services/battle_model_metadata.gd")
		var catalog := preload("res://scripts/battle/battle_ui/reviewed_model_catalog.gd")
		var pairs := preload("res://scripts/services/model_pair_pilot.gd")
		for path in [metadata.MODELS, metadata.ATTACHMENTS, pairs.CATALOG_PATH, pairs.GEOMETRY_CATALOG_PATH,
				pairs.NEW_CATALOG_PATH, pairs.RELEASE_CATALOG_PATH, pairs.PREVIOUS_CATALOG_PATH]:
			_check(not FileAccess.file_exists(path) and not ResourceLoader.exists(path), "Unexpected web 3D metadata " + path)
		_check(not pairs.enabled() and not catalog.supports("pikachu"), "Web must stay sprite-only")
		_check(catalog.resolve("pikachu", "").is_empty(), "Web must skip 3D lookups")
		var loader := root.get_node("WebAssetModuleService")
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).has('kanto')", true)):
			await _check_extended_maps(loader)
		else:
			var result: Dictionary = await loader._download_and_mount("cache-fixture", "res://cache_fixture.tscn")
			_check(result.success and ResourceLoader.exists("res://cache_fixture.tscn"), "Fixture pack should mount")
			print("WEB_MAP_FIXTURE ", JSON.stringify(result))
	var isolate := "--isolate" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		isolate = bool(JavaScriptBridge.eval("new URLSearchParams(location.search).has('isolate')", true))
	if isolate:
		await _isolate_panels()
		quit(failures)
		return
	var soak_ms := 0
	if OS.has_feature("web"):
		var minutes = JavaScriptBridge.eval("new URLSearchParams(location.search).get('soak')", true)
		if minutes != null:
			soak_ms = 60000 * (clampi(int(minutes), 1, 60) if str(minutes).is_valid_int() else 10)
	var started := Time.get_ticks_msec()
	var cycles := 0
	while true:
		var cycle_start := Time.get_ticks_msec()
		await _exercise_ui()
		cycles += 1
		if soak_ms == 0 or failures > 0:
			break
		await process_frame
		await process_frame
		root.get_node("WebMemoryProbe").mark("after_cleanup")
		var remaining := 10000 - (Time.get_ticks_msec() - cycle_start)
		if remaining > 0:
			await create_timer(remaining / 1000.0).timeout
		if Time.get_ticks_msec() - started >= soak_ms:
			break
	print("UI_CYCLES ", cycles, " elapsed_ms=", Time.get_ticks_msec() - started)
	await _check_battle_transition()
	print("desktop_web_performance_check: ", "PASS" if failures == 0 else "FAIL")
	quit(failures)

# Keep transition checks outside the timed UI and cleanup samples.
func _check_battle_transition() -> void:
	var battle: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(battle)
	var capture := battle.find_child("CaptureBallAnimationPlayer")
	var summon := battle.find_child("PokeballSummonAnimationPlayer")
	for effect in ["Grassy", "Misty", "Psychic", "Electric"]:
		var visual := battle.find_child(effect + "TerrainVisual")
		_check(visual.source_texture == null and not visual._loading, "Unused terrain loaded: " + effect)
	var platform: Node = battle.player_battle_platform
	_check(platform.get_platform_texture() == null, "Battle should wait for its environment")
	battle._apply_battle_environment(&"pvp_stadium")
	_check(platform.get_platform_texture() != null and platform.get_platform_texture() == battle.enemy_battle_platform.get_platform_texture(), "Both platforms need the chosen environment")
	var grassy := battle.find_child("GrassyTerrainVisual")
	var layer := grassy.get_parent() as CanvasItem
	layer.show()
	layer.hide()
	layer.show()
	while grassy._loading:
		await process_frame
	_check(grassy.source_texture != null, "Reopened terrain must display its sheet")
	layer.hide()
	_check(grassy.source_texture == null, "Hidden terrain should release its sheet")
	if capture.sheet.loading:
		await capture.sheet.completed
	_check(capture.sheet.texture != null and capture.sheet.texture == summon.sheet.texture, "Ball animations share a ready texture")
	battle.free()


# Repeat the panels separately, without the ten-second cadence of the soak.
func _isolate_panels() -> void:
	for phase in ["battle", "bag", "both"]:
		for cycle in 12:
			if phase != "battle":
				await _exercise_overlay()
			if phase != "bag":
				_exercise_battle()
			await process_frame
			await process_frame
			root.get_node("WebMemoryProbe").mark("after_" + phase)
			print("PANEL_MEMORY ", phase, " ", cycle + 1, " static=", int(Performance.get_monitor(Performance.MEMORY_STATIC)),
				" objects=", int(Performance.get_monitor(Performance.OBJECT_COUNT)))
			if failures > 0:
				return

func _exercise_ui() -> void:
	await _exercise_overlay()
	_exercise_battle()

func _exercise_overlay() -> void:
	var overlay: Node = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	var old_overlay: WeakRef = weakref(overlay)
	var grid := GridContainer.new()
	grid.columns = 5
	root.add_child(grid)
	overlay.bag_item_grid = grid
	overlay.bag_inventory_loaded = true
	var icons := ResourceLoader.list_directory("res://assets/items/icons")
	icons.sort()
	for file in icons:
		if file.ends_with(".png"):
			var id := file.get_basename().to_lower()
			overlay.bag_inventory_items.append({"id": id, "name": id, "category": "general", "quantity": 2})
			if overlay.bag_inventory_items.size() == COUNT:
				break
	_check(overlay.bag_inventory_items.size() == COUNT, "Missing inventory fixture icons")
	if failures == 0:
		await _exercise_bag(overlay, grid)
	grid.free()
	overlay.free()
	_check(old_overlay.get_ref() == null, "Freed overlay must not survive the cycle")

func _exercise_battle() -> void:
	var battle: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(battle)
	_check(battle.party_hover_card == null and battle.pokemon_hover_card == null and battle.move_hover_card == null, "Unused cards should stay unmounted")
	battle._ensure_party_hover_card()
	var card: Control = battle.party_hover_card
	battle._ensure_party_hover_card()
	_check(card != null and card == battle.party_hover_card, "The same card must serve subsequent hovers")
	var old_battle: WeakRef = weakref(battle)
	battle.free()
	_check(old_battle.get_ref() == null, "Freed battle must not survive the cycle")

func _exercise_bag(overlay: Node, grid: GridContainer) -> void:
	for sample in 3:
		overlay.bag_selected_item = {}
		overlay._clear_bag_grid()
		await process_frame
		var timings := {"fps": Engine.get_frames_per_second()}
		var start := Time.get_ticks_usec()
		overlay._refresh_bag_items()
		timings.first_us = Time.get_ticks_usec() - start
		timings.first_count = grid.get_child_count()
		for frame in 180:
			if grid.get_child_count() >= 15 and not timings.has("first_rows_us"):
				timings.first_rows_us = Time.get_ticks_usec() - start
			if grid.get_child_count() == COUNT:
				break
			await process_frame
		timings.full_us = Time.get_ticks_usec() - start
		if grid.get_child_count() != COUNT:
			_check(false, "All slots should be available")
			return
		var first := grid.get_child(0)
		overlay.bag_inventory_loading = true
		overlay._refresh_bag_items()
		_check(not grid.visible, "Items should be inaccessible during reload")
		overlay.bag_inventory_loading = false
		overlay._refresh_bag_items()
		_check(grid.visible and grid.get_child(0) == first, "A fresh identical inventory should reuse its grid")
		for action in ["unchanged", "quantity", "reorder"]:
			await process_frame
			if action == "quantity":
				overlay.bag_inventory_items[0].quantity = 8
			if action == "reorder":
				overlay.bag_inventory_items.append(overlay.bag_inventory_items.pop_front())
			start = Time.get_ticks_usec()
			overlay._refresh_bag_items()
			timings[action + "_us"] = Time.get_ticks_usec() - start
			var index := COUNT - 1 if action == "reorder" else 0
			if grid.get_child_count() != COUNT or grid.get_child(index) != first:
				_check(false, "Unexpected rebuild during " + action)
				return
			_check(first.hotbar_item == overlay.bag_inventory_items[index], "Current drag payload after " + action)
		print("BAG_TIMINGS ", JSON.stringify(timings))
	overlay._clear_bag_grid()
	overlay._refresh_bag_items()
	overlay.bag_inventory_items.resize(1)
	overlay._refresh_bag_items()
	for frame in 3:
		await process_frame
	_check(grid.get_child_count() == 1, "An outdated batch must not overwrite a newer result")


# Serve the local extended module and its manifest at /modules/ for this run.
func _check_extended_maps(loader: Node) -> void:
	var ids := ["kanto_route_20", "kanto_saffron_fighting_dojo", "kanto_saffron_gym",
		"kanto_seafoam_islands_1f", "kanto_seafoam_islands_b1f", "kanto_seafoam_islands_b2f",
		"kanto_seafoam_islands_b3f", "kanto_seafoam_islands_b4f",
		"kanto_cinnabar_lab_entrance", "kanto_cinnabar_lab_experiment_room",
		"kanto_cinnabar_lab_lounge", "kanto_cinnabar_lab_research_room"]
	for id in ids:
		var path: String = loader.scene_for_map(id)
		_check(not ResourceLoader.exists(path) and loader.module_for_scene(path) == loader.EXTENDED_MODULE_NAME,
			"Expected an on-demand map outside the core: " + id)
	var start := Time.get_ticks_msec()
	var result: Dictionary = await loader.ensure_scene_available(loader.scene_for_map(ids[0]))
	print("WEB_MAP_FIXTURE ", JSON.stringify(result), " elapsed_ms=", Time.get_ticks_msec() - start)
	_check(result.success, "The local Kanto module should mount")
	if result.success:
		for id in ids:
			var packed := load(loader.scene_for_map(id)) as PackedScene
			_check(packed != null and packed.can_instantiate(), "Load map after mount: " + id)
			await process_frame
