extends SceneTree

const STORE_SCENE := preload("res://scenes/interface/donator_store_popup.tscn")
const STORE_SCRIPT_PATH := "res://scripts/ui/donator_store_popup.gd"
const INVENTORY_SERVICE_PATH := "res://scripts/services/inventory_service.gd"
const OVERLAY_SCRIPT_PATH := "res://scripts/ui/ui_overlay.gd"

var failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var localization_manager := root.get_node_or_null("LocalizationManager")
	if localization_manager != null:
		localization_manager.set_locale("en")
		await process_frame
	var store := STORE_SCENE.instantiate() as DonatorStorePopup
	root.add_child(store)
	await process_frame

	_check(store != null, "Donator Store scene instantiates")
	if store == null:
		quit(1)
		return

	var source := FileAccess.get_file_as_string(STORE_SCRIPT_PATH)
	var inventory_service_source := FileAccess.get_file_as_string(INVENTORY_SERVICE_PATH)
	var overlay_source := preload("res://tests/fixtures/overlay_source.gd").read()
	_check(
		source.contains('const COSMETIC_FILTER_GROUP_ORDER: Array[String]'),
		"cosmetics define a compact primary filter layer"
	)
	for group_id: String in ["all", "outfits", "items"]:
		_check(source.contains('"%s",' % group_id), "cosmetics include the %s primary filter" % group_id)
	_check(
		source.contains('const COSMETIC_ITEM_CATEGORY_ORDER: Array[String]'),
		"loose cosmetic items define a category dropdown"
	)
	for subcategory_id: String in [
		"body",
		"hair",
		"headgear",
		"face",
		"facegear",
		"top",
		"bottom",
		"shoes",
	]:
		_check(source.contains('"%s",' % subcategory_id), "cosmetics include %s" % subcategory_id)

	for placeholder_id: String in [
		"aurora_outfit",
		"profile_accent_pack",
		"chat_flair_pack",
		"wardrobe_preset_slot",
		"aether_body_style",
		"aurora_hair",
		"aurora_headgear",
		"trailblazer_beard",
		"aurora_facegear",
		"aurora_top",
		"aurora_bottom",
		"aurora_shoes",
	]:
		_check(not source.contains('"id": "%s"' % placeholder_id), "placeholder cosmetic %s is absent" % placeholder_id)
	_check(
		not source.contains('scroll.name = "CosmeticSubcategoryScroll"'),
		"cosmetic filters no longer require horizontal scrolling"
	)
	var add_gems_button := store.find_child("AddGemsButton", true, false) as Button
	_check(add_gems_button != null, "Store exposes the Add Gems portal action")
	if add_gems_button != null:
		_check(
			add_gems_button.visible,
			"Add Gems is visible in the Store"
		)
		_check(add_gems_button.text == "Get Aether Gems", "Store uses the clear Aether Gems call to action")
		_check(add_gems_button.custom_minimum_size.x >= 184 and add_gems_button.icon != null,
			"Aether Gems is a prominent, icon-led header action")
		_check(add_gems_button.focus_mode == Control.FOCUS_ALL,
			"Aether Gems can be opened with keyboard focus")
		var auth_service := root.get_node_or_null("AuthService")
		_check(auth_service != null, "Store shares the authenticated portal service")
		if auth_service != null:
			var previous_session_token := str(auth_service.get("session_token"))
			auth_service.set("session_token", "")
			add_gems_button.emit_signal("pressed")
			await process_frame
			auth_service.set("session_token", previous_session_token)
		_check(not add_gems_button.disabled and not store.portal_launch_in_progress,
			"portal launch failure allows a retry")
		_check(store.add_gems_feedback_label.visible
			and store.add_gems_feedback_label.text == localization_manager.text("ui.store.add_gems_error"),
			"unauthenticated portal launch displays a localized message beside the action")
		store.add_gems_feedback_label.visible = false
	_check(source.contains('auth_service.call("create_account_portal_launch", locale, "gems")'),
		"Add Gems requests the dedicated authenticated Gems destination")
	_check(source.contains("OS.shell_open(str(result.get(\"url\", \"\")))"), "Add Gems opens only the returned portal URL")
	_check(source.contains("if portal_launch_in_progress:") and source.contains("add_gems_button.disabled = true"),
		"repeated clicks cannot request multiple portal launch tickets")
	_check(not source.contains("ko-fi.com") and not source.contains("direct_link_code")
		and not source.contains("KOFI_GEM") and not source.contains("€"),
		"the game Store contains no Ko-fi URL, product mapping, payment flag, or EUR price")
	_check(source.contains("product_grid.columns = 3"), "Store catalog uses three compact product columns")
	_check(
		source.contains("button.custom_minimum_size = Vector2(0, 140)"),
		"product cards use a compact browsing height"
	)
	_check(
		not source.contains("func _create_selection_footer()"),
		"product details and checkout no longer repeat in a separate footer"
	)
	_check(
		store.selection_title_label == store.character_preview_title_label,
		"selection details, preview and checkout share one contextual panel"
	)

	store.call("_select_category", "cosmetics")
	_check(store.cosmetic_subcategory_bar.visible, "cosmetic filters appear inside Cosmetics")
	_check(store.cosmetic_filter_group_buttons.size() == 3, "three compact cosmetic primary filters are built")
	_check(store.cosmetic_gender_control != null, "outfits include an audience filter")
	_check(store.active_cosmetic_filter_group == "outfits" and store.active_cosmetic_gender_filter == "mine",
		"Cosmetics opens on outfits for the current character gender")
	_check(store.cosmetic_item_category_select != null, "loose items use a category dropdown")
	_check(store.cosmetic_item_category_select.item_count == 9, "dropdown includes all eight item types")
	var item_category_popup := store.cosmetic_item_category_select.get_popup()
	_check(item_category_popup.has_theme_stylebox_override("panel"), "item category popup uses Store panel styling")
	_check(item_category_popup.has_theme_stylebox_override("hover"), "item category popup has a styled hover state")
	_check(item_category_popup.has_theme_icon_override("radio_checked"), "item category popup uses a custom selected indicator")
	_check(
		store.cosmetic_item_category_select.has_theme_icon_override("arrow"),
		"item category selector uses a custom dropdown arrow"
	)
	_check(not store.cosmetic_item_category_control.visible, "item category dropdown stays hidden for All")
	store.call("_select_cosmetic_filter_group", "items")
	_check(store.active_cosmetic_filter_group == "items", "Loose Items can become the active primary filter")
	_check(store.cosmetic_item_category_control.visible, "item category dropdown appears for Loose Items")
	_check(
		not store.product_buttons.has("adinho-classic-outfit"),
		"Loose Items excludes complete outfit boxes"
	)
	var hair_category_index := -1
	for index: int in range(store.cosmetic_item_category_select.item_count):
		if str(store.cosmetic_item_category_select.get_item_metadata(index)) == "hair":
			hair_category_index = index
			break
	store.call("_on_cosmetic_item_category_selected", hair_category_index)
	_check(store.active_cosmetic_subcategory == "hair", "dropdown applies the selected loose-item category")
	_check(store.product_buttons.has("adinho-chroma-hair"), "Hair dropdown category lists hair products")
	for item_id: String in [
		"aether-male-chroma-hair-1",
		"aether-male-chroma-hair-2",
		"aether-male-chroma-hair-3",
	]:
		_check(store.product_buttons.has(item_id), "%s is listed for male models" % item_id)
	store.call("_select_cosmetic_filter_group", "all")
	_check(store.product_buttons.has("adinho-classic-outfit"), "All includes complete outfit boxes")
	await _check_shared_cosmetic_gender_filter(store)
	_check(store.catalog_search_input != null, "Gift Store includes a catalog search bar")
	store.call("_on_catalog_search_changed", "adinho chroma beard")
	_check(
		store.product_buttons.size() == 1 and store.product_buttons.has("adinho-chroma-beard"),
		"catalog search filters products in the active category"
	)
	store.call("_select_category", "charms")
	_check(
		store.catalog_search_text == "" and store.catalog_search_input.text == "",
		"changing category clears the previous category's search"
	)
	store.call("_select_category", "cosmetics")

	store.call("_select_cosmetic_subcategory", "face")
	_check(store.active_cosmetic_subcategory == "face", "Face can become the active cosmetic subtab")
	_check(store.product_buttons.has("adinho-chroma-beard"), "grayscale beard is sold separately")
	_check(not store.product_buttons.has("adinho-classic-outfit"), "Face hides the Classic outfit box")

	store.call("_select_cosmetic_subcategory", "outfits")
	_check(store.product_buttons.has("mysterious-outfit"), "Outfits lists the unisex Mysterious Outfit Box")
	store.call("_select_product", "mysterious-outfit")
	var mysterious_item: Dictionary = store.call("_catalog_item", "mysterious-outfit")
	_check(mysterious_item.get("price", 0) == 550, "Mysterious Outfit uses the complete four-item outfit price")
	_check(mysterious_item.get("badge", "") == "4-ITEM BOX", "Mysterious Outfit communicates its four loose contents")
	var mysterious_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(mysterious_preview.get("hair", "") == "", "the full Mysterious hood explicitly hides incompatible hair")
	_check(mysterious_preview.get("facegear", "") == "Mysterious_Mask", "Mysterious preview includes the mask")
	_check(mysterious_preview.get("top", "") == "Mysterious_Shirt", "Mysterious preview includes the shirt and gloves")
	_check(mysterious_preview.get("bottom", "") == "Mysterious_Trousers", "Mysterious preview includes the trousers")
	_check(mysterious_preview.get("shoes", "") == "Mysterious_Shoes", "Mysterious preview includes the shoes")
	_check(store.product_buttons.has("adinho-classic-outfit"), "Outfits lists Adinho Classic as one six-item box")
	_check(store.product_buttons.has("ironfanton-outfit"), "Outfits lists IronFanton as one three-item box")
	store.call("_select_product", "ironfanton-outfit")
	var ironfanton_item: Dictionary = store.call("_catalog_item", "ironfanton-outfit")
	_check(ironfanton_item.get("price", 0) == 550, "IronFanton Outfit uses the three-component set price")
	_check(ironfanton_item.get("badge", "") == "3-ITEM BOX", "IronFanton Outfit communicates its three loose contents")
	var ironfanton_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(ironfanton_preview.get("hair", "") == "IronFanton_Hair", "IronFanton preview includes the hairstyle")
	_check(ironfanton_preview.get("facial_hair", "") == "IronFanton_Beard", "IronFanton preview includes the beard")
	_check(ironfanton_preview.get("top", "") == "IronFanton_Shirt", "IronFanton preview includes the shirt")
	_check(not store.product_buttons.has("aether-blossom-outfit"), "male Trainers initially see their own-gender outfits")
	store.active_cosmetic_gender_filter = "other"
	store.call("_render_products")
	_check(store.product_buttons.has("aether-blossom-outfit"), "male Trainers can switch to browse female-only outfits")
	store.active_cosmetic_gender_filter = "mine"
	store.call("_render_products")
	store.call("_select_product", "aether-blossom-outfit")
	var male_blossom_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(male_blossom_preview.get("gender", "") == "female", "female-only outfits use a female preview model for male Trainers")
	_check(male_blossom_preview.get("hair", "") == "Aether_Blossom_Hair", "cross-model outfit previews render their included hairstyle")
	store.call("_select_product", "adinho-classic-outfit")
	var classic_item: Dictionary = store.call("_catalog_item", "adinho-classic-outfit")
	_check(classic_item.get("name", "") == "Adinho Classic Box", "Classic product is clearly labelled as a box")
	_check(classic_item.get("badge", "") == "6-ITEM BOX", "Classic product communicates its six loose contents")
	var classic_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(classic_preview.get("hair", "") == "Adinho_Hair", "Classic preview includes the hairstyle")
	_check(classic_preview.get("facial_hair", "") == "Adinho_Beard", "Classic preview includes the beard")
	_check(
		classic_preview.get("facial_hair_color", "") == classic_preview.get("hair_color", ""),
		"Classic preview keeps the beard colour equal to the hair"
	)
	_check(classic_preview.get("facegear", "") == "Adinho_Glasses", "Classic preview includes the original glasses")
	_check(classic_preview.get("top", "") == "Adinho_Shirt", "Classic preview includes the original shirt")
	_check(classic_preview.get("bottom", "") == "Adinho_Trousers", "Classic preview includes the trousers")
	_check(classic_preview.get("shoes", "") == "Adinho_Shoes", "Classic preview includes the shoes")
	_check(store.character_preview_palette.visible, "Classic preview exposes its grayscale hair colour")
	_check(store.character_preview_viewport.get_child_count() == 1, "character preview renders the current trainer")
	var preview_visual := store.character_preview_viewport.get_child(0) as Node2D
	_check(
		preview_visual.position.y <= 96.0 and preview_visual.scale.y <= 2.25,
		"preview camera keeps the trainer visible from head to feet"
	)

	store.set_trainer_gender("female")
	_check(store.product_buttons.has("mysterious-outfit"), "unisex Mysterious Outfit stays available for female models")
	_check(not store.product_buttons.has("adinho-classic-outfit"), "female Trainers initially see their own-gender outfits")
	store.active_cosmetic_gender_filter = "other"
	store.call("_render_products")
	_check(store.product_buttons.has("adinho-classic-outfit"), "female Trainers can switch to browse male-only outfits")
	_check(store.product_buttons.has("ironfanton-outfit"), "other-gender filter includes male outfit boxes")
	store.active_cosmetic_gender_filter = "mine"
	store.call("_render_products")
	_check(store.product_buttons.has("aether-blossom-outfit"), "Aether Blossom is listed for compatible female models")
	store.call("_select_product", "aether-blossom-outfit")
	var blossom_item: Dictionary = store.call("_catalog_item", "aether-blossom-outfit")
	_check(blossom_item.get("name", "") == "Aether Blossom Box", "Aether Blossom product is clearly labelled as a box")
	_check(blossom_item.get("badge", "") == "4-ITEM BOX", "Aether Blossom communicates its four loose contents")
	var blossom_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(blossom_preview.get("hair", "") == "Aether_Blossom_Hair", "Aether Blossom preview includes the hairstyle")
	_check(blossom_preview.get("facegear", "") == "Aether_Blossom_Earrings", "Aether Blossom preview includes the earrings")
	_check(blossom_preview.get("top", "") == "Aether_Blossom_Dress", "Aether Blossom preview includes the dress")
	_check(blossom_preview.get("shoes", "") == "Aether_Blossom_Shoes", "Aether Blossom preview includes the shoes")
	_check(store.call("_item_gender_badge", blossom_item) == "FEMALE ONLY", "Aether Blossom cards identify female-only compatibility")
	store.call("_select_character_preview_direction", "up")
	var blossom_preview_visual := store.character_preview_viewport.get_child(0) as Node2D
	var blossom_hair_sprite := blossom_preview_visual.find_child("HairSprite", true, false) as AnimatedSprite2D
	var blossom_earrings_sprite := blossom_preview_visual.find_child("FaceGearSprite", true, false) as AnimatedSprite2D
	_check(
		blossom_earrings_sprite.z_index < blossom_hair_sprite.z_index,
		"Aether Blossom earrings render behind the hair while facing up"
	)
	store.call("_select_character_preview_direction", "down")
	_check(
		blossom_earrings_sprite.z_index > blossom_hair_sprite.z_index,
		"Aether Blossom earrings render in front of the hair while facing down"
	)
	store.call("_select_cosmetic_subcategory", "hair")
	_check(store.product_buttons.has("aether-blossom-chroma-hair"), "Aether Blossom Chroma Hair is sold separately")
	store.call("_select_product", "aether-blossom-chroma-hair")
	var blossom_chroma_hair_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(
		blossom_chroma_hair_preview.get("hair", "") == "Aether_Blossom_Hair_Chroma",
		"Aether Blossom Chroma Hair previews the BlackWhite asset"
	)
	_check(store.character_preview_palette.visible, "Aether Blossom Chroma Hair exposes the colour palette")
	var blossom_chroma_before_invalid: Dictionary = store.call("_current_character_preview_appearance")
	store.call("_on_character_preview_hex_text_changed", "#12zz34")
	var blossom_chroma_after_invalid: Dictionary = store.call("_current_character_preview_appearance")
	_check(
		blossom_chroma_after_invalid.get("hair_color", "")
			== blossom_chroma_before_invalid.get("hair_color", ""),
		"invalid Store preview hex colours are ignored"
	)
	store.call("_on_character_preview_hex_text_changed", "7A46C5")
	var blossom_chroma_custom_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(
		blossom_chroma_custom_preview.get("hair_color", "") == "#7a46c5",
		"Store Chroma preview accepts a custom hex colour"
	)
	for item_id: String in [
		"aether-female-chroma-hair-1",
		"aether-female-chroma-hair-2",
	]:
		_check(store.product_buttons.has(item_id), "%s is listed for female models" % item_id)
	store.call("_select_product", "aether-female-chroma-hair-1")
	var female_hair_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(
		female_hair_preview.get("hair", "") == "Aether_Female_Hair_01",
		"new female Chroma hairstyle renders in the Store preview"
	)
	store.call("_select_cosmetic_subcategory", "facegear")
	_check(store.product_buttons.has("aether-blossom-chroma-earrings"), "Aether Blossom Chroma Earrings are sold separately")
	store.call("_select_cosmetic_subcategory", "shoes")
	_check(store.product_buttons.has("aether-blossom-chroma-shoes"), "Aether Blossom Chroma Shoes are sold separately")
	_check(
		not source.contains("Aether_Blossom_Dress_Chroma"),
		"Aether Blossom Dress has no Chroma Store product"
	)
	store.call("_select_cosmetic_subcategory", "outfits")
	store.set_trainer_gender("male")
	_check(store.product_buttons.has("adinho-classic-outfit"), "Adinho Classic is listed for compatible male models")
	_check(not store.product_buttons.has("aether-blossom-outfit"), "female-only Aether Blossom is filtered from the default male outfit view")
	store.active_cosmetic_gender_filter = "other"
	store.call("_render_products")
	_check(store.product_buttons.has("aether-blossom-outfit"), "female-only Aether Blossom remains accessible from the other-gender filter")
	store.active_cosmetic_gender_filter = "mine"
	store.call("_render_products")
	_check(store.call("_item_gender_badge", classic_item) == "MALE ONLY", "Adinho cards visibly identify male-only compatibility")
	_check(
		store.call("_item_gender_compatibility_note", classic_item) == "Male character models only.",
		"Adinho selection details explain male-only compatibility"
	)
	store.call("_select_product", "adinho-classic-outfit")
	store.call("_select_character_preview_color", "#2b5f64")
	var recolored_classic_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(recolored_classic_preview.get("hair_color", "") == "#2b5f64", "Classic hair and beard colour changes stay inside the Store preview")
	_check(
		recolored_classic_preview.get("facial_hair_color", "") == "#2b5f64",
		"Classic beard follows the selected hair colour"
	)
	_check(store.trainer_appearance.get("hair", "") != "Adinho_Hair", "preview never equips the cosmetic on the saved trainer")
	store.call("_select_character_preview_direction", "up")
	_check(store.character_preview_direction == "up", "preview can show the cosmetic from the back")

	store.call("_select_cosmetic_subcategory", "hair")
	_check(store.product_buttons.has("adinho-chroma-hair"), "grayscale hair is sold separately")
	store.call("_select_product", "adinho-chroma-hair")
	var hair_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(hair_preview.get("hair", "") == "Adinho_Hair", "separate hair product previews the selected hairstyle")
	_check(
		hair_preview.get("top", "") == "Shirt"
			and hair_preview.get("bottom", "") == "Trousers"
			and hair_preview.get("shoes", "") == "Shoes",
		"hair preview keeps the complete starter outfit"
	)

	store.call("_select_cosmetic_subcategory", "body")
	_check(store.product_buttons.has("adinho-chroma-shirt"), "Chroma shirt is listed in the Body tab")

	store.call("_select_cosmetic_subcategory", "top")
	_check(store.product_buttons.has("adinho-chroma-shirt"), "Chroma shirt remains listed in the Top tab")
	store.call("_select_product", "adinho-chroma-shirt")
	store.call("_select_character_preview_color", "#7a46c5")
	var shirt_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(shirt_preview.get("top", "") == "Adinho_Shirt_Chroma", "selected Chroma shirt is the only clothing applied to the preview")
	_check(
		shirt_preview.get("bottom", "") == "Trousers" and shirt_preview.get("shoes", "") == "Shoes",
		"starter bottom and shoes remain while previewing a shirt"
	)
	_check(
		store.call("_selected_purchase_chroma_colors") == {"top": "#7a46c5"},
		"Chroma purchase includes the selected permanent base colour"
	)

	store.call("_select_cosmetic_filter_group", "outfits")
	store.call("_select_product", "adinho-classic-outfit")
	store.call("_select_character_preview_color", "#2b5f64")
	_check(
		store.call("_selected_purchase_chroma_colors")
			== {"hair": "#2b5f64", "facial_hair": "#2b5f64"},
		"outfit box purchase includes base colours for every Chroma component"
	)
	store.call("_select_cosmetic_filter_group", "items")

	store.call("_select_cosmetic_subcategory", "bottom")
	_check(store.product_buttons.has("adinho-chroma-trousers"), "grayscale trousers are sold separately")
	store.call("_select_product", "adinho-chroma-trousers")
	store.call("_select_character_preview_color", "#6b5c91")
	var trousers_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(trousers_preview.get("bottom", "") == "Adinho_Trousers_Chroma", "separate trousers use the Chroma appearance")
	_check(
		trousers_preview.get("top", "") == "Shirt" and trousers_preview.get("shoes", "") == "Shoes",
		"starter top and shoes remain while previewing trousers"
	)
	_check(trousers_preview.get("bottom_color", "") == "#6b5c91", "trousers have an independent preview colour")
	store.call("_select_cosmetic_subcategory", "shoes")
	_check(store.product_buttons.has("adinho-chroma-shoes"), "grayscale shoes are sold separately")
	store.call("_select_product", "adinho-chroma-shoes")
	var shoes_preview: Dictionary = store.call("_current_character_preview_appearance")
	_check(shoes_preview.get("shoes", "") == "Adinho_Shoes_Chroma", "separate shoes replace the starter shoes")
	_check(
		shoes_preview.get("top", "") == "Shirt" and shoes_preview.get("bottom", "") == "Trousers",
		"starter top and bottom remain while previewing shoes"
	)

	var client_target_prices := {
		"aether-blessing-voucher-3-days": 75,
		"aether-blessing-voucher-7-days": 150,
		"aether-blessing-voucher-14-days": 275,
		"aether-blessing-voucher-30-days": 500,
		"thor-outfit": 550,
		"emerald-luchador-outfit": 450,
		"akatsuki-outfit": 450,
		"irelia-outfit": 450,
		"kakashi-outfit": 450,
		"aether-voyager-outfit": 350,
		"rotom-engineer-outfit": 350,
		"celebi-forest-ranger-outfit": 350,
		"lucario-aura-fighter-outfit": 350,
		"relic-explorer-outfit": 350,
		"lugia-sky-captain-outfit": 350,
		"mysterious-outfit": 550,
		"adinho-classic-outfit": 550,
		"aether-blossom-outfit": 550,
		"ironfanton-outfit": 550,
		"aether-blossom-chroma-hair": 100,
		"aether-blossom-chroma-earrings": 100,
		"aether-blossom-chroma-shoes": 75,
		"aether-male-chroma-hair-1": 100,
		"aether-male-chroma-hair-2": 100,
		"aether-male-chroma-hair-3": 100,
		"aether-female-chroma-hair-1": 100,
		"aether-female-chroma-hair-2": 100,
		"adinho-chroma-hair": 100,
		"adinho-chroma-beard": 75,
		"adinho-chroma-glasses": 100,
		"adinho-chroma-shirt": 150,
		"adinho-chroma-trousers": 125,
		"adinho-chroma-shoes": 75,
		"giratina-origin-mount-box": 1000,
		"ho-oh-mount-box": 750,
		"yveltal-mount-box": 1000,
		"miraidon-mount-box": 750,
		"reshiram-mount-box": 750,
		"metagross-mount-box": 750,
		"salamence-mount-box": 750,
		"rayquaza-mount-box": 1000,
		"shadow-lugia-mount-box": 750,
		"mega-alakazam-mount-box": 750,
		"glaceon-mount-box": 500,
		"cobalion-mount-box": 500,
		"primal-kyogre-mount-box": 1000,
		"surf-charm": 350,
		"cut-charm": 250,
		"strength-charm": 300,
		"rock-smash-charm": 250,
		"flash-charm": 200,
		"dive-charm": 350,
		"defog-charm": 250,
		"rain-dance-charm": 250,
		"snowscape-charm": 250,
		"name-change-ticket": 250,
		"gender-chance-ticket": 100,
		"squirtle-guild-emblem-template": 150,
		"charmander-guild-emblem-template": 150,
		"bulbasaur-guild-emblem-template": 150,
		"venusaur-guild-emblem-template": 150,
		"charizard-guild-emblem-template": 150,
		"blastoise-guild-emblem-template": 150,
	}
	for item_id: String in client_target_prices:
		var priced_item: Dictionary = store.call("_catalog_item", item_id)
		_check(not priced_item.is_empty(), "%s exists in the client pricing catalog" % item_id)
		_check(
			int(priced_item.get("price", -1)) == int(client_target_prices[item_id]),
			"%s uses its canonical client preview price" % item_id
		)


	var adventure_outfits: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/male_adventure_outfits.json"))
	store.call("_select_category", "cosmetics")
	store.call("_select_cosmetic_filter_group", "outfits")
	for gender: String in ["male", "female"]:
		store.set_trainer_gender(gender)
		for outfit: Dictionary in adventure_outfits:
			var box_id := str(outfit["slug"]) + "-outfit"
			_check(store.product_buttons.has(box_id), box_id + " appears for " + gender)
			store.call("_select_product", box_id)
			var preview: Dictionary = store.call("_current_character_preview_appearance")
			_check(preview.get("gender") == gender, box_id + " uses the current model")
			for slot: String in outfit["parts"]:
				_check(preview.get(slot) == outfit["parts"][slot], box_id + " previews " + slot)
			_check(not store.character_preview_palette.visible, "fixed outfit has no Chroma selector")
			_check(store.character_preview_note_label.text.contains(localization_manager.text("ui.store.preview.fixed_colours")), "fixed outfit colours are explained")
	store.set_trainer_gender("male")

	store.apply_store_state(
		{"gems": 500},
		{
			"items": [
				{
					"itemId": "mysterious-outfit",
					"genders": ["female", "male"],
					"costs": [{"currency": "gems", "amount": 400}],
				},
				{
					"itemId": "aether-blessing-voucher-3-days",
					"genders": [],
					"costs": [{"currency": "gems", "amount": 75}],
				},
				{
					"itemId": "adinho-chroma-shirt",
					"genders": ["male"],
					"costs": [{"currency": "gems", "amount": 150}],
				},
				{
					"itemId": "aether-blossom-outfit",
					"genders": ["female"],
					"costs": [{"currency": "gems", "amount": 400}],
				},
				{
					"itemId": "squirtle-guild-emblem-template",
					"genders": [],
					"costs": [{"currency": "gems", "amount": 150}],
				},
				{
					"itemId": "charmander-guild-emblem-template",
					"genders": [],
					"costs": [{"currency": "gems", "amount": 150}],
				},
				{
					"itemId": "bulbasaur-guild-emblem-template",
					"genders": [],
					"costs": [{"currency": "gems", "amount": 150}],
				},
				{"itemId": "venusaur-guild-emblem-template", "genders": [], "costs": [{"currency": "gems", "amount": 150}]},
				{"itemId": "charizard-guild-emblem-template", "genders": [], "costs": [{"currency": "gems", "amount": 150}]},
				{"itemId": "blastoise-guild-emblem-template", "genders": [], "costs": [{"currency": "gems", "amount": 150}]},
				{"itemId": "surf-charm", "genders": [], "costs": [{"currency": "gems", "amount": 350}]},
				{"itemId": "cut-charm", "genders": [], "costs": [{"currency": "gems", "amount": 250}]},
				{"itemId": "strength-charm", "genders": [], "costs": [{"currency": "gems", "amount": 300}]},
				{"itemId": "rock-smash-charm", "genders": [], "costs": [{"currency": "gems", "amount": 250}]},
				{"itemId": "flash-charm", "genders": [], "costs": [{"currency": "gems", "amount": 200}]},
				{"itemId": "dive-charm", "genders": [], "costs": [{"currency": "gems", "amount": 350}]},
				{"itemId": "defog-charm", "genders": [], "costs": [{"currency": "gems", "amount": 250}]},
				{"itemId": "rain-dance-charm", "genders": [], "costs": [{"currency": "gems", "amount": 250}]},
				{"itemId": "snowscape-charm", "genders": [], "costs": [{"currency": "gems", "amount": 250}]},
			],
		}
	)
	var mounts_button := store.category_buttons.get("mounts") as Button
	_check(mounts_button != null and not mounts_button.visible, "categories without purchasable items stay hidden")
	store.call("_select_category", "featured")
	_check(store.product_buttons.size() <= 6, "Popular stays limited to six varied products")
	store.call("_select_category", "guilds")
	_check(store.product_buttons.has("squirtle-guild-emblem-template"), "Guilds lists the Squirtle emblem template")
	store.call("_select_product", "squirtle-guild-emblem-template")
	var emblem_template: Dictionary = store.call("_catalog_item", "squirtle-guild-emblem-template")
	var emblem_icon := load("res://assets/items/icons/SQUIRTLEGUILDEMBLEMTEMPLATE.png") as Texture2D
	_check(
		emblem_icon != null and emblem_icon.get_width() == 32 and emblem_icon.get_height() == 32,
		"Squirtle Guild emblem uses a transparent 32 by 32 pixel asset"
	)
	_check(emblem_template.get("icon") == emblem_icon, "Guild emblem Store product uses its template preview")
	_check(store.find_child("GuildEmblemStorePreview", true, false) != null, "Gift Store previews the Guild emblem")
	_check(store.call("_gem_price", "squirtle-guild-emblem-template") == 150, "Guild emblem uses its server Aether Gem price")
	_check(
		str(emblem_template.get("description", "")).contains("Consume")
		and str(emblem_template.get("badge", "")) == "GUILD UNLOCK",
		"Guild emblem Store product explains its consumable Guild unlock"
	)
	_check(
		inventory_service_source.contains('"guild": _dictionary_from_value(body.get("guild", {}))'),
		"inventory service returns the Guild updated by a template"
	)
	var bag_probe: Node = load(OVERLAY_SCRIPT_PATH).new()
	var guild_emblem := {"id": "squirtle-guild-emblem-template", "useAction": "apply_guild_emblem_template"}
	_check(
		overlay_source.contains('"apply_guild_emblem_template"')
		and bag_probe.call("_bag_item_can_use_from_bag", guild_emblem)
		and bag_probe.call("_bag_item_use_action_label", guild_emblem) == localization_manager.call("text", "ui.bag.action.use"),
		"Bag exposes the consumable Guild emblem unlock action"
	)
	bag_probe.free()
	for starter_id: String in [
		"charmander-guild-emblem-template",
		"bulbasaur-guild-emblem-template",
		"venusaur-guild-emblem-template",
		"charizard-guild-emblem-template",
		"blastoise-guild-emblem-template",
	]:
		_check(store.product_buttons.has(starter_id), "Guilds lists %s" % starter_id)
		var starter_template: Dictionary = store.call("_catalog_item", starter_id)
		var starter_icon := starter_template.get("icon") as Texture2D
		_check(
			starter_icon != null
			and starter_icon.get_width() == 32
			and starter_icon.get_height() == 32,
			"%s uses a 32 by 32 pixel asset" % starter_id
		)
		_check(
			store.call("_gem_price", starter_id) == 150,
			"%s uses its server Aether Gem price" % starter_id
		)

	store.call("_select_category", "charms")
	var charm_prices := {
		"surf-charm": 350,
		"cut-charm": 250,
		"strength-charm": 300,
		"rock-smash-charm": 250,
		"flash-charm": 200,
		"dive-charm": 350,
		"defog-charm": 250,
		"rain-dance-charm": 250,
		"snowscape-charm": 250,
	}
	for charm_id: String in charm_prices:
		_check(store.product_buttons.has(charm_id), "%s is listed as an available Charm" % charm_id)
		_check(store.call("_gem_price", charm_id) == charm_prices[charm_id], "%s uses its server Aether Gem price" % charm_id)
	store.call("_select_product", "surf-charm")
	_check(not store.purchase_button.disabled, "server-listed Surf Charm can be purchased")

	store.call("_select_category", "cosmetics")
	store.call("_select_cosmetic_subcategory", "outfits")
	_check(store.product_buttons.has("mysterious-outfit"), "server-listed Mysterious Outfit can be bought by either model")
	store.call("_select_product", "mysterious-outfit")
	_check(store.call("_gem_price", "mysterious-outfit") == 400, "Mysterious Outfit uses its server Aether Gem price")
	_check(not store.purchase_button.disabled, "Mysterious Outfit can be purchased with enough Aether Gems")
	store.call("_select_product", "aether-blossom-outfit")
	_check(not store.purchase_button.disabled, "male Trainers can purchase female-only cosmetics for trading or gifts")
	_check(store.call("_current_character_preview_appearance").get("gender", "") == "female", "purchasable cross-model cosmetics keep their compatible preview model")
	store.call("_select_cosmetic_subcategory", "top")
	store.call("_select_product", "adinho-chroma-shirt")
	_check(not store.purchase_button.disabled, "server-listed cosmetic can be purchased with enough Aether Gems")
	_check(store.selection_price_label.text.contains("150"), "server Aether Gem price overrides the preview catalog price")
	store.set_gem_balance(100)
	_check(store.purchase_button.disabled, "purchase is disabled when the Aether Gem balance is insufficient")

	store.call("_select_category", "membership")
	_check(not store.cosmetic_subcategory_bar.visible, "cosmetic subtabs stay out of other Store categories")
	store.call("_select_product", "aether-blessing-voucher-3-days")
	var blessing_item: Dictionary = store.call("_catalog_item", "aether-blessing-voucher-3-days")
	_check(
		blessing_item.get("name", "") == "Aether Blessing Voucher · 3 Days",
		"temporary supporter benefit is sold as a voucher"
	)
	_check(store.selection_description_label.text.contains("Shiny Pokémon are 5% more likely to appear")
		and store.selection_description_label.text.contains("Half-price travel between regions")
		and store.selection_description_label.text.contains("Two free Aether Anchors")
		and store.selection_description_label.text.contains("5% off NPC shops (not Aether Gems)")
		and store.selection_description_label.text.contains("Optional Blessed chat badge")
		and store.selection_description_label.text.contains("\n• ")
		and store.selection_description_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT,
		"Blessing Voucher details list every current benefit before purchase")
	_check(not store.purchase_button.disabled, "server-listed Blessing Vouchers can be purchased with Aether Gems")
	_check(store.selection_price_label.text.contains("75"), "Blessing Vouchers use their authoritative Aether Gem price")
	_check(store.purchase_button.text.contains("75"), "checkout button includes the authoritative Gem price")
	_check(store.status_label.text.contains("25 remaining"), "checkout previews the remaining Gem balance")
	var blessing_icon_paths := {
		"aether-blessing-voucher-3-days": "res://assets/items/icons/AETHERBLESSINGVOUCHER3DAYS.png",
		"aether-blessing-voucher-7-days": "res://assets/items/icons/AETHERBLESSINGVOUCHER7DAYS.png",
		"aether-blessing-voucher-14-days": "res://assets/items/icons/AETHERBLESSINGVOUCHER14DAYS.png",
		"aether-blessing-voucher-30-days": "res://assets/items/icons/AETHERBLESSINGVOUCHER30DAYS.png",
	}
	var blessing_icons: Array[Texture2D] = []
	for voucher_id: String in blessing_icon_paths:
		var voucher_icon := load(str(blessing_icon_paths[voucher_id])) as Texture2D
		var voucher_item: Dictionary = store.call("_catalog_item", voucher_id)
		_check(
			voucher_icon != null
			and voucher_icon.get_width() == 48
			and voucher_icon.get_height() == 48,
			"%s has a transparent 48x48 pixel-art item icon" % voucher_id
		)
		_check(voucher_item.get("icon") == voucher_icon, "%s uses its own Store icon" % voucher_id)
		blessing_icons.append(voucher_icon)
	_check(
		blessing_icons.size() == 4
		and blessing_icons[0] != blessing_icons[1]
		and blessing_icons[1] != blessing_icons[2]
		and blessing_icons[2] != blessing_icons[3],
		"Blessing durations use four distinct icon resources"
	)
	_check(store.product_buttons.has("patreon-supporter-preview"),
		"Blessings makes the Patreon membership discoverable")
	store.call("_select_product", "patreon-supporter-preview")
	_check(store.selection_description_label.text.contains("All Aether Blessing benefits are included")
		and store.selection_description_label.text.contains("Select a voucher to see them")
		and store.selection_description_label.text.contains("Supporter role and badge")
		and store.selection_description_label.text.contains("Aether Royal outfit box")
		and not store.selection_description_label.text.contains("Shiny Pokémon are 5% more likely")
		and store.selection_description_label.text.contains("\n• ")
		and store.selection_description_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT,
		"Patreon details refer to the vouchers instead of repeating Blessing benefits")
	_check(store.call("_gem_price", "patreon-supporter-preview") == -1
		and store.selection_price_label.text == localization_manager.text("ui.store.patreon.status_unknown")
		and store.status_label.text == localization_manager.text("ui.store.patreon.status_error_hint")
		and store.purchase_button.disabled,
		"failed Patreon account check is explained without becoming an Aether Gem offer")
	var patreon_card := store.product_buttons.get("patreon-supporter-preview") as Button
	var patreon_item: Dictionary = store.call("_catalog_item", "patreon-supporter-preview")
	_check(patreon_item.get("icon") == load("res://assets/ui/patreon_emblem.png"),
		"Patreon Support card retains its pixel-art icon")
	var patreon_appearance: Dictionary = store.call("_current_character_preview_appearance")
	for slot: String in ["top", "bottom", "shoes", "headgear", "cape"]:
		_check(str(patreon_appearance.get(slot, "")).begins_with("AetherRoyal_"),
			"Patreon player preview equips Royal %s" % slot)
	var patreon_visual := store.call("_create_character_preview_visual", patreon_appearance) as Node2D
	_check(patreon_visual.get_node("CapeSprite").visible and patreon_visual.get_node("CapeOverlaySprite").visible,
		"Patreon preview draws the rear cape and shoulder mantle")
	patreon_visual.free()
	var patreon_card_has_coming_later := false
	if patreon_card != null:
		for label_node: Node in patreon_card.find_children("*", "Label", true, false):
			if (label_node as Label).text == localization_manager.text("ui.store.coming_later"):
				patreon_card_has_coming_later = true
	_check(not patreon_card_has_coming_later,
		"existing Patreon membership is no longer labelled Coming Later")
	store.apply_patreon_status({
		"success": true, "available": true, "connected": false,
		"active": false, "manualRole": false, "benefitsEnabled": false,
	})
	_check(store.purchase_button.text == localization_manager.text("ui.store.patreon.connect")
		and not store.purchase_button.disabled
		and store.selection_price_label.text == localization_manager.text("ui.store.patreon.status_not_connected")
		and store.selection_description_label.text.contains("not active yet"),
		"unlinked players can open account linking while disabled benefits remain explicit")
	store.apply_patreon_status({
		"success": true, "available": true, "connected": false,
		"active": false, "manualRole": true, "benefitsEnabled": false,
	})
	_check(store.purchase_button.text == localization_manager.text("ui.store.patreon.connect")
		and store.selection_price_label.text == localization_manager.text("ui.store.patreon.status_manual_role")
		and store.selection_description_label.text.contains("granted this role directly")
		and store.selection_description_label.text.contains("does not verify Patreon membership")
		and store.selection_description_label.text.contains("not active yet"),
		"manual supporter grant is visible without implying a linked or paid membership")
	store.apply_patreon_status({
		"success": true, "available": true, "connected": true,
		"active": false, "manualRole": false, "benefitsEnabled": false,
	})
	_check(store.purchase_button.text == localization_manager.text("ui.store.patreon.view")
		and not store.purchase_button.disabled,
		"linked players without an active tier can view Patreon")
	store.apply_patreon_status({
		"success": true, "available": true, "connected": true,
		"active": false, "manualRole": true, "benefitsEnabled": false,
	})
	_check(store.purchase_button.text == localization_manager.text("ui.store.patreon.view")
		and store.selection_price_label.text == localization_manager.text("ui.store.patreon.status_manual_role")
		and store.selection_description_label.text.contains("does not verify Patreon membership"),
		"linked inactive players still see an independent manual supporter grant")
	store.apply_patreon_status({
		"success": true, "available": true, "connected": true,
		"active": true, "manualRole": false, "benefitsEnabled": false,
	})
	_check(store.purchase_button.text == localization_manager.text("ui.store.patreon.manage")
		and store.selection_price_label.text == localization_manager.text("ui.store.patreon.status_active"),
		"verified members can manage Patreon without claiming disabled benefits")
	store.call("_on_purchase_pressed")
	_check(store.patreon_external_dialog.visible and not store.purchase_in_progress,
		"linked players receive a leave-game confirmation instead of Gem checkout")
	store.patreon_external_dialog.hide()
	store.apply_patreon_status({
		"success": true, "available": true, "connected": true,
		"active": true, "manualRole": true, "benefitsEnabled": false,
	})
	_check(store.purchase_button.text == localization_manager.text("ui.store.patreon.manage")
		and store.selection_price_label.text == localization_manager.text("ui.store.patreon.status_active")
		and store.selection_description_label.text.contains("granted this role directly"),
		"verified members can also see their independent manual grant")
	store.apply_patreon_status({
		"success": true, "available": true, "connected": true,
		"active": true, "manualRole": false, "benefitsEnabled": true,
	})
	_check(not store.selection_description_label.text.contains("not active yet")
		and store.status_label.text == localization_manager.text("ui.store.patreon.status_active"),
		"benefit copy follows the server fulfillment flag")
	store.apply_patreon_status({
		"success": true, "available": false, "connected": false,
		"active": false, "manualRole": false, "benefitsEnabled": false,
	})
	_check(store.purchase_button.disabled, "unavailable linking cannot open Patreon")
	store.call("_on_purchase_pressed")
	_check(not store.purchase_in_progress,
		"Patreon actions cannot start the Aether Gem purchase flow")
	_check(source.contains('auth_service.call("get_patreon_store_status")')
		and source.contains('auth_service.call("create_account_portal_launch", locale, "account")')
		and source.contains('const PATREON_PAGE_URL := "https://www.patreon.com/c/PokeAether"'),
		"Patreon actions use authenticated status, the secure account portal, and a fixed Patreon URL")

	store.call("_select_category", "services")
	_check(store.product_buttons.size() == 2, "Trainer Services contains exactly two tickets")
	_check(store.product_buttons.has("name-change-ticket"), "Name Change Ticket is listed")
	_check(store.product_buttons.has("gender-chance-ticket"), "Gender Chance Ticket is listed")
	_check(not store.product_buttons.has("appearance_reset_ticket"), "Appearance Reset is removed")
	var name_ticket_icon := load("res://assets/items/icons/NAMECHANGETICKET.png") as Texture2D
	var gender_ticket_icon := load("res://assets/items/icons/GENDERCHANCETICKET.png") as Texture2D
	_check(
		name_ticket_icon != null
		and name_ticket_icon.get_width() == 48
		and name_ticket_icon.get_height() == 48,
		"Name Change Ticket has a 48x48 pixel-art item icon"
	)
	_check(
		gender_ticket_icon != null
		and gender_ticket_icon.get_width() == 48
		and gender_ticket_icon.get_height() == 48,
		"Gender Chance Ticket has a 48x48 pixel-art item icon"
	)
	store.apply_store_state({"gems": 0}, {"items": []})
	var blessings_button := store.category_buttons.get("membership") as Button
	_check(blessings_button != null and blessings_button.visible,
		"Patreon information keeps Blessings discoverable without Gem offers")
	store.call("_select_category", "membership")
	_check(store.product_buttons.has("patreon-supporter-preview"),
		"Patreon information stays visible when no vouchers are offered")

	if localization_manager != null:
		for locale: String in ["en", "nl", "pt_BR", "zh_CN"]:
			localization_manager.set_locale(locale)
			await process_frame
			_check(add_gems_button.text == localization_manager.text("ui.store.add_gems"),
				"Aether Gems action is localized for %s" % locale)
			_check(localization_manager.text("ui.store.add_gems_error_open") != "ui.store.add_gems_error_open",
				"browser launch failure is localized for %s" % locale)
			_check(localization_manager.text("ui.store.patreon.status_manual_role") != "ui.store.patreon.status_manual_role"
				and localization_manager.text("ui.store.patreon.manual_grant_note") != "ui.store.patreon.manual_grant_note",
				"manual Patreon grant is localized for %s" % locale)
			_check(localization_manager.text("ui.store.patreon.extras") != "ui.store.patreon.extras"
				and localization_manager.text("ui.store.blessing.voucher_intro") != "ui.store.blessing.voucher_intro"
				and localization_manager.text("ui.store.blessing.benefit.shiny") != "ui.store.blessing.benefit.shiny"
				and localization_manager.text("ui.store.blessing.benefit.travel") != "ui.store.blessing.benefit.travel"
				and localization_manager.text("ui.store.blessing.benefit.anchor") != "ui.store.blessing.benefit.anchor"
				and localization_manager.text("ui.store.blessing.benefit.shops") != "ui.store.blessing.benefit.shops"
				and localization_manager.text("ui.store.blessing.benefit.badge") != "ui.store.blessing.benefit.badge"
				and localization_manager.text("ui.store.patreon.status_unknown") != "ui.store.patreon.status_unknown"
				and localization_manager.text("ui.store.patreon.status_error_hint") != "ui.store.patreon.status_error_hint",
				"Blessing benefit list and Patreon account-check feedback are localized for %s" % locale)
		localization_manager.set_locale("nl")
		await process_frame
		var featured_button := store.category_buttons.get("featured") as Button
		_check(
			featured_button != null and featured_button.text == "Populair",
			"Store categories refresh live in Dutch"
		)
		_check(
			store.catalog_search_input.placeholder_text == "Zoek in Store...",
			"Store search refreshes live in Dutch"
		)
		localization_manager.set_locale("en")
		await process_frame

	store.queue_free()
	quit(1 if failed else 0)


func _choose_cosmetic_gender(store: DonatorStorePopup, filter_id: String) -> void:
	for index in range(store.cosmetic_gender_control.item_count):
		if str(store.cosmetic_gender_control.get_item_metadata(index)) == filter_id:
			store.cosmetic_gender_control.select(index)
			store.cosmetic_gender_control.item_selected.emit(index)
			return
	_check(false, "cosmetic gender option exists: " + filter_id)


func _check_shared_cosmetic_gender_filter(store: DonatorStorePopup) -> void:
	for gender: String in ["male", "female"]:
		store.set_trainer_gender(gender)
		var own_hair := "aether-" + gender + "-chroma-hair-1"
		var other_gender := "female" if gender == "male" else "male"
		var other_hair := "aether-" + other_gender + "-chroma-hair-1"
		for filter_id: String in ["mine", "other", "all"]:
			store.call("_select_cosmetic_subcategory", "hair")
			_choose_cosmetic_gender(store, filter_id)
			_check(store.cosmetic_gender_control.visible, "Hair keeps the gender filter visible")
			_check(store.product_buttons.has(own_hair) == (filter_id != "other"), "%s Hair applies %s to own-gender products" % [gender, filter_id])
			_check(store.product_buttons.has(other_hair) == (filter_id != "mine"), "%s Hair applies %s to other-gender products" % [gender, filter_id])
			store.call("_select_cosmetic_filter_group", "outfits")
			_check(store.active_cosmetic_gender_filter == filter_id, "switching to outfits preserves the gender choice")
			_check(store.product_buttons.has("mysterious-outfit") == (filter_id != "other"), "shared outfits follow the audience filter")
			store.call("_select_cosmetic_filter_group", "items")
			_check(store.active_cosmetic_gender_filter == filter_id and store.cosmetic_gender_control.visible, "switching to loose items preserves the visible gender choice")
			store.call("_select_cosmetic_subcategory", "facegear")
			_check(store.product_buttons.has("adinho-chroma-glasses") == (filter_id != "other"), "unisex loose items stay in My character and All genders")
			_check(not store.product_buttons.has("mysterious-outfit"), "gender filtering keeps outfit boxes out of loose items")
			store.call("_select_cosmetic_filter_group", "all")
			_check(store.active_cosmetic_gender_filter == filter_id and store.cosmetic_gender_control.visible, "All cosmetics preserves the visible gender choice")
			_check(store.product_buttons.has(own_hair) == (filter_id != "other") and store.product_buttons.has(other_hair) == (filter_id != "mine"), "All combines the same audience filter with both product types")
		store.call("_select_cosmetic_subcategory", "hair")
		_choose_cosmetic_gender(store, "mine")
		store.call("_select_product", own_hair)
		_choose_cosmetic_gender(store, "other")
		_check(store.selected_item_id == "" and store.purchase_button.disabled, "changing gender clears stale selection and checkout")
		store.call("_select_product", other_hair)
		_check(store.call("_current_character_preview_appearance").get("gender") == other_gender, "other-gender loose items use a compatible preview model")
		store.call("_on_catalog_search_changed", other_hair)
		_check(store.product_buttons.keys() == [other_hair], "search combines with loose item category and gender")
		store.call("_on_catalog_search_changed", "")

	store.set_trainer_gender("male")
	store.call("_select_cosmetic_subcategory", "hair")
	_choose_cosmetic_gender(store, "mine")
	var previous_loaded := store.store_catalog_loaded
	var previous_genders := store.authoritative_item_genders.duplicate(true)
	store.store_catalog_loaded = true
	store.authoritative_item_genders["aether-male-chroma-hair-1"] = ["female"]
	store.call("_render_products")
	_check(not store.product_buttons.has("aether-male-chroma-hair-1"), "loose item filter respects server gender metadata")
	_choose_cosmetic_gender(store, "other")
	_check(store.product_buttons.has("aether-male-chroma-hair-1"), "server compatibility overrides local audience metadata")
	store.store_catalog_loaded = previous_loaded
	store.authoritative_item_genders = previous_genders

	store.show()
	for locale: String in ["en", "nl", "pt_BR", "zh_CN"]:
		root.get_node("LocalizationManager").set_locale(locale)
		for group_id: String in ["outfits", "items", "all"]:
			store.call("_select_cosmetic_filter_group", group_id)
			await process_frame
			await process_frame
			_check(store.cosmetic_gender_control.get_item_text(2) == root.get_node("LocalizationManager").text("ui.store.cosmetic.gender.all"), "All genders option is localized: " + locale)
			var bar := store.cosmetic_subcategory_bar
			_check(bar.get_combined_minimum_size().x <= bar.get_parent().size.x, "cosmetic controls fit the catalog width: " + locale + " / " + group_id)
			_check(store.cosmetic_item_category_control.visible == (group_id == "items"), "item category visibility stays independent of gender")
	root.get_node("LocalizationManager").set_locale("en")
	store.hide()
	_choose_cosmetic_gender(store, "mine")
	store.call("_select_cosmetic_filter_group", "all")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS %s" % message)
		return

	failed = true
	push_error("FAIL %s" % message)
