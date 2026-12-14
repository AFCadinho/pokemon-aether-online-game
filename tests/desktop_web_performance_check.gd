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
		var panels = JavaScriptBridge.eval("new URLSearchParams(location.search).get('panels')", true)
		if panels in ["rebuild", "reuse"]:
			await _panel_trial(panels == "reuse")
			quit(failures)
			return
	var isolate := "--isolate" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		isolate = bool(JavaScriptBridge.eval("new URLSearchParams(location.search).has('isolate')", true))
	if isolate:
		await _isolate_panels()
		quit(failures)
		return
	var session := false
	var soak_ms := 0
	if OS.has_feature("web"):
		session = bool(JavaScriptBridge.eval("new URLSearchParams(location.search).has('session')", true))
		if session:
			await _compare_sprite_budgets()
			if failures > 0:
				quit(failures)
				return
		var minutes = JavaScriptBridge.eval("new URLSearchParams(location.search).get('soak')", true)
		if minutes != null:
			soak_ms = 60000 * (clampi(int(minutes), 1, 60) if str(minutes).is_valid_int() else 10)
	var started := Time.get_ticks_msec()
	var cycles := 0
	while true:
		var cycle_start := Time.get_ticks_msec()
		if session:
			await _exercise_map(cycles)
			await _check_battle_transition(true)
		await _exercise_ui()
		if session:
			print("SESSION_WORK_MS ", Time.get_ticks_msec() - cycle_start)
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

# The local Playwright route supplies the same 96 real sheets to both policies.
func _compare_sprite_budgets() -> void:
	var service := root.get_node("WebPokemonSpriteService")
	var budget: int = service.memory_budget_bytes
	_check(budget == 96 * 1024 * 1024, "Expected the browser cache budget")
	for limit: int in [0, budget]:
		service._clear_frames()
		service.memory_budget_bytes = limit
		for i in 96:
			# Keep a lead combatant hot while loading unrelated opponents.
			if i > 0 and i % 8 == 0:
				service.prefetch([{"species": "fixture0"}], true)
			var result: Dictionary = await service.load_frames("fixture%d" % i, "front")
			if result.get("frames") == null:
				_check(false, "Missing local animation %d" % i)
				service.memory_budget_bytes = budget
				return
		await process_frame
		await process_frame
		var stats: Dictionary = service.diagnostic_cache_stats()
		if limit == 0:
			_check(stats.entries == 96 and stats.estimatedRGBABytes > budget, "Control must exceed budget")
		else:
			_check(stats.estimatedRGBABytes <= budget and stats.entries < 96, "Decoded cache must stay bounded")
			_check(not service.get_cached_frames("fixture0", "front").is_empty(), "Priority prefetch must refresh the lead")
			_check(service.get_cached_frames("fixture1", "front").is_empty(), "Cold sheets must be evicted")
		root.get_node("WebMemoryProbe").mark("after_control" if limit == 0 else "after_budget")


func _exercise_map(cycle: int) -> void:
	var city := "pewter_city" if cycle % 2 == 0 else "route_1"
	var path := "res://generated/tiled_visuals/%s/%s.visual.tscn" % [city, city]
	var map: Node = load(path).instantiate()
	root.add_child(map)
	await process_frame
	await process_frame
	map.free()
	await process_frame
	_check(not ResourceLoader.has_cached(path), "Map scene retained after leaving " + city)


func _check_battle_transition(check_sprites := false) -> void:
	var battle: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(battle)
	if check_sprites:
		var box := battle.find_child("EnemySpriteBox")
		var frames: SpriteFrames = await box.request_web_sprite_frames("fixture0", "front")
		_check(frames != null, "Reopen the battle with a cached lead")
		var key: String = box._sprite_cache_key("fixture0", "front", false)
		_check(not box.sprite_frames_cache.has(key) and not box._shared_sprite_frames_cache.has(key),
				"SpriteBox must not pin downloaded sheets outside the budget")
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


# Keep the original three panel runs first for comparison with previous probes.
func _isolate_panels() -> void:
	for phase in ["battle", "bag", "both", "map", "environment"]:
		for cycle in 12:
			match phase:
				"map":
					await _exercise_map(cycle)
				"environment":
					await _check_battle_transition()
				_:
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

func _inventory_fixture(overlay: Node) -> GridContainer:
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
	return grid


func _exercise_overlay() -> void:
	var overlay: Node = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	var old_overlay: WeakRef = weakref(overlay)
	var grid := _inventory_fixture(overlay)
	if failures == 0:
		await _exercise_bag(overlay, grid)
	grid.free()
	overlay.free()
	_check(old_overlay.get_ref() == null, "Freed overlay must not survive the cycle")

# Compare the same sequence in separate tabs. A retained battle here only
# measures an idle shell. Never carry live combat state between matches.
func _panel_trial(reuse: bool) -> void:
	var probe := root.get_node("WebMemoryProbe")
	var report := {"debug": OS.is_debug_build(), "reuse": reuse, "slots": 0, "bag_us": [], "battle_us": []}
	var overlay: Node = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	var grid := _inventory_fixture(overlay)
	if failures == 0:
		overlay._refresh_bag_items()
		await _wait_for_grid(grid, COUNT)
		grid.child_entered_tree.connect(func(_slot: Node): report.slots += 1)
		var first := grid.get_child(0)
		var loan: Dictionary = overlay.bag_inventory_items[0].duplicate(true)
		loan.merge({"borrowed": true, "loanAssetId": "trial"})
		await process_frame
		probe.mark("after_bag_start")
		for cycle in 24:
			var add := cycle % 2 == 0
			if add:
				overlay.bag_inventory_items.insert(2, loan)
			else:
				overlay.bag_inventory_items.remove_at(2)
			var start := Time.get_ticks_usec()
			if not reuse:
				overlay._clear_bag_grid()
			overlay._refresh_bag_items()
			await _wait_for_grid(grid, COUNT + int(add))
			report.bag_us.append(Time.get_ticks_usec() - start)
			if reuse:
				_check(grid.get_child(0) == first, "A loan update must preserve the owned slot")
			_check(overlay.bag_item_slots.has("loan:trial") == add, "Loan must track inventory")
			await process_frame
			await process_frame
			probe.mark("after_bag_update")
		_check(report.slots == (12 if reuse else 12 * (2 * COUNT + 1)), "Unexpected slot creation count")
	grid.free()
	overlay.free()
	await process_frame
	probe.mark("after_bag_free")

	var scene := load("res://scenes/battle/battle.tscn") as PackedScene
	var battle: Node
	for cycle in 24:
		var start := Time.get_ticks_usec()
		if battle == null:
			battle = scene.instantiate()
			root.add_child(battle)
		battle.show()
		battle._ensure_party_hover_card()
		report.battle_us.append(Time.get_ticks_usec() - start)
		await process_frame
		battle.hide()
		if not reuse:
			battle.free()
			battle = null
		await process_frame
		await process_frame
		probe.mark("after_battle_close")
	if battle != null:
		battle.free()
	await process_frame
	await process_frame
	probe.mark("after_battle_free")
	JavaScriptBridge.eval("window.pokeaetherPanelTrial = " + JSON.stringify(report), true)


func _wait_for_grid(grid: GridContainer, expected: int) -> void:
	for frame in 180:
		if grid.get_child_count() == expected:
			return
		await process_frame
	_check(false, "Inventory did not finish in time")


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
