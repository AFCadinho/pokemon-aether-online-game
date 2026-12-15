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
	var mode := "soak" if root.get_meta("validation_world_soak", false) else "short"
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
	if root.get_meta("validation_world_idle", false):
		report.workload = "world_idle_v1"
		report.failed = not await _check_idle(settings)
		quit(1 if report.failed else 0)
		return
	var started := Time.get_ticks_usec()
	var cycles := (30 if full else 2) if endurance else 3
	var app_process: Object
	if endurance:
		app_process = Engine.get_singleton("JavaClassWrapper").call("wrap", "android.os.Process")
	for index in cycles:
		var cpu_start := 0
		if endurance:
			cpu_start = int(app_process.call("getElapsedCpuTime"))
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
		var reveal := {}
		var observe := _observe_reveal.bind(reveal, mount)
		observe.call()
		RenderingServer.frame_post_draw.connect(observe)
		var mount_steps: Dictionary = world.battle_screen_host.mount_steps_us if is_instance_valid(world.battle_screen_host) else {}
		if is_instance_valid(world.battle_screen_host) and world.battle_screen_host.outgoing_snapshot.texture != null:
			push_error("Unexpected fullscreen copy during Android Performance 2D replay")
			quit(1)
			return
		var battle := await _window(true, 15 if full else 5)
		RenderingServer.frame_post_draw.disconnect(observe)
		if not reveal.has("fullMs"):
			push_error("Battle content did not finish fading in")
			quit(1)
			return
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
			"city": city, "battle": battle, "stagesUs": stages, "mountUs": mount_steps, "reveal": reveal})
		if endurance:
			var entry: Dictionary = report.entries.back()
			entry.cpuMs = int(app_process.call("getElapsedCpuTime")) - cpu_start
			entry.power = preload("res://scripts/services/android_session_runtime.gd").read_power()
			entry.elapsedMs = (Time.get_ticks_usec() - started) / 1000.0
			entry.avatars = world.remote_player_avatars.size()
			entry.limit = Engine.max_fps
			if entry.avatars != COUNT or game.current_map.map_id != CITY_ID:
				push_error("Endurance scene changed")
				quit(1)
				return
		if full and not OS.is_debug_build():
			# Leave room in logcat for the full, chunked result at shutdown.
			print("WORLD_ENTRY ", index + 1, " ", JSON.stringify({
				"cpuMs": report.entries.back().cpuMs, "power": report.entries.back().power,
				"cityFrames": city.frameCount, "battleFrames": battle.frameCount, "drawMs": (draw - mount) / 1000.0}))
		else:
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
	var no_attachments: Array[Dictionary] = []
	hud.chat_panel.show()
	hud.message_scroll.show()
	hud.active_chat_tab = "all"
	report.chatSamples = []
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
	await _chat_sample("system", messages)
	var last := _chat_text(messages.get_child(-1))
	if oldest.get_ref() != null or last == null or not last.get_parsed_text().ends_with("Last"):
		return false
	hud.message_scroll.scroll_vertical = 0
	for frame in 5:
		await RenderingServer.frame_post_draw
	var first := _chat_text(messages.get_child(1))
	if first == null or not first.get_parsed_text().ends_with("Message 3"):
		return false
	for batch in 2:
		for i in limit:
			var sender := {"id": 70 + i, "displayName": "Trainer %d" % i}
			var text := "Welkom • Batalha • 测试 %d/%d" % [batch, i]
			match i % 12:
				1, 2, 3: hud.add_system_message(text)
				4: hud.add_system_warning(text)
				5: hud._add_user_chat_message(sender, sender.displayName, text, "map")
				6: hud._add_user_chat_message(sender, sender.displayName, text, "trade")
				7: hud._add_user_chat_message(sender, sender.displayName, text, "global", no_attachments, 0, {}, "", true, "Original")
				8: hud.add_system_pokemon_message(text, [{"species": "Eevee"}])
				_: hud._add_user_chat_message(sender, sender.displayName, text)
			if i % 10 == 9:
				await RenderingServer.frame_post_draw
		await _chat_sample("mixed%d" % (batch + 1), messages)
		if messages.get_child_count() != limit + 1:
			return false
	hud.message_scroll.scroll_vertical = 0
	await _chat_sample("top", messages)
	var sender_entry := _chat_text(messages.get_child(1))
	if sender_entry == null:
		push_error("Missing oldest chat label after scrolling")
		return false
	var context: Dictionary = sender_entry.get_meta("chat_message_context", {})
	if context.get("user", {}).get("id") != 70 or not str(context.get("text")).ends_with("1/0"):
		push_error("Wrong oldest chat sender or batch after scrolling")
		return false
	hud._queue_chat_scroll()
	return true


func _chat_text(row: Node) -> RichTextLabel:
	if row is RichTextLabel:
		return row
	var labels := row.find_children("*", "RichTextLabel", true, false)
	return labels.front() if not labels.is_empty() else null


func _chat_sample(label: String, messages: Node) -> void:
	for frame in 6:
		await RenderingServer.frame_post_draw
	var sample := _memory_sample(label)
	sample.labels = messages.find_children("*", "RichTextLabel", true, false).size() - 1
	report.chatSamples.append(sample)
	print("WORLD_CHAT ", JSON.stringify(sample))

# Allow deferred frees and draws to finish. Keep these samples out of the
# original city, replay and PvP series so older recordings remain comparable.
func _menu_sample(label: String) -> void:
	for frame in 5:
		await RenderingServer.frame_post_draw
	var sample := _memory_sample(label)
	report.menuSamples.append(sample)
	print("WORLD_MENU ", JSON.stringify(sample))


func _memory_sample(label: String) -> Dictionary:
	var debug: Object = Engine.get_singleton("JavaClassWrapper").call("wrap", "android.os.Debug")
	return {"step": label, "pssKiB": int(debug.call("getPss")),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"textureBytes": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)}


func _bag_sample(hud: Node, step: String) -> void:
	for frame in 5:
		await RenderingServer.frame_post_draw
	var sample := _memory_sample(step)
	sample.icons = hud.bag_item_grid.find_children("ItemIcon", "TextureRect", true, false).size()
	report.bagSamples.append(sample)
	print("WORLD_BAG ", JSON.stringify(sample))


func _fill_bag(hud: Node, count: int) -> void:
	hud.bag_inventory_items.clear()
	for index in count:
		hud.bag_inventory_items.append({"id": "potion", "name": "Potion", "quantity": 1,
			"borrowed": true, "loanAssetId": str(index + 1)})
	hud.bag_inventory_loaded = true
	hud._refresh_bag_items()
	for frame in 180:
		if hud.bag_item_grid.get_child_count() == count:
			break
		await process_frame


func _bag_page(hud: Node, step: String, count: int, bottom: bool) -> bool:
	var grid: GridContainer = hud.bag_item_grid
	var scroll := grid.get_parent() as ScrollContainer
	if grid.get_child_count() != count or hud.bag_item_slots.size() != count:
		return false
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value) if bottom else 0
	await _bag_sample(hud, step)
	var area := scroll.get_global_rect()
	var visible_cards := 0
	for slot in grid.get_children():
		if area.intersects(slot.get_global_rect()):
			visible_cards += 1
			if slot.quantity_label == null or slot.find_child("ItemIcon", true, false) == null:
				return false
	return visible_cards > 0 and area.intersects(grid.get_child(-1 if bottom else 0).get_global_rect())


func _close_bag(hud: Node) -> void:
	hud._on_bag_button_pressed()
	for frame in 90:
		if hud._retired_bag_slots.is_empty():
			break
		await process_frame


func _large_bag(hud: Node) -> bool:
	await _bag_sample(hud, "largeBase")
	hud.bag_popup.show()
	hud._activate_ui_panel(hud.bag_popup)
	await _fill_bag(hud, 240)
	if not await _bag_page(hud, "largeTop", 240, false):
		return false
	if not await _bag_page(hud, "largeBottom", 240, true):
		return false
	await _close_bag(hud)
	await _bag_sample(hud, "largeClose")
	return not hud.bag_popup.visible and hud.bag_item_grid.get_child_count() == 0


# Populate production controls locally. No account, storage requests or synthetic login.
func _check_offline_menu(hud: Node, name: String) -> bool:
	var panel: Control
	var first_support: Node
	for cycle in 2:
		var previous := panel
		match name:
			"settings":
				panel = hud.settings_menu
				panel.open()
				var support := panel.find_child("AndroidFieldTest", true, false)
				if support == null or (cycle == 1 and support != first_support):
					return false
				first_support = support
			"map":
				hud._setup_town_map_popup()
				panel = hud.town_map_popup
				panel.open_for_map(CITY_ID)
				if panel.map_canvas.background_texture == null:
					return false
			"pc":
				hud._setup_pc_ui()
				panel = hud.pc_popup
				panel.show()
				hud._activate_ui_panel(panel)
				var slots := []
				for index in 30:
					var mon := {"species": "Pikachu" if index % 2 else "Eevee", "level": 20}
					slots.append({"slotIndex": index, "pokemon": {"pokemon": mon}})
				hud.pc_current_box = {"slots": slots}
				hud._render_pc_party()
				hud._render_pc_box()
			"bag":
				panel = hud.bag_popup
				panel.show()
				hud._activate_ui_panel(panel)
				if cycle == 0:
					report.bagSamples = []
					await _bag_sample(hud, "shell")
				await _fill_bag(hud, 60)
			"dex":
				hud._setup_pokedex_popup()
				panel = hud.pokedex_popup
				hud._position_pokedex_popup()
				panel.show()
				hud._activate_ui_panel(panel)
				hud._clear_children(hud.pokedex_results_list)
				for index in 80:
					var species := {"id": "eevee" if index % 2 else "pikachu",
						"name": "Eevee" if index % 2 else "Pikachu", "owned": index % 3 == 0}
					hud.pokedex_results_list.add_child(hud._create_pokedex_species_button(species))
		await _menu_sample(name + (".open" if cycle == 0 else ".reopen"))
		if not panel.visible or (cycle == 1 and previous != panel):
			return false
		match name:
			"settings", "map": panel.close()
			"pc":
				if hud.pc_box_grid.get_child_count() != 30:
					return false
				hud._on_pc_close_button_pressed()
			"bag":
				if hud.bag_item_grid.get_child_count() != 60:
					return false
				if cycle == 0:
					if not await _bag_page(hud, "top", 60, false):
						return false
					if not await _bag_page(hud, "bottom", 60, true):
						return false
					if not await _bag_page(hud, "back", 60, false):
						return false
				await _close_bag(hud)
			"dex":
				if hud.pokedex_results_list.get_child_count() != 80:
					return false
				hud._hide_pokedex_popup()
		await _menu_sample(name + (".close" if cycle == 0 else ".reclose"))
		if panel.visible:
			return false
		match name:
			"map":
				if panel.map_canvas.background_texture != null:
					return false
			"pc":
				if hud.pc_party_list.get_child_count() or hud.pc_box_grid.get_child_count():
					return false
			"bag":
				if hud.bag_item_grid.get_child_count() or hud.bag_inventory_items.size() != 60:
					return false
			"dex":
				if hud.pokedex_results_list.get_child_count() or not hud.pokedex_species_list_icon_cache.is_empty():
					return false
	return true


func _pvp_memory(step: String) -> void:
	var sample := _memory_sample(step)
	report.pvpSamples.append(sample)
	print("WORLD_PVP_MEMORY ", JSON.stringify(sample))


func _check_deferred_pvp(hud: Node) -> bool:
	# Build the remaining sections locally, without entering queues or requesting
	# an AI catalog. Keep these out of the existing menu and Bag series.
	_pvp_memory("extraBase")
	for section in ["Ranked", "AI Sparring"]:
		hud._select_pvp_root_tab(section)
		for frame in 5:
			await RenderingServer.frame_post_draw
		if hud._current_pvp_section_name() != section:
			return false
		_pvp_memory("ranked" if section == "Ranked" else "sparring")
	if hud.pvp_ranked_tabs == null or hud.pvp_ai_sparring_tabs == null:
		return false
	var ranked: TabContainer = hud.pvp_ranked_tabs
	var sparring: TabContainer = hud.pvp_ai_sparring_tabs
	for section in ["Tournaments", "Custom / Casual", "Ranked", "AI Sparring"]:
		hud._select_pvp_root_tab(section)
		if hud._current_pvp_section_name() != section:
			return false
	for frame in 5:
		await RenderingServer.frame_post_draw
	_pvp_memory("repeat")
	if hud.pvp_ranked_tabs != ranked or hud.pvp_ai_sparring_tabs != sparring:
		return false
	if hud.pvp_ranked_rewards_tabs != null or hud.pvp_ai_sparring_hover_card != null:
		return false
	var tabs: TabContainer = hud.pvp_ranked_tabs
	var rewards := tabs.get_node("Rewards")
	tabs.current_tab = rewards.get_index()
	var content: TabContainer = hud.pvp_ranked_rewards_tabs
	if content == null or content.get_tab_count() < 2:
		return false
	tabs.current_tab = 0
	tabs.current_tab = rewards.get_index()
	hud._ensure_ai_sparring_hover_card()
	var card: Control = hud.pvp_ai_sparring_hover_card
	hud._ensure_ai_sparring_hover_card()
	return hud.pvp_ranked_rewards_tabs == content and card != null and card == hud.pvp_ai_sparring_hover_card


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
	report.menuSamples = []
	await _menu_sample("base")
	if not await _check_chat(hud):
		push_error("Android chat history or lazy panels failed")
		return false
	await _menu_sample("chat")
	if hud.settings_menu._controls_ready:
		return false
	hud._on_map_button_pressed()
	if hud.town_map_popup != null:
		return false # No Town Map in the empty inventory.
	for key in ["settings", "map", "pc"]:
		if not await _check_offline_menu(hud, key):
			push_error("Menu check failed: " + key)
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
	report.pvpSamples = []
	_pvp_memory("prepared")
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
	await _menu_sample("pvp.open")
	hud._hide_pvp_room_popup()
	await _menu_sample("pvp.close")
	if room.visible:
		return false
	pvp_step_start = Time.get_ticks_usec()
	await hud._open_pvp_popup_section("Custom / Casual")
	_pvp_step("reopen")
	print("WORLD_PVP_US ", JSON.stringify(report.pvpUs))
	if room != hud.pvp_room_popup or not room.visible or hud._current_pvp_section_name() != "Custom / Casual":
		return false
	await _menu_sample("pvp.reopen")
	hud._hide_pvp_room_popup()
	await _menu_sample("pvp.reclose")
	if room.visible:
		return false
	for key in ["bag", "dex"]:
		if not await _check_offline_menu(hud, key):
			push_error("Menu check failed: " + key)
			return false
	if not await _large_bag(hud):
		push_error("Large inventory check failed")
		return false
	if not await _check_deferred_pvp(hud):
		push_error("Deferred PvP controls were not built on first use or reused")
		return false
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

# Observe presented frames without delaying playback or changing the FPS window.
func _observe_reveal(result: Dictionary, start: int) -> void:
	if result.has("fullMs"):
		return
	var host: Control = world.battle_screen_host
	if not is_instance_valid(host) or not host.content.is_visible_in_tree() or host.content.modulate.a <= 0.0:
		return
	var elapsed := (Time.get_ticks_usec() - start) / 1000.0
	if result.is_empty():
		result.firstMs = elapsed
		result.frames = 0
	result.frames += 1
	if host.content.modulate.a >= 1.0:
		result.fullMs = elapsed


# Compare the same moving crowd before, during and after a real idle timeout.
# Only the QA package enables this mode. Keep the 30-minute sample independent.
func _check_idle(settings: Node) -> bool:
	var clock: Object = Engine.get_singleton("JavaClassWrapper").call("wrap", "android.os.Process")
	var session: Node = settings.android_session
	settings.set_android_battery_saver(true)
	await _window(false, 5)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	var started := Time.get_ticks_usec()
	session._input(touch)
	report.before = await _window(false, 15, clock)
	await _window(false, 44)
	while not session.idle and Time.get_ticks_usec() - started < 70_000_000:
		await process_frame
	report.idleAfterMs = (Time.get_ticks_usec() - started) / 1000.0
	if not session.idle or Engine.max_fps != 15:
		push_error("Battery saver never entered 15 FPS idle in the city")
		return false
	report.idle = await _window(false, 15, clock)
	session._input(touch)
	report.wakeLimit = Engine.max_fps
	report.after = await _window(false, 15, clock)
	settings.set_android_battery_saver(false)
	return report.wakeLimit == 30 and world.remote_player_avatars.size() == COUNT


func _window(combat: bool, seconds := 5, clock: Object = null) -> Dictionary:
	var stats := Stats.new()
	var intervals := battle_intervals if combat else city_intervals
	var peak_time := 0.0
	await process_frame
	var limit := Engine.max_fps if clock != null else 30
	var cpu_start := int(clock.call("getElapsedCpuTime")) if clock != null else 0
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
		if clock != null and Engine.max_fps != limit:
			push_error("Frame limit changed during a battery saver sample")
			return {}
		if endurance and now > last:
			intervals.append(now - last)
			if now - last > stats.maximum_usec:
				peak_time = Time.get_unix_time_from_system()
		stats.record(now - last, limit)
		last = now
	var row := stats.summary()
	if clock != null:
		row.cpuMs = int(clock.call("getElapsedCpuTime")) - cpu_start
		row.limit = limit
	if endurance:
		row.peakEndUnix = peak_time
	if combat:
		row.advanced = advanced
	return row
