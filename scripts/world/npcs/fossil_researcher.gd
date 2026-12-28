@tool
extends "res://scripts/world/npcs/dialogue_npc.gd"

signal revival_selected(box_id: String)

const MARKET := "cinnabar_fossil_revival"
const CONFIRMATION := preload("res://scenes/interface/aether_confirmation_dialog.tscn")
const ICONS := preload("res://scripts/services/item_icon_resolver.gd")


func interact_with_player(_player: Node2D) -> void:
	var world: Node = GameState.get_world()
	if world == null:
		return
	var sync: Dictionary = await world.call("sync_player_position_for_world_action")
	if not sync.get("success", false):
		await GameErrorDialogService.show_response(sync)
		return

	var market := _market_service()
	# Recover a confirmed exchange even if it used the last fossil in the bag.
	var box_id: String = market.pending_prize_item(MARKET)
	if box_id.is_empty():
		var result: Dictionary = await market.load_market(MARKET)
		if not result.get("success", false):
			await GameErrorDialogService.show_response(result)
			return
		var offers: Array = result.market.items
		if offers.is_empty():
			await show_dialogue()
			return
		box_id = await _choose_box(offers)
		if box_id.is_empty():
			return

	var exchange: Dictionary = await market.purchase_item(MARKET, box_id, 1)
	if not exchange.get("success", false):
		await GameErrorDialogService.show_response(exchange)
		return
	InventoryService.apply_inventory_items(exchange.inventory)
	SfxManager.play("npc_shop_purchase")
	var box_name: String = ItemLocalization.display_name(exchange.purchase.itemId)
	await show_dialogue([LocalizationManager.text("npc.fossil.received", {"box": box_name})])


func _market_service() -> Node:
	return get_node("/root/MarketService")


func _choose_box(offers: Array) -> String:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var dialog := CONFIRMATION.instantiate() as AetherConfirmationDialog
	layer.add_child(dialog)
	dialog.configure(display_name, LocalizationManager.text("npc.fossil.prompt"),
		LocalizationManager.text("npc.fossil.revive"), LocalizationManager.text("common.cancel"))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var select := OptionButton.new()
	select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog.style_option_button(select)
	row.add_child(select)
	for offer: Dictionary in offers:
		select.add_item(ItemLocalization.display_name(offer.itemId, offer.name))
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(56, 56)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(preview)
	dialog.add_custom_control(row)

	var ingredients := HBoxContainer.new()
	ingredients.add_theme_constant_override("separation", 8)
	ingredients.alignment = BoxContainer.ALIGNMENT_CENTER
	dialog.add_custom_control(ingredients)
	var show_recipe := func(index: int):
		preview.texture = ICONS.load_icon(offers[index].itemId)
		_show_ingredients(ingredients, offers[index].costs)
	select.item_selected.connect(show_recipe)
	show_recipe.call(0)
	dialog.confirmed.connect(func(): revival_selected.emit(offers[select.selected].itemId), CONNECT_ONE_SHOT)
	dialog.canceled.connect(func(): revival_selected.emit(""), CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(530, 334))
	select.grab_focus.call_deferred()
	var choice: String = await revival_selected
	layer.queue_free()
	return choice


func _show_ingredients(row: HBoxContainer, costs: Array) -> void:
	for child in row.get_children():
		child.free()
	for cost: Dictionary in costs:
		if row.get_child_count() > 0:
			var plus := Label.new()
			plus.text = "+"
			row.add_child(plus)
		var fossil: String = cost.currency
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = ICONS.load_icon(fossil)
		row.add_child(icon)
		var label := Label.new()
		label.text = ItemLocalization.display_name(fossil)
		label.add_theme_font_size_override("font_size", 14)
		row.add_child(label)
