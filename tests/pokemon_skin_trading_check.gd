extends SceneTree

const Workspace := preload("res://scripts/ui/trade_workspace.gd")
const Lending := preload("res://scripts/ui/lending_workspace.gd")
const ITEM := "skin-charizard-clone"
const STACK := {"itemId": ITEM, "name": "Clone Charizard Skin", "category": "cosmetics",
	"quantity": 2, "tradable": true, "useAction": "equip_pokemon_skin"}

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _has_skin_icon(node: Node) -> bool:
	for child in node.find_children("*", "TextureRect", true, false):
		if child.texture is AtlasTexture and child.texture.region == Rect2(0, 0, 64, 64):
			return true
	return false


func _run() -> void:
	var locale := root.get_node("LocalizationManager")
	var settings := root.get_node("SettingsManager")
	var previous: String = locale.current_locale
	settings.content_name_language = "localized"
	locale.set_locale("nl")
	var inventory := root.get_node("InventoryService")
	var ui = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	# Keep this test offline while the overlay initializes its other panels.
	ui.pvp_live_in_flight = true
	ui.pvp_ranked_queue_availability_in_flight = true
	root.add_child(ui)
	ui._setup_aether_exchange_popup()
	var exchange: AetherExchangePopup = ui.aether_exchange_popup
	var trade := Workspace.new()
	root.add_child(trade)
	await process_frame

	inventory.apply_inventory_state({"items": [STACK]})
	exchange.inventory_reloaded.emit()
	_check(ui._bag_item_by_id(ITEM).get("quantity") == 2, "Exchange updates Bag IDs")
	_check(ui.summary_skin_session.quantities.get("charizard-clone") == 2, "Summary sees the purchased stack")
	var label := "Clone Charizard-skin"
	_check(exchange._entry_name({"asset": STACK}, "listing") == label, "Listing uses localized skin name")
	_check(exchange._entry_name({"item": STACK}, "wish") == label, "Wish uses localized skin name")
	_check(exchange._asset_detail_text(STACK, "item").contains("terug in je tas"), "Skin removal hint")
	exchange.search_input.text = label
	_check(exchange._server_search_query() == ITEM, "Full localized name searches by ID")
	exchange.search_input.text = "clone"
	_check(exchange._server_search_query() == "clone", "Collection search remains broad")
	exchange.active_tab = "sell"
	exchange.sellable_items = [STACK]
	exchange._render_current_list()
	_check(exchange.rendered_list_entry_count == 1, "Skin can be found for resale")
	_check(exchange._entry_texture(STACK, "sell") is AtlasTexture, "Exchange uses follower art")

	trade.inventory_items = Workspace.normalize_inventory_candidates([
		STACK, {"itemId":"skin-blastoise-clone", "quantity":1, "borrowed":true},
		{"itemId":"skin-venusaur-clone", "quantity":1, "tradable":false},
	])
	trade._rebuild_item_selector_rows()
	_check(trade.item_selector_rows.size() == 1, "Only owned tradeable stacks")
	var entry: Dictionary = trade.item_selector_rows[ITEM]
	_check(entry.quantity.max_value == 2 and _has_skin_icon(entry.row), "Offer up to two skins using the icon")
	trade._filter_item_selector_rows("pokémon-skins")
	_check(entry.row.visible, "Search by localized skin category")
	trade._render_item_offer(trade.opponent_item_offer_list, STACK, false, 0)
	_check(_has_skin_icon(trade.opponent_item_offer_list), "Recipient sees the offered skin")
	var review := VBoxContainer.new()
	trade.add_child(review)
	trade._add_review_items(review, [STACK])
	_check(_has_skin_icon(review), "Final confirmation shows the skin")

	var worn := {"ownedPokemonId": 1, "skinItemId": ITEM, "tradable": true}
	trade.candidates = Workspace.collect_candidates([worn, {"ownedPokemonId": 2}])
	trade.trade = {"status": "active", "tradeId": "fixture"}
	trade.show()
	await process_frame
	var target := trade.local_offer_box.get_global_rect().get_center()
	if trade.get_viewport() != root:
		target += Vector2(trade.position)
	_check(trade.try_offer_party_drop(target, 0), "Drop handled by trade window")
	_check(trade.status_label.text.contains("Pokémon-overzicht → Skins"), "Equipped skin removal guidance")
	var lending := Lending.new()
	_check(not lending._pokemon_candidate_is_lendable({"pokemon": worn}), "Worn skin prevents lending")
	_check(lending._pokemon_candidate_is_lendable({"pokemon": {"skinItemId": null}}), "Unskinned Pokémon remain eligible")
	var pokemon := Pokemon.new("charizard", 50, "")
	pokemon.owned_pokemon_id = 1
	pokemon.skin_item_id = ITEM
	root.get_node("PlayerSave").party.append(pokemon)
	ui._refresh_mail_pokemon_attachment_options()
	_check(not ui.mail_compose_party_pokemon.has(pokemon), "Worn skin excludes Pokémon from mail")
	pokemon.skin_item_id = ""
	ui._refresh_mail_pokemon_attachment_options()
	_check(ui.mail_compose_party_pokemon.has(pokemon), "Removing the skin restores mail eligibility")
	lending.free()
	inventory.apply_inventory_state({"items": []})
	exchange.inventory_reloaded.emit()
	_check(ui._bag_item_by_id(ITEM).is_empty() and not ui.summary_skin_session.available("charizard-clone"),
		"Sold skin disappears from Bag and Summary")
	trade.queue_free()
	ui.queue_free()
	for tick in 10:
		await process_frame
	locale.set_locale(previous)
	print("Skin trading checks ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)
