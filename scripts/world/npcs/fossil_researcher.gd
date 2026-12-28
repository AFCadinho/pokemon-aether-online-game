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
	select.add_theme_constant_override("icon_max_width", 32)
	dialog.style_option_button(select)
	row.add_child(select)
	for offer: Dictionary in offers:
		var fossil: String = offer.costs[0].currency
		var label := "%s  →  %s" % [ItemLocalization.display_name(fossil),
			ItemLocalization.display_name(offer.itemId, offer.name)]
		select.add_icon_item(ICONS.load_icon(fossil), label)
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(56, 56)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture = ICONS.load_icon(offers[0].itemId)
	row.add_child(preview)
	dialog.add_custom_control(row)
	select.item_selected.connect(func(index: int): preview.texture = ICONS.load_icon(offers[index].itemId))
	dialog.confirmed.connect(func(): revival_selected.emit(offers[select.selected].itemId), CONNECT_ONE_SHOT)
	dialog.canceled.connect(func(): revival_selected.emit(""), CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(530, 290))
	select.grab_focus.call_deferred()
	var choice: String = await revival_selected
	layer.queue_free()
	return choice
