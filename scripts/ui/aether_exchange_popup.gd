class_name AetherExchangePopup
extends Panel

signal closed
signal wallet_changed
signal inventory_reloaded
signal pokemon_summary_requested(pokemon_payload: Dictionary)
signal pokemon_hover_requested(pokemon_payload: Dictionary, source_rect: Rect2)
signal pokemon_hover_ended

const UI_BG := Color("#050b14fa")
const UI_RAISED := Color("#081522f5")
const UI_INTERACTIVE := Color("#0b1d30f2")
const UI_BORDER := Color("#355672c0")
const UI_TEXT := Color("#eef5fb")
const UI_MUTED := Color("#91a4b7")
const UI_CYAN := Color("#71e4f3")
const UI_PURPLE := Color("#c694ff")
const UI_GOLD := Color("#f3cf70")
const UI_GREEN := Color("#70d6a1")
const UI_DANGER := Color("#ef7085")
const DROPDOWN_ARROW: Texture2D = preload("res://assets/ui/photo_mode_dropdown_arrow.svg")
const DROPDOWN_RADIO_CHECKED: Texture2D = preload("res://assets/ui/photo_mode_radio_checked.svg")
const DROPDOWN_RADIO_UNCHECKED: Texture2D = preload("res://assets/ui/photo_mode_radio_unchecked.svg")
const SkinCatalog := preload("res://scripts/services/pokemon_skin_catalog.gd")
const ITEM_ICON_RESOLVER := preload("res://scripts/services/item_icon_resolver.gd")
const EXCHANGE_SIZE := Vector2(1040, 660)
const MAX_PRICE := 2_147_483_647
const BROWSE_CARD_MIN_WIDTH := 172.0
const BROWSE_CARD_HEIGHT := 190.0
const BROWSE_GRID_MAX_COLUMNS := 5
const POKEMON_TYPES: Array[String] = [
	"normal", "fire", "water", "electric", "grass", "ice", "fighting", "poison",
	"ground", "flying", "psychic", "bug", "rock", "ghost", "dragon", "dark",
	"steel", "fairy",
]
const POKEMON_NATURES: Array[String] = [
	"hardy", "lonely", "brave", "adamant", "naughty",
	"bold", "docile", "relaxed", "impish", "lax",
	"timid", "hasty", "serious", "jolly", "naive",
	"modest", "mild", "quiet", "bashful", "rash",
	"calm", "gentle", "sassy", "careful", "quirky",
]

var active_tab := "browse"
var active_section := "market"
var asset_filter := "item"
var browse_listings: Array = []
var browse_wishes: Array = []
var wishlist_catalog: Array = []
var my_listings: Array = []
var my_wishes: Array = []
var sellable_items: Array = []
var sellable_pokemon: Array = []
var selected_entry: Dictionary = {}
var selected_kind := ""
var request_busy := false
var wallet_money := 0
var rendered_list_entry_count := 0
var confirmation_action := Callable()
var is_dragging_popup := false
var browse_filters: Dictionary = {
	"item": {
		"min_price": 0,
		"max_price": 0,
		"category": "",
		"sort_by": "newest",
		"sort_direction": "desc",
	},
	"pokemon": {
		"min_price": 0,
		"max_price": 0,
		"min_level": 1,
		"max_level": 100,
		"primary_type": "",
		"secondary_type": "",
		"nature": "",
		"ability": "",
		"shiny": -1,
		"hidden_ability": -1,
		"min_iv_hp": 0,
		"min_iv_atk": 0,
		"min_iv_def": 0,
		"min_iv_spa": 0,
		"min_iv_spd": 0,
		"min_iv_spe": 0,
		"sort_by": "newest",
		"sort_direction": "desc",
	},
}

var title_label: Label
var subtitle_label: Label
var money_label: Label
var tab_buttons: Dictionary = {}
var context_row: HBoxContainer
var context_panel: PanelContainer
var context_title_label: Label
var context_description_label: Label
var context_segment_panel: PanelContainer
var context_buttons: Dictionary = {}
var asset_buttons: Dictionary = {}
var request_item_button: Button
var portfolio_history := false
var detail_panel: Control
var action_bar: PanelContainer
var action_content: HBoxContainer
var status_timer: Timer
var pokemon_hover_active := false
var search_input: LineEdit
var search_timer: Timer
var refresh_button: Button
var advanced_filter_button: Button
var browse_sort_button: OptionButton
var advanced_filter_overlay: ColorRect
var advanced_filter_panel: PanelContainer
var advanced_filter_title: Label
var advanced_filter_fields: Dictionary = {}
var advanced_filter_controls: Dictionary = {}
var advanced_filter_sections: Dictionary = {}
var advanced_filter_apply_button: Button
var advanced_filter_clear_button: Button
var advanced_filter_cancel_button: Button
var list_caption: Label
var list_scroll: ScrollContainer
var list_container: GridContainer
var detail_stack: VBoxContainer
var status_label: Label
var confirmation_overlay: ColorRect
var confirmation_card: PanelContainer
var confirmation_title_label: Label
var confirmation_message_label: Label
var confirmation_confirm_button: Button
var confirmation_cancel_button: Button
var quantity_spin: SpinBox
var price_spin: SpinBox
var total_price_label: Label


func _nature_display(asset: Dictionary) -> String:
	var original := str(asset.get("nature", "—"))
	if asset.get("natureTreatment") != null:
		var manager := get_node_or_null("/root/LocalizationManager")
		var effective := str(asset.get("effectiveNature",original))
		if manager != null:
			return str(manager.call("text", "ui.nature_specialist.details", {"original":original, "effective":effective}))
		return "%s · Treated: %s" % [original, effective]
	return original


func _ready() -> void:
	custom_minimum_size = EXCHANGE_SIZE
	size = EXCHANGE_SIZE
	clip_contents = true
	var window_style := _panel_style(UI_BG, Color("#5d9ebddd"), 14, 2)
	window_style.set_content_margin(SIDE_LEFT, 0.0)
	window_style.set_content_margin(SIDE_TOP, 0.0)
	window_style.set_content_margin(SIDE_RIGHT, 0.0)
	window_style.set_content_margin(SIDE_BOTTOM, 0.0)
	add_theme_stylebox_override("panel", window_style)
	_build_interface()
	_center_in_parent()
	search_timer = Timer.new()
	search_timer.one_shot = true
	search_timer.wait_time = 0.3
	search_timer.timeout.connect(_refresh_search_results)
	add_child(search_timer)
	var localization := get_node_or_null("/root/LocalizationManager")
	if localization != null and not localization.locale_changed.is_connected(_on_locale_changed):
		localization.locale_changed.connect(_on_locale_changed)
	_translate_static_ui()


func _get_minimum_size() -> Vector2:
	# Container children may have different minimum sizes per tab. Returning the
	# window size here prevents those content changes from resizing the popup.
	return EXCHANGE_SIZE


func _input(event: InputEvent) -> void:
	if not visible or not is_dragging_popup:
		return
	var mouse_button := event as InputEventMouseButton
	if mouse_button != null and mouse_button.button_index == MOUSE_BUTTON_LEFT and not mouse_button.pressed:
		is_dragging_popup = false
		get_viewport().set_input_as_handled()
		return
	var mouse_motion := event as InputEventMouseMotion
	if mouse_motion != null:
		position += mouse_motion.relative
		_clamp_to_parent()
		get_viewport().set_input_as_handled()


func open_exchange() -> void:
	visible = true
	size = EXCHANGE_SIZE
	_clamp_to_parent()
	active_tab = "browse"
	active_section = "market"
	_normalize_filter_for_tab()
	confirmation_action = Callable()
	if confirmation_overlay != null:
		confirmation_overlay.visible = false
	if advanced_filter_overlay != null:
		advanced_filter_overlay.visible = false
	if advanced_filter_panel != null:
		advanced_filter_panel.visible = false
	selected_entry.clear()
	selected_kind = ""
	_set_status(_t("ui.exchange.status.loading"), UI_MUTED)
	request_busy = true
	_refresh_controls()
	var portfolio_loaded := await _load_portfolio()
	var browse_loaded := await _load_browse()
	request_busy = false
	_render_current_list()
	_refresh_controls()
	if portfolio_loaded and browse_loaded:
		_set_status("", UI_MUTED)


func close_exchange() -> void:
	if request_busy:
		return
	if confirmation_overlay != null and confirmation_overlay.visible:
		_on_confirmation_cancelled()
		return
	if advanced_filter_panel != null and advanced_filter_panel.visible:
		_hide_advanced_filter_panel()
		return
	is_dragging_popup = false
	_hide_pokemon_hover()
	visible = false
	closed.emit()


func _build_interface() -> void:
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 16)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 11)
	margin.add_child(layout)
	layout.add_child(_build_header())
	layout.add_child(_build_tabs())
	layout.add_child(_build_context_navigation())
	layout.add_child(_build_filters())

	var workspace := HBoxContainer.new()
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.add_theme_constant_override("separation", 12)
	layout.add_child(workspace)
	workspace.add_child(_build_list_panel())
	detail_panel = _build_detail_panel()
	workspace.add_child(detail_panel)
	layout.add_child(_build_action_bar())

	status_label = Label.new()
	status_label.custom_minimum_size = Vector2(0, 24)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.visible = false
	layout.add_child(status_label)
	status_timer = Timer.new()
	status_timer.one_shot = true
	status_timer.wait_time = 5.0
	status_timer.timeout.connect(func() -> void: status_label.visible = false)
	add_child(status_timer)

	_build_confirmation_overlay()
	_build_advanced_filter_panel()


func _build_confirmation_overlay() -> void:
	confirmation_overlay = ColorRect.new()
	confirmation_overlay.name = "ExchangeConfirmationOverlay"
	confirmation_overlay.visible = false
	confirmation_overlay.color = Color("#01050bc9")
	confirmation_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	confirmation_overlay.z_index = 20
	add_child(confirmation_overlay)
	confirmation_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	confirmation_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	confirmation_card = PanelContainer.new()
	confirmation_card.custom_minimum_size = Vector2(540, 210)
	confirmation_card.add_theme_stylebox_override(
		"panel", _panel_style(Color("#071321fc"), Color("#66d7e9e6"), 12, 2)
	)
	center.add_child(confirmation_card)

	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 18)
	confirmation_card.add_child(margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	margin.add_child(stack)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	stack.add_child(header)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(34, 34)
	icon.texture = load("res://assets/ui/aether_exchange_icon.svg")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(icon)

	confirmation_title_label = Label.new()
	confirmation_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirmation_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	confirmation_title_label.add_theme_font_size_override("font_size", 19)
	confirmation_title_label.add_theme_color_override("font_color", UI_TEXT)
	header.add_child(confirmation_title_label)

	var close_button := Button.new()
	close_button.text = "×"
	close_button.tooltip_text = _t("common.close")
	close_button.custom_minimum_size = Vector2(36, 34)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(_on_confirmation_cancelled)
	_apply_button_style(close_button)
	header.add_child(close_button)

	var accent := PanelContainer.new()
	accent.custom_minimum_size = Vector2(0, 2)
	var accent_style := StyleBoxFlat.new()
	accent_style.bg_color = UI_CYAN
	accent_style.set_corner_radius_all(1)
	accent.add_theme_stylebox_override("panel", accent_style)
	stack.add_child(accent)

	confirmation_message_label = Label.new()
	confirmation_message_label.custom_minimum_size = Vector2(0, 54)
	confirmation_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirmation_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	confirmation_message_label.add_theme_font_size_override("font_size", 14)
	confirmation_message_label.add_theme_color_override("font_color", UI_MUTED)
	stack.add_child(confirmation_message_label)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	stack.add_child(actions)

	confirmation_cancel_button = Button.new()
	confirmation_cancel_button.custom_minimum_size = Vector2(120, 38)
	confirmation_cancel_button.pressed.connect(_on_confirmation_cancelled)
	_apply_button_style(confirmation_cancel_button)
	actions.add_child(confirmation_cancel_button)

	confirmation_confirm_button = Button.new()
	confirmation_confirm_button.custom_minimum_size = Vector2(140, 38)
	confirmation_confirm_button.pressed.connect(_on_confirmation_confirmed)
	_apply_primary_button_style(confirmation_confirm_button)
	actions.add_child(confirmation_confirm_button)


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.name = "ExchangeDragHandle"
	header.custom_minimum_size = Vector2(0, 58)
	header.add_theme_constant_override("separation", 12)
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	header.mouse_default_cursor_shape = Control.CURSOR_MOVE
	header.gui_input.connect(_on_drag_handle_gui_input)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(50, 50)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = load("res://assets/ui/aether_exchange_icon.svg")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(icon)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(heading)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 23)
	title_label.add_theme_color_override("font_color", UI_TEXT)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(title_label)
	subtitle_label = Label.new()
	subtitle_label.add_theme_font_size_override("font_size", 11)
	subtitle_label.add_theme_color_override("font_color", UI_MUTED)
	subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(subtitle_label)
	var wallet_panel := PanelContainer.new()
	wallet_panel.custom_minimum_size = Vector2(165, 40)
	wallet_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet_panel.add_theme_stylebox_override("panel", _panel_style(UI_INTERACTIVE, Color.TRANSPARENT, 9, 0))
	header.add_child(wallet_panel)
	money_label = Label.new()
	money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	money_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	money_label.add_theme_font_size_override("font_size", 13)
	money_label.add_theme_color_override("font_color", UI_GOLD)
	money_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet_panel.add_child(money_label)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.custom_minimum_size = Vector2(40, 40)
	close_button.pressed.connect(close_exchange)
	_apply_button_style(close_button)
	header.add_child(close_button)
	return header


func _build_tabs() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for section: String in ["market", "create", "mine"]:
		if section == "mine":
			var spacer := Control.new()
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(spacer)
		var button := Button.new()
		button.custom_minimum_size = Vector2(160, 42)
		button.pressed.connect(_on_section_pressed.bind(section))
		_apply_primary_navigation_style(button)
		row.add_child(button)
		tab_buttons[section] = button
	return row


func _build_context_navigation() -> Control:
	context_panel = PanelContainer.new()
	context_panel.name = "ExchangeContextPanel"
	context_panel.custom_minimum_size = Vector2(0, 52)
	context_panel.add_theme_stylebox_override(
		"panel", _compact_panel_style(Color("#071522cc"), Color("#29465b99"), 10, 1, 14, 5)
	)
	context_row = HBoxContainer.new()
	context_row.add_theme_constant_override("separation", 14)
	context_panel.add_child(context_row)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 2)
	context_row.add_child(copy)
	context_title_label = Label.new()
	context_title_label.add_theme_font_size_override("font_size", 16)
	context_title_label.add_theme_color_override("font_color", UI_TEXT)
	copy.add_child(context_title_label)
	context_description_label = Label.new()
	context_description_label.add_theme_font_size_override("font_size", 10)
	context_description_label.add_theme_color_override("font_color", UI_MUTED)
	copy.add_child(context_description_label)
	context_segment_panel = PanelContainer.new()
	context_segment_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	context_segment_panel.add_theme_stylebox_override(
		"panel", _compact_panel_style(Color("#040b13e8"), Color("#29465b88"), 8, 1, 4, 4)
	)
	context_row.add_child(context_segment_panel)
	var segments := HBoxContainer.new()
	segments.add_theme_constant_override("separation", 3)
	context_segment_panel.add_child(segments)
	for mode: String in ["sell", "wanted", "active", "history", "browse"]:
		var button := Button.new()
		button.custom_minimum_size = Vector2(128, 32)
		button.pressed.connect(_on_context_pressed.bind(mode))
		segments.add_child(button)
		context_buttons[mode] = button
	return context_panel


func _on_context_pressed(mode: String) -> void:
	if request_busy:
		return
	if mode in ["active", "history"]:
		portfolio_history = mode == "history"
		selected_entry.clear()
		selected_kind = ""
		_render_current_list()
		_refresh_controls()
	else:
		await _on_tab_pressed(mode)


func _build_action_bar() -> Control:
	action_bar = PanelContainer.new()
	action_bar.name = "ExchangeActionBar"
	action_bar.custom_minimum_size = Vector2(0, 76)
	action_bar.add_theme_stylebox_override("panel", _panel_style(UI_RAISED, Color.TRANSPARENT, 10, 0))
	action_content = HBoxContainer.new()
	action_content.add_theme_constant_override("separation", 16)
	action_bar.add_child(action_content)
	return action_bar


func _build_filters() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for filter_id: String in ["item", "pokemon"]:
		var button := Button.new()
		button.custom_minimum_size = Vector2(100, 36)
		button.pressed.connect(_on_filter_pressed.bind(filter_id))
		_apply_category_button_style(button)
		row.add_child(button)
		asset_buttons[filter_id] = button
	search_input = LineEdit.new()
	search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_input.custom_minimum_size = Vector2(180, 36)
	search_input.clear_button_enabled = true
	search_input.text_changed.connect(_on_search_changed)
	_apply_line_edit_style(search_input)
	row.add_child(search_input)
	advanced_filter_button = Button.new()
	advanced_filter_button.name = "AdvancedFilterButton"
	advanced_filter_button.custom_minimum_size = Vector2(112, 36)
	advanced_filter_button.pressed.connect(_toggle_advanced_filter_panel)
	_apply_utility_button_style(advanced_filter_button)
	row.add_child(advanced_filter_button)
	browse_sort_button = OptionButton.new()
	browse_sort_button.name = "BrowseSortButton"
	browse_sort_button.custom_minimum_size = Vector2(180, 36)
	for sort_mode: String in [
		"newest_desc", "newest_asc", "price_desc", "price_asc", "level_desc", "level_asc",
	]:
		browse_sort_button.add_item("")
		browse_sort_button.set_item_metadata(browse_sort_button.item_count - 1, sort_mode)
	browse_sort_button.item_selected.connect(_on_browse_sort_selected)
	_apply_filter_option_style(browse_sort_button)
	row.add_child(browse_sort_button)
	refresh_button = Button.new()
	refresh_button.custom_minimum_size = Vector2(38, 36)
	refresh_button.pressed.connect(_refresh_current_tab)
	refresh_button.name = "RefreshButton"
	refresh_button.text = "↻"
	_apply_utility_button_style(refresh_button)
	row.add_child(refresh_button)
	return row


func _build_advanced_filter_panel() -> void:
	advanced_filter_overlay = ColorRect.new()
	advanced_filter_overlay.name = "ExchangeAdvancedFilterOverlay"
	advanced_filter_overlay.visible = false
	advanced_filter_overlay.color = Color("#01050bb8")
	advanced_filter_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	advanced_filter_overlay.z_index = 10
	add_child(advanced_filter_overlay)
	advanced_filter_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	advanced_filter_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	advanced_filter_panel = PanelContainer.new()
	advanced_filter_panel.name = "ExchangeAdvancedFilterPanel"
	advanced_filter_panel.visible = false
	advanced_filter_panel.custom_minimum_size = Vector2(790, 460)
	advanced_filter_panel.add_theme_stylebox_override(
		"panel", _panel_style(Color("#071321fc"), Color("#58cfe2e6"), 11, 2)
	)
	center.add_child(advanced_filter_panel)

	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 14)
	advanced_filter_panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	margin.add_child(stack)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	stack.add_child(header)
	advanced_filter_title = Label.new()
	advanced_filter_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	advanced_filter_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	advanced_filter_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	advanced_filter_title.add_theme_font_size_override("font_size", 17)
	advanced_filter_title.add_theme_color_override("font_color", UI_CYAN)
	header.add_child(advanced_filter_title)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.custom_minimum_size = Vector2(32, 30)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(_hide_advanced_filter_panel)
	_apply_button_style(close_button)
	header.add_child(close_button)

	var market_grid := GridContainer.new()
	market_grid.columns = 2
	market_grid.add_theme_constant_override("h_separation", 18)
	market_grid.add_theme_constant_override("v_separation", 7)
	stack.add_child(market_grid)

	_add_advanced_filter_field(market_grid, "min_price", _new_filter_spin(0, MAX_PRICE, 0), false)
	_add_advanced_filter_field(market_grid, "max_price", _new_filter_spin(0, MAX_PRICE, 0), false)
	_add_advanced_filter_field(market_grid, "category", _new_filter_line_edit(), false, true)
	_add_advanced_filter_field(market_grid, "min_level", _new_filter_spin(1, 100, 1), true)
	_add_advanced_filter_field(market_grid, "max_level", _new_filter_spin(1, 100, 100), true)
	_add_advanced_filter_field(market_grid, "primary_type", _new_filter_option(POKEMON_TYPES), true)
	_add_advanced_filter_field(market_grid, "secondary_type", _new_filter_option(POKEMON_TYPES), true)
	_add_advanced_filter_field(market_grid, "nature", _new_filter_option(POKEMON_NATURES), true)
	_add_advanced_filter_field(market_grid, "ability", _new_filter_line_edit(), true)
	_add_advanced_filter_field(market_grid, "shiny", _new_tristate_filter_option(), true)
	_add_advanced_filter_field(market_grid, "hidden_ability", _new_tristate_filter_option(), true)

	var iv_section := VBoxContainer.new()
	iv_section.add_theme_constant_override("separation", 5)
	stack.add_child(iv_section)
	advanced_filter_sections["ivs"] = iv_section
	var iv_title := Label.new()
	iv_title.name = "AdvancedFilterIvTitle"
	iv_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	iv_title.add_theme_font_size_override("font_size", 12)
	iv_title.add_theme_color_override("font_color", UI_CYAN)
	iv_section.add_child(iv_title)
	var iv_grid := GridContainer.new()
	iv_grid.columns = 3
	iv_grid.add_theme_constant_override("h_separation", 14)
	iv_grid.add_theme_constant_override("v_separation", 6)
	iv_section.add_child(iv_grid)
	for stat_id: String in ["hp", "atk", "def", "spa", "spd", "spe"]:
		_add_advanced_filter_field(
			iv_grid, "min_iv_%s" % stat_id, _new_filter_spin(0, 31, 0), true, false, true
		)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	stack.add_child(actions)
	advanced_filter_clear_button = Button.new()
	advanced_filter_clear_button.custom_minimum_size = Vector2(120, 34)
	advanced_filter_clear_button.pressed.connect(_clear_advanced_filters)
	_apply_button_style(advanced_filter_clear_button)
	actions.add_child(advanced_filter_clear_button)
	advanced_filter_cancel_button = Button.new()
	advanced_filter_cancel_button.custom_minimum_size = Vector2(120, 34)
	advanced_filter_cancel_button.pressed.connect(_hide_advanced_filter_panel)
	_apply_button_style(advanced_filter_cancel_button)
	actions.add_child(advanced_filter_cancel_button)
	advanced_filter_apply_button = Button.new()
	advanced_filter_apply_button.custom_minimum_size = Vector2(140, 34)
	advanced_filter_apply_button.pressed.connect(_apply_advanced_filters)
	_apply_primary_button_style(advanced_filter_apply_button)
	actions.add_child(advanced_filter_apply_button)


func _add_advanced_filter_field(
	parent: Container,
	field_id: String,
	control: Control,
	pokemon_only: bool,
	item_only := false,
	compact := false
) -> void:
	var field := HBoxContainer.new()
	field.custom_minimum_size = Vector2(238 if compact else 368, 34)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.set_meta("pokemon_only", pokemon_only)
	field.set_meta("item_only", item_only)
	field.add_theme_constant_override("separation", 8)
	parent.add_child(field)
	var label := Label.new()
	label.custom_minimum_size = Vector2(54 if compact else 112, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", UI_MUTED)
	field.add_child(label)
	control.custom_minimum_size = Vector2(0, 32)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_child(control)
	advanced_filter_fields[field_id] = {"root": field, "label": label}
	advanced_filter_controls[field_id] = control


func _new_filter_spin(minimum: int, maximum: int, initial: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = 1
	spin.value = initial
	spin.update_on_text_changed = true
	spin.allow_greater = false
	spin.allow_lesser = false
	_apply_line_edit_style(spin.get_line_edit())
	return spin


func _new_filter_line_edit() -> LineEdit:
	var input := LineEdit.new()
	input.clear_button_enabled = true
	_apply_line_edit_style(input)
	return input


func _new_filter_option(values: Array[String], include_any := true) -> OptionButton:
	var option := OptionButton.new()
	if include_any:
		option.add_item(_t("ui.exchange.filters.any"))
		option.set_item_metadata(0, "")
	for value: String in values:
		option.add_item(_humanize_identifier(value))
		option.set_item_metadata(option.item_count - 1, value)
	_apply_filter_option_style(option)
	return option


func _new_tristate_filter_option() -> OptionButton:
	var option := OptionButton.new()
	for value: int in [-1, 1, 0]:
		option.add_item("")
		option.set_item_metadata(option.item_count - 1, value)
	_apply_filter_option_style(option)
	return option


func _apply_filter_option_style(option: OptionButton) -> void:
	_apply_utility_button_style(option)
	option.add_theme_icon_override("arrow", DROPDOWN_ARROW)
	option.add_theme_constant_override("arrow_margin", 10)
	var popup := option.get_popup()
	popup.transparent_bg = true
	popup.borderless = true
	popup.max_size = Vector2i(420, 340)
	popup.add_theme_font_size_override("font_size", 13)
	popup.add_theme_color_override("font_color", UI_TEXT)
	popup.add_theme_color_override("font_hover_color", Color.WHITE)
	popup.add_theme_color_override("font_disabled_color", Color(UI_MUTED, 0.5))
	popup.add_theme_color_override("font_separator_color", UI_CYAN)
	popup.add_theme_color_override("font_outline_color", Color("#02070b"))
	popup.add_theme_constant_override("outline_size", 1)
	popup.add_theme_constant_override("icon_max_width", 14)
	popup.add_theme_constant_override("item_start_padding", 10)
	popup.add_theme_constant_override("item_end_padding", 12)
	popup.add_theme_constant_override("v_separation", 5)
	popup.add_theme_stylebox_override("panel", _filter_dropdown_popup_style())
	popup.add_theme_stylebox_override(
		"hover", _filter_dropdown_item_style(Color("#12344cf7"), UI_CYAN)
	)
	popup.add_theme_stylebox_override(
		"separator", _filter_dropdown_item_style(Color.TRANSPARENT, Color("#31566b88"), 0)
	)
	popup.add_theme_icon_override("radio_checked", DROPDOWN_RADIO_CHECKED)
	popup.add_theme_icon_override("radio_unchecked", DROPDOWN_RADIO_UNCHECKED)
	popup.add_theme_icon_override("radio_checked_disabled", DROPDOWN_RADIO_CHECKED)
	popup.add_theme_icon_override("radio_unchecked_disabled", DROPDOWN_RADIO_UNCHECKED)


func _filter_dropdown_popup_style() -> StyleBoxFlat:
	var style := _filter_dropdown_item_style(Color("#050e18fc"), Color("#4e8caae6"), 9)
	style.content_margin_left = 5
	style.content_margin_top = 6
	style.content_margin_right = 5
	style.content_margin_bottom = 6
	style.shadow_color = Color("#00000099")
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 6)
	return style


func _filter_dropdown_item_style(
	background: Color,
	border: Color,
	radius := 6
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 8
	style.content_margin_top = 5
	style.content_margin_right = 8
	style.content_margin_bottom = 5
	return style


func _build_list_panel() -> Control:
	var panel := PanelContainer.new()
	panel.name = "ExchangeListPanel"
	panel.custom_minimum_size = Vector2(0, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_style(UI_RAISED, Color.TRANSPARENT, 11, 0))
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 12)
	panel.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	var heading := HBoxContainer.new()
	layout.add_child(heading)
	list_caption = Label.new()
	list_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	list_caption.add_theme_font_size_override("font_size", 12)
	list_caption.add_theme_color_override("font_color", UI_MUTED)
	heading.add_child(list_caption)
	request_item_button = Button.new()
	request_item_button.name = "ExchangeRequestItemButton"
	request_item_button.custom_minimum_size = Vector2(150, 32)
	request_item_button.pressed.connect(_on_tab_pressed.bind("wishlist"))
	_apply_button_style(request_item_button)
	heading.add_child(request_item_button)
	list_scroll = ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.resized.connect(_update_list_grid_columns)
	layout.add_child(list_scroll)
	list_container = GridContainer.new()
	list_container.columns = 1
	list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_container.add_theme_constant_override("h_separation", 8)
	list_container.add_theme_constant_override("v_separation", 8)
	list_scroll.add_child(list_container)
	return panel


func _build_detail_panel() -> Control:
	var panel := PanelContainer.new()
	panel.name = "ExchangeDetailPanel"
	panel.custom_minimum_size = Vector2(365, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_style(UI_RAISED, UI_BORDER, 11, 1))
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 15)
	panel.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.name = "ExchangeDetailScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	detail_stack = VBoxContainer.new()
	detail_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_stack.add_theme_constant_override("separation", 10)
	scroll.add_child(detail_stack)
	return panel


func _on_drag_handle_gui_input(event: InputEvent) -> void:
	var mouse_button := event as InputEventMouseButton
	if mouse_button == null or mouse_button.button_index != MOUSE_BUTTON_LEFT:
		return
	is_dragging_popup = mouse_button.pressed
	if is_dragging_popup:
		move_to_front()
	accept_event()


func _clamp_to_parent() -> void:
	var parent_control := get_parent_control()
	if parent_control == null:
		return
	var available := parent_control.size
	var min_x := minf(0.0, available.x - size.x)
	var max_x := maxf(0.0, available.x - size.x)
	var max_y := maxf(0.0, available.y - size.y)
	# If the viewport is shorter than the popup, pin its header to the top so
	# the drag handle and close action always remain reachable.
	position = Vector2(
		clampf(position.x, min_x, max_x),
		clampf(position.y, 0.0, max_y),
	)


func _on_tab_pressed(tab: String) -> void:
	if request_busy or tab == active_tab:
		return
	active_tab = tab
	_hide_pokemon_hover()
	active_section = _section_for_tab(tab)
	_normalize_filter_for_tab()
	_hide_advanced_filter_panel()
	search_timer.stop()
	search_input.text = ""
	list_scroll.scroll_vertical = 0
	selected_entry.clear()
	selected_kind = ""
	match active_tab:
		"browse":
			await _refresh_browse()
		"wanted":
			await _refresh_wishes()
		"wishlist":
			await _refresh_wishlist_catalog()
		_:
			_render_current_list()
	_refresh_controls()


func _on_section_pressed(section: String) -> void:
	if request_busy:
		return
	active_section = section
	match section:
		"market":
			await _on_tab_pressed("browse")
		"create":
			await _on_tab_pressed("sell")
		_:
			await _on_tab_pressed("mine")


func _on_filter_pressed(filter_id: String) -> void:
	if request_busy or filter_id == asset_filter or (active_tab == "sell" and filter_id.is_empty()):
		return
	asset_filter = filter_id
	if advanced_filter_panel != null and advanced_filter_panel.visible:
		_refresh_advanced_filter_panel()
		_sync_advanced_filter_controls()
	selected_entry.clear()
	selected_kind = ""
	if active_tab == "browse":
		await _refresh_browse()
	else:
		_render_current_list()
	_refresh_controls()


func _on_browse_sort_selected(index: int) -> void:
	if request_busy or active_tab != "browse" or browse_sort_button == null:
		return
	var sort_mode := str(browse_sort_button.get_item_metadata(index))
	if not _apply_browse_sort_mode(sort_mode):
		_refresh_browse_sort_button()
		return
	selected_entry.clear()
	selected_kind = ""
	await _refresh_browse()


func _apply_browse_sort_mode(sort_mode: String) -> bool:
	var sort_by := ""
	var sort_direction := ""
	match sort_mode:
		"newest_desc":
			sort_by = "newest"
			sort_direction = "desc"
		"newest_asc":
			sort_by = "newest"
			sort_direction = "asc"
		"price_desc":
			sort_by = "price"
			sort_direction = "desc"
		"price_asc":
			sort_by = "price"
			sort_direction = "asc"
		"level_desc", "level_asc":
			if asset_filter != "pokemon":
				return false
			sort_by = "level"
			sort_direction = "desc" if sort_mode.ends_with("_desc") else "asc"
		_:
			return false
	var state := _current_browse_filter_state().duplicate(true)
	state["sort_by"] = sort_by
	state["sort_direction"] = sort_direction
	browse_filters[asset_filter] = state
	return true


func _refresh_browse_sort_button() -> void:
	if browse_sort_button == null:
		return
	var state := _current_browse_filter_state()
	var selected_mode := "%s_%s" % [
		str(state.get("sort_by", "newest")),
		str(state.get("sort_direction", "desc")),
	]
	var selected_index := 0
	for index in range(browse_sort_button.item_count):
		var sort_mode := str(browse_sort_button.get_item_metadata(index))
		browse_sort_button.set_item_text(index, _t("ui.exchange.sort.%s" % sort_mode))
		browse_sort_button.set_item_disabled(index, asset_filter == "item" and sort_mode.begins_with("level_"))
		if sort_mode == selected_mode:
			selected_index = index
	browse_sort_button.select(selected_index)


func _on_search_changed(_value: String) -> void:
	if active_tab in ["browse", "wanted", "wishlist"]:
		search_timer.start()
	else:
		_render_current_list()


func _refresh_search_results() -> void:
	match active_tab:
		"browse":
			await _refresh_browse()
		"wanted":
			await _refresh_wishes()
		"wishlist":
			await _refresh_wishlist_catalog()


func _toggle_advanced_filter_panel() -> void:
	if request_busy or active_tab != "browse":
		return
	var show_panel := not advanced_filter_panel.visible
	_hide_pokemon_hover()
	advanced_filter_overlay.visible = show_panel
	advanced_filter_panel.visible = show_panel
	if show_panel:
		_refresh_advanced_filter_panel()
		_sync_advanced_filter_controls()
		advanced_filter_overlay.move_to_front()
	_refresh_controls()


func _hide_advanced_filter_panel() -> void:
	if advanced_filter_overlay != null:
		advanced_filter_overlay.visible = false
	if advanced_filter_panel != null:
		advanced_filter_panel.visible = false
	_refresh_controls()


func _refresh_advanced_filter_panel() -> void:
	if advanced_filter_panel == null:
		return
	var is_pokemon := asset_filter == "pokemon"
	advanced_filter_panel.custom_minimum_size = Vector2(790, 460) if is_pokemon else Vector2(700, 230)
	advanced_filter_title.text = _t(
		"ui.exchange.filters.title_pokemon" if is_pokemon else "ui.exchange.filters.title_item"
	)
	for field_id_value: Variant in advanced_filter_fields:
		var field_id := str(field_id_value)
		var field_data := _dictionary(advanced_filter_fields.get(field_id))
		var root := field_data.get("root") as Control
		if root != null:
			root.visible = (
				(not bool(root.get_meta("pokemon_only", false)) or is_pokemon)
				and (not bool(root.get_meta("item_only", false)) or not is_pokemon)
			)
		var label := field_data.get("label") as Label
		if label != null:
			label.text = _t("ui.exchange.filters.%s" % field_id)
	var category_input := advanced_filter_controls.get("category") as LineEdit
	if category_input != null:
		category_input.placeholder_text = _t("ui.exchange.filters.category_hint")
	var ability_input := advanced_filter_controls.get("ability") as LineEdit
	if ability_input != null:
		ability_input.placeholder_text = _t("ui.exchange.filters.ability_hint")
	var iv_section := advanced_filter_sections.get("ivs") as VBoxContainer
	if iv_section != null:
		iv_section.visible = is_pokemon
		var iv_title := iv_section.get_node_or_null("AdvancedFilterIvTitle") as Label
		if iv_title != null:
			iv_title.text = _t("ui.exchange.filters.iv_section")
	_refresh_filter_option_labels()
	advanced_filter_clear_button.text = _t("ui.exchange.filters.clear")
	advanced_filter_cancel_button.text = _t("ui.exchange.filters.cancel")
	advanced_filter_apply_button.text = _t("ui.exchange.filters.apply")


func _refresh_filter_option_labels() -> void:
	for field_id: String in ["primary_type", "secondary_type", "nature"]:
		var option := advanced_filter_controls.get(field_id) as OptionButton
		if option == null:
			continue
		for index in range(option.item_count):
			var value := str(option.get_item_metadata(index))
			option.set_item_text(
				index,
				_t("ui.exchange.filters.any") if value.is_empty() else _humanize_identifier(value),
			)
	for field_id: String in ["shiny", "hidden_ability"]:
		var option := advanced_filter_controls.get(field_id) as OptionButton
		if option == null:
			continue
		for index in range(option.item_count):
			var value := int(option.get_item_metadata(index))
			var key := "any" if value < 0 else ("yes" if value == 1 else "no")
			option.set_item_text(index, _t("ui.exchange.filters.%s" % key))
func _sync_advanced_filter_controls(state_override: Dictionary = {}) -> void:
	var state := state_override if not state_override.is_empty() else _current_browse_filter_state()
	for field_id: String in [
		"min_price", "max_price", "min_level", "max_level",
		"min_iv_hp", "min_iv_atk", "min_iv_def", "min_iv_spa", "min_iv_spd", "min_iv_spe",
	]:
		var spin := advanced_filter_controls.get(field_id) as SpinBox
		if spin != null:
			spin.value = int(state.get(field_id, 0))
	for field_id: String in ["category", "ability"]:
		var input := advanced_filter_controls.get(field_id) as LineEdit
		if input != null:
			input.text = str(state.get(field_id, ""))
	_select_filter_option("primary_type", str(state.get("primary_type", "")))
	_select_filter_option("secondary_type", str(state.get("secondary_type", "")))
	_select_filter_option("nature", str(state.get("nature", "")))
	_select_filter_option("shiny", int(state.get("shiny", -1)))
	_select_filter_option("hidden_ability", int(state.get("hidden_ability", -1)))


func _select_filter_option(field_id: String, value: Variant) -> void:
	var option := advanced_filter_controls.get(field_id) as OptionButton
	if option == null:
		return
	for index in range(option.item_count):
		if option.get_item_metadata(index) == value:
			option.select(index)
			return
	option.select(0)


func _read_advanced_filter_controls(commit_state := true) -> Dictionary:
	var state := _current_browse_filter_state().duplicate(true)
	for field_id: String in [
		"min_price", "max_price", "min_level", "max_level",
		"min_iv_hp", "min_iv_atk", "min_iv_def", "min_iv_spa", "min_iv_spd", "min_iv_spe",
	]:
		var spin := advanced_filter_controls.get(field_id) as SpinBox
		if spin != null:
			state[field_id] = int(spin.value)
	for field_id: String in ["category", "ability"]:
		var input := advanced_filter_controls.get(field_id) as LineEdit
		if input != null:
			state[field_id] = input.text.strip_edges()
	for field_id: String in ["primary_type", "secondary_type", "nature", "shiny", "hidden_ability"]:
		var option := advanced_filter_controls.get(field_id) as OptionButton
		if option != null:
			state[field_id] = option.get_item_metadata(option.selected)
	if commit_state:
		browse_filters[asset_filter] = state
	return state


func _apply_advanced_filters() -> void:
	if request_busy or active_tab != "browse":
		return
	var state := _read_advanced_filter_controls(false)
	var min_price := int(state.get("min_price", 0))
	var max_price := int(state.get("max_price", 0))
	if min_price > 0 and max_price > 0 and min_price > max_price:
		_set_status(_t("ui.exchange.filters.price_range_error"), UI_DANGER)
		return
	if asset_filter == "pokemon" and int(state.get("min_level", 1)) > int(state.get("max_level", 100)):
		_set_status(_t("ui.exchange.filters.level_range_error"), UI_DANGER)
		return
	browse_filters[asset_filter] = state
	_hide_advanced_filter_panel()
	await _refresh_browse()


func _clear_advanced_filters() -> void:
	if request_busy or active_tab != "browse":
		return
	_sync_advanced_filter_controls(_default_browse_filter_state(asset_filter))


func _default_browse_filter_state(filter_id: String) -> Dictionary:
	if filter_id == "pokemon":
		return {
			"min_price": 0, "max_price": 0, "min_level": 1, "max_level": 100,
			"primary_type": "", "secondary_type": "", "nature": "", "ability": "", "shiny": -1,
			"hidden_ability": -1,
			"min_iv_hp": 0, "min_iv_atk": 0, "min_iv_def": 0,
			"min_iv_spa": 0, "min_iv_spd": 0, "min_iv_spe": 0,
			"sort_by": "newest", "sort_direction": "desc",
		}
	return {
		"min_price": 0, "max_price": 0, "category": "",
		"sort_by": "newest", "sort_direction": "desc",
	}


func _current_browse_filter_state() -> Dictionary:
	if not browse_filters.has(asset_filter):
		browse_filters[asset_filter] = _default_browse_filter_state(asset_filter)
	return _dictionary(browse_filters.get(asset_filter))


func _current_browse_filter_params() -> Dictionary:
	var state := _current_browse_filter_state()
	var params: Dictionary = {}
	var min_price := int(state.get("min_price", 0))
	var max_price := int(state.get("max_price", 0))
	if min_price > 0:
		params["minPrice"] = min_price
	if max_price > 0:
		params["maxPrice"] = max_price
	var sort_by := str(state.get("sort_by", "")).strip_edges()
	if not sort_by.is_empty():
		params["sortBy"] = sort_by
		params["sortDirection"] = str(state.get("sort_direction", "asc"))
	if asset_filter == "item":
		var category := str(state.get("category", "")).strip_edges()
		if not category.is_empty():
			params["itemCategory"] = category
		return params
	var min_level := int(state.get("min_level", 1))
	var max_level := int(state.get("max_level", 100))
	if min_level > 1:
		params["minLevel"] = min_level
	if max_level < 100:
		params["maxLevel"] = max_level
	for field_id: String in ["nature", "ability"]:
		var value := str(state.get(field_id, "")).strip_edges()
		if not value.is_empty():
			params[field_id] = value
	var type_param_by_field := {
		"primary_type": "primaryType",
		"secondary_type": "secondaryType",
	}
	for field_id: String in type_param_by_field:
		var type_value := str(state.get(field_id, "")).strip_edges()
		if not type_value.is_empty():
			params[str(type_param_by_field.get(field_id))] = type_value
	var shiny := int(state.get("shiny", -1))
	if shiny >= 0:
		params["shiny"] = shiny == 1
	var hidden_ability := int(state.get("hidden_ability", -1))
	if hidden_ability >= 0:
		params["hiddenAbility"] = hidden_ability == 1
	var iv_param_by_stat := {
		"hp": "minHpIv", "atk": "minAtkIv", "def": "minDefIv",
		"spa": "minSpAtkIv", "spd": "minSpDefIv", "spe": "minSpeedIv",
	}
	for stat_id: String in iv_param_by_stat:
		var minimum_iv := int(state.get("min_iv_%s" % stat_id, 0))
		if minimum_iv > 0:
			params[str(iv_param_by_stat.get(stat_id))] = minimum_iv
	return params


func _active_advanced_filter_count() -> int:
	var params := _current_browse_filter_params()
	var filter_count := params.size()
	if params.has("sortBy"):
		filter_count -= 1
	if params.has("sortDirection"):
		filter_count -= 1
	return maxi(filter_count, 0)


func _refresh_current_tab() -> void:
	if request_busy:
		return
	request_busy = true
	_refresh_controls()
	var refreshed: bool
	match active_tab:
		"browse":
			refreshed = await _load_browse()
		"wanted":
			refreshed = await _load_wishes()
		"wishlist":
			refreshed = await _load_wishlist_catalog()
		_:
			refreshed = await _load_portfolio()
	request_busy = false
	_render_current_list()
	_refresh_controls()
	if refreshed:
		_set_status(_t("ui.exchange.status.updated"), UI_GREEN)


func _refresh_browse() -> void:
	if request_busy or active_tab != "browse":
		return
	request_busy = true
	_refresh_controls()
	await _load_browse()
	request_busy = false
	_render_current_list()
	_refresh_controls()


func _refresh_wishes() -> void:
	if request_busy or active_tab != "wanted":
		return
	request_busy = true
	_refresh_controls()
	await _load_wishes()
	request_busy = false
	_render_current_list()
	_refresh_controls()


func _refresh_wishlist_catalog() -> void:
	if request_busy or active_tab != "wishlist":
		return
	request_busy = true
	_refresh_controls()
	await _load_wishlist_catalog()
	request_busy = false
	_render_current_list()
	_refresh_controls()


func _server_search_query() -> String:
	var query := search_input.text.strip_edges() if search_input != null else ""
	if query.is_empty() or (active_tab == "browse" and asset_filter == "pokemon"):
		return query
	# Listings and wishes index the stable item ID and the English item name.
	var items := get_node_or_null("/root/ItemLocalization")
	if items != null:
		for skin: Dictionary in SkinCatalog.SKINS.values():
			var item_id: String = skin.item_id
			if query.nocasecmp_to(str(items.call("display_name", item_id))) == 0:
				return item_id
	return query


func _load_browse() -> bool:
	var service := get_node_or_null("/root/AetherExchangeService")
	var result: Dictionary = (
		await service.call(
			"load_listings",
			asset_filter,
			_server_search_query(),
			50,
			0,
			_current_browse_filter_params(),
		)
		if service != null
		else {"success": false, "error": _t("ui.exchange.error.load")}
	)
	if not bool(result.get("success", false)):
		browse_listings.clear()
		_set_status(str(result.get("error", _t("ui.exchange.error.load"))), UI_DANGER)
		return false
	browse_listings = _array(result.get("listings", [])).duplicate(true)
	return true


func _load_wishes() -> bool:
	var service := get_node_or_null("/root/AetherExchangeService")
	var result: Dictionary = (
		await service.call(
			"load_wishes",
			_server_search_query(),
			50,
			0,
		)
		if service != null
		else {"success": false, "error": _t("ui.exchange.error.load")}
	)
	if not bool(result.get("success", false)):
		browse_wishes.clear()
		_set_status(str(result.get("error", _t("ui.exchange.error.load"))), UI_DANGER)
		return false
	browse_wishes = _array(result.get("wishes", [])).duplicate(true)
	return true


func _load_wishlist_catalog() -> bool:
	var service := get_node_or_null("/root/AetherExchangeService")
	var result: Dictionary = (
		await service.call(
			"load_wishlist_catalog",
			_server_search_query(),
			50,
			0,
		)
		if service != null
		else {"success": false, "error": _t("ui.exchange.error.load")}
	)
	if not bool(result.get("success", false)):
		wishlist_catalog.clear()
		_set_status(str(result.get("error", _t("ui.exchange.error.load"))), UI_DANGER)
		return false
	wishlist_catalog = _array(result.get("items", [])).duplicate(true)
	return true


func _load_portfolio() -> bool:
	var service := get_node_or_null("/root/AetherExchangeService")
	var result: Dictionary = (
		await service.call("load_portfolio")
		if service != null
		else {"success": false, "error": _t("ui.exchange.error.load")}
	)
	if not bool(result.get("success", false)):
		my_listings.clear()
		my_wishes.clear()
		sellable_items.clear()
		sellable_pokemon.clear()
		_set_status(str(result.get("error", _t("ui.exchange.error.load"))), UI_DANGER)
		return false
	my_listings = _array(result.get("listings", [])).duplicate(true)
	my_wishes = _array(result.get("wishes", [])).duplicate(true)
	sellable_items = _array(result.get("sellableItems", [])).duplicate(true)
	sellable_pokemon = _array(result.get("sellablePokemon", [])).duplicate(true)
	wallet_money = maxi(int(_dictionary(result.get("wallet", {})).get("money", 0)), 0)
	_refresh_money()
	return true


func _render_current_list() -> void:
	_hide_pokemon_hover()
	_clear_children(list_container)
	var entries: Array = []
	var kind := "listing"
	match active_tab:
		"wanted":
			kind = "wish"
			entries = browse_wishes
		"wishlist":
			kind = "wish_catalog"
			entries = wishlist_catalog
		"sell":
			kind = "sell"
			if asset_filter != "pokemon":
				entries.append_array(sellable_items)
			if asset_filter != "item":
				entries.append_array(sellable_pokemon)
		"mine":
			for value: Variant in my_listings:
				var listing := _dictionary(value).duplicate(true)
				listing["_exchangeKind"] = "listing"
				if str(listing.get("assetType", "")) == asset_filter:
					entries.append(listing)
			if asset_filter == "item":
				for value: Variant in my_wishes:
					var wish := _dictionary(value).duplicate(true)
					wish["_exchangeKind"] = "wish"
					entries.append(wish)
			entries = entries.filter(func(value: Variant) -> bool:
				return (str(_dictionary(value).get("status", "active")) != "active") == portfolio_history
			)
		_:
			entries = browse_listings

	var query := search_input.text.strip_edges().to_lower()
	if active_tab != "browse" and not query.is_empty():
		entries = entries.filter(func(value: Variant) -> bool:
			var entry := _dictionary(value)
			var entry_kind := str(entry.get("_exchangeKind", kind))
			var asset := _entry_asset(entry, entry_kind)
			return (
				_entry_name(entry, entry_kind).to_lower().contains(query)
				or str(asset.get("itemId", "")).to_lower().contains(query)
				or str(asset.get("name", "")).to_lower().contains(query)
			)
		)

	rendered_list_entry_count = entries.size()
	list_caption.text = _list_caption(entries.size())
	list_caption.visible = active_tab != "mine"
	if active_tab == "mine":
		_render_portfolio_sections(entries)
	elif entries.is_empty():
		list_container.columns = 1
		var empty := Label.new()
		empty.name = "ExchangeEmptyState"
		empty.text = _t("ui.exchange.empty.history" if active_tab == "mine" and portfolio_history else "ui.exchange.empty.%s" % active_tab)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", UI_MUTED)
		empty.custom_minimum_size = Vector2(0, 120)
		list_container.add_child(empty)
	else:
		_update_list_grid_columns()
		for value: Variant in entries:
			var entry := _dictionary(value)
			list_container.add_child(_entry_button(entry, str(entry.get("_exchangeKind", kind))))
	if not _selection_still_visible(entries):
		selected_entry.clear()
		selected_kind = ""
	_render_detail()


func _render_portfolio_sections(entries: Array) -> void:
	list_container.columns = 2 if asset_filter == "item" else 1
	var listings: Array = []
	var wishes: Array = []
	for value: Variant in entries:
		var entry := _dictionary(value)
		if str(entry.get("_exchangeKind", "listing")) == "wish":
			wishes.append(entry)
		else:
			listings.append(entry)
	_add_portfolio_section("listings", listings, "listing")
	if asset_filter == "item":
		_add_portfolio_section("requests", wishes, "wish")


func _add_portfolio_section(section_id: String, entries: Array, kind: String) -> void:
	var section := PanelContainer.new()
	section.name = "ExchangePortfolio%sSection" % section_id.capitalize()
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_stylebox_override(
		"panel", _compact_panel_style(Color("#071522cc"), Color("#29465b99"), 9, 1, 12, 10)
	)
	list_container.add_child(section)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	section.add_child(stack)
	var title := Label.new()
	title.name = "PortfolioSectionTitle"
	var title_variant := "history" if portfolio_history else "active"
	var title_key := "ui.exchange.portfolio.%s_%s" % [section_id, title_variant]
	if section_id == "listings":
		title_key += "_%s" % asset_filter
	title.text = _t(title_key, {"count": entries.size()})
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", UI_PURPLE if section_id == "requests" else UI_CYAN)
	stack.add_child(title)
	var description := Label.new()
	description.name = "PortfolioSectionDescription"
	description.text = _t("ui.exchange.portfolio.%s_description_%s" % [section_id, title_variant])
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 11)
	description.add_theme_color_override("font_color", UI_MUTED)
	stack.add_child(description)
	if entries.is_empty():
		var empty := Label.new()
		empty.name = "PortfolioSectionEmptyState"
		empty.text = _t("ui.exchange.portfolio.%s_empty_%s" % [section_id, title_variant], {
			"asset": _t("ui.exchange.filter.%s" % asset_filter).to_lower(),
		})
		empty.custom_minimum_size = Vector2(0, 44)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", Color(UI_MUTED, 0.78))
		stack.add_child(empty)
		return
	var entry_grid := GridContainer.new()
	entry_grid.name = "PortfolioEntriesGrid"
	entry_grid.columns = 2 if section_id == "listings" and asset_filter == "pokemon" else 1
	entry_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry_grid.add_theme_constant_override("h_separation", 8)
	entry_grid.add_theme_constant_override("v_separation", 8)
	stack.add_child(entry_grid)
	for entry: Dictionary in entries:
		entry_grid.add_child(_entry_button(entry, kind))
	if entry_grid.columns == 2 and entries.size() % 2 == 1:
		var spacer := Control.new()
		spacer.name = "PortfolioGridSpacer"
		spacer.custom_minimum_size = Vector2(BROWSE_CARD_MIN_WIDTH, 0)
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry_grid.add_child(spacer)


func _update_list_grid_columns() -> void:
	if list_container == null:
		return
	if active_tab == "mine":
		list_container.columns = 2 if asset_filter == "item" else 1
		return
	if active_tab not in ["browse", "wanted", "wishlist"]:
		list_container.columns = 1
		return
	if rendered_list_entry_count == 0:
		list_container.columns = 1
		return
	var available_width := list_scroll.size.x if list_scroll != null else 0.0
	if available_width <= 0.0:
		available_width = 560.0
	# The list is initially laid out across the full workspace. Forms add the
	# detail panel afterwards, so reserve that width before the grid's minimum
	# size can force the panel beyond the popup's right edge.
	if detail_panel != null and detail_panel.visible and list_scroll != null:
		var list_panel := list_scroll.get_parent_control().get_parent_control().get_parent_control()
		var workspace := detail_panel.get_parent_control() as BoxContainer
		if list_panel != null and workspace != null:
			var panel_chrome := maxf(list_panel.size.x - list_scroll.size.x, 0.0)
			var reserved_width := (
				detail_panel.get_combined_minimum_size().x
				+ workspace.get_theme_constant("separation")
				+ panel_chrome
			)
			available_width = minf(
				available_width,
				maxf(workspace.size.x - reserved_width, BROWSE_CARD_MIN_WIDTH),
			)
	var columns := int(floor((available_width + 8.0) / (BROWSE_CARD_MIN_WIDTH + 8.0)))
	list_container.columns = clampi(columns, 1, BROWSE_GRID_MAX_COLUMNS)


func _entry_button(entry: Dictionary, kind: String) -> Button:
	var button := Button.new()
	var browse_card := active_tab in ["browse", "wanted", "wishlist"]
	var portfolio_wish := active_tab == "mine" and kind == "wish"
	button.custom_minimum_size = Vector2(
		BROWSE_CARD_MIN_WIDTH if browse_card else 0.0,
		BROWSE_CARD_HEIGHT if browse_card else (82 if portfolio_wish else 70),
	)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	if browse_card:
		_build_browse_card_content(button, entry, kind)
	elif portfolio_wish:
		_build_portfolio_wish_content(button, entry)
	else:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.expand_icon = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.add_theme_constant_override("icon_max_width", 52)
		button.text = "%s\n%s" % [_entry_name(entry, kind), _entry_subtitle(entry, kind)]
		button.icon = _entry_texture(entry, kind)
	var asset := _entry_asset(entry, kind)
	var is_pokemon := _entry_asset_type(entry, kind) == "pokemon"
	button.tooltip_text = "" if is_pokemon else _entry_name(entry, kind)
	if is_pokemon:
		button.mouse_entered.connect(_show_pokemon_hover.bind(button, asset.duplicate(true)))
		button.mouse_exited.connect(_hide_pokemon_hover)
	button.set_meta("exchange_selection_key", _entry_selection_key(entry, kind))
	button.set_meta("exchange_kind", kind)
	button.pressed.connect(_select_entry.bind(entry, kind))
	_apply_listing_button_style(button, _entry_matches_selection(entry, kind))
	return button


func _build_portfolio_wish_content(button: Button, entry: Dictionary) -> void:
	button.text = ""
	button.icon = null
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 9)
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)
	var icon := TextureRect.new()
	icon.name = "PortfolioWishIcon"
	icon.custom_minimum_size = Vector2(48, 48)
	icon.texture = _entry_texture(entry, "wish")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)

	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 3)
	row.add_child(content)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("separation", 8)
	content.add_child(heading)
	var name := Label.new()
	name.name = "PortfolioWishName"
	name.text = _entry_name(entry, "wish")
	name.tooltip_text = name.text
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.add_theme_font_size_override("font_size", 14)
	name.add_theme_color_override("font_color", UI_TEXT)
	heading.add_child(name)
	var price := Label.new()
	price.name = "PortfolioWishPrice"
	price.text = _t("ui.exchange.price_each", {
		"amount": _format_money(int(entry.get("unitPrice", 0))),
	})
	price.add_theme_font_size_override("font_size", 13)
	price.add_theme_color_override("font_color", UI_GOLD)
	heading.add_child(price)

	var total_quantity := maxi(int(entry.get("quantity", 1)), 1)
	var fulfilled_quantity := _wish_fulfilled_quantity(entry)
	var progress := ProgressBar.new()
	progress.name = "PortfolioWishProgress"
	progress.custom_minimum_size = Vector2(0, 8)
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.max_value = total_quantity
	progress.value = fulfilled_quantity
	progress.show_percentage = false
	progress.add_theme_stylebox_override(
		"background", _compact_panel_style(UI_INTERACTIVE, UI_BORDER, 4, 1, 0, 0)
	)
	progress.add_theme_stylebox_override(
		"fill", _compact_panel_style(Color("#26778b"), UI_CYAN, 4, 1, 0, 0)
	)
	content.add_child(progress)

	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(footer)
	var progress_label := Label.new()
	progress_label.name = "PortfolioWishProgressLabel"
	progress_label.text = _t("ui.exchange.wishlist.progress", {
		"fulfilled": fulfilled_quantity,
		"quantity": total_quantity,
	})
	progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_label.add_theme_font_size_override("font_size", 11)
	progress_label.add_theme_color_override("font_color", UI_MUTED)
	footer.add_child(progress_label)
	var state := Label.new()
	state.name = "PortfolioWishState"
	state.text = _t("ui.exchange.wishlist.state.%s" % str(entry.get("status", "active")))
	state.add_theme_font_size_override("font_size", 11)
	state.add_theme_color_override("font_color", UI_PURPLE)
	footer.add_child(state)
	progress.tooltip_text = progress_label.text


func _build_browse_card_content(button: Button, entry: Dictionary, kind: String) -> void:
	button.text = ""
	button.icon = null
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 8)
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 4)
	margin.add_child(stack)
	var icon := TextureRect.new()
	icon.name = "BrowseCardIcon"
	icon.custom_minimum_size = Vector2(48, 48)
	icon.texture = _entry_texture(entry, kind)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(icon)

	var name := Label.new()
	name.name = "BrowseCardName"
	name.text = _entry_name(entry, kind)
	name.tooltip_text = name.text
	name.custom_minimum_size = Vector2(0, 34)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.max_lines_visible = 2
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.add_theme_font_size_override("font_size", 15)
	name.add_theme_color_override("font_color", UI_TEXT)
	stack.add_child(name)

	var asset := _entry_asset(entry, kind)
	var metadata_label := Label.new()
	metadata_label.name = "BrowseCardTrait"
	if _entry_asset_type(entry, kind) == "pokemon":
		metadata_label.text = _t("ui.exchange.summary.level", {"value": int(asset.get("level", 1))})
	elif kind == "wish":
		metadata_label.text = _t("ui.exchange.wishlist.progress", {
			"fulfilled": _wish_fulfilled_quantity(entry),
			"quantity": maxi(int(entry.get("quantity", 1)), 1),
		})
	else:
		metadata_label.text = "×%d" % maxi(int(entry.get("quantity", 1)), 1)
	metadata_label.visible = kind != "wish_catalog"
	metadata_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	metadata_label.add_theme_font_size_override("font_size", 13)
	metadata_label.add_theme_color_override("font_color", UI_MUTED)
	if _entry_asset_type(entry, kind) == "pokemon":
		if bool(asset.get("shiny", false)):
			metadata_label.text += " · ★"
		if bool(asset.get("hiddenAbility", asset.get("hidden_ability", false))):
			metadata_label.text += " · HA"
		metadata_label.tooltip_text = _t("ui.exchange.summary.shiny") + " / " + _t("ui.exchange.summary.hidden_ability")
	stack.add_child(metadata_label)
	if kind == "wish":
		var total_quantity := maxi(int(entry.get("quantity", 1)), 1)
		var progress := ProgressBar.new()
		progress.name = "BrowseWishProgress"
		progress.custom_minimum_size = Vector2(0, 9)
		progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress.max_value = total_quantity
		progress.value = _wish_fulfilled_quantity(entry)
		progress.show_percentage = false
		progress.add_theme_stylebox_override(
			"background", _compact_panel_style(UI_INTERACTIVE, UI_BORDER, 4, 1, 0, 0)
		)
		progress.add_theme_stylebox_override(
			"fill", _compact_panel_style(Color("#26778b"), UI_CYAN, 4, 1, 0, 0)
		)
		progress.tooltip_text = metadata_label.text
		stack.add_child(progress)

	var price := Label.new()
	price.name = "BrowseCardPrice"
	price.text = (
		_t("ui.exchange.wishlist.choose")
		if kind == "wish_catalog"
		else _t("ui.exchange.price_each", {"amount": _format_money(int(entry.get("unitPrice", 0)))})
		if kind == "wish"
		else _t(
			"ui.exchange.total",
			{"amount": _format_money(int(entry.get("totalPrice", 0)))},
		)
	)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.add_theme_font_size_override("font_size", 16)
	price.add_theme_color_override("font_color", UI_MUTED if kind == "wish_catalog" else UI_GOLD)
	stack.add_child(price)
	if _entry_asset_type(entry, kind) == "item" and kind not in ["wish", "wish_catalog"] and int(entry.get("quantity", 1)) > 1:
		var unit_price := Label.new()
		unit_price.text = _t("ui.exchange.price_each", {"amount": _format_money(int(entry.get("unitPrice", 0)))})
		unit_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unit_price.add_theme_font_size_override("font_size", 12)
		unit_price.add_theme_color_override("font_color", UI_MUTED)
		stack.add_child(unit_price)


func _select_entry(entry: Dictionary, kind: String) -> void:
	if request_busy:
		return
	selected_entry = entry.duplicate(true)
	_hide_pokemon_hover()
	selected_kind = kind
	# Keep the grid and scroll position intact while inspecting another offer.
	for child: Node in list_container.find_children("*", "Button", true, false):
		_apply_listing_button_style(child, str(child.get_meta("exchange_kind", "")) == kind and str(child.get_meta("exchange_selection_key", "")) == _entry_selection_key(entry, kind))
	_render_detail()


func _render_detail() -> void:
	_clear_children(detail_stack)
	_clear_children(action_content)
	quantity_spin = null
	price_spin = null
	total_price_label = null
	var is_form := active_tab in ["sell", "wishlist"]
	detail_panel.visible = is_form
	action_bar.visible = not is_form
	action_bar.custom_minimum_size.y = 100 if selected_kind == "wish" else 76
	_update_list_grid_columns()
	var target: BoxContainer = detail_stack if is_form else action_content
	if selected_entry.is_empty():
		var prompt := Label.new()
		prompt.text = _t("ui.exchange.select.%s" % active_tab)
		prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prompt.size_flags_vertical = Control.SIZE_EXPAND_FILL
		prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		prompt.add_theme_color_override("font_color", UI_MUTED)
		target.add_child(prompt)
		return

	var asset := _entry_asset(selected_entry, selected_kind)
	var asset_type := _entry_asset_type(selected_entry, selected_kind)
	if is_form:
		if asset_type == "pokemon":
			detail_stack.add_child(_build_pokemon_detail_header(asset))
		else:
			detail_stack.add_child(_build_item_detail_header(asset))
		if selected_kind == "sell":
			_build_sell_controls(asset)
		elif selected_kind == "wish_catalog":
			_build_wishlist_controls()
		return

	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	action_content.add_child(identity)
	var name := Label.new()
	name.name = "ExchangeSelectedName"
	name.text = _entry_name(selected_entry, selected_kind)
	name.tooltip_text = name.text
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.add_theme_font_size_override("font_size", 17)
	identity.add_child(name)
	var subtitle := Label.new()
	subtitle.text = _t("ui.exchange.summary.level", {"value": int(asset.get("level", 1))}) if asset_type == "pokemon" else "%s · ×%d" % [_asset_detail_text(asset, "item"), int(selected_entry.get("quantity", 1))]
	subtitle.tooltip_text = subtitle.text
	subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", UI_MUTED)
	identity.add_child(subtitle)
	if asset_type == "pokemon":
		action_content.add_child(_build_summary_button(asset))
	if selected_kind == "wish":
		_build_wish_controls()
	else:
		_build_listing_controls()


func _show_pokemon_hover(source: Control, asset: Dictionary) -> void:
	if source == null or not visible or asset.is_empty():
		return
	pokemon_hover_active = true
	pokemon_hover_requested.emit(_pokemon_summary_payload(asset), source.get_global_rect())


func _hide_pokemon_hover() -> void:
	if not pokemon_hover_active:
		return
	pokemon_hover_active = false
	pokemon_hover_ended.emit()


func _build_summary_button(asset: Dictionary) -> Button:
	var button := Button.new()
	button.name = "PokemonSummaryButton"
	button.text = _t("ui.exchange.action.open_summary")
	button.tooltip_text = _t("ui.exchange.action.open_summary_tooltip")
	button.custom_minimum_size = Vector2(130, 38)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_on_pokemon_summary_pressed.bind(asset.duplicate(true)))
	_apply_button_style(button)
	return button


func _build_item_detail_header(asset: Dictionary) -> Control:
	var hero := PanelContainer.new()
	hero.name = "ItemDetailHeader"
	hero.add_theme_stylebox_override(
		"panel", _compact_panel_style(Color("#081725ee"), UI_BORDER, 10, 1, 10, 9)
	)
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 72)
	row.add_theme_constant_override("separation", 12)
	hero.add_child(row)

	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(72, 72)
	icon_frame.add_theme_stylebox_override(
		"panel", _compact_panel_style(Color("#050d17e8"), Color(UI_GOLD, 0.55), 9, 1, 5, 5)
	)
	row.add_child(icon_frame)
	var icon_center := CenterContainer.new()
	icon_frame.add_child(icon_center)
	var icon := TextureRect.new()
	icon.name = "ItemDetailIcon"
	icon.custom_minimum_size = Vector2(48, 48)
	icon.texture = _entry_texture(selected_entry, selected_kind)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_center.add_child(icon)

	var information := VBoxContainer.new()
	information.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	information.alignment = BoxContainer.ALIGNMENT_CENTER
	information.add_theme_constant_override("separation", 5)
	row.add_child(information)
	var name := Label.new()
	name.text = _entry_name(selected_entry, selected_kind)
	name.tooltip_text = name.text
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.add_theme_font_size_override("font_size", 19)
	name.add_theme_color_override("font_color", UI_TEXT)
	information.add_child(name)
	var description := Label.new()
	description.text = _asset_detail_text(asset, "item")
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.max_lines_visible = 3
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	description.add_theme_font_size_override("font_size", 11)
	description.add_theme_color_override("font_color", UI_MUTED)
	information.add_child(description)
	return hero


func _build_pokemon_detail_header(asset: Dictionary) -> Control:
	var hero := PanelContainer.new()
	hero.name = "PokemonPurchaseHeader"
	hero.add_theme_stylebox_override("panel", _panel_style(UI_RAISED, Color.TRANSPARENT, 10, 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	hero.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(72, 72)
	icon.texture = _entry_texture(selected_entry, selected_kind)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(icon)
	var information := VBoxContainer.new()
	information.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	information.alignment = BoxContainer.ALIGNMENT_CENTER
	information.add_theme_constant_override("separation", 4)
	row.add_child(information)
	var name := Label.new()
	name.text = _entry_name(selected_entry, selected_kind)
	name.tooltip_text = name.text
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.add_theme_font_size_override("font_size", 19)
	information.add_child(name)
	var traits := Label.new()
	traits.text = _t("ui.exchange.summary.level", {"value": int(asset.get("level", 1))})
	if bool(asset.get("shiny", false)):
		traits.text += " · " + _t("ui.exchange.summary.shiny")
	if bool(asset.get("hiddenAbility", asset.get("hidden_ability", false))):
		traits.text += " · HA"
	traits.add_theme_color_override("font_color", UI_MUTED)
	information.add_child(traits)
	var summary_button := _build_summary_button(asset)
	summary_button.custom_minimum_size = Vector2(150, 36)
	summary_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(summary_button)
	return hero


func _on_pokemon_summary_pressed(asset: Dictionary) -> void:
	pokemon_summary_requested.emit(_pokemon_summary_payload(asset))


func _pokemon_summary_payload(asset: Dictionary) -> Dictionary:
	var payload := asset.duplicate(true)
	if _optional_text(payload.get("species")).is_empty():
		payload["species"] = _optional_text(
			payload.get("formId"),
			_optional_text(payload.get("speciesId"), _optional_text(payload.get("speciesName")))
		)
	var origin := _dictionary(payload.get("origin", {})).duplicate(true)
	for key: String in [
		"currentTrainerName", "current_trainer_name", "ownerName", "owner_name",
		"currentTrainerUserId", "current_trainer_user_id", "ownerUserId", "owner_user_id",
		"originalTrainerName", "original_trainer_name", "otName", "ot_name",
		"originalTrainerUserId", "original_trainer_user_id", "originalOwnerUserId", "original_owner_user_id",
	]:
		origin.erase(key)
	origin["currentTrainerName"] = _t("ui.exchange.summary.exchange_trainer")
	payload["origin"] = origin
	return payload


func _build_sell_controls(asset: Dictionary) -> void:
	var asset_type := _entry_asset_type(selected_entry, selected_kind)
	if asset_type == "item":
		quantity_spin = SpinBox.new()
		quantity_spin.min_value = 1
		quantity_spin.max_value = maxi(int(asset.get("quantity", 1)), 1)
		quantity_spin.value = 1
		quantity_spin.update_on_text_changed = true
		quantity_spin.value_changed.connect(_update_sell_total)
		detail_stack.add_child(_labeled_control(_t("ui.exchange.quantity"), quantity_spin))
	else:
		quantity_spin = null
	price_spin = SpinBox.new()
	price_spin.min_value = 1
	price_spin.max_value = MAX_PRICE
	price_spin.value = 100
	price_spin.step = 1
	price_spin.update_on_text_changed = true
	price_spin.value_changed.connect(_update_sell_total)
	detail_stack.add_child(_labeled_control(_t("ui.exchange.asking_price") if asset_type == "pokemon" else _t("ui.exchange.unit_price"), price_spin))
	total_price_label = Label.new()
	total_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total_price_label.add_theme_font_size_override("font_size", 16)
	total_price_label.add_theme_color_override("font_color", UI_GOLD)
	detail_stack.add_child(total_price_label)
	var list_button := Button.new()
	list_button.custom_minimum_size = Vector2(0, 42)
	list_button.text = _t("ui.exchange.action.list")
	list_button.pressed.connect(_confirm_list_selected)
	_apply_primary_button_style(list_button)
	detail_stack.add_child(list_button)
	_update_sell_total(0)


func _build_wishlist_controls() -> void:
	quantity_spin = SpinBox.new()
	quantity_spin.min_value = 1
	quantity_spin.max_value = 999
	quantity_spin.value = 1
	quantity_spin.update_on_text_changed = true
	quantity_spin.value_changed.connect(_update_sell_total)
	detail_stack.add_child(_labeled_control(_t("ui.exchange.quantity"), quantity_spin))
	price_spin = SpinBox.new()
	price_spin.min_value = 1
	price_spin.max_value = MAX_PRICE
	price_spin.value = 100
	price_spin.step = 1
	price_spin.update_on_text_changed = true
	price_spin.value_changed.connect(_update_sell_total)
	detail_stack.add_child(_labeled_control(_t("ui.exchange.offer_each"), price_spin))
	total_price_label = Label.new()
	total_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total_price_label.add_theme_font_size_override("font_size", 16)
	total_price_label.add_theme_color_override("font_color", UI_GOLD)
	detail_stack.add_child(total_price_label)
	var create_button := Button.new()
	create_button.name = "ExchangeCreateWishButton"
	create_button.custom_minimum_size = Vector2(0, 42)
	create_button.text = _t("ui.exchange.action.add_wish")
	create_button.pressed.connect(_confirm_create_wish)
	_apply_primary_button_style(create_button)
	detail_stack.add_child(create_button)
	var escrow_note := Label.new()
	escrow_note.text = _t("ui.exchange.wishlist.escrow_note")
	escrow_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	escrow_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	escrow_note.add_theme_font_size_override("font_size", 13)
	escrow_note.add_theme_color_override("font_color", UI_MUTED)
	detail_stack.add_child(escrow_note)
	_update_sell_total(0)


func _build_wish_controls() -> void:
	var status := str(selected_entry.get("status", "active"))
	var total_quantity := maxi(int(selected_entry.get("quantity", 1)), 1)
	var fulfilled_quantity := _wish_fulfilled_quantity(selected_entry)
	var remaining_quantity := _wish_remaining_quantity(selected_entry)
	var information := VBoxContainer.new()
	information.alignment = BoxContainer.ALIGNMENT_CENTER
	information.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_content.add_child(information)
	var price := Label.new()
	price.text = _t("ui.exchange.price_each", {"amount": _format_money(int(selected_entry.get("unitPrice", 0)))})
	price.add_theme_font_size_override("font_size", 17)
	price.add_theme_color_override("font_color", UI_GOLD)
	information.add_child(price)
	var progress := ProgressBar.new()
	progress.name = "ExchangeWishProgress"
	progress.custom_minimum_size = Vector2(240, 12)
	progress.max_value = total_quantity
	progress.value = fulfilled_quantity
	progress.show_percentage = false
	progress.add_theme_stylebox_override(
		"background", _compact_panel_style(UI_INTERACTIVE, UI_BORDER, 5, 1, 0, 0)
	)
	progress.add_theme_stylebox_override(
		"fill", _compact_panel_style(Color("#26778b"), UI_CYAN, 5, 1, 0, 0)
	)
	progress.tooltip_text = _t("ui.exchange.wishlist.progress", {
		"fulfilled": fulfilled_quantity,
		"quantity": total_quantity,
	})
	information.add_child(progress)
	var progress_label := Label.new()
	progress_label.name = "ExchangeWishProgressLabel"
	progress_label.text = progress.tooltip_text
	progress_label.add_theme_font_size_override("font_size", 12)
	progress_label.add_theme_color_override("font_color", UI_MUTED)
	information.add_child(progress_label)
	if status != "active":
		var state := Label.new()
		state.text = _t("ui.exchange.wishlist.state.%s" % status)
		information.add_child(state)
		return
	var action := Button.new()
	action.name = "ExchangeWishActionButton"
	action.custom_minimum_size = Vector2(160, 40)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if bool(selected_entry.get("isMine", false)):
		action.text = _t("ui.exchange.action.cancel_wish")
		action.pressed.connect(_confirm_cancel_wish)
		_apply_button_style(action)
	else:
		var item_id := str(_dictionary(selected_entry.get("item", {})).get("itemId", ""))
		var available := _available_item_quantity(item_id)
		var deliverable := mini(available, remaining_quantity)
		if deliverable > 0:
			var quantity_group := VBoxContainer.new()
			quantity_group.custom_minimum_size = Vector2(155, 0)
			var quantity_label := Label.new()
			quantity_label.text = _t("ui.exchange.wishlist.quantity_to_sell")
			quantity_label.add_theme_font_size_override("font_size", 12)
			quantity_label.add_theme_color_override("font_color", UI_MUTED)
			quantity_group.add_child(quantity_label)
			quantity_spin = SpinBox.new()
			quantity_spin.min_value = 1
			quantity_spin.max_value = deliverable
			quantity_spin.value = deliverable
			quantity_spin.update_on_text_changed = true
			quantity_spin.value_changed.connect(_update_wish_fulfill_total)
			quantity_group.add_child(quantity_spin)
			total_price_label = Label.new()
			total_price_label.add_theme_font_size_override("font_size", 12)
			total_price_label.add_theme_color_override("font_color", UI_GOLD)
			quantity_group.add_child(total_price_label)
			action_content.add_child(quantity_group)
			_update_wish_fulfill_total(0)
		action.text = _t("ui.exchange.action.fulfill_wish")
		action.disabled = deliverable < 1
		if deliverable < 1:
			var reason := Label.new()
			reason.text = _t("ui.exchange.wishlist.none_available")
			reason.add_theme_font_size_override("font_size", 11)
			reason.add_theme_color_override("font_color", UI_MUTED)
			information.add_child(reason)
			action.tooltip_text = reason.text
		action.pressed.connect(_confirm_fulfill_wish)
		_apply_primary_button_style(action)
	action.set_meta("exchange_unavailable", action.disabled)
	action.disabled = action.disabled or request_busy
	action_content.add_child(action)


func _build_listing_controls() -> void:
	var status := str(selected_entry.get("status", "active"))
	if status != "active":
		var state := Label.new()
		state.text = _t("ui.exchange.state.%s" % status)
		state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		action_content.add_child(state)
		return
	var action := Button.new()
	action.name = "ExchangeListingActionButton"
	action.custom_minimum_size = Vector2(160, 40)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if active_tab == "mine" or bool(selected_entry.get("isMine", false)):
		action.text = _t("ui.exchange.action.cancel") if active_tab == "mine" else _t("ui.exchange.action.owned")
		action.disabled = active_tab != "mine"
		if active_tab == "mine":
			action.pressed.connect(_confirm_cancel_selected)
		_apply_button_style(action)
	else:
		action.text = _t("ui.exchange.action.buy_price", {"amount": _format_money(int(selected_entry.get("totalPrice", 0)))})
		action.disabled = wallet_money < int(selected_entry.get("totalPrice", 0))
		if action.disabled:
			var reason := Label.new()
			reason.text = _t("ui.exchange.insufficient_funds")
			reason.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			reason.add_theme_color_override("font_color", UI_MUTED)
			reason.add_theme_font_size_override("font_size", 12)
			action_content.add_child(reason)
		action.pressed.connect(_confirm_buy_selected)
		_apply_primary_button_style(action)
	action.set_meta("exchange_unavailable", action.disabled)
	action.disabled = action.disabled or request_busy
	action_content.add_child(action)


func _confirm_list_selected() -> void:
	var quantity := int(quantity_spin.value) if quantity_spin != null else 1
	var unit_price := int(price_spin.value) if price_spin != null else 0
	var total := quantity * unit_price
	var request_id := _new_request_id("list")
	_show_confirmation(
		_t("ui.exchange.confirm.list_title"),
		_t("ui.exchange.confirm.list", {
			"name": _entry_name(selected_entry, selected_kind),
			"quantity": quantity,
			"amount": _format_money(total),
		}),
		Callable(self, "_list_selected").bind(quantity, unit_price, request_id)
	)


func _confirm_buy_selected() -> void:
	_show_confirmation(
		_t("ui.exchange.confirm.buy_title"),
		_t("ui.exchange.confirm.buy", {
			"name": _entry_name(selected_entry, selected_kind),
			"amount": _format_money(int(selected_entry.get("totalPrice", 0))),
		}),
		Callable(self, "_buy_selected").bind(str(selected_entry.get("id", "")), _new_request_id("buy"))
	)


func _confirm_cancel_selected() -> void:
	_show_confirmation(
		_t("ui.exchange.confirm.cancel_title"),
		_t("ui.exchange.confirm.cancel", {"name": _entry_name(selected_entry, selected_kind)}),
		Callable(self, "_cancel_selected").bind(str(selected_entry.get("id", "")), _new_request_id("cancel")),
		true
	)


func _confirm_create_wish() -> void:
	var quantity := int(quantity_spin.value) if quantity_spin != null else 1
	var unit_price := int(price_spin.value) if price_spin != null else 0
	var total := quantity * unit_price
	_show_confirmation(
		_t("ui.exchange.confirm.wish_title"),
		_t("ui.exchange.confirm.wish", {
			"name": _entry_name(selected_entry, selected_kind),
			"quantity": quantity,
			"amount": _format_money(total),
		}),
		Callable(self, "_create_wish_selected").bind(quantity, unit_price, _new_request_id("wish"))
	)


func _confirm_fulfill_wish() -> void:
	var quantity := int(quantity_spin.value) if quantity_spin != null else 0
	var payment := quantity * int(selected_entry.get("unitPrice", 0))
	_show_confirmation(
		_t("ui.exchange.confirm.fulfill_wish_title"),
		_t("ui.exchange.confirm.fulfill_wish", {
			"name": _entry_name(selected_entry, selected_kind),
			"quantity": quantity,
			"amount": _format_money(payment),
		}),
		Callable(self, "_fulfill_wish_selected").bind(
			str(selected_entry.get("id", "")), quantity, _new_request_id("fulfill-wish")
		)
	)


func _confirm_cancel_wish() -> void:
	_show_confirmation(
		_t("ui.exchange.confirm.cancel_wish_title"),
		_t("ui.exchange.confirm.cancel_wish", {
			"name": _entry_name(selected_entry, selected_kind),
			"amount": _format_money(_wish_remaining_total_price(selected_entry)),
		}),
		Callable(self, "_cancel_wish_selected").bind(
			str(selected_entry.get("id", "")), _new_request_id("cancel-wish")
		),
		true
	)


func _show_confirmation(title: String, message: String, action: Callable, danger := false) -> void:
	confirmation_action = action
	confirmation_title_label.text = title
	confirmation_message_label.text = message
	confirmation_cancel_button.text = _t("common.cancel")
	confirmation_confirm_button.text = _t("common.confirm")
	if danger:
		_apply_danger_button_style(confirmation_confirm_button)
	else:
		_apply_primary_button_style(confirmation_confirm_button)
	confirmation_overlay.visible = true
	confirmation_confirm_button.grab_focus()


func _on_confirmation_cancelled() -> void:
	confirmation_action = Callable()
	confirmation_overlay.visible = false


func _on_confirmation_confirmed() -> void:
	var action := confirmation_action
	confirmation_action = Callable()
	confirmation_overlay.visible = false
	if action.is_valid():
		action.call()


func _unhandled_key_input(event: InputEvent) -> void:
	if confirmation_overlay == null or not confirmation_overlay.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_on_confirmation_cancelled()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_on_confirmation_confirmed()
			get_viewport().set_input_as_handled()


func _list_selected(quantity: int, unit_price: int, request_id: String) -> void:
	if request_busy:
		return
	request_busy = true
	_refresh_controls()
	_set_status(_t("ui.exchange.status.listing"), UI_MUTED)
	var asset_type := _entry_asset_type(selected_entry, selected_kind)
	var result: Dictionary
	var service := get_node_or_null("/root/AetherExchangeService")
	if service == null:
		await _finish_mutation({"success": false, "error": _t("ui.exchange.error.action")}, "ui.exchange.status.listed")
		return
	if asset_type == "item":
		result = await service.call("create_item_listing",
			str(selected_entry.get("itemId", "")), quantity, unit_price, request_id
		)
	else:
		result = await service.call("create_pokemon_listing",
			int(selected_entry.get("pokemonId", 0)), unit_price, request_id
		)
	await _finish_mutation(result, "ui.exchange.status.listed")


func _buy_selected(listing_id: String, request_id: String) -> void:
	if request_busy:
		return
	request_busy = true
	_refresh_controls()
	_set_status(_t("ui.exchange.status.buying"), UI_MUTED)
	var service := get_node_or_null("/root/AetherExchangeService")
	await _finish_mutation(
		await service.call("buy_listing", listing_id, request_id) if service != null else {"success": false, "error": _t("ui.exchange.error.action")},
		"ui.exchange.status.bought"
	)


func _cancel_selected(listing_id: String, request_id: String) -> void:
	if request_busy:
		return
	request_busy = true
	_refresh_controls()
	_set_status(_t("ui.exchange.status.cancelling"), UI_MUTED)
	var service := get_node_or_null("/root/AetherExchangeService")
	await _finish_mutation(
		await service.call("cancel_listing", listing_id, request_id) if service != null else {"success": false, "error": _t("ui.exchange.error.action")},
		"ui.exchange.status.cancelled"
	)


func _create_wish_selected(quantity: int, unit_price: int, request_id: String) -> void:
	if request_busy:
		return
	request_busy = true
	_refresh_controls()
	_set_status(_t("ui.exchange.status.creating_wish"), UI_MUTED)
	var service := get_node_or_null("/root/AetherExchangeService")
	var item_id := str(selected_entry.get("itemId", ""))
	await _finish_wish_mutation(
		await service.call("create_wish", item_id, quantity, unit_price, request_id)
		if service != null
		else {"success": false, "error": _t("ui.exchange.error.action")},
		"ui.exchange.status.wish_created"
	)


func _fulfill_wish_selected(wish_id: String, quantity: int, request_id: String) -> void:
	if request_busy:
		return
	request_busy = true
	_refresh_controls()
	_set_status(_t("ui.exchange.status.fulfilling_wish"), UI_MUTED)
	var service := get_node_or_null("/root/AetherExchangeService")
	await _finish_wish_mutation(
		await service.call("fulfill_wish", wish_id, quantity, request_id)
		if service != null
		else {"success": false, "error": _t("ui.exchange.error.action")},
		"ui.exchange.status.wish_fulfilled"
	)


func _cancel_wish_selected(wish_id: String, request_id: String) -> void:
	if request_busy:
		return
	request_busy = true
	_refresh_controls()
	_set_status(_t("ui.exchange.status.cancelling_wish"), UI_MUTED)
	var service := get_node_or_null("/root/AetherExchangeService")
	await _finish_wish_mutation(
		await service.call("cancel_wish", wish_id, request_id)
		if service != null
		else {"success": false, "error": _t("ui.exchange.error.action")},
		"ui.exchange.status.wish_cancelled"
	)


func _reload_inventory() -> void:
	var service := get_node_or_null("/root/InventoryService")
	if service != null:
		var result: Dictionary = await service.call("load_inventory")
		if result.get("success", false):
			inventory_reloaded.emit()


func _finish_wish_mutation(result: Dictionary, success_key: String) -> void:
	if not bool(result.get("success", false)):
		request_busy = false
		_refresh_controls()
		_set_status(str(result.get("error", _t("ui.exchange.error.action"))), UI_DANGER)
		return
	var wallet := _dictionary(result.get("wallet", {}))
	wallet_money = maxi(int(wallet.get("money", wallet_money)), 0)
	var wallet_service := get_node_or_null("/root/PlayerWalletService")
	if wallet_service != null:
		wallet_service.call("apply_wallet_result", {"success": true, "wallet": wallet})
	wallet_changed.emit()
	await _reload_inventory()
	var portfolio_loaded := await _load_portfolio()
	var wishes_loaded := await _load_wishes()
	request_busy = false
	selected_entry.clear()
	selected_kind = ""
	_render_current_list()
	_refresh_controls()
	if portfolio_loaded and wishes_loaded:
		_set_status(_t(success_key), UI_GREEN)


func _finish_mutation(result: Dictionary, success_key: String) -> void:
	if not bool(result.get("success", false)):
		request_busy = false
		_refresh_controls()
		_set_status(str(result.get("error", _t("ui.exchange.error.action"))), UI_DANGER)
		return
	var wallet := _dictionary(result.get("wallet", {}))
	wallet_money = maxi(int(wallet.get("money", wallet_money)), 0)
	var wallet_service := get_node_or_null("/root/PlayerWalletService")
	if wallet_service != null:
		wallet_service.call("apply_wallet_result", {"success": true, "wallet": wallet})
	wallet_changed.emit()
	await _reload_inventory()
	var party_loaded := true
	var listing := _dictionary(result.get("listing", {}))
	if _mutation_requires_party_refresh(listing, success_key):
		var party_service := get_node_or_null("/root/PlayerPartyStateService")
		var party_result: Dictionary = (
			await party_service.call("refresh_party")
			if party_service != null
			else {"success": false}
		)
		party_loaded = bool(party_result.get("success", false))
	var portfolio_loaded := await _load_portfolio()
	var browse_loaded := await _load_browse()
	request_busy = false
	selected_entry.clear()
	selected_kind = ""
	_render_current_list()
	_refresh_controls()
	if portfolio_loaded and browse_loaded and party_loaded:
		_set_status(_t(success_key), UI_GREEN)
	elif portfolio_loaded and browse_loaded and not party_loaded:
		_set_status(_t("ui.exchange.error.party_refresh"), UI_DANGER)


func _mutation_requires_party_refresh(listing: Dictionary, success_key: String) -> bool:
	return (
		str(listing.get("assetType", "")) == "pokemon"
		and success_key in ["ui.exchange.status.listed", "ui.exchange.status.cancelled"]
	)


func _refresh_controls() -> void:
	_normalize_filter_for_tab()
	for key: Variant in tab_buttons:
		var button := tab_buttons[key] as Button
		button.text = _t("ui.exchange.nav.%s" % str(key))
		button.disabled = request_busy
		_apply_primary_navigation_style(button, str(key) == active_section)
	_refresh_context_navigation()
	_refresh_asset_filter_buttons()
	search_input.editable = not request_busy
	search_input.placeholder_text = _t(
		"ui.exchange.search_wishlist" if active_tab == "wishlist"
		else ("ui.exchange.search_wanted" if active_tab == "wanted" else "ui.exchange.search")
	)
	if advanced_filter_button != null:
		var filter_count := _active_advanced_filter_count()
		advanced_filter_button.text = _t(
			"ui.exchange.filters.button_active" if filter_count > 0 else "ui.exchange.filters.button",
			{"count": filter_count},
		)
		advanced_filter_button.visible = active_tab == "browse"
		advanced_filter_button.disabled = request_busy
		_apply_utility_button_style(advanced_filter_button, filter_count > 0 or (advanced_filter_panel != null and advanced_filter_panel.visible))
	if browse_sort_button != null:
		browse_sort_button.visible = active_tab == "browse"
		browse_sort_button.disabled = request_busy
		_refresh_browse_sort_button()
	if advanced_filter_apply_button != null:
		advanced_filter_apply_button.disabled = request_busy
	if advanced_filter_clear_button != null:
		advanced_filter_clear_button.disabled = request_busy
	if refresh_button != null:
		refresh_button.text = "↻"
		refresh_button.tooltip_text = _t("ui.exchange.refresh")
		refresh_button.disabled = request_busy
	request_item_button.text = _t("ui.exchange.mode.wishlist")
	request_item_button.visible = active_tab == "browse" and asset_filter == "item"
	request_item_button.disabled = request_busy
	for content: Control in [action_content, detail_stack]:
		for button: Node in content.find_children("*", "Button", true, false):
			if not button.has_meta("exchange_unavailable"):
				button.set_meta("exchange_unavailable", (button as Button).disabled)
			(button as Button).disabled = request_busy or bool(button.get_meta("exchange_unavailable"))
	if quantity_spin != null:
		quantity_spin.editable = not request_busy
	if price_spin != null:
		price_spin.editable = not request_busy
	_refresh_money()


func _normalize_filter_for_tab() -> void:
	active_section = _section_for_tab(active_tab)
	if active_tab in ["wanted", "wishlist"]:
		asset_filter = "item"
		return
	if asset_filter not in ["item", "pokemon"]:
		asset_filter = "item"


func _section_for_tab(tab: String) -> String:
	if tab in ["browse", "wishlist"]:
		return "market"
	if tab in ["sell", "wanted"]:
		return "create"
	return "mine"


func _refresh_context_navigation() -> void:
	context_panel.visible = active_tab in ["sell", "wanted", "wishlist", "mine"]
	context_row.visible = context_panel.visible
	if context_panel.visible:
		context_title_label.text = _t("ui.exchange.context_title.%s" % active_tab)
		context_description_label.text = _t("ui.exchange.context_description.%s" % active_tab)
	for mode: String in context_buttons:
		var button := context_buttons[mode] as Button
		button.visible = (active_section == "create" and mode in ["sell", "wanted"]) or (active_tab == "mine" and mode in ["active", "history"]) or (active_tab == "wishlist" and mode == "browse")
		button.text = _t("ui.exchange.context.%s" % mode)
		button.disabled = request_busy
		var selected := mode == active_tab or (active_tab == "mine" and mode == ("history" if portfolio_history else "active"))
		_apply_segment_button_style(button, selected)


func _refresh_asset_filter_buttons() -> void:
	for filter_id: String in asset_buttons:
		var button := asset_buttons[filter_id] as Button
		button.text = _t("ui.exchange.filter.%s" % filter_id)
		button.visible = active_tab in ["browse", "sell", "mine"]
		button.disabled = request_busy
		_apply_category_button_style(button, filter_id == asset_filter)


func _center_in_parent() -> void:
	var parent_control := get_parent_control()
	if parent_control == null:
		return
	size = EXCHANGE_SIZE
	position = (parent_control.size - size) * 0.5
	_clamp_to_parent()


func _translate_static_ui() -> void:
	title_label.text = _t("ui.exchange.title")
	subtitle_label.text = _t("ui.exchange.subtitle")
	search_input.placeholder_text = _t("ui.exchange.search")
	_refresh_advanced_filter_panel()
	if confirmation_cancel_button != null:
		confirmation_cancel_button.text = _t("common.cancel")
	if confirmation_confirm_button != null:
		confirmation_confirm_button.text = _t("common.confirm")
	_refresh_controls()
	if list_container != null:
		_render_current_list()


func _on_locale_changed(_locale: String) -> void:
	_translate_static_ui()


func _refresh_money() -> void:
	if money_label != null:
		money_label.text = _t("ui.exchange.wallet", {"amount": _format_money(wallet_money)})


func _update_sell_total(_value: float) -> void:
	if total_price_label == null:
		return
	var quantity := int(quantity_spin.value) if quantity_spin != null else 1
	var unit_price := int(price_spin.value) if price_spin != null else 0
	total_price_label.text = _t("ui.exchange.form_total", {"amount": _format_money(quantity * unit_price)})


func _update_wish_fulfill_total(_value: float) -> void:
	if total_price_label == null or quantity_spin == null:
		return
	var payment := int(quantity_spin.value) * int(selected_entry.get("unitPrice", 0))
	total_price_label.text = _t("ui.exchange.wishlist.payout", {"amount": _format_money(payment)})


func _wish_fulfilled_quantity(entry: Dictionary) -> int:
	var quantity := maxi(int(entry.get("quantity", 1)), 1)
	var fallback := quantity if str(entry.get("status", "active")) == "fulfilled" else 0
	return clampi(int(entry.get("fulfilledQuantity", fallback)), 0, quantity)


func _wish_remaining_quantity(entry: Dictionary) -> int:
	var quantity := maxi(int(entry.get("quantity", 1)), 1)
	return clampi(
		int(entry.get("remainingQuantity", quantity - _wish_fulfilled_quantity(entry))),
		0,
		quantity,
	)


func _wish_remaining_total_price(entry: Dictionary) -> int:
	return maxi(
		int(entry.get(
			"remainingTotalPrice",
			_wish_remaining_quantity(entry) * int(entry.get("unitPrice", 0)),
		)),
		0,
	)


func _entry_name(entry: Dictionary, kind: String) -> String:
	var asset := _entry_asset(entry, kind)
	var asset_type := _entry_asset_type(entry, kind)
	if asset_type == "pokemon":
		var nickname := _optional_text(asset.get("nickname"))
		var species_id := _optional_text(
			asset.get("formId"),
			_optional_text(asset.get("speciesId"), _optional_text(asset.get("species")))
		)
		var species_fallback := _optional_text(asset.get("speciesName"), _humanize_identifier(species_id, _t("ui.exchange.pokemon")))
		var species := _content_name("species", species_id, species_fallback)
		return "%s (%s)" % [nickname, species] if not nickname.is_empty() else species
	var item_id := _optional_text(asset.get("itemId"))
	var fallback := _optional_text(asset.get("name"), _optional_text(item_id, _t("ui.exchange.item")))
	var items := get_node_or_null("/root/ItemLocalization")
	if items != null and not SkinCatalog.skin_for_item(item_id).is_empty():
		return str(items.call("display_name", item_id, fallback))
	return fallback


func _entry_subtitle(entry: Dictionary, kind: String) -> String:
	var asset := _entry_asset(entry, kind)
	if kind == "wish_catalog":
		return _t("ui.exchange.wishlist.choose")
	if kind == "sell":
		if _entry_asset_type(entry, kind) == "pokemon":
			return _t("ui.exchange.pokemon_summary", {
				"level": int(asset.get("level", 1)),
				"nature": _nature_display(asset),
			})
		return _t("ui.exchange.owned", {"quantity": int(asset.get("quantity", 1))})
	var status := str(entry.get("status", "active"))
	if kind == "wish":
		return "%s · %s · %s  •  %s" % [
			_t("ui.exchange.order.request"),
			_t("ui.exchange.wishlist.progress", {
				"fulfilled": _wish_fulfilled_quantity(entry),
				"quantity": int(entry.get("quantity", 1)),
			}),
			_t("ui.exchange.price_each", {"amount": _format_money(int(entry.get("unitPrice", 0)))}),
			_t("ui.exchange.wishlist.state.%s" % status),
		]
	return "%s · %s  •  %s" % [
		_t("ui.exchange.order.listing"),
		_t("ui.exchange.total", {"amount": _format_money(int(entry.get("totalPrice", 0)))}),
		_t("ui.exchange.state.%s" % status),
	]


func _entry_asset(entry: Dictionary, kind: String) -> Dictionary:
	if kind in ["sell", "wish_catalog"]:
		return entry
	if kind == "wish":
		return _dictionary(entry.get("item", {}))
	return _dictionary(entry.get("asset", {}))


func _entry_asset_type(entry: Dictionary, kind: String) -> String:
	if kind in ["wish", "wish_catalog"]:
		return "item"
	if kind != "sell":
		return str(entry.get("assetType", "item"))
	return "pokemon" if entry.has("pokemonId") or entry.has("speciesId") or entry.has("speciesName") else "item"


func _available_item_quantity(item_id: String) -> int:
	var normalized := item_id.strip_edges().to_lower().replace("_", "-").replace(" ", "-")
	for value: Variant in sellable_items:
		var item := _dictionary(value)
		if str(item.get("itemId", "")).strip_edges().to_lower() == normalized:
			return maxi(int(item.get("quantity", 0)), 0)
	return 0


func _asset_detail_text(asset: Dictionary, asset_type: String) -> String:
	if asset_type == "item":
		var description := str(asset.get("shortDesc", "")).strip_edges()
		var item_id := str(asset.get("itemId", ""))
		var items := get_node_or_null("/root/ItemLocalization")
		if items != null and not SkinCatalog.skin_for_item(item_id).is_empty():
			description = str(items.call("short_description", item_id, description))
		return description if not description.is_empty() else _t("ui.exchange.item_description")
	var parts: Array[String] = [
		_t("ui.exchange.detail.level", {"value": int(asset.get("level", 1))}),
		_t("ui.exchange.detail.nature", {"value": _nature_display(asset)}),
		_t("ui.exchange.detail.ability", {"value": str(asset.get("ability", "—"))}),
	]
	var ivs := _dictionary(asset.get("ivs", {}))
	if not ivs.is_empty():
		parts.append(_t("ui.exchange.detail.ivs", {"value": _iv_summary(ivs)}))
	if bool(asset.get("shiny", false)):
		parts.append(_t("ui.exchange.detail.shiny"))
	return "\n".join(parts)


func _entry_texture(entry: Dictionary, kind: String) -> Texture2D:
	var asset := _entry_asset(entry, kind)
	if _entry_asset_type(entry, kind) == "pokemon":
		var species := _optional_text(asset.get("formId"))
		if species.is_empty():
			species = _optional_text(asset.get("speciesName"), _optional_text(asset.get("speciesId")))
		return PokemonAssets.load_party_icon(species, bool(asset.get("shiny", false)))
	return _load_item_icon(
		str(asset.get("itemId", asset.get("id", ""))),
		str(asset.get("machineKind", "")),
		str(asset.get("machineMoveType", "")),
	)


func _load_item_icon(item_id: String, machine_kind: String = "", machine_move_type: String = "") -> Texture2D:
	var player_save := get_node_or_null("/root/PlayerSave")
	var cosmetic_gender := str(player_save.get("gender")) if player_save != null else "male"
	return ITEM_ICON_RESOLVER.load_icon(item_id, machine_kind, machine_move_type, cosmetic_gender)


func _list_caption(count: int) -> String:
	return _t("ui.exchange.catalog.%s" % active_tab, {"count": count})


func _selection_still_visible(entries: Array) -> bool:
	if selected_entry.is_empty():
		return false
	for value: Variant in entries:
		var entry := _dictionary(value)
		if _entry_selection_key(entry, selected_kind) == _entry_selection_key(selected_entry, selected_kind):
			selected_entry = entry.duplicate(true)
			return true
	return false


func _entry_matches_selection(entry: Dictionary, kind: String) -> bool:
	if selected_kind != kind:
		return false
	return _entry_selection_key(entry, kind) == _entry_selection_key(selected_entry, kind)


func _entry_selection_key(entry: Dictionary, kind: String) -> String:
	if kind == "wish_catalog":
		return "wish-catalog:%s" % _optional_text(entry.get("itemId"))
	if kind == "wish":
		return "wish:%s" % _optional_text(entry.get("id"))
	if kind != "sell":
		return "listing:%s" % _optional_text(entry.get("id"))
	if _entry_asset_type(entry, kind) == "pokemon":
		return "pokemon:%s" % _optional_text(entry.get("pokemonId"))
	return "item:%s" % _optional_text(entry.get("itemId"))


func _optional_text(value: Variant, fallback := "") -> String:
	if value == null:
		return fallback
	var text := str(value).strip_edges()
	return fallback if text.is_empty() or text == "<null>" else text


func _humanize_identifier(value: String, fallback := "") -> String:
	var normalized := value.strip_edges().replace("_", " ").replace("-", " ")
	return normalized.capitalize() if not normalized.is_empty() else fallback


func _content_name(kind: String, content_id: String, fallback: String) -> String:
	if content_id.is_empty():
		return fallback
	var content_localization := get_node_or_null("/root/ContentLocalization")
	if content_localization == null:
		return fallback
	return str(content_localization.call("display_name", kind, content_id, fallback))


func _labeled_control(label_text: String, control: Control) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", UI_TEXT)
	row.add_child(label)
	control.custom_minimum_size = Vector2(145, 36)
	if control is SpinBox:
		_apply_line_edit_style((control as SpinBox).get_line_edit())
	row.add_child(control)
	return row


func _set_status(message: String, color: Color) -> void:
	if status_label == null:
		return
	status_timer.stop()
	status_label.text = message
	status_label.visible = not message.is_empty()
	status_label.add_theme_color_override("font_color", color)
	if color == UI_GREEN:
		status_timer.start()


func _format_money(value: int) -> String:
	var digits := str(maxi(value, 0))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.right(3) + result
		digits = digits.left(digits.length() - 3)
	return digits + result


func _iv_summary(ivs: Dictionary) -> String:
	return "%d / %d / %d / %d / %d / %d" % [
		int(ivs.get("hp", 0)), int(ivs.get("atk", 0)), int(ivs.get("def", 0)),
		int(ivs.get("spa", 0)), int(ivs.get("spd", 0)), int(ivs.get("spe", 0)),
	]


func _new_request_id(prefix: String) -> String:
	return "%s-%d-%d" % [prefix, Time.get_unix_time_from_system(), randi()]


func _apply_button_style(button: Button, selected := false) -> void:
	var bg := Color("#12324af5") if selected else UI_INTERACTIVE
	var border := UI_CYAN if selected else UI_BORDER
	button.add_theme_stylebox_override("normal", _panel_style(bg, border, 8, 1))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#12324af5"), UI_CYAN, 8, 1))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("#173e5af5"), UI_CYAN, 8, 1))
	button.add_theme_stylebox_override("disabled", _panel_style(Color("#07111dcc"), Color("#263b4d99"), 8, 1))
	button.add_theme_stylebox_override("focus", _panel_style(Color("#12324af5"), UI_CYAN, 8, 2))
	button.add_theme_color_override("font_color", UI_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(UI_MUTED, 0.55))


func _apply_primary_navigation_style(button: Button, selected := false) -> void:
	var background := Color("#15566df5") if selected else Color("#071522b8")
	var border := UI_CYAN if selected else Color("#29465b88")
	button.add_theme_stylebox_override("normal", _panel_style(background, border, 9, 1))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#103047e8"), Color("#5fa9c2cc"), 9, 1))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("#0f465bf5"), UI_CYAN, 9, 1))
	button.add_theme_stylebox_override("disabled", _panel_style(Color("#07111dcc"), Color("#263b4d66"), 9, 1))
	button.add_theme_stylebox_override("focus", _panel_style(background, UI_CYAN, 9, 2))
	button.add_theme_color_override("font_color", Color.WHITE if selected else UI_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(UI_MUTED, 0.55))
	button.add_theme_font_size_override("font_size", 15)


func _apply_segment_button_style(button: Button, selected := false) -> void:
	var background := Color("#17384df2") if selected else Color.TRANSPARENT
	var border := Color("#47758f88") if selected else Color.TRANSPARENT
	button.add_theme_stylebox_override("normal", _panel_style(background, border, 6, 1 if selected else 0))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#0e2638dd"), Color("#355f7899"), 6, 1))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("#17384df2"), UI_CYAN, 6, 1))
	button.add_theme_stylebox_override("disabled", _panel_style(Color.TRANSPARENT, Color.TRANSPARENT, 6, 0))
	button.add_theme_stylebox_override("focus", _panel_style(background, UI_CYAN, 6, 1))
	button.add_theme_color_override("font_color", UI_CYAN if selected else UI_MUTED)
	button.add_theme_color_override("font_hover_color", UI_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(UI_MUTED, 0.5))


func _apply_category_button_style(button: Button, selected := false) -> void:
	var background := Color("#102b3ef0") if selected else Color("#07111d99")
	var border := Color("#5eb8cedd") if selected else Color("#29465b77")
	button.add_theme_stylebox_override("normal", _panel_style(background, border, 7, 1))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#102b3ef0"), Color("#5eb8cedd"), 7, 1))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("#14374df5"), UI_CYAN, 7, 1))
	button.add_theme_stylebox_override("disabled", _panel_style(Color("#07111dcc"), Color("#263b4d66"), 7, 1))
	button.add_theme_stylebox_override("focus", _panel_style(background, UI_CYAN, 7, 2))
	button.add_theme_color_override("font_color", UI_TEXT if selected else UI_MUTED)
	button.add_theme_color_override("font_disabled_color", Color(UI_MUTED, 0.5))


func _apply_utility_button_style(button: Button, selected := false) -> void:
	var background := Color("#0d2232dd") if selected else Color("#07111daa")
	var border := Color("#4c7a92bb") if selected else Color("#29465b66")
	button.add_theme_stylebox_override("normal", _panel_style(background, border, 7, 1))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#0d2232dd"), Color("#4c7a92bb"), 7, 1))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("#102b3ef0"), UI_CYAN, 7, 1))
	button.add_theme_stylebox_override("disabled", _panel_style(Color("#07111dcc"), Color("#263b4d55"), 7, 1))
	button.add_theme_stylebox_override("focus", _panel_style(background, UI_CYAN, 7, 1))
	button.add_theme_color_override("font_color", UI_TEXT if selected else UI_MUTED)
	button.add_theme_color_override("font_disabled_color", Color(UI_MUTED, 0.5))


func _apply_listing_button_style(button: Button, selected := false) -> void:
	var background := Color("#10293bed") if selected else Color("#081725cc")
	var border := Color("#65bfd5e6") if selected else Color("#29465b88")
	var width := 2 if selected else 1
	button.add_theme_stylebox_override("normal", _panel_style(background, border, 8, width))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#0e2638ed"), Color("#4f8da8cc"), 8, 1))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("#12324af5"), UI_CYAN, 8, 2))
	button.add_theme_stylebox_override("disabled", _panel_style(Color("#07111dcc"), Color("#263b4d66"), 8, 1))
	button.add_theme_stylebox_override("focus", _panel_style(background, UI_CYAN, 8, 2))
	button.add_theme_color_override("font_color", UI_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(UI_MUTED, 0.55))


func _apply_line_edit_style(input: LineEdit) -> void:
	input.add_theme_stylebox_override("normal", _input_style(Color("#030812e8"), UI_BORDER))
	input.add_theme_stylebox_override("focus", _input_style(Color("#071524f5"), UI_CYAN, 2))
	input.add_theme_stylebox_override("read_only", _input_style(Color("#07111dcc"), Color("#263b4d99")))
	input.add_theme_color_override("font_color", UI_TEXT)
	input.add_theme_color_override("font_uneditable_color", Color(UI_MUTED, 0.7))
	input.add_theme_color_override("font_placeholder_color", Color(UI_MUTED, 0.75))
	input.add_theme_color_override("caret_color", UI_CYAN)
	input.add_theme_color_override("selection_color", Color(UI_CYAN, 0.28))
	input.add_theme_color_override("clear_button_color", UI_MUTED)
	input.add_theme_color_override("clear_button_color_pressed", UI_TEXT)


func _input_style(background: Color, border: Color, border_width := 1) -> StyleBoxFlat:
	var style := _panel_style(background, border, 8, border_width)
	style.content_margin_left = 11
	style.content_margin_top = 6
	style.content_margin_right = 9
	style.content_margin_bottom = 6
	return style


func _apply_primary_button_style(button: Button) -> void:
	_apply_button_style(button)
	button.add_theme_stylebox_override("normal", _panel_style(Color("#15566df5"), UI_CYAN, 8, 1))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#1c6d87f5"), Color("#b8f6ff"), 8, 1))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("#0f465bf5"), UI_CYAN, 8, 1))
	button.add_theme_color_override("font_color", UI_TEXT)


func _apply_danger_button_style(button: Button) -> void:
	_apply_button_style(button)
	button.add_theme_stylebox_override("normal", _panel_style(Color("#5a1e2bf5"), UI_DANGER, 8, 1))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#78283af5"), Color("#ff9aaa"), 8, 1))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("#451720f5"), UI_DANGER, 8, 1))
	button.add_theme_color_override("font_color", UI_TEXT)


func _panel_style(background: Color, border: Color, radius: int, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style


func _compact_panel_style(
	background: Color,
	border: Color,
	radius: int,
	width: int,
	horizontal_margin: int,
	vertical_margin: int
) -> StyleBoxFlat:
	var style := _panel_style(background, border, radius, width)
	style.content_margin_left = horizontal_margin
	style.content_margin_right = horizontal_margin
	style.content_margin_top = vertical_margin
	style.content_margin_bottom = vertical_margin
	return style


func _clear_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _t(key: String, values := {}) -> String:
	var localization := get_node_or_null("/root/LocalizationManager")
	return str(localization.call("text", key, values)) if localization != null else key


func _dictionary(value: Variant) -> Dictionary:
	return value as Dictionary if value is Dictionary else {}


func _array(value: Variant) -> Array:
	return value as Array if value is Array else []
