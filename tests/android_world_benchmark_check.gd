extends SceneTree
## Only the offline validation APK, with Android internet permissions removed.
const Stats := preload("res://scripts/services/android_performance_window.gd")
const Crowd := preload("res://tests/fixtures/validation_crowd.gd")
const CITY := "res://scenes/overworld/kanto/towns/cerulean_city/cerulean_city.tscn"
const CITY_ID := "kanto_cerulean_city"
const COUNT := 25
var world: Node
var report := {"entries": [], "pssMiB": {}, "resources": {}}
var endurance := false
var city_intervals := PackedInt32Array()
var battle_intervals := PackedInt32Array()
var pvp_step_start: int

func _pvp_step(name: String) -> void:
	var now := Time.get_ticks_usec()
	report.pvpUs[name] = now - pvp_step_start
	pvp_step_start = now

func _init() -> void:
	_run.call_deferred()

func _sample(label: String) -> void:
	var wrapper := Engine.get_singleton("JavaClassWrapper")
	var debug: Object = wrapper.call("wrap", "android.os.Debug")
	report.pssMiB[label] = int(debug.call("getPss")) / 1024.0
	# These counters overlap with PSS. They explain changes, never add them up.
	report.resources[label] = {
		"staticBytes": OS.get_static_memory_usage(),
		"peakStaticBytes": OS.get_static_memory_peak_usage(),
		"textureBytes": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
	}
	print("WORLD_SAMPLE ", label, " ", report.pssMiB[label], " ", JSON.stringify(report.resources[label]))

func _startup_stage(stage: String) -> void:
	print("WORLD_LOADING ", stage, " ", JSON.stringify({
		"ticksMs": Time.get_ticks_msec(), "staticBytes": OS.get_static_memory_usage(),
		"peakStaticBytes": OS.get_static_memory_peak_usage()}))

func _run() -> void:
	if OS.get_name() != "Android" or root.get_node("AuthService").is_authenticated():
		quit(1)
		return
	var settings := root.get_node("SettingsManager")
	settings.share_android_performance = false
	settings.battle_presentation_mode = "2d"
	settings.set_android_profile("performance")
	settings.set_android_fps_limit(30)
	var mode := "short"
	if OS.is_debug_build() and FileAccess.file_exists("user://validation-world-mode.txt"):
		mode = FileAccess.get_file_as_string("user://validation-world-mode.txt").strip_edges()
	endurance = mode in ["soak", "probe"]
	var full := mode == "soak"
	report.workload = ("world_2d_v1" if full else "probe") if endurance else "world_short_v1"
	report.template = "debug" if OS.is_debug_build() else "release"
	report.platform = OS.get_name()
	report.renderer = RenderingServer.get_current_rendering_method()
	report.gpu = RenderingServer.get_video_adapter_name()
	report.profile = settings.active_android_profile
	report.limit = Engine.max_fps
	report.architecture = Engine.get_architecture_name()
	report.viewport = [root.size.x, root.size.y]
	report.godot = Engine.get_version_info().string
	var game := root.get_node("GameState")
	var loader: Control = load("res://tests/fixtures/validation_loading_screen.gd").new()
	root.add_child(loader)
	var start := Time.get_ticks_usec()
	var scene: PackedScene = await loader._load_world_scene_threaded(_startup_stage)
	if scene == null:
		quit(1)
		return
	loader.free()
	_startup_stage("map")
	_sample("scene")
	var city_scene := load(CITY) as PackedScene
	_seed_metadata(city_scene.get_state())
	game.set_prepared_world_state({"hasSavedState": true, "mapScene": city_scene,
		"savedState": {"mapScenePath": CITY, "position": {"x": 640, "y": 480}}})
	_startup_stage("instantiate")
	world = scene.instantiate()
	root.add_child(world)
	await RenderingServer.frame_post_draw
	report.loadMs = (Time.get_ticks_usec() - start) / 1000.0
	if game.current_map == null or game.current_map.map_id != CITY_ID or not world.get_node("UIOverlay").is_node_ready():
		push_error("Missing city or HUD")
		quit(1)
		return
	_startup_stage("crowd")
	var sprites := root.get_node("WebPokemonSpriteService")
	for pair in [["eevee", "front"], ["pikachu", "back"]]:
		var actor: Dictionary = await sprites.load_frames(pair[0], pair[1])
		if actor.get("frames") == null:
			quit(1)
			return
	world._apply_remote_player_states(Crowd.states(CITY_ID, COUNT, 0))
	for i in 180:
		await process_frame
		if world.remote_player_avatars.size() == COUNT:
			break
	report.avatars = world.remote_player_avatars.size()
	if report.avatars != COUNT:
		push_error("City crowd missing")
		quit(1)
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://android-world-city.png")
	_sample("city")
	var started := Time.get_ticks_usec()
	var cycles := (30 if full else 2) if endurance else 3
	for index in cycles:
		if endurance:
			# Exercise the shared battle font and the existing chat without a socket.
			world.get_node("UIOverlay").add_system_message("Welkom • Batalha • 测试 • Battle %d" % (index + 1))
		var city := await _window(false, 45 if full else 5)
		var replay := preload("res://tests/fixtures/validation_replay.gd").recording()
		var stages := {}
		var mount := Time.get_ticks_usec()
		if not world.start_battle_replay(replay, Callable(), stages):
			quit(1)
			return
		var ready := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var draw := Time.get_ticks_usec()
		var mount_steps: Dictionary = world.battle_screen_host.mount_steps_us if is_instance_valid(world.battle_screen_host) else {}
		if is_instance_valid(world.battle_screen_host) and world.battle_screen_host.outgoing_snapshot.texture != null:
			push_error("Unexpected fullscreen copy during Android Performance 2D replay")
			quit(1)
			return
		var battle := await _window(true, 15 if full else 5)
		_sample("battle%d" % index)
		if index == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://android-world-battle.png")
		var old := weakref(world.battle_instance) as WeakRef
		await world.battle_instance.stop_battle_replay()
		world.close_battle_replay(false)
		await process_frame
		await process_frame
		if old.get_ref() != null or world.is_in_battle or not battle.advanced:
			push_error("Replay did not advance or close")
			quit(1)
			return
		_sample("return%d" % index)
		report.entries.append({"readyMs": (ready - mount) / 1000.0, "drawMs": (draw - mount) / 1000.0,
			"city": city, "battle": battle, "stagesUs": stages, "mountUs": mount_steps})
		if endurance:
			var entry: Dictionary = report.entries.back()
			entry.elapsedMs = (Time.get_ticks_usec() - started) / 1000.0
			entry.avatars = world.remote_player_avatars.size()
			entry.limit = Engine.max_fps
			if entry.avatars != COUNT or game.current_map.map_id != CITY_ID:
				push_error("Endurance scene changed")
				quit(1)
				return
		print("WORLD_ENTRY ", JSON.stringify(report.entries.back()))
	if endurance:
		report.cityP95Ms = _p95(city_intervals)
		report.battleP95Ms = _p95(battle_intervals)
		endurance = false # The extra arrows are a separate measurement.
	report.hints = await _visible_hints()
	report.failed = report.pssMiB.values().min() <= 0 or Engine.max_fps != 30 or not await _check_panels()
	if not _check_initial_map(scene):
		push_error("Missing initial map in the exported game")
		report.failed = true
	var file := FileAccess.open("user://android-world-details.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	quit(1 if report.failed else 0)

func _check_initial_map(scene: PackedScene) -> bool:
	# Check the exported fallback without triggering NPC or account requests.
	var fresh := scene.instantiate()
	var placeholder := fresh.get_node_or_null("CurrentMap/PlayersHouse") as InstancePlaceholder
	var valid := false
	if placeholder != null:
		var house: Node = fresh._load_starting_house(placeholder)
		valid = house != null and house.has_node("Spawns/InitialSpawn")
	fresh.free()
	return valid

func _visible_hints() -> Dictionary:
	# Measure visible hints independently of whichever exits the camera sees.
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	var route := load("res://scenes/world/transition_hints/route_transition_hint.tscn").instantiate() as Node2D
	var door := load("res://scenes/world/transition_hints/door_transition_hint.tscn").instantiate() as Node2D
	canvas.add_child(route)
	canvas.add_child(door)
	route.position = root.get_visible_rect().size * 0.5
	door.position = route.position + Vector2(100, 0)
	await RenderingServer.frame_post_draw
	var stats := await _window(false)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://android-world-hints.png")
	canvas.free()
	return stats

func _check_chat(hud: Node) -> bool:
	if hud.chat_moderation_popup != null or hud.staff_chat_moderation_popup != null or hud.evolution_overlay != null:
		return false
	var messages: Node = hud.message_list
	hud.add_system_message("Old")
	var oldest := weakref(messages.get_child(-1)) as WeakRef
	var limit: int = hud.chat_row_limit
	if limit != 120:
		return false
	# All three row types must count even during a single frame burst.
	for i in limit:
		hud.add_system_message("Message %d" % i)
	hud.add_system_pokemon_message("Share")
	hud._add_user_chat_message({}, "Trainer", "Hello")
	hud.add_system_warning("Last")
	if messages.get_child_count() != limit + 1 or messages.get_child(0) != hud.message_entry_template:
		return false
	await process_frame
	await process_frame
	if oldest.get_ref() != null or not messages.get_child(1).get_parsed_text().ends_with("Message 3"):
		return false
	return messages.get_child(-1).get_parsed_text().ends_with("Last")

func _check_panels() -> bool:
	var hud := world.get_node("UIOverlay")
	for path in ["res://scenes/overworld/kanto/towns/pallet_town/players_house.tscn",
			"res://scenes/interface/friendlist_popup.tscn",
			"res://scenes/interface/guild_popup.tscn",
			"res://assets/sprites/mugshots/dadinho_mugshot.png",
			"res://assets/sprites/mugshots/cuttable_tree.png",
			"res://assets/ui/maps/kanto_region_map_aether.png"]:
		if ResourceLoader.has_cached(path):
			push_error("Unexpected resource in Cerulean City: " + path)
			return false
	if hud.pc_popup != null or hud.town_map_popup != null or hud.pvp_room_popup != null:
		return false
	if hud.pvp_poll_timer == null or hud.pvp_poll_request == null:
		return false
	# Stay offline. Exercise local controls after all timing and memory windows.
	if not await _check_chat(hud):
		push_error("Android chat history or lazy panels failed")
		return false
	if hud.settings_menu._controls_ready:
		return false
	hud.settings_menu.open()
	var support := hud.settings_menu.find_child("AndroidFieldTest", true, false) as Node
	hud.settings_menu.close()
	hud.settings_menu.open()
	if support == null or hud.settings_menu.find_child("AndroidFieldTest", true, false) != support:
		return false
	hud.settings_menu.close()
	hud._on_map_button_pressed()
	if hud.town_map_popup != null:
		return false # No Town Map in the empty inventory.
	hud._setup_town_map_popup()
	var town: Control = hud.town_map_popup
	town.open_for_map(CITY_ID)
	if not town.visible:
		return false
	town.close()
	hud._setup_town_map_popup()
	if hud.town_map_popup != town or town.visible:
		return false
	hud._setup_pc_ui()
	var pc: Control = hud.pc_popup
	hud._setup_pc_ui()
	if pc == null or hud.pc_popup != pc:
		return false
	if ResourceLoader.has_cached("res://scripts/ui/ui_overlay_pvp.gd"):
		push_error("PvP layout loaded before opening the room")
		return false
	report.pvpUs = {}
	pvp_step_start = Time.get_ticks_usec()
	hud._on_pvp_button_pressed()
	_pvp_step("menu")
	await RenderingServer.frame_post_draw
	_pvp_step("menuDraw")
	if not hud.pvp_mode_menu.visible or hud.pvp_room_popup != null:
		return false
	# Measure the worst frame while choosing, separate from the first draw.
	var until := Time.get_ticks_usec() + 250000
	var longest := 0
	while Time.get_ticks_usec() < until:
		var before := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		longest = maxi(longest, Time.get_ticks_usec() - before)
	report.pvpUs.choiceMaxFrame = longest
	_startup_stage("pvp_before")
	pvp_step_start = Time.get_ticks_usec()
	await hud._open_pvp_popup_section("Tournaments", _pvp_step)
	_pvp_step("show")
	await RenderingServer.frame_post_draw
	_pvp_step("draw")
	_startup_stage("pvp_after")
	_sample("pvp")
	var room: Control = hud.pvp_room_popup
	if room == null or not room.visible or hud._current_pvp_section_name() != "Tournaments":
		return false
	hud._hide_pvp_room_popup()
	pvp_step_start = Time.get_ticks_usec()
	await hud._open_pvp_popup_section("Custom / Casual")
	_pvp_step("reopen")
	print("WORLD_PVP_US ", JSON.stringify(report.pvpUs))
	if room != hud.pvp_room_popup or not room.visible or hud._current_pvp_section_name() != "Custom / Casual":
		return false
	hud._hide_pvp_room_popup()
	if hud.skills_panel != null or hud.mount_loadout_panel != null:
		return false
	hud._on_skills_button_pressed()
	var skills: Control = hud.skills_panel
	if skills == null or not skills.visible:
		return false
	hud._on_mount_button_pressed()
	var mounts: Control = hud.mount_loadout_panel
	if mounts == null or not mounts.visible or skills.visible:
		return false
	hud._on_skills_button_pressed()
	return hud.skills_panel == skills and skills.visible and not mounts.visible

func _seed_metadata(state: SceneState) -> void:
	# Preserve authored NPCs, with empty offline responses for server data.
	var empty := {"success": true, "metadata": {}}
	var npcs := root.get_node("NpcMetadataService")
	root.get_node("EncounterMetadataService").encounter_area_cache[CITY_ID] = empty
	for i in state.get_node_count():
		for j in state.get_node_property_count(i):
			var key := state.get_node_property_name(i, j)
			if key not in [&"npc_id", &"trainer_id", &"overworld_pokemon_id"]:
				continue
			var id := str(state.get_node_property_value(i, j))
			match key:
				&"npc_id":
					npcs.npc_metadata_cache[npcs._get_cache_key(npcs._get_http_locale(), id)] = empty
				&"trainer_id":
					root.get_node("TrainerMetadataService").trainer_metadata_cache[id] = empty
				&"overworld_pokemon_id":
					root.get_node("OverworldPokemonMetadataService").overworld_pokemon_metadata_cache[id] = empty

func _p95(intervals: PackedInt32Array) -> float:
	intervals.sort()
	return intervals[ceili(0.95 * intervals.size()) - 1] / 1000.0

func _window(combat: bool, seconds := 5) -> Dictionary:
	var stats := Stats.new()
	var intervals := battle_intervals if combat else city_intervals
	var peak_time := 0.0
	await process_frame
	var start := Time.get_ticks_usec()
	var last := start
	var move := start
	var step := 1
	var advanced := false
	while last - start < seconds * 1000000:
		if combat:
			var controls: Node = world.battle_instance.replay_controls
			if not controls.playing and not controls.busy:
				controls._toggle()
			advanced = advanced or controls.index > 0
		elif last >= move:
			world._apply_remote_player_states(Crowd.states(CITY_ID, COUNT, step), false)
			step = -step
			move = last + 500000
		await process_frame
		var now := Time.get_ticks_usec()
		if endurance and now > last:
			intervals.append(now - last)
			if now - last > stats.maximum_usec:
				peak_time = Time.get_unix_time_from_system()
		stats.record(now - last, 30)
		last = now
	var row := stats.summary()
	if endurance:
		row.peakEndUnix = peak_time
	if combat:
		row.advanced = advanced
	return row
