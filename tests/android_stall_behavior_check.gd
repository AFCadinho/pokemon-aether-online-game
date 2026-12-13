extends SceneTree

const Sheet := preload("res://scripts/battle/animations/ball_sheet.gd")
const Capture := preload("res://scripts/battle/animations/capture_ball_animation_player.gd")
const Summon := preload("res://scripts/battle/animations/pokeball_summon_animation_player.gd")
var failures := 0
var thrown := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await _balls()
	await _bag()
	print("android_stall_behavior_check: ", "PASS" if failures == 0 else "FAIL")
	quit(failures)

func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _balls() -> void:
	var ticket := Sheet.request(self, true)
	var capture := Capture.new()
	var summon := Summon.new()
	root.add_child(capture)
	root.add_child(summon)
	if ticket.loading:
		await ticket.completed
	_check(ticket.texture != null and capture.sheet.texture == ticket.texture and summon.sheet.texture == ticket.texture, "Players share a loaded ball sheet")
	# Force a pending request even if the device completed the real one immediately.
	var delayed := Sheet.Request.new()
	delayed.loading = true
	capture.sheet = delayed
	summon.sheet = delayed
	capture.ball_thrown.connect(func(): thrown += 1)
	summon.ball_thrown.connect(func(): thrown += 1)
	capture.play_capture_preview("poke-ball", 0, true)
	summon.play_summon("poke-ball")
	capture.cancel()
	summon.cancel()
	_check(thrown == 0, "No throw before the sheet is ready")
	delayed.texture = ticket.texture
	delayed.loading = false
	delayed.completed.emit()
	_check(thrown == 0 and not capture.visible and not summon.visible, "Cancelled throws stay cancelled")
	summon.playback_speed = 100.0
	capture.playback_speed = 100.0
	await summon.play_summon("poke-ball")
	await capture.play_capture_preview("poke-ball", 0, false)
	_check(thrown == 2 and not capture.visible and not summon.visible, "Both animations can finish")
	capture.free()
	summon.free()

func _bag() -> void:
	var overlay: Node = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	var grid := GridContainer.new()
	grid.columns = 5
	root.add_child(grid)
	overlay.bag_item_grid = grid
	overlay.bag_search_input = LineEdit.new()
	overlay.bag_button = TextureButton.new()
	overlay.bag_inventory_loaded = true
	overlay.bag_build_budget_usec = 1
	for id in ["potion", "antidote", "rare-candy"]:
		overlay.bag_inventory_items.append({"id": id, "name": id, "quantity": 2})
	overlay.bag_inventory_items.append({"id": "potion", "name": "potion", "quantity": 1, "borrowed": true, "loanAssetId": "123"})
	overlay._refresh_bag_items()
	_check(grid.get_child_count() == 1, "A long refresh yields to the next frame")
	overlay.bag_search_input.text = "potion"
	overlay.bag_inventory_items[0].quantity = 3
	overlay._refresh_bag_items()
	overlay._select_bag_item(overlay.bag_inventory_items.back())
	for tick in 5:
		await process_frame
	_check(grid.get_child_count() == 2 and overlay.bag_item_slots.has("loan:123") and overlay.bag_item_slots.has("owned:potion"), "Search supersedes incomplete results and preserves separate loans")
	_check(grid.get_child(0).hotbar_item.quantity == 3 and overlay.bag_selected_item.borrowed, "Assignment and selection use the current item")
	overlay.bag_search_input.text = ""
	overlay._refresh_bag_items()
	overlay._hide_bag_popup()
	await process_frame
	_check(grid.get_child_count() == 1, "Closing stops grid creation")
	overlay._refresh_bag_items()
	grid.free()
	await process_frame
	overlay.bag_search_input.free()
	overlay.bag_button.free()
	overlay.free()
