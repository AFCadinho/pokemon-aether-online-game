extends SceneTree
## Optional SUMMARY_MODEL_CATALOG points to a verified local model catalog.
class OfflineSprites extends "res://scripts/services/web_pokemon_sprite_service.gd":
	func is_available() -> bool:
		return false


class PrizeCounter extends "res://scripts/services/market_service.gd":
	func purchase_item(market_id: String, item_id: String, quantity := 1, _request_id := "") -> Dictionary:
		if market_id != "celadon_item_prizes" or item_id != "skin-charizard-clone" or quantity != 1:
			return {"success": false}
		return {
			"success": true, "wallet": {"casino_tokens": 0},
			"inventory": [{"itemId": item_id, "quantity": 1, "category": "cosmetics",
				"useAction": "equip_pokemon_skin", "tradable": true}],
			"purchase": {"itemId": item_id, "quantity": 1, "totalPrice": 2000, "currency": "casino_tokens"},
		}


var failed := false
var ui
var models := false
var bag := []
var reject := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _run() -> void:
	root.get_node("WebPokemonSpriteService").set_script(OfflineSprites)
	var settings := root.get_node("SettingsManager")
	var catalog := OS.get_environment("SUMMARY_MODEL_CATALOG")
	models = not catalog.is_empty()
	settings.battle_presentation_mode = "3d" if models else "2d"
	settings.battle_3d_catalog_path = catalog
	settings._manual_model_catalog_this_session = true
	var save := root.get_node("PlayerSave")
	var locales := root.get_node("LocalizationManager")
	var old_locale: String = locales.current_locale
	ui = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var index := 0
	for species in ["charizard", "blastoise", "venusaur", "charizard", "pikachu", "mewtwo"]:
		var p := Pokemon.new(species, 50, "leftovers")
		p.owned_pokemon_id = index + 1
		p.shiny = index == 3
		p.types = [["fire", "flying"], ["water"], ["grass", "poison"], ["fire"], ["electric"], ["psychic"]][index]
		p.max_hp = 150
		p.current_hp = 150
		save.party.append(p)
		index += 1
	ui.summary_skin_session.submit = _save_skin
	if not models:
		_check_prize_counter()
		for locale in ["nl", "pt_BR", "zh_CN", "en"]:
			locales.set_locale(locale)
			var locked = _card_tab(5)
			locked.rows["mewtwo-armored"].pressed.emit()
			await process_frame
			_check(locked.action.disabled and locked.selected == "mewtwo-armored", "Preview only until granted")
			_check_choice_fits(locked.rows["mewtwo-armored"], locale)
			ui._hide_pokemon_summary_popup()
			await process_frame
			var lapras := Pokemon.new("lapras", 25, "")
			lapras.owned_pokemon_id = 131
			lapras.skin_item_id = "skin-lapras-silph-crystal"
			var previous = save.party[4]
			save.party[4] = lapras
			var crystal = _card_tab(4)
			await process_frame
			_check(crystal.selected == "lapras-silph-crystal", "Silph gift skin selected")
			_check_choice_fits(crystal.rows["lapras-silph-crystal"], locale)
			ui._hide_pokemon_summary_popup()
			save.party[4] = previous
			await process_frame
	for skin in ["charizard-clone", "blastoise-clone", "venusaur-clone", "mewtwo-armored"]:
		bag.append({"itemId": "skin-" + skin, "category": "cosmetics",
			"quantity": 1, "tradable": true, "useAction": "equip_pokemon_skin"})
	ui.summary_skin_session.set_inventory(bag)
	for slot in [0, 1, 2, 3, 5]:
		if models:
			settings.battle_presentation_mode = "2.5d" if slot == 1 else "3d"
		await _check_card(slot, save.party[slot])
		ui._hide_pokemon_summary_popup()
		await process_frame
	save.party[5].shiny = true
	await _check_card(5, save.party[5])
	ui._hide_pokemon_summary_popup()
	await process_frame
	if not models:
		_check_bag()
		_check_competing_cards()
	locales.set_locale(old_locale)
	ui.queue_free()
	for tick in 10:
		await process_frame
	print("Summary skin checks ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)


func _check_prize_counter() -> void:
	root.get_node("MarketService").set_script(PrizeCounter)
	var save := root.get_node("PlayerSave")
	save.casino_tokens = 2000
	ui.open_market({"id": "celadon_item_prizes", "name": "Item Prizes", "items": [{
		"itemId": "skin-charizard-clone", "name": "Clone Charizard Skin", "category": "cosmetics",
		"maxPurchaseQuantity": 1, "costs": [{"currency": "casino_tokens", "amount": 2000}],
	}]})
	_check(ui.market_detail_icon.texture is AtlasTexture, "Prize counter shows the Clone icon")
	_check(not ui.market_buy_button.disabled and ui.market_quantity_spinbox.max_value == 1, "One skin for 2000 tokens")
	_check(not ui.summary_skin_session.available("charizard-clone"), "Skin starts unowned")
	ui.market_buy_button.pressed.emit()
	_check(save.casino_tokens == 0 and ui.market_buy_button.disabled, "Redeeming spends the exact token balance")
	_check(ui.summary_skin_session.can_change(save.party[0], "charizard-clone"), "Prize can be equipped immediately")
	ui._hide_market_popup()


func _save_skin(pokemon_id: int, item_id: String, previous: String) -> Dictionary:
	var pokemon: Pokemon = root.get_node("PlayerSave").party[pokemon_id - 1]
	_check(ui.summary_skin_session.pending, "Lock other cards until the server responds")
	_check(pokemon.skin_item_id == previous, "Request includes current equipment")
	if reject:
		return {"success": false}
	for row in bag:
		if row.itemId == item_id:
			row.quantity -= 1
		if row.itemId == previous:
			row.quantity += 1
	var items := bag.filter(func(row): return row.quantity > 0)
	pokemon.skin_item_id = item_id
	ui.summary_skin_session.set_inventory(items)
	return {"success": true, "inventory": items}


func _check_bag() -> void:
	var payload := {"species": "charizard", "skinItemId": "skin-charizard-clone"}
	var loaded := PokemonFactory.create_pokemon_from_backend_payload(payload)
	_check(ui.summary_skin_session.equipped(loaded) == "charizard-clone", "Skin restored from party payload")
	ui._open_readonly_pokemon_summary(payload)
	_check(ui._summary_skin_id(loaded) == "charizard-clone", "Read-only Summary respects equipped appearance")
	_check(not ui._can_modify_summary_pokemon(), "Read-only Summary cannot change skins")
	ui._hide_pokemon_summary_popup()
	ui.bag_inventory_items = ui._normalize_bag_inventory_items(bag + [
		{"itemId": "trainer-hat", "category": "cosmetics", "useAction": "unlock_appearance"}])
	ui.bag_inventory_loaded = true
	ui.active_bag_category = "cosmetics"
	ui._refresh_bag_items()
	_check(ui.bag_item_slots.size() == 5, "All cosmetics")
	ui.bag_cosmetic_filters.get_node("trainer").pressed.emit()
	_check(ui.bag_item_slots.size() == 1, "Trainer cosmetics")
	ui.bag_cosmetic_filters.get_node("skins").pressed.emit()
	_check(ui.bag_item_slots.size() == 4, "Skin filter")
	var item: Dictionary = ui.bag_inventory_items[0]
	_check(ItemIconResolver.load_icon(item.id) is AtlasTexture, "Skin icon")
	_check(item.shortDesc.contains("Charizard"), "Localized compatibility hint")
	_check(ui._bag_item_can_use_from_bag(item) and not ui._bag_item_can_assign_to_hotbar(item), "Preview only")
	ui._on_bag_item_selected(item)
	_check(ui.bag_item_use_party_list.get_child_count() == 2, "Two eligible Charizard")
	ui._on_bag_item_use_pokemon_selected(0)
	var tab = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	_check(tab.selected == "charizard-clone" and tab.pokemon.skin_item_id == "", "Bag opens preview")
	reject = true
	tab.action.pressed.emit()
	reject = false
	_check(tab.pokemon.skin_item_id == "" and not tab.action.disabled, "Failed request leaves state intact")
	ui._hide_pokemon_summary_popup()


func _card_tab(slot: int):
	ui._show_pokemon_summary(slot)
	ui.pokemon_summary_tab_buttons.skins.pressed.emit()
	return ui.pokemon_summary_content_stack.get_node("SummarySkins")


func _check_competing_cards() -> void:
	var first = _card_tab(0)
	first.rows["charizard-clone"].pressed.emit()
	first.action.pressed.emit()
	var second = _card_tab(3)
	second.rows["charizard-clone"].pressed.emit()
	_check(second.action.disabled, "Second card can preview but cannot equip the only copy")
	_check(not second.session.can_change(second.pokemon, "charizard-clone"), "One copy")
	_check(not second.session.can_change(second.pokemon, "venusaur-clone"), "Species restriction")
	_card_tab(0).action.pressed.emit()
	second = _card_tab(3)
	_check(not second.action.disabled, "Removing a skin frees the copy on the other open card")
	second.action.pressed.emit()
	_check(_card_tab(0).selected == "" and _card_tab(3).selected == "charizard-clone", "Independent selection")
	ui._hide_pokemon_summary_popup("interactive:owned:1")
	ui._hide_pokemon_summary_popup("interactive:owned:4")
	var empty = _card_tab(4)
	_check(empty.rows.size() == 1 and empty.action.disabled, "Unsupported species has only Original")
	ui._hide_pokemon_summary_popup()


func _check_choice_fits(button: Button, locale: String) -> void:
	var font := button.get_theme_font("font")
	var ink := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size"))
	var status := button.get_node("Status") as Label
	_check(ink.x + 50 < status.size.x - status.get_minimum_size().x, "Choice fits in " + locale + " " + button.text)


func _check_card(slot: int, pokemon: Pokemon) -> void:
	var skin_id := "mewtwo-armored" if pokemon.species == "mewtwo" else pokemon.species + "-clone"
	print("Checking ", skin_id, " slot ", slot)
	var before := pokemon.to_battle_state_dict()
	var locale: String = "en" if slot == 5 else ["nl", "pt_BR", "zh_CN", "en"][slot]
	root.get_node("LocalizationManager").set_locale(locale)
	ui._show_pokemon_summary(slot)
	var popup: PanelContainer = ui.pokemon_summary_popup
	var tabs: Dictionary = ui.pokemon_summary_tab_buttons
	for tick in 4:
		await process_frame
	var info_size := popup.size
	tabs.skins.pressed.emit()
	var tab = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	_check(tab.rows.size() == 2, "Original and one compatible skin")
	tab.rows[skin_id].pressed.emit()
	_check(tab.session.equipped(pokemon).is_empty(), "Selection does not equip")
	for frame in 5:
		await process_frame
	_check(popup.size == info_size, "Fixed card size in " + locale + str(popup.size))
	_check(tab.action.get_global_rect().end.y <= ui.pokemon_summary_content_panel.get_global_rect().end.y, "Visible button")
	_check(tab.walkers.get_child_count() == 4, "Four walking directions")
	_check(tab.rows[skin_id].get_global_rect().end.y <= tab.walkers.get_global_rect().position.y, "Visible rows")
	_check(tabs.skins.get_global_rect().end.x <= popup.get_global_rect().end.x, "Last tab fits")
	for button: Button in tab.rows.values():
		_check_choice_fits(button, locale)
	var expected := preload("res://scripts/services/pokemon_skin_catalog.gd").follower_frames(pokemon, skin_id)
	for cell in tab.walkers.get_children():
		var walk: AnimatedSprite2D = cell.get_child(0)
		var frame := walk.sprite_frames.get_frame_texture(walk.animation, 0) as AtlasTexture
		_check(walk.is_playing() and walk.sprite_frames == expected and frame != null, "Skin follower")
	if models:
		var preview = ui.pokemon_summary_sprite.get_parent().get_node("SummaryModelPreview")
		await _wait_for_preview(preview)
		_check(preview.requested_key.ends_with("@shiny") == pokemon.shiny, "Original variant under the skin")
		_check(not preview.skin_overrides.is_empty(), "Applied mask on " + skin_id)
		if preview.actor != null:
			preview.rotate_by(-55 if pokemon.species != "blastoise" else -270)
			var actor = preview.actor
			preview.play_clip("idle")
			preview.set_zoom(2.0)
			await RenderingServer.frame_post_draw
			var pose = actor.transform
			var armor = preview.skin_overrides[0] if pokemon.species == "mewtwo" and not preview.skin_overrides.is_empty() else null
			tab.rows[""].pressed.emit()
			_check(preview.skin_overrides.is_empty(), "Original restored")
			if pokemon.species == "mewtwo":
				_check(not is_instance_valid(armor), "Switching to Original detaches the armor")
				preview.play_clip("idle")
			tab.rows[skin_id].pressed.emit()
			_check(preview.actor == actor and actor.transform == pose and preview.zoom_factor == 2.0, "Actor and zoom retained")
			await RenderingServer.frame_post_draw
			preview.set_zoom(1.0)
	var output := OS.get_environment("SKIN_CAPTURE")
	if not output.is_empty():
		for tick in 10:
			await process_frame
		RenderingServer.force_draw()
		var area := root.get_final_transform() * popup.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, popup.size)
		var shot := root.get_texture().get_image().get_region(Rect2i(area.grow(3)))
		var file := locale if slot != 5 else ("mewtwo-shiny" if pokemon.shiny else "mewtwo")
		_check(shot.save_png(output.path_join(file + ".png")) == OK, "Save preview")
	tabs.general.pressed.emit()
	await process_frame
	_check(ui._summary_skin_id(pokemon) == "", "Leaving preview cancels selection")
	tabs.skins.pressed.emit()
	tab = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	tab.rows[skin_id].pressed.emit()
	tab.action.pressed.emit()
	await process_frame
	tabs.general.pressed.emit()
	await process_frame
	_check(ui._summary_skin_id(pokemon) == skin_id, "Equipped appearance survives tab switch")
	if models:
		var equipped = ui.pokemon_summary_sprite.get_parent().get_node("SummaryModelPreview")
		_check(equipped.requested_key.ends_with("@shiny") == pokemon.shiny and not equipped.skin_overrides.is_empty(), "Equipped model retains its variant")
	tabs.skins.pressed.emit()
	tab = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	tab.action.pressed.emit()
	await process_frame
	tab = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	_check(tab.selected == "" and tab.session.equipped(pokemon).is_empty(), "Remove restores Original")
	_check(before == pokemon.to_battle_state_dict(), "Battle data unchanged")
	if models:
		var preview = ui.pokemon_summary_sprite.get_parent().get_node("SummaryModelPreview")
		await _wait_for_preview(preview)
		_check(preview.actor != null and preview.skin_overrides.is_empty(), "Original 3D appearance")
		_check(preview.requested_key.ends_with("@shiny") == pokemon.shiny, "Restored shiny identity")


func _wait_for_preview(preview: Control) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while preview.is_loading() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not preview.is_loading(), "Model loaded before timeout")
