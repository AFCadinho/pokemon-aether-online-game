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

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/interface/ui_overlay.tscn") as PackedScene
	_expect(not ResourceLoader.has_cached("res://scripts/ui/ui_overlay_pvp.gd"),
		"Loading the HUD scene does not compile the PvP room builder")
	if OS.get_cmdline_user_args().is_empty():
		_check_pvp_preparation(packed)
	var overlay := packed.instantiate()
	# The live tab check advances frames. Keep the unrelated queue poll offline.
	overlay.set("pvp_ranked_queue_availability_in_flight", true)
	root.add_child(overlay)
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
