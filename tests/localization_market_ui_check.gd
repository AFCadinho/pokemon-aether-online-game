extends SceneTree

const OVERLAY_SCENE_PATH := "res://scenes/interface/ui_overlay.tscn"

var failed := false
var localization_manager: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	localization_manager = root.get_node_or_null("LocalizationManager")
	_check(localization_manager != null, "Market localization check can access LocalizationManager")
	if localization_manager == null:
		quit(1)
		return

	var original_locale := str(localization_manager.get("current_locale"))
	_check_market_runtime_translation()
	localization_manager.call("set_locale", original_locale)
	await process_frame
	quit(1 if failed else 0)


func _check_market_runtime_translation() -> void:
	var packed := load(OVERLAY_SCENE_PATH) as PackedScene
	_check(packed != null, "localized Market overlay loads")
	if packed == null:
		return

	var overlay := packed.instantiate()
	overlay.set("root_control", overlay.get_node_or_null("Control"))
	localization_manager.call("set_locale", "nl")
	overlay.call("_setup_market_popup")
	overlay.call("open_market", {
		"id": "battle_point_exchange",
		"name": "Pallet Town Poké Mart",
		"locationName": "Pallet Town",
		"items": [{
			"itemId": "potion",
			"name": "Potion",
			"category": "medicine",
			"shortDesc": "Restores 20 HP.",
			"costs": [{
				"currency": "money",
				"amount": 285,
				"baseAmount": 300,
				"membershipDiscountPercent": 5,
			}],
		}, {
			"itemId": "focus-sash",
			"name": "Focus Sash",
			"category": "held-items",
			"shortDesc": "Lets its holder survive one hit.",
			"costs": [{"currency": "battle_points", "amount": 15}],
		}, {
			"itemId": "leftovers",
			"name": "Leftovers",
			"category": "held-items",
			"shortDesc": "Restores HP every turn.",
			"costs": [{"currency": "battle_points", "amount": 20}],
		}],
	})
	var game_state := root.get_node_or_null("GameState")
	_check(
		game_state != null and bool(game_state.call("is_overworld_input_locked")),
		"opening a Market window blocks player movement"
	)

	var title := overlay.get("market_title_label") as Label
	var subtitle := overlay.get("market_subtitle_label") as Label
	var search := overlay.get("market_search_input") as LineEdit
	var sort_select := overlay.get("market_sort_select") as OptionButton
	var caption := overlay.get("market_catalog_caption_label") as Label
	var detail_description := overlay.get("market_detail_description_label") as Label
	var buy_button := overlay.get("market_buy_button") as Button
	_check(title != null and title.text == "Pallet Town Poké Mart", "Market preserves its proper name")
	_check(
		subtitle != null and subtitle.text.contains("Trainerbenodigdheden"),
		"Market activity renders in Dutch"
	)
	_check(search != null and search.placeholder_text == "Doorzoek het aanbod...", "Market search renders in Dutch")
	_check(sort_select != null and sort_select.get_item_text(0) == "Naam A–Z", "Market name sort renders in Dutch")
	_check(
		str((overlay.get("market_context") as Dictionary).get("id", "")) == "battle_point_exchange",
		"Market retains the named catalog id"
	)
	var name_sorted: Array = overlay.call("_filtered_market_items")
	_check(
		name_sorted.size() == 3 and str(name_sorted[0].get("id", "")) == "focus-sash",
		"Market defaults to neutral alphabetical sorting"
	)
	if sort_select != null:
		sort_select.select(1)
	var price_ascending: Array = overlay.call("_filtered_market_items")
	_check(
		price_ascending.size() == 3
		and int(price_ascending[0].get("price", 0)) == 15
		and int(price_ascending[2].get("price", 0)) == 285,
		"Market can sort prices from low to high"
	)
	if sort_select != null:
		sort_select.select(2)
	var price_descending: Array = overlay.call("_filtered_market_items")
	_check(
		price_descending.size() == 3
		and int(price_descending[0].get("price", 0)) == 285
		and int(price_descending[2].get("price", 0)) == 15,
		"Market can sort prices from high to low"
	)
	_check(caption != null and caption.text == "WINKELAANBOD", "Market catalog caption renders in Dutch")
	_check(
		detail_description != null and detail_description.text == "Herstelt 20 HP.",
		"Market uses the Dutch item description"
	)
	_check(buy_button != null and buy_button.text.begins_with("Kopen"), "Market purchase action renders in Dutch")
	var selected_item := overlay.get("market_selected_item") as Dictionary
	_check(int(selected_item.get("price", 0)) == 285, "Market uses the server-calculated member price")
	_check(
		int(selected_item.get("membershipDiscountPercent", 0)) == 5,
		"Market preserves the active Aether Blessing discount"
	)
	_check(
		overlay.call("_format_market_currency_amount", 38, "battle_points") == "38 BP",
		"Market formats Battle Point prices"
	)
	_check(
		overlay.call("_market_currency_spent_message", 570, "money")
		== "₽570 is van je wallet afgeschreven.",
		"Pokédollar purchases report the authoritative wallet deduction"
	)
	_check(
		overlay.call("_market_currency_spent_message", 500, "aetherite")
		== "500 Aetherite is van je wallet afgeschreven.",
		"Aetherite purchases report the authoritative wallet deduction"
	)
	_check(
		overlay.call("_market_currency_spent_message", 40, "battle_points")
		== "40 BP is van je wallet afgeschreven.",
		"Battle Point purchases report the authoritative wallet deduction"
	)
	_check(
		overlay.call("_market_currency_received_message", 500, "money")
		== "₽500 is aan je wallet toegevoegd.",
		"Item Buyer sales report the authoritative wallet credit"
	)
	_check(
		overlay.call("_market_category_label", "medicine") == "Medicijnen",
		"Market category reuses localized Bag terminology"
	)

	localization_manager.call("set_locale", "pt_BR")
	overlay.call("_on_locale_changed", "pt_BR")
	_check(subtitle != null and subtitle.text.contains("Suprimentos"), "Market activity updates to Portuguese")
	_check(search != null and search.placeholder_text == "Buscar no catálogo...", "Market search updates to Portuguese")
	_check(sort_select != null and sort_select.get_item_text(0) == "Nome A–Z", "Market sort updates to Portuguese")
	_check(caption != null and caption.text == "CATÁLOGO DA LOJA", "Market caption updates to Portuguese")
	_check(
		detail_description != null and detail_description.text == "Restaura 20 PS.",
		"Market item description updates to Portuguese"
	)
	_check(buy_button != null and buy_button.text.begins_with("Comprar"), "Market action updates to Portuguese")

	var secondary_modal := PanelContainer.new()
	secondary_modal.visible = true
	(overlay.get("root_control") as Control).add_child(secondary_modal)
	overlay.call("_activate_ui_panel", secondary_modal)
	overlay.call("_hide_market_popup")
	_check(
		game_state != null and bool(game_state.call("is_overworld_input_locked")),
		"closing one of multiple modal windows keeps player movement blocked"
	)
	secondary_modal.visible = false
	_check(
		game_state != null and not bool(game_state.call("is_overworld_input_locked")),
		"closing the last modal window restores player movement"
	)
	game_state.call("lock_overworld_input")
	secondary_modal.visible = true
	overlay.call("_activate_ui_panel", secondary_modal)
	secondary_modal.visible = false
	_check(
		bool(game_state.call("is_overworld_input_locked")),
		"closing a modal does not release an overworld lock owned by another flow"
	)
	game_state.call("unlock_overworld_input")

	localization_manager.call("set_locale", "nl")
	var settings := root.get_node("SettingsManager")
	var original_name_language: String = settings.get("content_name_language")
	settings.set("content_name_language", "localized")
	overlay.call("open_market", {
		"id": "safari_ticket_shop",
		"name": "Safari Ticket Seller",
		"items": [{
			"itemId": "safari-ticket-day",
			"name": "Safari Ticket (24 Hours)",
			"category": "key-items",
			"costs": [{"currency": "money", "amount": 3000}],
		}],
	})
	_check(title != null and title.text == "Safariticketverkoper", "Safari shop title renders in Dutch")
	selected_item = overlay.get("market_selected_item") as Dictionary
	_check(selected_item.get("name") == "Safariticket (24 uur)", "Safari ticket renders its localized Bag name")
	_check(
		detail_description != null and detail_description.text == "Een ticket voor 24 uur in de Safari Zone.",
		"Safari ticket renders its localized description"
	)
	_check_prize_markets(overlay)
	overlay.call("_hide_market_popup")
	settings.set("content_name_language", original_name_language)
	for loader_property: String in ["pokemon_summary_sprite_loader", "pokedex_sprite_loader"]:
		var loader := overlay.get(loader_property) as Node
		if loader != null:
			loader.free()
	overlay.free()


func _check_prize_markets(overlay: Node) -> void:
	var player_save := root.get_node("PlayerSave")
	var original_tokens := int(player_save.get("casino_tokens"))
	player_save.set("casino_tokens", 1200)
	overlay.call("open_market", {
		"id": "celadon_pokemon_prizes",
		"name": "Pokémon Prizes",
		"items": [{
			"itemId": "dratini-box",
			"speciesId": "dratini",
			"name": "Dratini Box",
			"category": "Pokémon",
			"shortDesc": "Level 20",
			"maxPurchaseQuantity": 1,
			"costs": [{"currency": "casino_tokens", "amount": 1200}],
		}],
	})
	var wallet := overlay.get("market_money_label") as Label
	var delivery := overlay.get("market_delivery_hint_label") as Label
	var icon := overlay.get("market_detail_icon") as TextureRect
	var buy := overlay.get("market_buy_button") as Button
	_check(wallet.text.contains("Casino Tokens"), "prize shop shows the Casino Token balance")
	_check(not buy.disabled and buy.text.contains("Casino Tokens"), "the exact token balance can buy a Pokémon")
	_check(delivery.text.contains("je Bag") and icon.texture != null, "Pokémon shop shows delivery and the species sprite")

	var box := {"id": "dratini-box", "name": "Dratini Box", "useAction": "open_pokemon_prize_box"}
	_check(overlay.call("_bag_item_can_use_from_bag", box) and overlay.call("_bag_item_use_action_label", box) == "Box openen",
		"the Dratini Box can be opened from the Bag")
	_check(not overlay.call("_bag_item_can_assign_to_hotbar", box), "a prize box requires the Bag confirmation")

	for species: String in ["abra", "clefairy", "dratini", "scyther", "pinsir", "porygon", "omanyte", "kabuto", "aerodactyl",
			"lileep", "anorith", "cranidos", "shieldon", "tirtouga", "archen", "tyrunt", "amaura",
			"dracozolt", "arctozolt", "dracovish", "arctovish"]:
		box.id = species + "-box"
		_check(overlay.call("_bag_item_can_use_from_bag", box), "Open %s Box from the Bag" % species)
		var bag_icon: Texture2D = overlay.call("_load_item_icon", species + "-box")
		var home_sprite := PokemonAssets.load_home_sprite(species)
		_check(bag_icon != null and home_sprite != null
			and bag_icon.get_image().get_data() == home_sprite.get_image().get_data(),
			"%s Box uses its Pokémon HOME sprite as its item icon" % species)

	overlay.call("open_market", {
		"id": "celadon_item_prizes",
		"name": "Item Prizes",
		"items": [{
			"itemId": "ability-patch",
			"name": "Ability Patch",
			"category": "medicine",
			"maxPurchaseQuantity": 1,
			"costs": [{"currency": "casino_tokens", "amount": 2000}],
		}],
	})
	_check(buy.disabled and buy.text.contains("Casino Tokens"), "an unaffordable Patch cannot be purchased")
	player_save.set("casino_tokens", original_tokens)


func _check(condition: bool, label: String) -> void:
	if condition:
		return
	failed = true
	push_error(label)
