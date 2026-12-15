extends SceneTree

const WINDOWS := [
	["trainer_card_popup", "_show_trainer_card", "_hide_trainer_card"],
	["donator_store_popup", "_on_donator_store_button_pressed", "_hide_donator_store_popup"],
	["market_popup", "open_market", "_hide_market_popup"],
	["aether_exchange_popup", "_on_aether_exchange_button_pressed", "_hide_aether_exchange"],
	["aether_atelier_popup", "open_aether_atelier", "_hide_aether_atelier"],
	["bank_popup", "open_bank", "_hide_bank"],
	["move_mentor_popup", "open_move_mentor", "_hide_move_mentor"],
	["move_deleter_popup", "open_move_deleter", "_hide_move_deleter"],
	["shiny_tracker_popup", "_show_shiny_tracker", "_hide_shiny_tracker"],
]

var failed := false

class OfflineWorld extends Node:
	func start_pvp_battle_from_response(_response: Dictionary) -> bool:
		return true

func _android_probe() -> bool:
	var args := OS.get_cmdline_user_args()
	return "--chat-window" in args or "--chat-soak" in args or "--pvp-sections" in args

func _init() -> void:
	if _android_probe():
		ProjectSettings.set_setting("_custom_features", "android")
	_run.call_deferred()

func _run() -> void:
	if _android_probe():
		root.get_node("AndroidMusicPackService")._busy = true
	var packed := load("res://scenes/interface/ui_overlay.tscn") as PackedScene
	_expect(not ResourceLoader.has_cached("res://scripts/ui/ui_overlay_pvp.gd"),
		"Loading the HUD scene does not compile the PvP room builder")
	if OS.get_cmdline_user_args().is_empty():
		_check_pvp_preparation(packed)
	var overlay := packed.instantiate()
	# The live tab check advances frames. Keep the unrelated queue poll offline.
	overlay.set("pvp_ranked_queue_availability_in_flight", true)
	root.add_child(overlay)
	if "--pvp-sections" in OS.get_cmdline_user_args():
		await _check_pvp_sections(overlay, packed)
		overlay.free()
		await process_frame
		quit(1 if failed else 0)
		return
	if "--chat-window" in OS.get_cmdline_user_args() or "--chat-soak" in OS.get_cmdline_user_args():
		if "--chat-soak" in OS.get_cmdline_user_args():
			await _check_chat_soak(overlay)
		else:
			await _check_chat_window(overlay)
		overlay.free()
		await process_frame
		quit(1 if failed else 0)
		return
	if OS.get_name() != "Android":
		var room: Control = overlay.get("pvp_room_popup")
		overlay.call("_setup_pvp_room_popup")
		_expect(room != null and overlay.get("pvp_room_popup") == room,
			"Desktop HUD still builds the PvP room once at startup")
	var args := OS.get_cmdline_user_args()
	if "--chat-android" in args or "--chat-unlimited" in args:
		await _measure_chat(overlay, "--chat-android" in args)
		overlay.free()
		await process_frame
		quit(1 if failed else 0)
		return
	if OS.get_name() != "Android":
		await _check_pvp_live_tab(overlay)
	for entry: Array in WINDOWS:
		_expect(overlay.get(entry[0]) == null, "%s is absent after actual HUD startup" % entry[0])
	var inventory: Node = root.get_node("InventoryService")
	_expect(inventory.mount_box_opened.is_connected(Callable(overlay, "_on_mount_box_inventory_updated")), "mount box notifications work before the tracker is first opened")
	var locale: Node = root.get_node("LocalizationManager")
	var original_locale: String = locale.current_locale
	locale.set_locale("nl")
	for entry: Array in WINDOWS:
		if entry[1] == "open_market":
			overlay.call(entry[1], {"items": []})
		else:
			await overlay.call(entry[1])
		var popup: Control = overlay.get(entry[0])
		_expect(popup != null and popup.visible, "%s opens through its real player action" % entry[0])
		if popup == null:
			continue
		if entry[0] == "trainer_card_popup":
			var tabs: TabContainer = overlay.get("trainer_card_tabs")
			_expect(tabs.get_tab_title(0) == "Overzicht", "a card constructed after a locale change uses the current locale")
		overlay.call(entry[2])
		_expect(not popup.visible, "%s closes normally" % entry[0])
		var child_count := overlay.get_node("Control").get_child_count()
		if entry[1] == "open_market":
			overlay.call(entry[1], {"items": []})
		else:
			await overlay.call(entry[1])
		_expect(overlay.get(entry[0]) == popup and overlay.get_node("Control").get_child_count() == child_count, "%s reopens without duplicate windows or signals" % entry[0])
		overlay.call(entry[2])
	locale.set_locale(original_locale)
	_check_chat_cleanup(overlay)
	overlay.free()
	await process_frame
	print("startup_lazy_popups_check: %s" % ("FAIL" if failed else "PASS"))
	quit(1 if failed else 0)

func _check_pvp_sections(hud: Node, packed: PackedScene) -> void:
	_expect(hud.pvp_room_popup == null, "Android waits for a mode")
	hud._on_pvp_button_pressed()
	await hud._open_pvp_popup_section("Tournaments")
	var room: Control = hud.pvp_room_popup
	_expect(hud._current_pvp_section_name() == "Tournaments" and hud.pvp_root_tabs.get_tab_count() == 4,
		"The lightweight page keeps all mode positions")
	_expect(hud.pvp_ranked_tabs == null and hud.pvp_room_form == null and hud.pvp_ai_sparring_tabs == null,
		"Tournaments leaves all other sections unloaded")
	hud._hide_pvp_room_popup()
	var locale: Node = root.get_node("LocalizationManager")
	var initial: String = locale.current_locale
	locale.set_locale("nl")
	hud.pvp_training_ai_catalog_loaded = true
	await hud._open_pvp_popup_section("AI Sparring")
	var ai: TabContainer = hud.pvp_ai_sparring_tabs
	_expect(ai != null and ai.is_ancestor_of(hud.pvp_training_ai_bot_row) and hud.pvp_room_form == null,
		"AI Sparring owns its inputs without a Custom room")
	hud._set_pvp_room_busy(true)
	_expect(hud.pvp_ai_sparring_allow_spectators.disabled, "AI busy state works without Custom")
	hud._set_pvp_room_busy(false)
	hud._hide_pvp_room_popup()
	await hud._open_pvp_popup_section("Custom / Casual")
	_expect(hud.pvp_room_popup == room and hud.pvp_ranked_tabs == null and
		hud.pvp_popup_title_label.text == locale.text("ui.pvp.mode.custom"), "Custom uses the latest locale")
	hud._on_pvp_room_mode_selected("join")
	hud.pvp_room_code_input.text = "ABC123"
	hud._hide_pvp_room_popup()
	# Select the local page without making online queue and validation requests.
	hud._select_pvp_root_tab("Ranked")
	await _check_pvp_live_tab(hud)
	hud._select_pvp_root_tab("AI Sparring")
	hud._select_pvp_root_tab("Custom / Casual")
	_expect(hud.pvp_ai_sparring_tabs == ai and hud.pvp_room_code_input.text == "ABC123",
		"Switching modes keeps controls and room input")
	locale.set_locale(initial)
	var direct := packed.instantiate()
	direct.pvp_ranked_queue_availability_in_flight = true
	root.add_child(direct)
	direct._setup_pvp_room_popup(Callable(), "Ranked")
	direct._refresh_pvp_localized_ui()
	_expect(direct.pvp_ranked_tabs != null and direct.pvp_room_form == null and
		direct.pvp_ai_sparring_tabs == null, "Direct Ranked open skips both other forms")
	var world := OfflineWorld.new()
	root.add_child(world)
	world.add_to_group("world")
	direct.pvp_active_queue_entry_id = "offline"
	await direct._start_pvp_battle_from_response({})
	_expect(not direct.pvp_battle_starting and direct.pvp_active_queue_entry_id.is_empty() and
		direct.pvp_room_form == null, "Ranked battle entry resets state without a Custom room")
	world.free()
	for frame in 4:
		await process_frame
	direct.free()
	for section in ["Custom / Casual", "AI Sparring"]:
		var first := packed.instantiate()
		first.pvp_ranked_queue_availability_in_flight = true
		root.add_child(first)
		first.pvp_training_ai_catalog_loaded = true
		await first._open_pvp_popup_section(section)
		_expect(first._current_pvp_section_name() == section and first.pvp_ranked_tabs == null,
			"Direct %s opens independently" % section)
		if section == "Custom / Casual":
			first._on_pvp_room_battle_purpose_selected("training")
			first._on_pvp_room_mode_selected("create")
			_expect(first.pvp_training_room_team_input.visible and first.pvp_ai_sparring_tabs == null,
				"Training with a room code does not need the AI editor")
		else:
			_expect(first.pvp_training_ai_team_search != null and first.pvp_room_form == null,
				"AI editor does not need the room form")
		first._hide_pvp_room_popup()
		for frame in 4:
			await process_frame
		first.free()


func _check_pvp_live_tab(hud: Node) -> void:
	# Simulate a cached response so this test never needs a live match service.
	hud.set("pvp_live_loaded", true)
	var label: Label = hud.get("pvp_live_status_label")
	label.text = "pending"
	await process_frame
	await process_frame
	_expect(label.text == "pending", "Building the room leaves the hidden live list alone")
	var tabs: TabContainer = hud.get("pvp_ranked_tabs")
	var battles := tabs.get_node("Battles") as Control
	tabs.current_tab = tabs.get_tab_idx_from_control(battles)
	await process_frame
	await process_frame
	_expect(label.text != "pending", "Selecting Battles refreshes the live list")
	tabs.current_tab = 0


func _check_pvp_preparation(packed: PackedScene) -> void:
	# Keep the HUD detached to exercise the Android path before desktop _ready.
	var hud := packed.instantiate()
	hud.set("root_control", hud.get_node("Control"))
	hud.call("_request_pvp_builder")
	hud.call("_request_pvp_builder")
	_expect(hud.get("pvp_builder_pending") and hud.get("pvp_room_popup") == null,
		"Repeated menu visits prepare the script without constructing the room")
	hud.call("_exit_tree")
	_expect(not hud.get("pvp_builder_pending") and hud.call("_take_pvp_builder") == null,
		"Leaving without choosing a mode drains the request")
	hud.call("_request_pvp_builder")
	hud.call("_setup_pvp_room_popup")
	_expect(not hud.get("pvp_builder_pending") and hud.get("pvp_room_popup") != null,
		"Immediate selection consumes the pending script")
	hud.call("_request_pvp_builder")
	_expect(not hud.get("pvp_builder_pending"), "An existing room needs no further preparation")
	hud.free()


func _check_chat_window(hud: Node) -> void:
	var messages: VBoxContainer = hud.message_list
	var no_attachments: Array[Dictionary] = []
	var scroll: ScrollContainer = hud.message_scroll
	hud.chat_panel.show()
	scroll.show()
	hud.active_chat_tab = "all"
	for frame in 6:
		await process_frame
	var before := OS.get_static_memory_usage()
	for i in 120:
		var text := "Welkom [b]%d[/b] • 测试" % i
		if i in [1, 63, 119]:
			text += " extra words".repeat(16)
		hud._add_user_chat_message({"id": i + 1}, "Trainer", text,
			"map" if i % 2 == 0 else "global", no_attachments, 0, {}, "2026-12-15T12:00:00Z")
	for frame in 8:
		await process_frame
	var labels := messages.find_children("*", "RichTextLabel", true, false).size() - 1
	print("CHAT_WINDOW labels=", labels, " staticDeltaMiB=", (OS.get_static_memory_usage() - before) / 1048576.0)
	_expect(messages.get_child_count() == 121 and labels > 0 and labels < 60, "Full history with fewer live text fields")
	var oldest := messages.get_child(1)
	_expect(oldest.get_child_count() == 0, "Offscreen sender content retired")
	var bar := scroll.get_v_scroll_bar()
	_expect(absf(bar.max_value - bar.page - bar.value) < 2, "Wrapped tail scrolls to bottom")
	var middle := messages.get_child(64) as Control
	scroll.scroll_vertical = int(middle.position.y)
	for frame in 6:
		await process_frame
	var wrapped_height := middle.size.y
	_expect(middle.get_child_count() == 1 and wrapped_height > 20, "Wrapped message loads in the middle")
	scroll.scroll_vertical = 0
	for frame in 6:
		await process_frame
	_expect(middle.get_child_count() == 0 and is_equal_approx(middle.size.y, wrapped_height),
		"Retired row retains the measured height")
	var entry := oldest.get_node_or_null("MessageLine/MessageText") as RichTextLabel
	_expect(entry != null, "Scrolling back restores oldest row")
	if entry == null:
		return
	var context: Dictionary = entry.get_meta("chat_message_context")
	_expect(context.user.id == 1 and context.sent_at == "2026-12-15T12:00:00Z" and
		entry.get_parsed_text().contains("Welkom [b]0[/b]"), "Sender, timestamp and literal message survive scrolling")
	_expect(entry.has_node("TouchContextGesture") and entry.get_meta("chat_sender_end_x") > 0,
		"Restored text keeps copy and sender actions")
	hud.active_chat_tab = "map"
	hud._refresh_chat_message_visibility()
	for frame in 4:
		await process_frame
	_expect(not messages.get_child(2).visible and oldest.visible and
		not oldest.get_node("MessageLine/Header/ChannelPrefix").visible, "Channel filter and prefix still work")
	scroll.hide()
	hud.add_system_warning("While hidden")
	var hidden_row := messages.get_child(-1)
	for frame in 4:
		await process_frame
	_expect(hidden_row.get_child_count() == 0, "Hidden chat skips new text controls")
	scroll.show()
	for frame in 6:
		await process_frame
	_expect(hidden_row.get_child_count() == 1 and hidden_row.get_child(0).get_parsed_text().ends_with("While hidden"),
		"Reopening chat restores incoming warnings")
	hud._add_user_chat_message({}, "Translator", "Hallo", "map", no_attachments, 0, {}, "", true, "Hello")
	var translated := messages.get_child(-1)
	var badge: Button = translated.get_node("MessageLine/Header/TranslationBadge")
	badge.pressed.emit()
	for i in 80:
		hud.add_system_warning("Notice %d" % i)
	for frame in 6:
		await process_frame
	_expect(not is_instance_valid(oldest) and messages.get_child_count() == 121, "Oldest rows still expire")
	_expect(translated.get_node("MessageLine/MessageText").get_parsed_text().ends_with("Hello"),
		"Translation selection persists offscreen")
	_check_chat_cleanup(hud)


func _check_chat_soak(hud: Node) -> void:
	# Isolate the same messages as the world soak, without mounting any battles.
	var messages: Node = hud.message_list
	for frame in 6:
		await process_frame
	var baseline := _chat_nodes(messages)
	var full := 0
	for count in range(1, 241):
		hud.add_system_message("Welkom • Batalha • 测试 • Battle %d" % count)
		for frame in 4:
			await process_frame
		if count in [1, 3, 12, 28, 30, 120, 180, 240]:
			var added := _chat_nodes(messages) - baseline
			print("CHAT_SOAK ", count, " rows=", messages.get_child_count() - 1, " added=", added)
			if count == 120:
				full = added
			if count >= 120:
				_expect(messages.get_child_count() == 121 and added == full,
					"Bounded chat history and node count after %d messages" % count)

func _chat_nodes(node: Node) -> int:
	var total := 1
	for child in node.get_children(true):
		total += _chat_nodes(child)
	return total

func _measure_chat(overlay: Node, android: bool) -> void:
	# Run in two fresh processes. Include internal timers and scrollbars.
	var limit: int = overlay.ANDROID_CHAT_ROW_LIMIT if android else 0
	overlay.chat_row_limit = limit
	var messages: Node = overlay.message_list
	for frame in 6:
		await process_frame
	var baseline := OS.get_static_memory_usage()
	var initial := messages.get_child_count()
	for batch in 36:
		for i in 10:
			overlay.add_system_message("Welkom • Batalha • 测试 • Battle %d" % (batch * 10 + i + 1))
		for frame in 3:
			await process_frame
		if (batch + 1) % 12 == 0:
			var count := (batch + 1) * 10
			var expected := mini(limit + 1, initial + count) if android else initial + count
			_expect(messages.get_child_count() == expected, "History size after %d messages" % count)
			print("CHAT ", count, " limit=", limit, " rows=", messages.get_child_count() - 1,
				" nodes=", _chat_nodes(messages), " staticDeltaMiB=", (OS.get_static_memory_usage() - baseline) / 1048576.0)

func _check_chat_cleanup(overlay: Node) -> void:
	# Force a tiny history on desktop and simulate a duplicate after reconnect.
	overlay.chat_row_limit = 1
	var latest: Button
	for _i in 2:
		var row := HBoxContainer.new()
		var entry := RichTextLabel.new()
		var badge := Button.new()
		row.add_child(entry)
		row.add_child(badge)
		latest = overlay._create_chat_ai_translation_button(entry, badge, "repeat")
		row.add_child(latest)
		overlay._append_chat_row(row)
	_expect(overlay.chat_ai_translation_controls.get("repeat", {}).get("button") == latest,
		"Removing an older message keeps its replacement's translation controls")
	overlay.add_system_message("Next")
	_expect(not overlay.chat_ai_translation_controls.has("repeat"), "Eviction releases translation controls")
	overlay._on_chat_ai_translation_received("repeat", "late")
	_expect(overlay.message_list.get_child_count() == 2 and overlay.message_list.get_child(0) == overlay.message_entry_template,
		"Late translations preserve the live row and template")

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
	else:
		print("PASS: ", message)
