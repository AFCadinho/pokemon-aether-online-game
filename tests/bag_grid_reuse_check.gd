extends SceneTree
## Exercise the same live grid through inventory mutations and interrupted builds.
var failures := 0

func _init() -> void:
	if "--android-window" in OS.get_cmdline_user_args():
		ProjectSettings.set_setting("_custom_features", "android")
		_android_window.call_deferred()
		return
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _android_window() -> void:
	root.get_node("AndroidMusicPackService")._busy = true
	var bag: Node = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	bag.pvp_ranked_queue_availability_in_flight = true
	root.add_child(bag)
	var grid: GridContainer = bag.bag_item_grid
	var scroll := grid.get_parent() as ScrollContainer
	bag.bag_popup.show()
	bag.bag_inventory_loaded = true
	for i in 98:
		bag.bag_inventory_items.append({"id": "potion", "name": "Potion %d" % i,
			"quantity": 1, "borrowed": true, "loanAssetId": str(i)})
	bag.bag_inventory_items.append({"id": "glaceon-mount-box", "name": "Glaceon Mount Box",
		"category": "mounts", "quantity": 2, "useAction": "open_mount_box"})
	var owned := {"id": "antidote", "name": "Antidote", "quantity": 2, "gameplay": {"heal": 20}}
	bag.bag_inventory_items.append(owned)
	bag._refresh_bag_items()
	for frame in 100:
		if grid.get_child_count() == 100:
			break
		await process_frame
	for frame in 5:
		await process_frame
	var height := grid.size.y
	var first := grid.get_child(0)
	var last := grid.get_child(-1)
	var cards := grid.find_children("ItemContent", "", true, false)
	_check(cards.size() < 60 and first.quantity_label != null and last.quantity_label == null,
		"Only nearby cards are populated")
	_check(grid.get_child(-2).find_child("MountBoxMode", true, false) != null,
		"Mount box keeps its extra movement label")
	owned.quantity = 9
	bag._refresh_bag_items()
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	for frame in 5:
		await process_frame
	_check(last == grid.get_child(-1) and first.quantity_label == null and first.icon_texture == null,
		"Updating an offscreen quantity keeps slots and drops offscreen content")
	var card := last.get_node("ItemContent")
	_check(cards.has(card) and card.name_label.text == "Antidote" and card.quantity_label.text == "x9",
		"Reused loan card displays the new name and updated owned quantity")
	_check(card.icon.texture != null and card.icon.texture == last.icon_texture and
		last._get_drag_data(Vector2.ZERO).item.quantity == 9, "Icon and drag use the current item")
	bag._select_bag_item(last.hotbar_item)
	scroll.scroll_vertical = 0
	for frame in 5:
		await process_frame
	_check(grid.size.y == height and first.quantity_label.text == bag._bag_item_quantity_marker(first.hotbar_item)
		and first.get_node("ItemContent").name_label.text == "Potion 0", "Backscroll restores the loan and layout")
	_check(last.get_theme_stylebox("panel").border_width_left == 2, "Selection stays on the original slot")
	bag.bag_search_input.text = "Antidote"
	bag._refresh_bag_items()
	for frame in 18:
		await process_frame
	_check(grid.get_child_count() == 1 and grid.get_child(0).quantity_label.text == "x9",
		"Filtering while retiring cards preserves the only match")
	bag.bag_search_input.clear()
	bag._refresh_bag_items()
	bag._hide_bag_popup()
	for frame in 10:
		await process_frame
	_check(grid.get_child_count() == 0 and bag.bag_item_slots.is_empty() and bag.bag_inventory_items.size() == 100,
		"Closing during a build clears cards and keeps inventory data")
	bag.free()
	await process_frame
	print("bag_grid_android_window: ", "PASS" if failures == 0 else "FAIL")
	quit(failures)


func _run() -> void:
	var bag: Node = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	var grid := GridContainer.new()
	grid.columns = 5
	root.add_child(grid)
	bag.bag_item_grid = grid
	bag.bag_inventory_loaded = true
	bag.bag_search_input = LineEdit.new()
	bag.bag_button = TextureButton.new()
	var owned := {"id": "potion", "quantity": 2, "gameplay": {"heal": 20}}
	var loan := {"id": "potion", "quantity": 1, "borrowed": true, "loanAssetId": "123"}
	var antidote := {"id": "antidote", "quantity": 1}
	bag.bag_inventory_items.assign([owned, loan, antidote])
	bag._refresh_bag_items()
	var first := grid.get_child(0)
	var borrowed := grid.get_child(1)
	var last := grid.get_child(2)
	bag._select_bag_item(loan)
	bag.bag_inventory_loading = true
	bag._refresh_bag_items()
	_check(not grid.visible, "Items are inaccessible while loading")
	owned.quantity = 9
	bag.bag_inventory_loading = false
	bag._refresh_bag_items()
	_check(grid.visible and grid.get_child(0) == first and grid.get_child(1) == borrowed, "Selection reset retains controls")
	_check(first.get_theme_stylebox("panel").border_width_left == 2 and borrowed.get_theme_stylebox("panel").border_width_left == 1, "Selection highlight follows the new selection")
	_check(first.quantity_label.text == "x9" and first._get_drag_data(Vector2.ZERO).item.quantity == 9, "Quantity and drag payload stay in sync")

	owned.gameplay.heal = 50
	var other := loan.duplicate(true)
	other.loanAssetId = "456"
	bag.bag_inventory_items.assign([other, antidote, owned, loan])
	bag._refresh_bag_items()
	_check(first.get_parent() == null and first.is_queued_for_deletion(), "Changed metadata immediately retires old controls")
	_check(grid.get_child(1) == last and grid.get_child(3) == borrowed, "Unchanged owned and loan slots retain their identities")
	_check(grid.get_child(0).hotbar_item == other and grid.get_child(2).hotbar_item == owned, "New slots occupy the requested gaps")
	var replacement := grid.get_child(2)
	_check(replacement._get_drag_data(Vector2.ZERO).item.gameplay.heal == 50, "Drag uses refreshed metadata")
	bag.bag_search_input.text = "potion"
	bag._refresh_bag_items()
	_check(grid.get_child_count() == 3 and grid.get_child(1) == replacement and grid.get_child(2) == borrowed, "Filtering preserves matching controls")

	# Cancel a partially inserted set, then replace it with a smaller result.
	bag.bag_search_input.clear()
	for i in 100:
		var extra := loan.duplicate(true)
		extra.loanAssetId = "new%d" % i
		bag.bag_inventory_items.insert(i, extra)
	bag._refresh_bag_items()
	bag._hide_bag_popup()
	bag.bag_inventory_items.assign([loan, owned])
	bag._refresh_bag_items()
	for tick in 5:
		await process_frame
	_check(grid.get_child_count() == 2 and grid.get_child(0) == borrowed and grid.get_child(1) == replacement, "Old batches cannot append stale slots after closing")
	_check(bag.bag_item_slots.size() == 2 and bag.bag_item_slots["loan:123"] == borrowed, "No hidden slots remain in the index")
	bag._bag_grid_locale = "outdated"
	bag._refresh_bag_items()
	_check(grid.get_child(0) != borrowed, "Localization changes invalidate all bindings")
	bag.bag_search_input.free()
	bag.bag_button.free()
	grid.free()
	bag.free()
	await process_frame
	print("bag_grid_reuse_check: ", "PASS" if failures == 0 else "FAIL")
	quit(failures)
