extends SceneTree

const APPEARANCE := preload("res://scripts/services/character_appearance_service.gd")
const PLAYER_DATA := preload("res://scripts/data/player_data.gd")
const STORE_SCRIPT_PATH := "res://scripts/ui/donator_store_popup.gd"
const UI_SCRIPT_PATH := "res://scripts/ui/ui_overlay.gd"
const INVENTORY_SERVICE_PATH := "res://scripts/services/inventory_service.gd"
const PLAYER_SCRIPT_PATH := "res://scripts/world/player.gd"

var failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(APPEARANCE.HAIR_COLOR_SWATCHES.size() >= 14, "hair palette offers natural and expressive choices")
	_check(APPEARANCE.CHROMA_COLOR_SWATCHES.size() >= 20, "Chroma palette covers a broad colour range")
	for hairstyle: Dictionary in [
		{"gender": "male", "id": "Aether_Male_Hair_01"},
		{"gender": "male", "id": "Aether_Male_Hair_02"},
		{"gender": "male", "id": "Aether_Male_Hair_03"},
		{"gender": "female", "id": "Aether_Female_Hair_01"},
		{"gender": "female", "id": "Aether_Female_Hair_02"},
	]:
		var hairstyle_id := str(hairstyle.get("id", ""))
		var hairstyle_gender := str(hairstyle.get("gender", ""))
		_check(
			APPEARANCE.get_available_part_ids("hair", hairstyle_gender).has(hairstyle_id),
			"%s is available for %s models" % [hairstyle_id, hairstyle_gender]
		)
		_check(
			APPEARANCE.is_tintable_part("hair", hairstyle_id),
			"%s supports Chroma colours" % hairstyle_id
		)
	for gender: String in ["male", "female"]:
		for mysterious_part: Dictionary in [
			{"category": "facegear", "id": "Mysterious_Mask"},
			{"category": "top", "id": "Mysterious_Shirt"},
			{"category": "bottom", "id": "Mysterious_Trousers"},
			{"category": "shoes", "id": "Mysterious_Shoes"},
		]:
			var category := str(mysterious_part.get("category", ""))
			var part_id := str(mysterious_part.get("id", ""))
			_check(
				APPEARANCE.get_available_part_ids(category, gender).has(part_id),
				"%s is available for %s models" % [part_id, gender]
			)
			var part_frames := APPEARANCE.get_part_frames(category, part_id, gender)
			_check(part_frames != null, "%s renders for %s models" % [part_id, gender])
		for movement_style: String in [
			APPEARANCE.BODY_MOVEMENT_FISH,
			APPEARANCE.BODY_MOVEMENT_RIDE,
		]:
			for mysterious_part: Dictionary in [
				{"category": "top", "id": "Mysterious_Shirt"},
				{"category": "bottom", "id": "Mysterious_Trousers"},
				{"category": "shoes", "id": "Mysterious_Shoes"},
			]:
				var category := str(mysterious_part.get("category", ""))
				var part_id := str(mysterious_part.get("id", ""))
				var movement_texture := APPEARANCE._load_part_texture_for_movement(
					category,
					part_id,
					gender,
					movement_style
				)
				_check(
					movement_texture != null
						and movement_texture.resource_path.ends_with(
							"/%s/%s_%s.png" % [movement_style, part_id, movement_style]
						),
					"%s includes its authored %s pose for %s models"
						% [part_id, movement_style, gender]
				)
	_check(APPEARANCE.SKIN_TONE_SWATCHES.size() >= 13, "skin palette includes Default plus twelve curated tones")
	_check(
		str(APPEARANCE.SKIN_TONE_SWATCHES[0].get("label", "")) == "Default"
			and str(APPEARANCE.SKIN_TONE_SWATCHES[0].get("id", "")) == APPEARANCE.DEFAULT_SKIN_TONE,
		"skin palette exposes the unchanged original body colour"
	)
	_check(
		not APPEARANCE.get_available_body_model_ids("male").has("Gen4_Base_M_Tan")
			and not APPEARANCE.get_available_body_model_ids("male").has("Gen4_Base_M_Dark"),
		"legacy skin-specific bodies are hidden from the body-model selector"
	)
	_check(
		APPEARANCE.resolve_body_model_id("Gen4_Base_M_Tan", "male") == APPEARANCE.DEFAULT_MALE_BODY_ID,
		"legacy tan body resolves to the male base model"
	)
	_check(
		APPEARANCE.resolve_skin_tone("Gen4_Base_M_Tan", "#ffffff", "male") == APPEARANCE.LEGACY_TAN_SKIN_TONE,
		"legacy tan body retains its visual skin tone"
	)
	_check(
		APPEARANCE.resolve_skin_tone("Gen4_Base_M_Dark", "", "male") == APPEARANCE.LEGACY_DARK_SKIN_TONE,
		"legacy dark body retains its visual skin tone"
	)
	for legacy_null_value: String in ["<null>", " NULL ", "none"]:
		_check(
			APPEARANCE.resolve_hair_color(legacy_null_value, "male") == APPEARANCE.DEFAULT_MALE_HAIR_COLOR
				and APPEARANCE.resolve_skin_tone(APPEARANCE.DEFAULT_MALE_BODY_ID, legacy_null_value, "male") == APPEARANCE.DEFAULT_SKIN_TONE
				and APPEARANCE.resolve_eye_color(legacy_null_value, "male") == APPEARANCE.DEFAULT_MALE_EYE_COLOR,
			"legacy null appearance colours normalize consistently: %s" % legacy_null_value
		)
		_check(
			APPEARANCE.deserialize_part_id(legacy_null_value) == "",
			"legacy null appearance part normalizes consistently: %s" % legacy_null_value
		)

	var player_data := PLAYER_DATA.new() as PlayerData
	player_data.gender = "male"
	player_data.apply_appearance_state({
		"body": "Gen4_Base_M_Dark",
		"skin_tone": "#ffffff",
	})
	_check(player_data.appearance_body_id == APPEARANCE.DEFAULT_MALE_BODY_ID, "loaded legacy body migrates to the base model")
	_check(player_data.appearance_skin_tone == APPEARANCE.LEGACY_DARK_SKIN_TONE, "loaded legacy body migrates its skin tone")
	player_data.apply_appearance_state({
		"body": "<null>",
		"hair": "null",
		"headgear": "none",
		"facial_hair": "<NULL>",
		"facegear": " NULL ",
		"top": "NONE",
		"bottom": "<null>",
		"shoes": "null",
		"hair_color": "<null>",
		"skin_tone": "null",
		"eye_color": "none",
		"facegear_color": null,
		"facial_hair_color": "<null>",
		"top_color": "null",
		"bottom_color": "none",
		"shoes_color": "<NULL>",
	})
	var normalized_legacy_appearance := player_data.to_appearance_state()
	_check(
		normalized_legacy_appearance.get("body") == APPEARANCE.DEFAULT_MALE_BODY_ID
			and normalized_legacy_appearance.get("hair") == APPEARANCE.UNEQUIPPED_PART_ID
			and normalized_legacy_appearance.get("headgear") == APPEARANCE.UNEQUIPPED_PART_ID
			and normalized_legacy_appearance.get("facial_hair") == APPEARANCE.UNEQUIPPED_PART_ID
			and normalized_legacy_appearance.get("facegear") == APPEARANCE.UNEQUIPPED_PART_ID
			and normalized_legacy_appearance.get("top") == APPEARANCE.UNEQUIPPED_PART_ID
			and normalized_legacy_appearance.get("bottom") == APPEARANCE.UNEQUIPPED_PART_ID
			and normalized_legacy_appearance.get("shoes") == APPEARANCE.UNEQUIPPED_PART_ID
			and normalized_legacy_appearance.get("hair_color") == APPEARANCE.DEFAULT_MALE_HAIR_COLOR
			and normalized_legacy_appearance.get("skin_tone") == APPEARANCE.DEFAULT_SKIN_TONE
			and normalized_legacy_appearance.get("eye_color") == APPEARANCE.DEFAULT_MALE_EYE_COLOR
			and normalized_legacy_appearance.get("facegear_color") == "#ffffff"
			and normalized_legacy_appearance.get("facial_hair_color") == "#ffffff"
			and normalized_legacy_appearance.get("top_color") == "#ffffff"
			and normalized_legacy_appearance.get("bottom_color") == "#ffffff"
			and normalized_legacy_appearance.get("shoes_color") == "#ffffff",
		"all legacy null appearance values normalize to save-safe defaults"
	)
	player_data.free()

	var shirt_frames := APPEARANCE.get_tinted_part_frames(
		"top",
		"Adinho_Shirt_Chroma",
		"male",
		APPEARANCE.BODY_MOVEMENT_DEFAULT,
		Color("#3f6fb2"),
		true
	)
	_check(shirt_frames != null, "Chroma shirt can be tinted")
	if shirt_frames != null:
		var shirt_image := APPEARANCE._get_texture_image(
			shirt_frames.get_frame_texture(&"idle_down", 0)
		)
		_check(_count_opaque_colours(shirt_image, true) >= 5, "Chroma tint preserves multiple authored shade levels")

	var base_body_frames := APPEARANCE.get_body_frames(APPEARANCE.DEFAULT_MALE_BODY_ID, "male")
	var default_body_frames := APPEARANCE.get_skin_tinted_body_frames(
		APPEARANCE.DEFAULT_MALE_BODY_ID,
		"male",
		APPEARANCE.BODY_MOVEMENT_DEFAULT,
		APPEARANCE.DEFAULT_SKIN_TONE
	)
	var light_body_frames := APPEARANCE.get_skin_tinted_body_frames(
		APPEARANCE.DEFAULT_MALE_BODY_ID,
		"male",
		APPEARANCE.BODY_MOVEMENT_DEFAULT,
		"#f2d2bd"
	)
	var deep_body_frames := APPEARANCE.get_skin_tinted_body_frames(
		APPEARANCE.DEFAULT_MALE_BODY_ID,
		"male",
		APPEARANCE.BODY_MOVEMENT_DEFAULT,
		"#3f271f"
	)
	_check(light_body_frames != null and deep_body_frames != null, "skin-tone body frames render")
	_check(default_body_frames == base_body_frames, "Default skin tone keeps the original body frames unchanged")
	if base_body_frames != null and light_body_frames != null and deep_body_frames != null:
		var base_image := APPEARANCE._get_texture_image(base_body_frames.get_frame_texture(&"idle_down", 0))
		var light_image := APPEARANCE._get_texture_image(light_body_frames.get_frame_texture(&"idle_down", 0))
		var deep_image := APPEARANCE._get_texture_image(deep_body_frames.get_frame_texture(&"idle_down", 0))
		_check(_count_changed_pixels(light_image, deep_image) > 0, "different skin tones create visibly different body pixels")
		_check(_non_skin_pixels_are_preserved(base_image, deep_image), "skin tint preserves outlines and non-skin body details")

	var store_source := FileAccess.get_file_as_string(STORE_SCRIPT_PATH)
	var ui_source := preload("res://tests/fixtures/overlay_source.gd").read()
	var inventory_service_source := FileAccess.get_file_as_string(INVENTORY_SERVICE_PATH)
	var player_source := FileAccess.get_file_as_string(PLAYER_SCRIPT_PATH)
	_check(not store_source.contains("PREVIEW_COLOR_SWATCHES"), "Store preview no longer keeps a divergent local palette")
	_check(store_source.contains("CharacterAppearanceService.CHROMA_COLOR_SWATCHES"), "Store preview uses the shared Chroma palette")
	_check(store_source.contains("ColorPickerButton.new()"), "Store preview includes a custom colour picker")
	_check(
		store_source.contains('"ui.store.search"')
			and store_source.contains("func _item_matches_catalog_search"),
		"Gift Store exposes catalog search"
	)
	_check(
		store_source.contains('character_preview_hex_input.placeholder_text = "#RRGGBB"')
			and store_source.contains("normalize_hex_color_code"),
		"Store Chroma preview accepts validated hex colour codes"
	)
	_check(ui_source.contains("CharacterAppearanceService.SKIN_TONE_SWATCHES"), "customization uses the shared skin palette")
	_check(ui_source.contains('"skin_tone":'), "customization can read and update skin tone")
	_check(ui_source.contains("ColorPickerButton.new()"), "customization includes custom natural trainer colours")
	_check(
		ui_source.contains('{"id": "eyes", "label_key": "ui.appearance.category.eyes"}')
			and ui_source.contains("func _create_trainer_card_eye_appearance_content")
			and ui_source.contains('panel.name = "AppearanceColorPalette_%s" % color_key')
			and not ui_source.contains("NaturalColorsPopup"),
		"Natural colours live in focused Body, Hair, and Eyes views"
	)
	_check(
		ui_source.contains('custom_row.visible = false')
			and ui_source.contains("_on_trainer_card_color_advanced_toggled")
			and ui_source.contains('button.text = "✓" if is_selected else ""'),
		"Color palettes emphasize selection and collapse advanced input"
	)
	_check(
		ui_source.contains('hex_input.placeholder_text = "#RRGGBB"')
			and ui_source.contains("func _on_trainer_card_hex_color_changed"),
		"Trainer Card natural colours accept validated hex colour codes"
	)
	_check(
		not ui_source.contains(
			'_create_trainer_card_color_palette(content_stack, "Chroma Color"'
		)
			and ui_source.contains("func _apply_saved_chroma_color_for_part"),
		"Character Customization no longer edits Chroma colours for free"
	)
	for cosmetic_item_id: String in [
		"mysterious-outfit",
		"mysterious-mask",
		"mysterious-shirt",
		"mysterious-trousers",
		"mysterious-shoes",
		"aether-blossom-outfit",
		"aether-blossom-hair",
		"aether-blossom-earrings",
		"aether-blossom-dress",
		"aether-blossom-shoes",
		"aether-blossom-chroma-hair",
		"aether-blossom-chroma-earrings",
		"aether-blossom-chroma-shoes",
		"aether-male-chroma-hair-1",
		"aether-male-chroma-hair-2",
		"aether-male-chroma-hair-3",
		"aether-female-chroma-hair-1",
		"aether-female-chroma-hair-2",
		"adinho-classic-outfit",
		"adinho-classic-sunglasses",
		"adinho-classic-shirt",
		"adinho-classic-trousers",
		"adinho-classic-shoes",
		"adinho-chroma-hair",
		"adinho-chroma-beard",
		"adinho-chroma-glasses",
		"adinho-chroma-shirt",
		"adinho-chroma-trousers",
		"adinho-chroma-shoes",
	]:
		var icon_gender := (
			"female"
			if cosmetic_item_id.begins_with("aether-blossom")
				or cosmetic_item_id.begins_with("aether-female")
			else "male"
		)
		var cosmetic_icon := APPEARANCE.get_cosmetic_item_icon(cosmetic_item_id, icon_gender)
		_check(cosmetic_icon != null, "%s has a cosmetic thumbnail" % cosmetic_item_id)
		if cosmetic_icon != null:
			var icon_image := cosmetic_icon.get_image()
			_check(
				icon_image.get_width() <= 64 and icon_image.get_height() <= 64,
				"%s icon fits a 64-pixel thumbnail" % cosmetic_item_id
			)
	var battle_shirt_icon := APPEARANCE.get_appearance_part_icon("top", "Shirt", "male")
	_check(
		battle_shirt_icon != null and battle_shirt_icon.get_image().get_height() == 64,
		"wardrobe thumbnails use the Trainer Card battle-art scale when available"
	)
	_check(
		APPEARANCE.get_cosmetic_item_icon("adinho-chroma-shirt", "male")
			== APPEARANCE.get_cosmetic_item_icon("adinho-chroma-shirt", "male"),
		"cosmetic thumbnails are cached"
	)
	_check(
		APPEARANCE.get_cosmetic_item_icon("aether-blossom-outfit", "male")
			== APPEARANCE.get_cosmetic_item_icon("aether-blossom-outfit", "female"),
		"female-only outfit boxes always render their complete compatible-model icon"
	)
	for wardrobe_part: Dictionary in [
		{"category": "top", "id": "Shirt"},
		{"category": "top", "id": "IronFanton_Shirt"},
		{"category": "hair", "id": "IronFanton_Hair"},
	]:
		var wardrobe_icon := APPEARANCE.get_appearance_part_icon(
			str(wardrobe_part.get("category", "")),
			str(wardrobe_part.get("id", "")),
			"male"
		)
		_check(wardrobe_icon != null, "%s has a wardrobe thumbnail" % str(wardrobe_part.get("id", "")))
		if wardrobe_icon != null:
			var wardrobe_image := wardrobe_icon.get_image()
			_check(
				wardrobe_image.get_width() <= 64 and wardrobe_image.get_height() <= 64,
				"wardrobe thumbnails fit a 64-pixel icon"
			)
	var missing_wardrobe_icons: Array[String] = []
	for wardrobe_gender: String in ["male", "female"]:
		for wardrobe_category: String in [
			"hair",
			"headgear",
			"facial_hair",
			"facegear",
			"top",
			"bottom",
			"shoes",
		]:
			for wardrobe_part_id: String in APPEARANCE.get_available_part_ids(
				wardrobe_category,
				wardrobe_gender
			):
				if APPEARANCE.get_appearance_part_icon(
					wardrobe_category,
					wardrobe_part_id,
					wardrobe_gender
				) == null:
					missing_wardrobe_icons.append(
						"%s:%s:%s" % [wardrobe_gender, wardrobe_category, wardrobe_part_id]
					)
	_check(
		missing_wardrobe_icons.is_empty(),
		"every selectable wardrobe cosmetic has a thumbnail: %s" % ", ".join(missing_wardrobe_icons)
	)
	_check(
		APPEARANCE.resolve_cosmetic_icon_gender("male", ["female"]) == "female",
		"gender-specific cosmetic icons use the item's compatible model"
	)
	_check(
		APPEARANCE.resolve_cosmetic_icon_gender("male", ["male", "female"]) == "male",
		"unisex cosmetic icons keep the current trainer model"
	)
	_check(
		store_source.contains("get_store_cosmetic_item_icon(")
			and store_source.contains("_preview_gender_for_item(item)"),
		"Store cards use cosmetic thumbnails for the item's compatible model"
	)
	_check(
		ui_source.contains("_bag_item_icon_gender(item_id)")
			and ui_source.contains("func _bag_item_allowed_genders"),
		"Bag slots render cosmetic icons with the item's compatible gender"
	)
	_check(
		ui_source.contains(
			'use_action in ["unlock_appearance", "open_item_bundle"] and not _bag_item_matches_player_gender(item)'
		)
			and ui_source.contains('LocalizationManager.text("ui.bag.action.model_only"'),
		"Bag disables using incompatible cosmetics and outfit boxes"
	)
	_check(
		inventory_service_source.contains("APPEARANCE_ITEM_RETURN_ENDPOINT")
			and inventory_service_source.contains("func return_appearance_item"),
		"inventory service exposes the wardrobe-to-Bag return action"
	)
	_check(
		player_source.contains(
			'CharacterAppearanceService.get_eyebrows_for_hair(\n'
				+ "\t\t\t\tPlayerSave.appearance_hair_id,"
		),
		"equipping hair refreshes its linked eyebrows on the overworld player"
	)
	_check(
		inventory_service_source.contains('"slotLimit"')
			and inventory_service_source.contains('"slotCounts"')
			and inventory_service_source.contains('"appearanceSlotLimit"')
			and inventory_service_source.contains('"appearanceSlotCounts"'),
		"inventory service preserves authoritative per-slot wardrobe capacity"
	)
	var bag_probe: Node = load(UI_SCRIPT_PATH).new()
	var classic_box := {"id": "adinho-classic-outfit", "useAction": "open_item_bundle"}
	_check(
			inventory_service_source.contains('"grantedItems"')
				and ui_source.contains('use_action == "open_item_bundle"')
				and bag_probe.call("_bag_item_can_use_from_bag", classic_box)
				and bag_probe.call("_bag_item_use_action_label", classic_box) == root.get_node("LocalizationManager").call("text", "ui.bag.action.use"),
		"Bag can open the Classic box and refresh its granted component items"
	)
	bag_probe.free()
	_check(
		ui_source.contains("CharacterAppearanceService.get_appearance_part_icon(")
			and ui_source.contains('part_button.add_theme_constant_override("icon_max_width", 42)'),
		"Character Customization renders real sprite thumbnails in wardrobe options"
	)
	_check(
		ui_source.contains('trainer_card_appearance_unequip_button.name = "AppearanceUnequipButton"')
			and not ui_source.contains('trainer_card_part_buttons["%s:" % normalized_category]'),
		"Character Customization keeps unequip outside the cosmetic item grid"
	)
	_check(
		ui_source.contains('trainer_card_appearance_return_button.name = "AppearanceReturnToBagButton"')
			and ui_source.contains("InventoryService.return_appearance_item(source_item_id)"),
		"Character Customization labels the selected cosmetic return action"
	)
	_check(
		ui_source.contains("const DEFAULT_APPEARANCE_SLOT_LIMIT := 8")
			and ui_source.contains("func _refresh_trainer_card_appearance_capacity_label()")
			and ui_source.contains('"ui.appearance.wardrobe_capacity"'),
		"Character Customization shows the eight-item limit for each cosmetic slot"
	)
	_check(
		not player_source.contains("_apply_face_gear_frame_alignment")
			and not player_source.contains("_get_frame_opaque_center_y"),
		"facegear uses authored walking frames without per-frame pixel alignment"
	)
	_check(
		player_source.contains("_apply_activity_layer_offset(sprite, normalized_category)"),
		"facegear shares the normal cosmetic activity-offset path"
	)

	quit(1 if failed else 0)


func _count_opaque_colours(image: Image, exclude_near_black: bool = false) -> int:
	if image == null:
		return 0
	var colours := {}
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var pixel := image.get_pixel(x, y)
			if pixel.a <= 0.001:
				continue
			if exclude_near_black and _luminance(pixel) <= 0.035:
				continue
			colours[pixel.to_html(false)] = true
	return colours.size()


func _count_changed_pixels(first: Image, second: Image) -> int:
	if first == null or second == null:
		return 0
	var changed := 0
	for y: int in range(mini(first.get_height(), second.get_height())):
		for x: int in range(mini(first.get_width(), second.get_width())):
			if not first.get_pixel(x, y).is_equal_approx(second.get_pixel(x, y)):
				changed += 1
	return changed


func _non_skin_pixels_are_preserved(source: Image, tinted: Image) -> bool:
	if source == null or tinted == null:
		return false
	for y: int in range(mini(source.get_height(), tinted.get_height())):
		for x: int in range(mini(source.get_width(), tinted.get_width())):
			var source_pixel := source.get_pixel(x, y)
			if source_pixel.a <= 0.001 or APPEARANCE._is_skin_palette_pixel(source_pixel):
				continue
			if not source_pixel.is_equal_approx(tinted.get_pixel(x, y)):
				return false
	return true


func _luminance(color: Color) -> float:
	return (color.r * 0.2126) + (color.g * 0.7152) + (color.b * 0.0722)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
		return
	failed = true
	push_error("FAIL %s" % label)
