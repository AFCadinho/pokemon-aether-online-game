extends SceneTree
## Offline diagnostic. No account, server, saved setting or production asset request.
const ART := "res://assets/battles/moves_3d"
const FRONT := "res://assets/sprites/pokemon/front/"
const SAMPLE := 96
var report := {}
var art: Array[String] = []
var service: Node
var archive := preload("res://tests/fixtures/android_benchmark_sheets.gd").new()

func _init() -> void:
	_run.call_deferred()

func _collect_art(path: String) -> void:
	for name in ResourceLoader.list_directory(path):
		if name.ends_with("/"):
			_collect_art(path.path_join(name.trim_suffix("/")))
		elif name.ends_with(".png"):
			art.append(path.path_join(name))

func _snapshot(label: String) -> void:
	await process_frame
	await process_frame
	var resident := 0
	for path in art:
		if ResourceLoader.has_cached(path):
			resident += 1
	report[label] = {
		"move_png_cached": resident,
		"static_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		"models_cached": ResourceLoader.has_cached("res://scripts/battle/battle_ui/reviewed_model_catalog.json"),
		"attachments_cached": ResourceLoader.has_cached("res://data/battle_move_attachments_3d.json"),
		"texture_bytes": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"sprite_cache": service.diagnostic_cache_stats(),
	}
	print("MEMORY ", label, " ", JSON.stringify(report[label]))

func _sample_ids() -> Array[String]:
	var ids: Array[String] = []
	if OS.has_feature("android"):
		if archive.open_fixture() != OK:
			return []
		for file in archive.get_files():
			if file.ends_with("/sheet.png"):
				ids.append(file.get_base_dir())
	else:
		for id in DirAccess.get_directories_at(FRONT):
			if FileAccess.file_exists(FRONT + id + "/sheet.png") and FileAccess.file_exists(FRONT + id + "/animation.json"):
				ids.append(id)
	ids.sort()
	if ids.size() < SAMPLE:
		return []
	var selected: Array[String] = []
	for i in SAMPLE:
		selected.append(ids[int((i + 0.5) * ids.size() / SAMPLE)])
	return selected

func _read(path: String) -> PackedByteArray:
	return archive.read_file(path) if OS.has_feature("android") else FileAccess.get_file_as_bytes(FRONT + path)

func _sheet(id: String) -> int:
	var metadata = JSON.parse_string(_read(id + "/animation.json").get_string_from_utf8())
	var png := _read(id + "/sheet.png")
	var image := Image.new()
	var start := Time.get_ticks_usec()
	if not metadata is Dictionary or image.load_png_from_buffer(png) != OK:
		return -1
	var bounds: Rect2 = service._calculate_visual_bounds(metadata, image)
	var frames: SpriteFrames = service._build_frames(metadata, image)
	if frames == null:
		return -1
	service._remember("animated/front/" + id, {"frames": frames, "visual_bounds": bounds})
	return Time.get_ticks_usec() - start

func _summary(times: Array[int]) -> Dictionary:
	times.sort()
	return {"count": times.size(), "median_us": times[ceili(times.size() * 0.5) - 1],
		"p95_us": times[ceili(times.size() * 0.95) - 1], "max_us": times.back()}

func _crowd(size: int) -> Dictionary:
	var script = load("res://scripts/world/remote_player_avatar.gd")
	var group := Node2D.new()
	root.add_child(group)
	var states := []
	var start := Time.get_ticks_usec()
	for i in size:
		var avatar: Node = script.new()
		group.add_child(avatar)
		var state := {"userId": i + 1, "username": "Test%d" % i, "mapId": "cerulean_city",
			"position": {"x": (i % 10 + 1) * 64, "y": (floori(i / 10.0) + 1) * 48}, "facingDirection": "down"}
		states.append(state)
		avatar.apply_state(state)
	var setup := Time.get_ticks_usec() - start
	var batches: Array[int] = []
	var intervals: Array[int] = []
	await process_frame
	var previous := Time.get_ticks_usec()
	for frame in 30:
		start = Time.get_ticks_usec()
		for i in size:
			group.get_child(i).apply_state(states[i])
		batches.append(Time.get_ticks_usec() - start)
		await process_frame
		var now := Time.get_ticks_usec()
		intervals.append(now - previous)
		previous = now
	group.free()
	return {"setup_us": setup, "batch": _summary(batches), "frame": _summary(intervals)}

func _run() -> void:
	root.get_node("SettingsManager").battle_presentation_mode = "2d"
	service = root.get_node("WebPokemonSpriteService")
	if not OS.has_feature("android") and "memory_budget_bytes" in service:
		service.memory_budget_bytes = service.ANDROID_CACHE_BYTES
	_collect_art(ART)
	var ids := _sample_ids()
	if ids.size() != SAMPLE or art.is_empty():
		push_error("Missing benchmark assets")
		quit(1)
		return
	report = {"platform": OS.get_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(), "move_png_total": art.size(),
		"cohort": ",".join(ids).sha256_text(), "crowds": {}}
	await _snapshot("initial")
	var start := Time.get_ticks_usec()
	var world := load("res://scripts/world/world.gd") as Script
	if world == null or not world.can_instantiate():
		quit(1)
		return
	report.world_script_us = Time.get_ticks_usec() - start
	await _snapshot("world_script")
	for size in [10, 25, 50, 100]:
		report.crowds[str(size)] = await _crowd(size)
	var scene := load("res://scenes/battle/battle.tscn") as PackedScene
	for i in 3:
		var battle := scene.instantiate()
		root.add_child(battle)
		await _snapshot("battle_%d" % i)
		battle.queue_free()
		await process_frame
	await _snapshot("after_battles")
	var times: Array[int] = []
	for id in ids:
		var elapsed := _sheet(id)
		if elapsed < 0:
			push_error("Invalid sheet " + id)
			quit(1)
			return
		times.append(elapsed)
		if times.size() % 32 == 0:
			await _snapshot("sheets_%d" % times.size())
		await process_frame
	if OS.has_feature("android"):
		archive.close_fixture()
	report.sheet_build = _summary(times)
	if OS.get_name() == "Android":
		report.deferred_art = await _check_deferred_art()
		if not report.deferred_art:
			push_error("Unexpected battle art residency or missing terrain sheet")
			quit(1)
			return
	var output := FileAccess.open("user://android-memory-details.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "  "))
	output.close()
	print("ANDROID_MEMORY_RESULT ", JSON.stringify(report))
	quit()

# Run after the measured scenarios. Verify that the exported paths resolve
# and the active visual releases its reference even on rapid switches.
func _check_deferred_art() -> bool:
	for path in [
		"res://scripts/battle/arenas/generic/grassfield_layout.gd",
		"res://scripts/battle/arenas/shared/animated_spectator.gd",
		"res://assets/models/battle/substitute/substitute_doll.fbx",
		"res://assets/models/battle/pokeball/openable_pokeball.fbx",
	]:
		if ResourceLoader.has_cached(path):
			push_error("Unexpected 3D resource in 2D: " + path)
			return false
	var catalog := load("res://scripts/battle/battle_environment_catalog.gd") as Script
	for id in [&"water", &"cave", &"pvp_stadium"]:
		print("ART profile ", id)
		if ResourceLoader.has_cached(catalog.PROFILES[id]) or not catalog.get_profile(id).is_valid():
			return false
	var scene := load("res://scenes/battle/battle.tscn") as PackedScene
	var battle := scene.instantiate()
	var passed := true
	for name in ["Grassy", "Misty", "Psychic", "Electric"]:
		print("ART terrain ", name)
		var visual := battle.find_child(name + "TerrainVisual") as TerrainFieldVisual
		if visual == null or visual.sheet_path.is_empty() or ResourceLoader.has_cached(visual.sheet_path):
			passed = false
			break
		visual.owner = null
		visual.get_parent().remove_child(visual)
		visual.hide()
		root.add_child(visual)
		visual.show()
		visual.hide()
		visual.show()
		for i in 180:
			if not visual._loading:
				break
			await process_frame
		if visual.source_texture == null or visual.source_texture.resource_path != visual.sheet_path:
			passed = false
		await RenderingServer.frame_post_draw
		visual.hide()
		if visual.source_texture != null:
			passed = false
		visual.free()
	battle.free()
	if not passed:
		return false
	return await _check_battle_controls(scene)

func _check_battle_controls(scene: PackedScene) -> bool:
	print("ART party")
	var battle := scene.instantiate()
	root.add_child(battle)
	var ok: bool = battle.calc_panel.content.get_child_count() == 0
	var icon_slot: Node = battle.player_stage_party_grid.get_child(0)
	var full_slot: Node = battle.player_party_grid.get_child(0)
	ok = ok and icon_slot.details_column == null and full_slot.details_column != null
	for slot: Node in [icon_slot, full_slot]:
		slot.set_pokemon_data({"species": "Pikachu", "hp": 42, "maxHp": 100, "status": "psn"})
	# Exercise the new visuals across a draw before clearing their state.
	await RenderingServer.frame_post_draw
	ok = ok and icon_slot.icon_status_badge.visible and not icon_slot.icon_status_badge.text.is_empty()
	ok = ok and full_slot.hp_bar.value == 42 and full_slot.status_icon.texture != null
	icon_slot.set_empty()
	ok = ok and not icon_slot.icon_status_badge.visible
	var platform: Node = battle.player_battle_platform
	var hazards := {"spikes": platform.spikes_image, "toxicspikes": platform.toxic_spikes_image,
		"stealthrock": platform.stealth_rock_image, "stickyweb": platform.sticky_webs_image}
	for effect in hazards:
		print("ART hazard ", effect)
		var icon: TextureRect = hazards[effect]
		ok = ok and icon.texture == null
		platform.set_side_effects([{"effect": effect}])
		await RenderingServer.frame_post_draw
		ok = ok and icon.texture != null and icon.visible
		platform.clear_side_effect_visuals()
		ok = ok and not icon.visible
	print("ART controls")
	for path in ["mechanics/tera-icon.png", "mechanics/z-move.png", "effect/spikes.png", "special_move.png"]:
		ok = ok and not ResourceLoader.has_cached("res://assets/battles/" + path)
	ok = ok and battle.party_hover_card == null and battle.move_hover_card == null and battle.pokemon_hover_card == null
	battle._ensure_party_hover_card()
	battle._ensure_pokemon_hover_card()
	battle._show_move_hover({"name": "Surf", "category": "Special", "type": "Water"}, Rect2())
	var card: Control = battle.move_hover_card
	battle._hide_move_hover()
	battle._ensure_move_hover_card()
	ok = ok and card == battle.move_hover_card and not card.visible and card.category_node.texture != null
	ok = ok and battle.get_node_or_null("%PartyHoverCard") == battle.party_hover_card
	battle._update_z_move_button_icon([])
	ok = ok and battle.z_move_button.texture_normal != null
	battle.player_side_effects_panel.set_side_effects([{"effect": "spikes"}])
	ok = ok and battle.player_side_effects_panel.effects_container.get_child(1).get_node("EffectIcon").texture != null
	battle.calc_panel.show()
	battle.calc_drawer.show()
	ok = ok and battle.calc_panel.content.get_child_count() > 0
	var settings := root.get_node("SettingsManager")
	print("ART video")
	var original: String = settings.active_android_profile
	settings.active_android_profile = "performance"
	battle._apply_battle_environment(&"pvp_stadium")
	var video: VideoStreamPlayer = battle.battle_background_video
	ok = ok and battle.battle_background.texture != null and video.stream == null and not video.visible
	settings.active_android_profile = "balanced"
	battle._sync_battle_background_video()
	ok = ok and video.visible and video.is_playing()
	settings.active_android_profile = "performance"
	battle._sync_battle_background_video()
	ok = ok and video.stream == null and not video.visible and not video.is_playing()
	settings.active_android_profile = original
	battle.free()
	return ok
