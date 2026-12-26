extends PanelContainer

const ArenaCameraPolicy := preload("res://scripts/services/aether_clash_camera_policy.gd")

signal closed

@export var defer_android_tabs := false
var _controls_ready := false

const ExternalLinks = preload("res://scripts/core/external_links.gd")
const LanguageSelectorStyle := preload("res://scripts/ui/language_selector_style.gd")
const StorageConfirmation := preload("res://scripts/ui/aether_confirmation_dialog.gd")
const LOGIN_SCENE_PATH := "res://scenes/interface/login_screen.tscn"
const LOADING_SCENE_PATH := "res://scenes/interface/loading_screen.tscn"
const MINIMUM_MENU_SIZE := Vector2(900, 680)
const NAVIGATION_WIDTH := 208.0
const NAVIGATION_BUTTON_HEIGHT := 46.0
const UI_BG := Color("#07111ff7")
const UI_SLOT_BG := Color("#0d1c30eb")
const UI_ROW_BG := Color("#0a1829c7")
const UI_INPUT_BG := Color("#050d1aed")
const UI_BORDER := Color("#7aa7f4")
const UI_BORDER_SOFT := Color("#315070")
const UI_BORDER_FOCUS := Color("#7aa7f4")
const UI_TEXT := Color("#f1f5fb")
const UI_MUTED_TEXT := Color("#aebbc9")
const UI_SECTION_TEXT := Color("#b980ff")
const UI_PURPLE_HOVER := Color("#b980ff")
const UI_DANGER := Color("#ff6b74")
const UI_DANGER_BG := Color("#2a1015e8")
const ACCOUNT_DIALOG_STATUS_HEIGHT := 30.0
const PRIVACY_DIALOG_STATUS_HEIGHT := 38.0
const LOGOUT_CONFIRM_SIZE := Vector2(360, 154)
const LOGOUT_CONFIRM_Z_INDEX := 2200

@onready var settings_layout: VBoxContainer = $MarginContainer/VBoxContainer
@onready var battle_animations_check_box: CheckBox = $MarginContainer/VBoxContainer/BattleAnimationsCheckBox
@onready var weather_effects_check_box: CheckBox = $MarginContainer/VBoxContainer/WeatherEffectsCheckBox
@onready var terrain_effects_check_box: CheckBox = $MarginContainer/VBoxContainer/TerrainEffectsCheckBox
var android_profile_options: OptionButton
var android_profile_hint: Label
var android_advice: Control
var android_retest_button: Button
var android_battery_toggle: CheckBox
var android_adaptive_toggle: CheckBox
var android_quality_options: OptionButton
var desktop_quality_options: OptionButton
var desktop_fps_options: OptionButton
var android_fps_options: OptionButton
var android_performance_toggle: CheckBox
var desktop_performance_toggle: CheckBox
var performance_details_check_box: CheckBox
var performance_check_box: CheckBox
var display_own_name_check_box: CheckBox
var hide_other_players_check_box: CheckBox
var language_label: Label
var language_options_button: OptionButton
var battle_presentation_options: OptionButton
var battle_presentation_hint: Label
var battle_camera_motion_toggle: CheckBox
var android_move_camera_toggle: CheckBox
var android_idle_camera_toggle: CheckBox
var sprite_storage_button: Button
var model_storage_button: Button
var sprite_storage_hint: Label
var model_storage_hint: Label
var storage_feedback_label: Label
var storage_refresh_elapsed := 0.0
var storage_confirm_dialog: StorageConfirmation
var terminology_label: Label
var terminology_options_button: OptionButton
var terminology_hint_label: Label
var input_binding_buttons: Dictionary = {}
var input_binding_capture_action := ""
@onready var fullscreen_check_box: CheckBox = $MarginContainer/VBoxContainer/FullscreenCheckBox
@onready var resolution_options_button: OptionButton = $MarginContainer/VBoxContainer/ResolutionOptionsButton
var world_pixel_scale_label: Label
var world_pixel_scale_options_button: OptionButton
var world_pixel_scale_hint_label: Label
var ui_scale_label: Label
var ui_scale_slider: HSlider
var ui_scale_value_label: Label
var compact_navigation: OptionButton
var cursor_scale_label: Label
var cursor_scale_slider: HSlider
var cursor_scale_value_label: Label
@onready var master_volume_slider: HSlider = $MarginContainer/VBoxContainer/MasterVolumeRow/MasterVolumeSlider
@onready var master_volume_value_label: Label = $MarginContainer/VBoxContainer/MasterVolumeRow/MasterVolumeValueLabel
@onready var music_volume_slider: HSlider = $MarginContainer/VBoxContainer/MusicVolumeRow/MusicVolumeSlider
@onready var music_volume_value_label: Label = $MarginContainer/VBoxContainer/MusicVolumeRow/MusicVolumeValueLabel
@onready var battle_music_options_button: OptionButton = $MarginContainer/VBoxContainer/BattleMusicOptionsButton
@onready var battle_sfx_volume_slider: HSlider = $MarginContainer/VBoxContainer/BattleSfxVolumeRow/BattleSfxVolumeSlider
@onready var battle_sfx_volume_value_label: Label = $MarginContainer/VBoxContainer/BattleSfxVolumeRow/BattleSfxVolumeValueLabel
@onready var overworld_sfx_volume_slider: HSlider = $MarginContainer/VBoxContainer/OverworldSfxVolumeRow/OverworldSfxVolumeSlider
@onready var overworld_sfx_volume_value_label: Label = $MarginContainer/VBoxContainer/OverworldSfxVolumeRow/OverworldSfxVolumeValueLabel
@onready var pokemon_cry_volume_slider: HSlider = $MarginContainer/VBoxContainer/PokemonCryVolumeRow/PokemonCryVolumeSlider
@onready var pokemon_cry_volume_value_label: Label = $MarginContainer/VBoxContainer/PokemonCryVolumeRow/PokemonCryVolumeValueLabel
@onready var ui_volume_slider: HSlider = $MarginContainer/VBoxContainer/UiVolumeRow/UiVolumeSlider
@onready var ui_volume_value_label: Label = $MarginContainer/VBoxContainer/UiVolumeRow/UiVolumeValueLabel
@onready var notification_volume_slider: HSlider = $MarginContainer/VBoxContainer/NotificationVolumeRow/NotificationVolumeSlider
@onready var notification_volume_value_label: Label = $MarginContainer/VBoxContainer/NotificationVolumeRow/NotificationVolumeValueLabel
@onready var close_button: Button = $MarginContainer/VBoxContainer/Header/CloseButton

var loading_controls := false
var logging_out := false
var logout_confirmation_requested := false
var tab_container: TabContainer
var settings_workspace: HBoxContainer
var settings_navigation: VBoxContainer
var settings_navigation_panel: PanelContainer
var settings_navigation_buttons: Array[Button] = []
var settings_footer: HBoxContainer
var autosave_label: Label
var account_tab_root: Control
var account_user_label: Label
var account_status_label: Label
var account_portal_button: Button
var account_portal_note_label: Label
var edit_account_button: Button
var logout_button: Button
var exit_game_button: Button
var credits_button: Button
var credits_status_label: Label
var about_version_label: Label
var support_report_status_label: Label
var support_view_report_button: Button
var support_copy_report_button: Button
var logout_confirm_dialog: PanelContainer
var logout_confirm_return_button: Button
var logout_confirm_cancel_button: Button
var logout_confirm_title_label: Label
var logout_confirm_message_label: Label
var account_return_note_label: Label
var account_details_dialog: PanelContainer
var account_details_panel: PanelContainer
var account_dialog_status_label: Label
var account_confirm_button: Button
var account_cancel_button: Button
var account_display_name_input: LineEdit
var account_current_password_input: LineEdit
var account_new_password_input: LineEdit
var account_confirm_password_input: LineEdit
var privacy_manage_button: Button
var privacy_export_button: Button
var delete_account_button: Button
var privacy_dialog: PanelContainer
var privacy_dialog_title_label: Label
var privacy_dialog_message_label: Label
var privacy_password_input: LineEdit
var privacy_delete_confirmation_input: LineEdit
var privacy_dialog_status_label: Label
var privacy_open_folder_button: Button
var privacy_confirm_button: Button
var privacy_cancel_button: Button
var privacy_action := ""
var privacy_action_busy := false
var privacy_last_export_path := ""
var account_status_key := ""
var account_status_values: Dictionary = {}
var account_status_is_error := false
var account_dialog_status_key := ""
var account_dialog_status_values: Dictionary = {}
var account_dialog_status_is_error := false
var _styled_navigation_tab := -1


func _ready() -> void:
	add_to_group("performance_menu")
	if is_instance_valid(SettingsManager.android_session):
		visibility_changed.connect(SettingsManager.android_session.menu_visibility_changed)
	custom_minimum_size = MINIMUM_MENU_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Only the permanent overworld HUD opts in. Login and battle menus
	# still initialize immediately when their own scenes are instantiated.
	if not defer_android_tabs or OS.get_name() != "Android":
		_ensure_controls()
	visible = false


func _ensure_controls() -> void:
	if _controls_ready:
		return
	_controls_ready = true
	_setup_tabs()
	_setup_logout_confirm_dialog()
	_apply_premium_styles()
	if WindowFit.is_mobile_browser_ui():
		_apply_touch_style(self)
	LanguageSelectorStyle.configure(language_options_button)
	LanguageSelectorStyle.configure(terminology_options_button)
	_configure_graphics_dropdowns()
	battle_animations_check_box.toggled.connect(_on_battle_animations_toggled)
	weather_effects_check_box.toggled.connect(_on_weather_effects_toggled)
	terrain_effects_check_box.toggled.connect(_on_terrain_effects_toggled)
	display_own_name_check_box.toggled.connect(_on_display_own_name_toggled)
	hide_other_players_check_box.toggled.connect(_on_hide_other_players_toggled)
	performance_details_check_box.toggled.connect(_on_performance_details_toggled)
	performance_check_box.toggled.connect(_on_performance_toggled)
	fullscreen_check_box.toggled.connect(_on_fullscreen_toggled)
	resolution_options_button.item_selected.connect(_on_resolution_selected)
	world_pixel_scale_options_button.item_selected.connect(_on_world_pixel_scale_selected)
	ui_scale_slider.value_changed.connect(_on_ui_scale_changed)
	cursor_scale_slider.value_changed.connect(_on_cursor_scale_changed)
	master_volume_slider.value_changed.connect(_on_master_volume_changed)
	music_volume_slider.value_changed.connect(_on_music_volume_changed)
	battle_music_options_button.item_selected.connect(_on_battle_music_selected)
	battle_sfx_volume_slider.value_changed.connect(_on_battle_sfx_volume_changed)
	overworld_sfx_volume_slider.value_changed.connect(_on_overworld_sfx_volume_changed)
	pokemon_cry_volume_slider.value_changed.connect(_on_pokemon_cry_volume_changed)
	ui_volume_slider.value_changed.connect(_on_ui_volume_changed)
	notification_volume_slider.value_changed.connect(_on_notification_volume_changed)
	language_options_button.item_selected.connect(_on_language_selected)
	terminology_options_button.item_selected.connect(_on_terminology_selected)
	account_portal_button.pressed.connect(_on_account_portal_button_pressed)
	logout_button.pressed.connect(_on_logout_button_pressed)
	exit_game_button.pressed.connect(_on_exit_game_button_pressed)
	credits_button.pressed.connect(_on_credits_button_pressed)
	support_view_report_button.pressed.connect(_on_view_crash_report_pressed)
	support_copy_report_button.pressed.connect(_on_copy_crash_report_pressed)
	close_button.pressed.connect(close)
	if not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)
	_apply_settings_to_controls()
	_refresh_localized_content()
	DesktopAssetUsageService.usage_updated.connect(_refresh_asset_storage_controls)


func _configure_graphics_dropdowns() -> void:
	for dropdown: OptionButton in [
		resolution_options_button,
		world_pixel_scale_options_button,
	]:
		LanguageSelectorStyle.configure(dropdown)


func show_graphics_tab() -> void:
	_ensure_controls()
	tab_container.current_tab = 2
	_focus_active_navigation_button()


func open(context: String = "game") -> void:
	_ensure_controls()
	_apply_settings_to_controls()
	DesktopAssetUsageService.request_refresh()
	_refresh_asset_storage_controls()
	_apply_context(context)
	_refresh_impersonation_account_controls()
	_refresh_support_report_state()
	visible = true
	_focus_active_navigation_button()


func _process(_delta: float) -> void:
	if visible:
		_fit_to_viewport()
		storage_refresh_elapsed += _delta
		if storage_refresh_elapsed >= 0.5:
			storage_refresh_elapsed = 0.0
			_refresh_asset_storage_controls()
	if OS.has_feature("web") and visible and fullscreen_check_box != null:
		fullscreen_check_box.set_pressed_no_signal(SettingsManager.fullscreen)
		fullscreen_check_box.disabled = not bool(JavaScriptBridge.eval("Boolean(window.pokeaetherFullscreen?.supported())", true))
		var error: Variant = JavaScriptBridge.eval("window.pokeaetherFullscreen?.error() || ''", true)
		fullscreen_check_box.tooltip_text = str(error) if error != null else ""
		resolution_options_button.disabled = true
	if visible and world_pixel_scale_options_button != null:
		if world_pixel_scale_options_button.disabled != (OS.has_feature("web") or ArenaCameraPolicy.is_locked(get_tree())):
			_apply_world_pixel_scale_options_to_control()


func _apply_touch_style(node: Node) -> void:
	if node is Label:
		var label := node as Label
		label.add_theme_font_size_override("font_size", maxi(20, label.get_theme_font_size("font_size")))
	elif node is BaseButton:
		var button := node as BaseButton
		button.custom_minimum_size.y = maxf(64, button.custom_minimum_size.y)
		button.add_theme_font_size_override("font_size", 20)
	elif node is HSlider:
		(node as HSlider).custom_minimum_size.y = 64
	for child in node.get_children():
		_apply_touch_style(child)


func _fit_to_viewport() -> void:
	var available := get_viewport_rect().size - Vector2(24, 24)
	var menu_size := get_combined_minimum_size().max(custom_minimum_size)
	var factor := minf(1.0, minf(available.x / menu_size.x, available.y / menu_size.y))
	if anchor_left or anchor_right or anchor_top or anchor_bottom:
		set_anchors_preset(Control.PRESET_TOP_LEFT)
	if size != menu_size:
		size = menu_size
	var desired_scale := Vector2.ONE * maxf(factor, 0.1)
	if scale != desired_scale:
		scale = desired_scale
	var centered := (get_viewport_rect().size - size * scale) * 0.5
	if position != centered:
		position = centered
	if compact_navigation != null:
		for index in compact_navigation.item_count:
			var tab_index := compact_navigation.get_item_id(index)
			var title := tab_container.get_tab_title(tab_index)
			if compact_navigation.get_item_text(index) != title:
				compact_navigation.set_item_text(index, title)
			var hidden := tab_container.is_tab_hidden(tab_index)
			if compact_navigation.is_item_disabled(index) != hidden:
				compact_navigation.set_item_disabled(index, hidden)
		if compact_navigation.selected != tab_container.current_tab:
			compact_navigation.select(tab_container.current_tab)


func show_impersonation_return_confirmation() -> void:
	if not AuthService.is_impersonating():
		return
	open("game")
	if tab_container != null and account_tab_root != null:
		tab_container.current_tab = account_tab_root.get_index()
		_refresh_navigation_state()
	_show_logout_confirm_dialog()


func close() -> void:
	if is_instance_valid(android_advice):
		android_advice._cancel()
	if storage_confirm_dialog != null:
		storage_confirm_dialog.hide_dialog()
	if account_details_dialog != null:
		_hide_account_details_dialog()
	if privacy_dialog != null:
		_hide_privacy_dialog()
	logout_confirmation_requested = false
	if logout_confirm_dialog != null:
		_hide_logout_confirm_dialog()
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not input_binding_capture_action.is_empty() and event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		if key_event.keycode == KEY_ESCAPE or key_event.physical_keycode == KEY_ESCAPE:
			_cancel_input_binding_capture()
		else:
			var keycode := key_event.physical_keycode
			if keycode == KEY_NONE:
				keycode = key_event.keycode
			if keycode != KEY_NONE:
				SettingsManager.set_input_binding(input_binding_capture_action, keycode)
				input_binding_capture_action = ""
				_refresh_input_binding_buttons()
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("ui_cancel"):
		return

	if is_instance_valid(android_advice):
		android_advice._cancel()
	elif storage_confirm_dialog != null and storage_confirm_dialog.visible:
		storage_confirm_dialog.hide_dialog()
	elif privacy_dialog != null and privacy_dialog.visible:
		_hide_privacy_dialog()
	elif account_details_dialog != null and account_details_dialog.visible:
		_hide_account_details_dialog()
	elif logout_confirm_dialog != null and logout_confirm_dialog.visible:
		_hide_logout_confirm_dialog()
	else:
		close()
	get_viewport().set_input_as_handled()


func _apply_settings_to_controls() -> void:
	loading_controls = true
	if desktop_quality_options != null:
		desktop_quality_options.select(SettingsManager.BattleQuality.PRESETS.find(SettingsManager.desktop_battle_quality_preset))
		desktop_fps_options.select(SettingsManager.BattleQuality.FPS_LIMITS.find(SettingsManager.desktop_fps_limit))
	if android_quality_options != null:
		_refresh_android_profile_controls()
	if android_performance_toggle != null:
		android_performance_toggle.set_pressed_no_signal(SettingsManager.share_android_performance)
	if desktop_performance_toggle != null:
		desktop_performance_toggle.set_pressed_no_signal(SettingsManager.share_desktop_performance)
	if battle_presentation_options != null:
		for index in battle_presentation_options.item_count:
			if battle_presentation_options.get_item_metadata(index) == SettingsManager.battle_presentation_mode:
				battle_presentation_options.select(index)
	if battle_camera_motion_toggle != null:
		battle_camera_motion_toggle.button_pressed = SettingsManager.battle_3d_camera_motion
	if android_move_camera_toggle != null:
		android_move_camera_toggle.button_pressed = SettingsManager.android_3d_move_camera
	if android_idle_camera_toggle != null:
		android_idle_camera_toggle.button_pressed = SettingsManager.android_3d_idle_camera_motion
	battle_animations_check_box.button_pressed = SettingsManager.battle_animations
	weather_effects_check_box.button_pressed = SettingsManager.weather_effects
	terrain_effects_check_box.button_pressed = SettingsManager.terrain_effects
	display_own_name_check_box.button_pressed = SettingsManager.display_own_name
	hide_other_players_check_box.button_pressed = SettingsManager.hide_other_players
	_apply_language_options_to_control()
	_apply_terminology_options_to_control()


	performance_details_check_box.button_pressed = SettingsManager.performance_details
	performance_check_box.button_pressed = SettingsManager.show_performance
	fullscreen_check_box.button_pressed = SettingsManager.fullscreen
	_apply_resolution_options_to_control()
	_apply_world_pixel_scale_options_to_control()
	resolution_options_button.disabled = SettingsManager.fullscreen
	_set_percentage_control(ui_scale_slider, ui_scale_value_label, SettingsManager.ui_scale)
	_set_percentage_control(cursor_scale_slider, cursor_scale_value_label, SettingsManager.cursor_scale)

	_set_volume_control(master_volume_slider, master_volume_value_label, SettingsManager.master_volume)
	_set_volume_control(music_volume_slider, music_volume_value_label, SettingsManager.music_volume)
	_apply_battle_music_options_to_control()
	_set_volume_control(battle_sfx_volume_slider, battle_sfx_volume_value_label, SettingsManager.battle_sfx_volume)
	_set_volume_control(overworld_sfx_volume_slider, overworld_sfx_volume_value_label, SettingsManager.overworld_sfx_volume)
	_set_volume_control(pokemon_cry_volume_slider, pokemon_cry_volume_value_label, SettingsManager.pokemon_cry_volume)
	_set_volume_control(ui_volume_slider, ui_volume_value_label, SettingsManager.ui_volume)
	_set_volume_control(notification_volume_slider, notification_volume_value_label, SettingsManager.notification_volume)
	_refresh_input_binding_buttons()

	loading_controls = false


func _setup_tabs() -> void:
	if tab_container != null:
		return

	tab_container = TabContainer.new()
	tab_container.name = "SettingsTabs"
	tab_container.tabs_visible = false
	tab_container.use_hidden_tabs_for_min_size = false
	tab_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.tab_changed.connect(_on_settings_tab_changed)

	settings_workspace = HBoxContainer.new()
	settings_workspace.name = "SettingsWorkspace"
	settings_workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_workspace.add_theme_constant_override("separation", 16)
	settings_layout.add_child(settings_workspace)
	settings_layout.move_child(settings_workspace, 1)

	settings_navigation_panel = PanelContainer.new()
	settings_navigation_panel.name = "SettingsNavigationPanel"
	settings_navigation_panel.custom_minimum_size.x = NAVIGATION_WIDTH
	settings_navigation_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_workspace.add_child(settings_navigation_panel)

	var navigation_margin := MarginContainer.new()
	navigation_margin.add_theme_constant_override("margin_left", 10)
	navigation_margin.add_theme_constant_override("margin_top", 12)
	navigation_margin.add_theme_constant_override("margin_right", 10)
	navigation_margin.add_theme_constant_override("margin_bottom", 12)
	settings_navigation_panel.add_child(navigation_margin)

	settings_navigation = VBoxContainer.new()
	settings_navigation.name = "SettingsNavigation"
	settings_navigation.add_theme_constant_override("separation", 6)
	navigation_margin.add_child(settings_navigation)

	var content_panel := PanelContainer.new()
	content_panel.name = "SettingsContentPanel"
	content_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color("#081522e8"), Color("#315070cc"), 12, 1)
	)
	settings_workspace.add_child(content_panel)
	content_panel.add_child(tab_container)

	var general_tab := _create_tab_content(
		"General", "ui.settings.tab.general", "ui.settings.section.gameplay_subtitle"
	)
	var language_tab := _create_tab_content(
		"Language", "ui.settings.tab.language", "ui.settings.section.language_subtitle"
	)
	var graphics_tab := _create_tab_content(
		"Graphics", "ui.settings.tab.graphics", "ui.settings.section.display_subtitle"
	)
	var sound_tab := _create_tab_content(
		"Sound", "ui.settings.tab.sound", "ui.settings.section.audio_mix_subtitle"
	)
	var controls_tab := _create_tab_content(
		"Controls", "ui.settings.tab.controls", "ui.settings.section.controls_subtitle"
	)
	var account_tab := _create_tab_content(
		"Account", "ui.settings.tab.account", "ui.settings.account.page_subtitle"
	)
	var support_tab := _create_tab_content(
		"Support", "ui.settings.tab.support", "ui.settings.support.description"
	)
	var about_tab := _create_tab_content(
		"About", "ui.settings.tab.about", "ui.settings.about.description"
	)
	account_tab_root = account_tab.get_parent().get_parent().get_parent() as Control
	_build_navigation()
	if WindowFit.is_mobile_browser_ui():
		settings_navigation_panel.hide()
		compact_navigation = OptionButton.new()
		compact_navigation.name = "CompactSettingsNavigation"
		compact_navigation.custom_minimum_size.y = 44
		for index in tab_container.get_tab_count():
			compact_navigation.add_item(tab_container.get_tab_title(index), index)
		compact_navigation.item_selected.connect(func(index: int): tab_container.current_tab = compact_navigation.get_item_id(index))
		settings_layout.add_child(compact_navigation)
		settings_layout.move_child(compact_navigation, 1)
		custom_minimum_size = Vector2(540, 500)
	if OS.has_feature("android"):
		_create_android_quality_controls(graphics_tab)
	elif OS.has_feature("pc"):
		_create_desktop_quality_controls(graphics_tab)
	_create_world_pixel_scale_control()
	_create_ui_scale_control()
	_create_cursor_scale_control()

	language_label = Label.new()
	_set_localized_text(language_label, "ui.settings.language")
	language_options_button = OptionButton.new()
	language_options_button.name = "LanguageOptionsButton"
	language_options_button.focus_mode = Control.FOCUS_ALL
	terminology_label = Label.new()
	_set_localized_text(terminology_label, "ui.settings.terminology")
	terminology_options_button = OptionButton.new()
	terminology_options_button.name = "TerminologyOptionsButton"
	terminology_options_button.focus_mode = Control.FOCUS_ALL
	terminology_hint_label = Label.new()
	terminology_hint_label.name = "TerminologyHintLabel"
	terminology_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_localized_text(terminology_hint_label, "ui.settings.terminology_hint")
	_create_display_own_name_check_box()
	_create_hide_other_players_check_box()
	var gameplay_rows: Array = [
		_create_toggle_setting(battle_animations_check_box, "ui.settings.enable_move_animations"),
		_create_toggle_setting(weather_effects_check_box, "ui.settings.enable_weather_effects"),
		_create_toggle_setting(terrain_effects_check_box, "ui.settings.enable_terrain_effects"),
		_create_toggle_setting(display_own_name_check_box, "ui.settings.display_own_name"),
		_create_toggle_setting(hide_other_players_check_box, "ui.settings.hide_other_players"),
	]
	_move_nodes_to_container(general_tab, gameplay_rows)
	if not OS.has_feature("mobile"):
		var layout_options := OptionButton.new()
		layout_options.name = "BattleUILayoutOptions"
		layout_options.add_item("Full screen")
		layout_options.add_item("Classic (single battles)")
		layout_options.select(1 if SettingsManager.battle_ui_layout == "classic" else 0)
		layout_options.item_selected.connect(func(index): SettingsManager.set_battle_ui_layout("classic" if index == 1 else "immersive"))
		var layout_label := Label.new()
		layout_label.text = "Battle UI (next battle)"
		general_tab.add_child(_create_labeled_control_row(layout_label, layout_options))
	if SettingsManager.supports_3d_presentation():
		var presentation_label := Label.new()
		presentation_label.text = "Battle visuals (next battle)"
		battle_presentation_options = OptionButton.new()
		battle_presentation_options.name = "BattlePresentationOptions"
		var modes := PackedStringArray(["2d", "3d"] if SettingsManager.is_android_3d_experimental() else ["2d", "2.5d", "3d"])
		for mode in modes:
			var title: String = {"2d": "2D — animated sprites", "2.5d": "2.5D — models, 2D background", "3d": "3D — models and 3D arena"}[mode]
			if mode == "3d" and SettingsManager.is_android_3d_experimental():
				title = LocalizationManager.text("ui.visual_choice.android.choose.3d")
			battle_presentation_options.add_item(title)
			battle_presentation_options.set_item_metadata(battle_presentation_options.item_count - 1, mode)
		battle_presentation_options.item_selected.connect(func(index):
			if not loading_controls:
				SettingsManager.set_battle_presentation_mode(str(battle_presentation_options.get_item_metadata(index)))
				if android_profile_options != null:
					_refresh_android_profile_controls())
		var presentation_hint := Label.new()
		battle_presentation_hint = presentation_hint
		presentation_hint.text = LocalizationManager.text("ui.visual_choice.android.settings_hint") if SettingsManager.is_android_3d_experimental() else "2.5D and 3D share models. If a model is unavailable, the battle uses 2D sprites."
		presentation_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		general_tab.add_child(_create_labeled_control_row(presentation_label, battle_presentation_options, presentation_hint))
		if SettingsManager.is_android_3d_experimental():
			_create_android_move_camera_toggle(graphics_tab)
			_create_android_idle_camera_toggle(graphics_tab)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		battle_camera_motion_toggle = CheckBox.new()
		battle_camera_motion_toggle.name = "BattleCameraMotionToggle"
		battle_camera_motion_toggle.text = "Gentle 3D camera movement"
		battle_camera_motion_toggle.toggled.connect(func(enabled):
			if not loading_controls:
				SettingsManager.set_battle_3d_camera_motion(enabled))
		graphics_tab.add_child(battle_camera_motion_toggle)
		sprite_storage_button = Button.new()
		sprite_storage_button.name = "RemoveSpriteFiles"
		sprite_storage_button.custom_minimum_size.y = 40
		_set_localized_text(sprite_storage_button, "ui.settings.storage.remove")
		sprite_storage_button.pressed.connect(_confirm_remove_sprites)
		model_storage_button = Button.new()
		model_storage_button.name = "RemoveModelFiles"
		model_storage_button.custom_minimum_size.y = 40
		_set_localized_text(model_storage_button, "ui.settings.storage.remove")
		model_storage_button.pressed.connect(_confirm_remove_models)
		var sprite_storage_label := Label.new()
		_set_localized_text(sprite_storage_label, "ui.settings.storage.sprites")
		var model_storage_label := Label.new()
		_set_localized_text(model_storage_label, "ui.settings.storage.models")
		sprite_storage_hint = Label.new()
		model_storage_hint = Label.new()
		var sprite_storage_row := _create_labeled_control_row(sprite_storage_label, sprite_storage_button, sprite_storage_hint, 164)
		var model_storage_row := _create_labeled_control_row(model_storage_label, model_storage_button, model_storage_hint, 164)
		graphics_tab.add_child(sprite_storage_row)
		graphics_tab.add_child(model_storage_row)
		storage_feedback_label = Label.new()
		storage_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		storage_feedback_label.hide()
		graphics_tab.add_child(storage_feedback_label)
		_wrap_settings_section(graphics_tab, "ui.settings.storage.title", "ui.settings.storage.hint",
			[sprite_storage_row, model_storage_row, storage_feedback_label])
		storage_confirm_dialog = preload("res://scenes/interface/aether_confirmation_dialog.tscn").instantiate()
		add_child(storage_confirm_dialog)
		_set_localized_text(storage_confirm_dialog.title_label, "ui.settings.storage.confirm_title")
		_set_localized_text(storage_confirm_dialog.confirm_button, "ui.settings.storage.remove")
		_set_localized_text(storage_confirm_dialog.cancel_button, "common.cancel")
	_wrap_settings_section(
		general_tab,
		"",
		"",
		general_tab.get_children()
	)
	var language_row := _create_labeled_control_row(language_label, language_options_button)
	var terminology_row := _create_labeled_control_row(
		terminology_label, terminology_options_button, terminology_hint_label
	)
	_move_nodes_to_container(language_tab, [language_row, terminology_row])
	_wrap_settings_section(
		language_tab,
		"",
		"",
		language_tab.get_children()
	)
	var display_label := fullscreen_check_box.get_node("../DisplayLabel") as Label
	var resolution_label := resolution_options_button.get_node("../ResolutionLabel") as Label
	performance_check_box = CheckBox.new()
	performance_check_box.name = "PerformanceCheckBox"
	performance_check_box.focus_mode = Control.FOCUS_ALL
	var performance_row := _create_toggle_setting(performance_check_box, "ui.settings.show_performance")
	var performance_hint := Label.new()
	performance_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	performance_hint.add_theme_font_size_override("font_size", 12)
	performance_hint.add_theme_color_override("font_color", UI_MUTED_TEXT)
	_set_localized_text(performance_hint, "ui.settings.performance_hint")
	performance_details_check_box = CheckBox.new()
	performance_details_check_box.name = "PerformanceDetailsCheckBox"
	var performance_details_row := _create_toggle_setting(
		performance_details_check_box, "ui.settings.performance_details"
	)
	var performance_details_hint := Label.new()
	performance_details_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	performance_details_hint.add_theme_font_size_override("font_size", 12)
	performance_details_hint.add_theme_color_override("font_color", UI_MUTED_TEXT)
	_set_localized_text(performance_details_hint, "ui.settings.performance_details_hint")
	var fullscreen_row := _create_toggle_setting(fullscreen_check_box, "ui.settings.fullscreen")
	var resolution_row := _create_labeled_control_row(
		resolution_label, resolution_options_button
	)
	if OS.has_feature("mobile"):
		fullscreen_row.hide()
		resolution_row.hide()
	var world_scale_row := _create_labeled_control_row(
		world_pixel_scale_label, world_pixel_scale_options_button, world_pixel_scale_hint_label
	)
	var ui_scale_row := _create_labeled_control_row(ui_scale_label, ui_scale_slider.get_parent() as Control)
	var cursor_scale_row := _create_labeled_control_row(
		cursor_scale_label, cursor_scale_slider.get_parent() as Control
	)
	if display_label != null:
		display_label.get_parent().remove_child(display_label)
		display_label.queue_free()
	_move_nodes_to_container(graphics_tab, [
		fullscreen_row,
		resolution_row,
		world_scale_row,
		ui_scale_row,
		cursor_scale_row,
		performance_row,
		performance_hint,
		performance_details_row,
		performance_details_hint,
	])
	_wrap_settings_section(graphics_tab, "ui.settings.section.display", "", [
		fullscreen_row,
		resolution_row,
		world_scale_row,
		ui_scale_row,
		cursor_scale_row,
		performance_row,
		performance_hint,
		performance_details_row,
		performance_details_hint,
	])
	var audio_label := master_volume_slider.get_node("../../AudioLabel") as Label
	var battle_music_label := battle_music_options_button.get_node("../BattleMusicLabel") as Label
	var battle_music_row := _create_labeled_control_row(
		battle_music_label, battle_music_options_button
	)
	if audio_label != null:
		audio_label.get_parent().remove_child(audio_label)
		audio_label.queue_free()
	for volume_row: Control in [
		master_volume_slider.get_parent(),
		music_volume_slider.get_parent(),
		battle_sfx_volume_slider.get_parent(),
		overworld_sfx_volume_slider.get_parent(),
		pokemon_cry_volume_slider.get_parent(),
		ui_volume_slider.get_parent(),
		notification_volume_slider.get_parent(),
	]:
		volume_row.custom_minimum_size.y = 38.0
		var volume_label := volume_row.get_child(0) as Label
		volume_label.custom_minimum_size.x = 170.0
		volume_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wrap_settings_section(sound_tab, "ui.settings.section.sound_general", "", [
		master_volume_slider.get_parent(),
		music_volume_slider.get_parent(),
		battle_music_row,
	])
	_wrap_settings_section(sound_tab, "ui.settings.section.sound_game", "", [
		battle_sfx_volume_slider.get_parent(),
		overworld_sfx_volume_slider.get_parent(),
		pokemon_cry_volume_slider.get_parent(),
	])
	_wrap_settings_section(sound_tab, "ui.settings.section.sound_interface", "", [
		ui_volume_slider.get_parent(),
		notification_volume_slider.get_parent(),
	])
	_build_controls_tab(controls_tab)
	_build_account_tab(account_tab)
	_build_support_tab(support_tab)
	_build_about_tab(about_tab)
	_create_settings_footer()


func _apply_context(context: String) -> void:
	var show_account_tab := context != "login"
	if exit_game_button != null:
		exit_game_button.visible = show_account_tab
	if account_tab_root != null:
		account_tab_root.visible = show_account_tab
		var account_tab_index: int = account_tab_root.get_index()
		if tab_container != null and tab_container.has_method("set_tab_hidden"):
			tab_container.call("set_tab_hidden", account_tab_index, not show_account_tab)
		if account_tab_index >= 0 and account_tab_index < settings_navigation_buttons.size():
			settings_navigation_buttons[account_tab_index].visible = show_account_tab

	if show_account_tab:
		_refresh_account_tab()
		_refresh_navigation_state()
		return

	if tab_container != null:
		tab_container.current_tab = 0
	_refresh_navigation_state()


func _build_navigation() -> void:
	_styled_navigation_tab = -1
	if settings_navigation == null or tab_container == null:
		return

	for index: int in range(tab_container.get_tab_count()):
		if index == 6:
			var navigation_spacer := Control.new()
			navigation_spacer.name = "NavigationSpacer"
			navigation_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
			navigation_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			settings_navigation.add_child(navigation_spacer)
		var tab_root := tab_container.get_child(index)
		var button := Button.new()
		button.name = "%sNavigationButton" % str(tab_root.name)
		button.custom_minimum_size = Vector2(NAVIGATION_WIDTH - 20.0, NAVIGATION_BUTTON_HEIGHT)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
		button.set_meta("settings_tab_index", index)
		if tab_root.has_meta("i18n_tab_key"):
			_set_localized_text(button, str(tab_root.get_meta("i18n_tab_key")))
		button.pressed.connect(_on_navigation_button_pressed.bind(index))
		settings_navigation.add_child(button)
		settings_navigation_buttons.append(button)
	_refresh_navigation_state()


func _on_navigation_button_pressed(tab_index: int) -> void:
	if tab_container == null:
		return
	tab_container.current_tab = tab_index
	_refresh_navigation_state()


func _on_settings_tab_changed(_tab_index: int) -> void:
	_refresh_navigation_state()


func _refresh_navigation_state() -> void:
	if tab_container == null:
		return
	for index: int in range(settings_navigation_buttons.size()):
		if _styled_navigation_tab < 0 or (tab_container.current_tab != _styled_navigation_tab and index in [_styled_navigation_tab, tab_container.current_tab]):
			_apply_navigation_button_style(settings_navigation_buttons[index], index == tab_container.current_tab)
	_styled_navigation_tab = tab_container.current_tab
	_update_focus_links()


func _focus_active_navigation_button() -> void:
	if tab_container == null:
		close_button.grab_focus()
		return
	var active_index := tab_container.current_tab
	if active_index >= 0 and active_index < settings_navigation_buttons.size():
		var button := settings_navigation_buttons[active_index]
		if button.visible:
			button.grab_focus()
			return
	close_button.grab_focus()


func _update_focus_links() -> void:
	if tab_container == null or settings_navigation_buttons.is_empty():
		return
	var visible_buttons: Array[Button] = []
	for button: Button in settings_navigation_buttons:
		if button.visible:
			visible_buttons.append(button)
	for index: int in range(visible_buttons.size()):
		var button := visible_buttons[index]
		button.focus_neighbor_top = visible_buttons[maxi(index - 1, 0)].get_path()
		button.focus_neighbor_bottom = visible_buttons[mini(index + 1, visible_buttons.size() - 1)].get_path()

	var active_index := tab_container.current_tab
	if active_index < 0 or active_index >= settings_navigation_buttons.size():
		return
	var active_button := settings_navigation_buttons[active_index]
	var active_tab := tab_container.get_child(active_index)
	var first_control := _find_first_focusable_control(active_tab)
	if first_control != null:
		active_button.focus_neighbor_right = first_control.get_path()
		first_control.focus_neighbor_left = active_button.get_path()


func _find_first_focusable_control(node: Node) -> Control:
	if node is Control:
		var control := node as Control
		if control.visible and control.focus_mode == Control.FOCUS_ALL:
			if not control is BaseButton or not (control as BaseButton).disabled:
				return control
	for child: Node in node.get_children():
		var candidate := _find_first_focusable_control(child)
		if candidate != null:
			return candidate
	return null


func _create_tab_content(
	tab_name: String,
	translation_key: String,
	description_key: String
) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.set_meta("i18n_tab_key", translation_key)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.scroll_vertical_custom_step = 32.0
	scroll.follow_focus = true
	tab_container.add_child(scroll)
	tab_container.set_tab_title(scroll.get_index(), LocalizationManager.text(translation_key))

	var margin := MarginContainer.new()
	margin.name = "%sMargin" % tab_name
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 16)
	scroll.add_child(margin)

	var page := VBoxContainer.new()
	page.name = "%sPage" % tab_name
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)

	var page_header := VBoxContainer.new()
	page_header.name = "%sPageHeader" % tab_name
	page_header.add_theme_constant_override("separation", 4)
	page.add_child(page_header)

	var page_title := Label.new()
	page_title.name = "%sPageTitle" % tab_name
	page_title.set_meta("settings_page_title", true)
	_set_localized_text(page_title, translation_key)
	page_title.add_theme_font_size_override("font_size", 24)
	page_title.add_theme_color_override("font_color", UI_TEXT)
	page_header.add_child(page_title)

	var page_subtitle := Label.new()
	page_subtitle.name = "%sPageSubtitle" % tab_name
	page_subtitle.set_meta("settings_page_subtitle", true)
	_set_localized_text(page_subtitle, description_key)
	page_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page_subtitle.add_theme_font_size_override("font_size", 13)
	page_subtitle.add_theme_color_override("font_color", UI_MUTED_TEXT)
	page_header.add_child(page_subtitle)

	var content := VBoxContainer.new()
	content.name = "%sContent" % tab_name
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	page.add_child(content)
	return content


func _create_android_move_camera_toggle(container: Control) -> void:
	android_move_camera_toggle = CheckBox.new()
	android_move_camera_toggle.name = "AndroidMoveCameraToggle"
	android_move_camera_toggle.button_pressed = SettingsManager.android_3d_move_camera
	android_move_camera_toggle.toggled.connect(func(enabled):
		if not loading_controls:
			SettingsManager.set_android_3d_move_camera(enabled))
	container.add_child(_create_toggle_setting(android_move_camera_toggle, "ui.settings.android_move_camera"))


func _create_android_idle_camera_toggle(container: Control) -> void:
	android_idle_camera_toggle = CheckBox.new()
	android_idle_camera_toggle.name = "AndroidIdleCameraToggle"
	android_idle_camera_toggle.button_pressed = SettingsManager.android_3d_idle_camera_motion
	android_idle_camera_toggle.toggled.connect(func(enabled):
		if not loading_controls:
			SettingsManager.set_android_3d_idle_camera_motion(enabled))
	container.add_child(_create_toggle_setting(android_idle_camera_toggle, "ui.settings.android_idle_camera"))


func _create_labeled_control_row(
	label: Label,
	control: Control,
	hint: Label = null,
	control_minimum_width := 268.0
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 58.0 if hint == null else 68.0
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(UI_ROW_BG, Color(0, 0, 0, 0), 8, 0))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 9)
	panel.add_child(margin)

	var row: BoxContainer = VBoxContainer.new() if WindowFit.is_mobile_browser_ui() else HBoxContainer.new()
	row.add_theme_constant_override("separation", 10 if WindowFit.is_mobile_browser_ui() else 18)
	margin.add_child(row)

	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 3)
	row.add_child(copy)
	_move_node(label, copy)
	label.set_meta("settings_row_label", true)
	label.add_theme_color_override("font_color", UI_TEXT)
	label.add_theme_font_size_override("font_size", 14)
	if hint != null:
		_move_node(hint, copy)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_color_override("font_color", UI_MUTED_TEXT)
		hint.add_theme_font_size_override("font_size", 11)

	_move_node(control, row)
	control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, control_minimum_width)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return panel


func _create_toggle_setting(check_box: CheckBox, label_key: String) -> PanelContainer:
	var label := Label.new()
	_set_localized_text(label, label_key)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", UI_TEXT)
	label.set_meta("settings_row_label", true)

	var panel := PanelContainer.new()
	panel.name = "%sSettingRow" % check_box.name.trim_suffix("CheckBox")
	panel.custom_minimum_size.y = 50.0
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.add_theme_stylebox_override("panel", _make_panel_style(UI_ROW_BG, Color(0, 0, 0, 0), 8, 0))
	panel.gui_input.connect(_on_toggle_row_gui_input.bind(check_box))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 7)
	panel.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	margin.add_child(row)
	row.add_child(label)
	_move_node(check_box, row)
	check_box.text = ""
	check_box.remove_meta("i18n_text_key")
	check_box.remove_meta("i18n_text_uppercase")
	check_box.focus_mode = Control.FOCUS_ALL
	check_box.custom_minimum_size = Vector2(48, 30)
	check_box.tooltip_text = LocalizationManager.text(label_key)
	check_box.set_meta("i18n_tooltip_key", label_key)
	return panel


func _on_toggle_row_gui_input(event: InputEvent, check_box: CheckBox) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			check_box.button_pressed = not check_box.button_pressed


func _move_node(node: Node, new_parent: Node) -> void:
	if node == null or new_parent == null:
		return
	var current_parent := node.get_parent()
	if current_parent != null:
		current_parent.remove_child(node)
	new_parent.add_child(node)


func _create_settings_footer() -> void:
	settings_footer = HBoxContainer.new()
	settings_footer.name = "SettingsFooter"
	settings_footer.custom_minimum_size.y = 36.0
	settings_footer.alignment = BoxContainer.ALIGNMENT_BEGIN
	settings_footer.add_theme_constant_override("separation", 7)
	settings_layout.add_child(settings_footer)

	var saved_dot := Label.new()
	saved_dot.text = "●"
	saved_dot.set_meta("settings_saved_dot", true)
	saved_dot.add_theme_color_override("font_color", Color("#54d99b"))
	saved_dot.add_theme_font_size_override("font_size", 10)
	settings_footer.add_child(saved_dot)

	autosave_label = Label.new()
	autosave_label.name = "AutosaveLabel"
	_set_localized_text(autosave_label, "ui.settings.autosave")
	autosave_label.add_theme_color_override("font_color", UI_MUTED_TEXT)
	autosave_label.add_theme_font_size_override("font_size", 12)
	settings_footer.add_child(autosave_label)

	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_footer.add_child(footer_spacer)

	if exit_game_button != null:
		exit_game_button.custom_minimum_size = Vector2(126, 32)
		settings_footer.add_child(exit_game_button)


func _create_world_pixel_scale_control() -> void:
	world_pixel_scale_label = Label.new()
	world_pixel_scale_label.name = "WorldPixelScaleLabel"
	_set_localized_text(world_pixel_scale_label, "ui.settings.world_pixel_scale")

	world_pixel_scale_options_button = OptionButton.new()
	world_pixel_scale_options_button.name = "WorldPixelScaleOptionsButton"
	world_pixel_scale_options_button.focus_mode = Control.FOCUS_ALL

	world_pixel_scale_hint_label = Label.new()
	world_pixel_scale_hint_label.name = "WorldPixelScaleHintLabel"
	world_pixel_scale_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_localized_text(world_pixel_scale_hint_label, "ui.settings.world_pixel_scale_hint")


func _create_ui_scale_control() -> void:
	ui_scale_label = Label.new()
	_set_localized_text(ui_scale_label, "ui.settings.ui_scale")
	var row := HBoxContainer.new()
	row.name = "UIScaleRow"
	row.add_theme_constant_override("separation", 10)
	ui_scale_slider = HSlider.new()
	ui_scale_slider.name = "UIScaleSlider"
	ui_scale_slider.custom_minimum_size = Vector2(160, 44)
	ui_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_scale_slider.min_value = SettingsManager.MIN_UI_SCALE
	ui_scale_slider.max_value = SettingsManager.MAX_UI_SCALE
	ui_scale_slider.step = 5.0
	row.add_child(ui_scale_slider)
	ui_scale_value_label = Label.new()
	ui_scale_value_label.custom_minimum_size = Vector2(48, 0)
	row.add_child(ui_scale_value_label)
	var reset := Button.new()
	reset.name = "ResetUIScaleButton"
	_set_localized_text(reset, "ui.settings.ui_scale_reset")
	reset.custom_minimum_size.y = 44
	reset.pressed.connect(func(): ui_scale_slider.value = SettingsManager.DEFAULT_UI_SCALE)
	row.add_child(reset)


func _on_ui_scale_changed(value: float) -> void:
	_set_percentage_value_label(ui_scale_value_label, value)
	if not loading_controls:
		SettingsManager.set_ui_scale(value)


func _create_cursor_scale_control() -> void:
	cursor_scale_label = Label.new()
	cursor_scale_label.name = "CursorScaleLabel"
	_set_localized_text(cursor_scale_label, "ui.settings.cursor_scale")

	var row := HBoxContainer.new()
	row.name = "CursorScaleRow"
	row.add_theme_constant_override("separation", 10)

	cursor_scale_slider = HSlider.new()
	cursor_scale_slider.name = "CursorScaleSlider"
	cursor_scale_slider.custom_minimum_size = Vector2(160, 0)
	cursor_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cursor_scale_slider.min_value = SettingsManager.MIN_CURSOR_SCALE
	cursor_scale_slider.max_value = SettingsManager.MAX_CURSOR_SCALE
	cursor_scale_slider.step = 5.0
	cursor_scale_slider.value = SettingsManager.DEFAULT_CURSOR_SCALE
	row.add_child(cursor_scale_slider)

	cursor_scale_value_label = Label.new()
	cursor_scale_value_label.name = "CursorScaleValueLabel"
	cursor_scale_value_label.custom_minimum_size = Vector2(48, 0)
	cursor_scale_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(cursor_scale_value_label)


func _build_controls_tab(controls_tab: VBoxContainer) -> void:
	_add_input_binding_control(
		controls_tab,
		"toggle_running_shoes",
		"RunningShoes",
		"ui.settings.controls.running_shoes",
		"ui.settings.controls.running_shoes_hint"
	)
	_add_input_binding_control(
		controls_tab,
		"fish",
		"Fishing",
		"ui.settings.controls.fishing",
		"ui.settings.controls.fishing_hint"
	)
	_add_input_binding_control(
		controls_tab,
		"mount",
		"Mount",
		"ui.settings.controls.mount",
		"ui.settings.controls.mount_hint"
	)
	_add_input_binding_control(
		controls_tab,
		"pickpocket",
		"Thieving",
		"ui.settings.controls.thieving",
		"ui.settings.controls.thieving_hint"
	)
	_wrap_settings_section(
		controls_tab,
		"ui.settings.section.controls",
		"",
		controls_tab.get_children()
	)


func _add_input_binding_control(
	controls_tab: VBoxContainer,
	action: String,
	control_name: String,
	label_key: String,
	hint_key: String
) -> void:
	var row := HBoxContainer.new()
	row.name = "%sBindingRow" % control_name
	row.add_theme_constant_override("separation", 12)

	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 2)
	row.add_child(copy)

	var label := Label.new()
	_set_localized_text(label, label_key)
	label.add_theme_color_override("font_color", UI_TEXT)
	copy.add_child(label)

	var hint := Label.new()
	_set_localized_text(hint, hint_key)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", UI_MUTED_TEXT)
	copy.add_child(hint)

	var binding_button := Button.new()
	binding_button.name = "%sBindingButton" % control_name
	binding_button.custom_minimum_size = Vector2(112, 38)
	binding_button.focus_mode = Control.FOCUS_ALL
	binding_button.pressed.connect(_start_input_binding_capture.bind(action))
	row.add_child(binding_button)
	input_binding_buttons[action] = binding_button

	var reset_button := Button.new()
	reset_button.name = "Reset%sBindingButton" % control_name
	reset_button.text = "↺"
	reset_button.tooltip_text = LocalizationManager.text("ui.settings.controls.reset")
	reset_button.set_meta("i18n_tooltip_key", "ui.settings.controls.reset")
	reset_button.custom_minimum_size = Vector2(42, 38)
	reset_button.focus_mode = Control.FOCUS_ALL
	reset_button.pressed.connect(_reset_input_binding.bind(action))
	row.add_child(reset_button)

	controls_tab.add_child(row)


func _start_input_binding_capture(action: String) -> void:
	input_binding_capture_action = action
	_refresh_input_binding_buttons()


func _cancel_input_binding_capture() -> void:
	input_binding_capture_action = ""
	_refresh_input_binding_buttons()


func _reset_input_binding(action: String) -> void:
	input_binding_capture_action = ""
	SettingsManager.reset_input_binding(action)
	_refresh_input_binding_buttons()


func _refresh_input_binding_buttons() -> void:
	for action_value: Variant in input_binding_buttons:
		var action := str(action_value)
		var button := input_binding_buttons.get(action) as Button
		if button == null:
			continue
		button.text = (
			LocalizationManager.text("ui.settings.controls.press_key")
			if input_binding_capture_action == action
			else SettingsManager.get_input_binding_label(action)
		)


func _move_nodes_to_container(container: VBoxContainer, nodes: Array) -> void:
	for node_value: Variant in nodes:
		var node := node_value as Node
		if node == null:
			continue
		var current_parent := node.get_parent()
		if current_parent != null:
			current_parent.remove_child(node)
		container.add_child(node)


func _wrap_settings_section(container: VBoxContainer, title_key: String, subtitle_key: String, nodes: Array) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_panel_style(UI_SLOT_BG, UI_BORDER_SOFT, 10, 1))
	container.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 13)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	margin.add_child(stack)

	if not title_key.is_empty():
		var title := Label.new()
		title.set_meta("settings_section_title", true)
		_set_localized_text(title, title_key, true)
		title.add_theme_font_size_override("font_size", 10)
		title.add_theme_color_override("font_color", UI_SECTION_TEXT)
		stack.add_child(title)

	if not subtitle_key.is_empty():
		var subtitle := Label.new()
		_set_localized_text(subtitle, subtitle_key)
		subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		subtitle.add_theme_font_size_override("font_size", 11)
		subtitle.add_theme_color_override("font_color", UI_MUTED_TEXT)
		stack.add_child(subtitle)

	for node_value: Variant in nodes.duplicate():
		var node := node_value as Node
		if node == null or node == card:
			continue
		var current_parent := node.get_parent()
		if current_parent != null:
			current_parent.remove_child(node)
		stack.add_child(node)


func _build_account_tab(account_tab: VBoxContainer) -> void:
	account_user_label = Label.new()
	account_user_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	account_user_label.add_theme_color_override("font_color", UI_TEXT)
	account_user_label.add_theme_font_size_override("font_size", 15)
	account_tab.add_child(account_user_label)

	account_portal_note_label = Label.new()
	_set_localized_text(account_portal_note_label, "ui.settings.account.portal_note")
	account_portal_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	account_portal_note_label.add_theme_font_size_override("font_size", 12)
	account_portal_note_label.add_theme_color_override("font_color", UI_MUTED_TEXT)
	account_tab.add_child(account_portal_note_label)

	account_portal_button = Button.new()
	_set_localized_text(account_portal_button, "ui.settings.account.portal")
	account_portal_button.focus_mode = Control.FOCUS_ALL
	account_tab.add_child(account_portal_button)

	account_status_label = Label.new()
	account_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	account_status_label.add_theme_font_size_override("font_size", 12)
	account_status_label.visible = false
	account_tab.add_child(account_status_label)

	var name_restore_panel := VBoxContainer.new()
	name_restore_panel.set_script(preload("res://scripts/ui/trainer_name_restore_panel.gd"))
	account_tab.add_child(name_restore_panel)
	name_restore_panel.connect("name_restored", _refresh_account_tab)

	account_return_note_label = Label.new()
	_set_localized_text(account_return_note_label, "ui.settings.account.return_note")
	account_return_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	account_return_note_label.add_theme_font_size_override("font_size", 12)
	account_tab.add_child(account_return_note_label)

	logout_button = Button.new()
	_set_localized_text(logout_button, "ui.settings.account.return_login")
	logout_button.focus_mode = Control.FOCUS_ALL
	account_tab.add_child(logout_button)

	exit_game_button = Button.new()
	_set_localized_text(exit_game_button, "ui.settings.account.exit_game")
	exit_game_button.focus_mode = Control.FOCUS_ALL

	_wrap_settings_section(
		account_tab,
		"ui.settings.account.section.manage",
		"",
		[account_user_label, account_portal_note_label, account_portal_button, account_status_label, name_restore_panel]
	)
	_wrap_settings_section(
		account_tab,
		"ui.settings.account.section.session",
		"",
		[account_return_note_label, logout_button]
	)


func _build_about_tab(about_tab: VBoxContainer) -> void:
	var about_label := Label.new()
	about_label.text = "PokeAether"
	about_label.add_theme_font_size_override("font_size", 20)
	about_tab.add_child(about_label)

	about_version_label = Label.new()
	var version: String = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	about_version_label.set_meta("version", version)
	_update_about_version_label()
	about_tab.add_child(about_version_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	about_tab.add_child(spacer)

	credits_button = Button.new()
	_set_localized_text(credits_button, "ui.settings.about.credits")
	credits_button.focus_mode = Control.FOCUS_ALL
	about_tab.add_child(credits_button)

	credits_status_label = Label.new()
	credits_status_label.visible = false
	credits_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits_status_label.add_theme_font_size_override("font_size", 12)
	about_tab.add_child(credits_status_label)

	var legal_note := Label.new()
	_set_localized_text(legal_note, "ui.settings.about.legal")
	legal_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legal_note.add_theme_font_size_override("font_size", 12)
	about_tab.add_child(legal_note)


func _build_support_tab(support_tab: VBoxContainer) -> void:
	if OS.has_feature("android"):
		_create_android_performance_controls(support_tab)
	elif OS.has_feature("pc") and not OS.has_feature("web"):
		_create_desktop_performance_controls(support_tab)
	var privacy_note := Label.new()
	_set_localized_text(privacy_note, "ui.settings.support.privacy")
	privacy_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	privacy_note.add_theme_font_size_override("font_size", 12)
	privacy_note.add_theme_color_override("font_color", UI_MUTED_TEXT)
	support_tab.add_child(privacy_note)

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 10)
	support_tab.add_child(button_row)

	support_view_report_button = Button.new()
	support_view_report_button.name = "ViewCrashReportButton"
	_set_localized_text(support_view_report_button, "ui.settings.support.view_report")
	support_view_report_button.focus_mode = Control.FOCUS_ALL
	button_row.add_child(support_view_report_button)

	support_copy_report_button = Button.new()
	support_copy_report_button.name = "CopyCrashReportButton"
	_set_localized_text(support_copy_report_button, "ui.settings.support.copy_report")
	support_copy_report_button.focus_mode = Control.FOCUS_ALL
	button_row.add_child(support_copy_report_button)

	support_report_status_label = Label.new()
	support_report_status_label.name = "CrashReportStatusLabel"
	support_report_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	support_report_status_label.add_theme_font_size_override("font_size", 12)
	support_tab.add_child(support_report_status_label)
	_refresh_support_report_state()
	if OS.has_feature("android"):
		var field_panel := preload("res://scripts/ui/android_field_panel.gd").new()
		field_panel.menu = self
		support_tab.add_child(field_panel)


func _create_display_own_name_check_box() -> CheckBox:
	display_own_name_check_box = CheckBox.new()
	_set_localized_text(display_own_name_check_box, "ui.settings.display_own_name")
	display_own_name_check_box.focus_mode = Control.FOCUS_ALL
	return display_own_name_check_box


func _create_hide_other_players_check_box() -> CheckBox:
	hide_other_players_check_box = CheckBox.new()
	_set_localized_text(hide_other_players_check_box, "ui.settings.hide_other_players")
	hide_other_players_check_box.focus_mode = Control.FOCUS_ALL
	return hide_other_players_check_box


func _setup_logout_confirm_dialog() -> void:
	logout_confirm_dialog = PanelContainer.new()
	logout_confirm_dialog.name = "LogoutConfirmPopup"
	logout_confirm_dialog.visible = false
	logout_confirm_dialog.top_level = true
	logout_confirm_dialog.z_as_relative = false
	logout_confirm_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	logout_confirm_dialog.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_ENABLED)
	logout_confirm_dialog.z_index = LOGOUT_CONFIRM_Z_INDEX
	logout_confirm_dialog.custom_minimum_size = LOGOUT_CONFIRM_SIZE
	logout_confirm_dialog.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(logout_confirm_dialog)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	logout_confirm_dialog.add_child(margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	margin.add_child(stack)

	var header := HBoxContainer.new()
	stack.add_child(header)

	logout_confirm_title_label = Label.new()
	_set_localized_text(logout_confirm_title_label, "ui.settings.account.return_login")
	logout_confirm_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logout_confirm_title_label.add_theme_font_size_override("font_size", 17)
	logout_confirm_title_label.add_theme_color_override("font_color", UI_SECTION_TEXT)
	header.add_child(logout_confirm_title_label)

	var close_dialog_button := Button.new()
	close_dialog_button.text = "X"
	close_dialog_button.custom_minimum_size = Vector2(32, 28)
	close_dialog_button.focus_mode = Control.FOCUS_NONE
	close_dialog_button.pressed.connect(_hide_logout_confirm_dialog)
	header.add_child(close_dialog_button)

	logout_confirm_message_label = Label.new()
	_set_localized_text(logout_confirm_message_label, "ui.settings.logout.message")
	logout_confirm_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	logout_confirm_message_label.add_theme_font_size_override("font_size", 14)
	logout_confirm_message_label.add_theme_color_override("font_color", UI_TEXT)
	stack.add_child(logout_confirm_message_label)

	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_END
	button_row.add_theme_constant_override("separation", 10)
	stack.add_child(button_row)

	logout_confirm_cancel_button = Button.new()
	_set_localized_text(logout_confirm_cancel_button, "common.cancel")
	logout_confirm_cancel_button.custom_minimum_size = Vector2(104, 32)
	logout_confirm_cancel_button.focus_mode = Control.FOCUS_NONE
	logout_confirm_cancel_button.pressed.connect(_hide_logout_confirm_dialog)
	button_row.add_child(logout_confirm_cancel_button)

	logout_confirm_return_button = Button.new()
	_set_localized_text(logout_confirm_return_button, "common.return")
	logout_confirm_return_button.custom_minimum_size = Vector2(112, 32)
	logout_confirm_return_button.focus_mode = Control.FOCUS_ALL
	logout_confirm_return_button.pressed.connect(_logout_confirmed)
	button_row.add_child(logout_confirm_return_button)


func _setup_account_details_dialog() -> void:
	account_details_dialog = PanelContainer.new()
	account_details_dialog.name = "AccountDetailsPopup"
	account_details_dialog.visible = false
	account_details_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	account_details_dialog.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	account_details_panel = account_details_dialog

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	account_details_dialog.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	margin.add_child(layout)

	var title_row := HBoxContainer.new()
	layout.add_child(title_row)

	var title_label := Label.new()
	_set_localized_text(title_label, "ui.settings.account.edit")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 16)
	title_row.add_child(title_label)

	var close_dialog_button := Button.new()
	close_dialog_button.text = "X"
	close_dialog_button.custom_minimum_size = Vector2(30, 28)
	close_dialog_button.pressed.connect(_hide_account_details_dialog)
	title_row.add_child(close_dialog_button)

	var display_hint := Label.new()
	_set_localized_text(display_hint, "ui.settings.account.display_hint")
	display_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	display_hint.add_theme_font_size_override("font_size", 11)
	layout.add_child(display_hint)

	account_display_name_input = _create_account_line_edit("ui.settings.account.display_name", false)
	layout.add_child(account_display_name_input)

	var password_hint := Label.new()
	_set_localized_text(password_hint, "ui.settings.account.password_hint")
	password_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	password_hint.add_theme_font_size_override("font_size", 11)
	layout.add_child(password_hint)

	account_current_password_input = _create_account_line_edit("ui.settings.account.current_password", true)
	layout.add_child(account_current_password_input)

	account_new_password_input = _create_account_line_edit("ui.settings.account.new_password", true)
	layout.add_child(account_new_password_input)

	account_confirm_password_input = _create_account_line_edit("ui.settings.account.confirm_password", true)
	layout.add_child(account_confirm_password_input)

	account_dialog_status_label = Label.new()
	account_dialog_status_label.custom_minimum_size = Vector2(0, ACCOUNT_DIALOG_STATUS_HEIGHT)
	account_dialog_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	account_dialog_status_label.add_theme_font_size_override("font_size", 12)
	layout.add_child(account_dialog_status_label)

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 8)
	layout.add_child(button_row)

	var button_spacer := Control.new()
	button_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_row.add_child(button_spacer)

	account_cancel_button = Button.new()
	_set_localized_text(account_cancel_button, "common.cancel")
	account_cancel_button.custom_minimum_size = Vector2(92, 32)
	account_cancel_button.pressed.connect(_hide_account_details_dialog)
	button_row.add_child(account_cancel_button)

	account_confirm_button = Button.new()
	_set_localized_text(account_confirm_button, "common.confirm")
	account_confirm_button.custom_minimum_size = Vector2(104, 32)
	account_confirm_button.pressed.connect(_account_details_confirmed)
	button_row.add_child(account_confirm_button)


func _setup_privacy_dialog() -> void:
	privacy_dialog = PanelContainer.new()
	privacy_dialog.name = "PrivacyActionPopup"
	privacy_dialog.visible = false
	privacy_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	privacy_dialog.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	privacy_dialog.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	margin.add_child(layout)

	var title_row := HBoxContainer.new()
	layout.add_child(title_row)

	privacy_dialog_title_label = Label.new()
	privacy_dialog_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	privacy_dialog_title_label.add_theme_font_size_override("font_size", 16)
	title_row.add_child(privacy_dialog_title_label)

	var close_dialog_button := Button.new()
	close_dialog_button.text = "X"
	close_dialog_button.custom_minimum_size = Vector2(30, 28)
	close_dialog_button.pressed.connect(_hide_privacy_dialog)
	title_row.add_child(close_dialog_button)

	privacy_dialog_message_label = Label.new()
	privacy_dialog_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	privacy_dialog_message_label.add_theme_font_size_override("font_size", 12)
	layout.add_child(privacy_dialog_message_label)

	privacy_export_button = Button.new()
	_set_localized_text(privacy_export_button, "ui.settings.privacy.export")
	privacy_export_button.focus_mode = Control.FOCUS_NONE
	layout.add_child(privacy_export_button)

	delete_account_button = Button.new()
	_set_localized_text(delete_account_button, "ui.settings.privacy.delete")
	delete_account_button.focus_mode = Control.FOCUS_NONE
	layout.add_child(delete_account_button)

	privacy_password_input = _create_account_line_edit("ui.settings.account.current_password", true)
	privacy_password_input.visible = false
	layout.add_child(privacy_password_input)

	privacy_delete_confirmation_input = _create_account_line_edit("ui.settings.privacy.delete_confirmation", false)
	privacy_delete_confirmation_input.visible = false
	layout.add_child(privacy_delete_confirmation_input)

	privacy_dialog_status_label = Label.new()
	privacy_dialog_status_label.custom_minimum_size = Vector2(0, PRIVACY_DIALOG_STATUS_HEIGHT)
	privacy_dialog_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	privacy_dialog_status_label.add_theme_font_size_override("font_size", 12)
	privacy_dialog_status_label.visible = false
	layout.add_child(privacy_dialog_status_label)

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 8)
	layout.add_child(button_row)

	privacy_open_folder_button = Button.new()
	_set_localized_text(privacy_open_folder_button, "ui.settings.privacy.open_folder")
	privacy_open_folder_button.custom_minimum_size = Vector2(112, 32)
	privacy_open_folder_button.visible = false
	privacy_open_folder_button.pressed.connect(_on_privacy_open_folder_pressed)
	button_row.add_child(privacy_open_folder_button)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_row.add_child(spacer)

	privacy_cancel_button = Button.new()
	_set_localized_text(privacy_cancel_button, "common.cancel")
	privacy_cancel_button.custom_minimum_size = Vector2(92, 32)
	privacy_cancel_button.pressed.connect(_hide_privacy_dialog)
	button_row.add_child(privacy_cancel_button)

	privacy_confirm_button = Button.new()
	_set_localized_text(privacy_confirm_button, "common.confirm")
	privacy_confirm_button.custom_minimum_size = Vector2(104, 32)
	privacy_confirm_button.visible = false
	privacy_confirm_button.pressed.connect(_privacy_action_confirmed)
	button_row.add_child(privacy_confirm_button)


func _create_account_line_edit(placeholder_key: String, secret: bool) -> LineEdit:
	var input := LineEdit.new()
	_set_localized_placeholder(input, placeholder_key)
	input.custom_minimum_size = Vector2(300, 32)
	input.secret = secret
	input.clear_button_enabled = true
	return input


func _set_localized_text(control: Control, key: String, uppercase: bool = false) -> void:
	control.set_meta("i18n_text_key", key)
	control.set_meta("i18n_text_uppercase", uppercase)
	var translated := LocalizationManager.text(key)
	control.set("text", translated.to_upper() if uppercase else translated)


func _set_localized_placeholder(input: LineEdit, key: String) -> void:
	input.set_meta("i18n_placeholder_key", key)
	input.placeholder_text = LocalizationManager.text(key)


func _refresh_localized_controls(node: Node) -> void:
	if node is Control and node.has_meta("i18n_text_key"):
		var key := str(node.get_meta("i18n_text_key"))
		var translated := LocalizationManager.text(key)
		if bool(node.get_meta("i18n_text_uppercase", false)):
			translated = translated.to_upper()
		node.set("text", translated)
	if node is LineEdit and node.has_meta("i18n_placeholder_key"):
		(node as LineEdit).placeholder_text = LocalizationManager.text(
			str(node.get_meta("i18n_placeholder_key"))
		)
	if node is Control and node.has_meta("i18n_tooltip_key"):
		(node as Control).tooltip_text = LocalizationManager.text(
			str(node.get_meta("i18n_tooltip_key"))
		)
	for child: Node in node.get_children():
		_refresh_localized_controls(child)


func _refresh_tab_titles() -> void:
	if tab_container == null:
		return
	for index: int in range(tab_container.get_tab_count()):
		var tab_root := tab_container.get_child(index)
		if tab_root != null and tab_root.has_meta("i18n_tab_key"):
			tab_container.set_tab_title(
				index,
				LocalizationManager.text(str(tab_root.get_meta("i18n_tab_key")))
			)


func _refresh_localized_content() -> void:
	if desktop_quality_options != null:
		for index in desktop_quality_options.item_count:
			desktop_quality_options.set_item_text(index, LocalizationManager.text("ui.settings.android.quality." + str(desktop_quality_options.get_item_metadata(index))))
		desktop_fps_options.set_item_text(0, LocalizationManager.text("ui.settings.battle.fps_unlimited"))
	if android_quality_options != null:
		_refresh_android_profile_controls()
	LocalizationManager.localize_tree(self)
	if battle_presentation_options != null and SettingsManager.is_android_3d_experimental():
		for index in battle_presentation_options.item_count:
			if battle_presentation_options.get_item_metadata(index) == "3d":
				battle_presentation_options.set_item_text(index, LocalizationManager.text("ui.visual_choice.android.choose.3d"))
	_refresh_localized_controls(self)
	_refresh_tab_titles()
	_refresh_navigation_state()
	_update_about_version_label()
	_apply_language_options_to_control()
	_apply_terminology_options_to_control()
	_apply_world_pixel_scale_options_to_control()
	_refresh_impersonation_account_controls()
	if account_user_label != null and account_tab_root != null and account_tab_root.visible:
		_refresh_account_tab()
	if not account_status_key.is_empty():
		_set_account_status_key(account_status_key, account_status_values, account_status_is_error)
	if not account_dialog_status_key.is_empty():
		_set_account_dialog_status_key(
			account_dialog_status_key,
			account_dialog_status_values,
			account_dialog_status_is_error
		)
	if privacy_dialog != null and privacy_dialog.visible:
		_refresh_privacy_dialog_copy()
	_refresh_support_report_state()
	_refresh_asset_storage_controls()


func _update_about_version_label() -> void:
	if about_version_label == null:
		return
	var version := str(about_version_label.get_meta("version", "")).strip_edges()
	about_version_label.text = (
		LocalizationManager.text("ui.settings.about.version", {"version": version})
		if version != "" and version != "dev"
		else LocalizationManager.text("ui.settings.about.alpha_build")
	)


func _on_locale_changed(_locale: String) -> void:
	_refresh_localized_content()


func _apply_premium_styles() -> void:
	_styled_navigation_tab = -1
	add_theme_stylebox_override("panel", _make_glass_panel_style(14, 1))
	if settings_navigation_panel != null:
		settings_navigation_panel.add_theme_stylebox_override(
			"panel",
			_make_panel_style(Color("#091727e8"), Color("#315070cc"), 12, 1)
		)
	if tab_container != null:
		tab_container.add_theme_constant_override("tab_separation", 4)
		tab_container.add_theme_constant_override("side_margin", 4)
		tab_container.add_theme_stylebox_override("panel", _make_panel_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0))
		tab_container.add_theme_stylebox_override("tab_selected", _make_button_style(Color("#1b2c4eee"), UI_BORDER, 8, 1))
		tab_container.add_theme_stylebox_override("tab_hovered", _make_button_style(Color("#203966f2"), UI_BORDER_FOCUS, 8, 1))
		tab_container.add_theme_stylebox_override("tab_unselected", _make_button_style(UI_SLOT_BG, UI_BORDER_SOFT, 8, 1))
		tab_container.add_theme_color_override("font_selected_color", UI_TEXT)
		tab_container.add_theme_color_override("font_unselected_color", UI_MUTED_TEXT)
		tab_container.add_theme_color_override("font_hovered_color", UI_TEXT)

	_apply_styles_recursive(self)
	if storage_confirm_dialog != null:
		_apply_button_style(storage_confirm_dialog.confirm_button, "danger")
	for button: Button in [sprite_storage_button, model_storage_button]:
		if button != null:
			_apply_button_style(button, "danger")
			button.add_theme_stylebox_override("disabled", _make_button_style(UI_ROW_BG, UI_BORDER_SOFT))
			button.add_theme_color_override("font_disabled_color", UI_MUTED_TEXT)
	for slider: HSlider in [
		master_volume_slider,
		music_volume_slider,
		battle_sfx_volume_slider,
		overworld_sfx_volume_slider,
		pokemon_cry_volume_slider,
		ui_volume_slider,
		notification_volume_slider,
	]:
		_apply_slider_style(slider)
	if logout_button != null:
		_apply_button_style(logout_button)
	if exit_game_button != null:
		_apply_button_style(exit_game_button, "danger")
	if delete_account_button != null:
		_apply_button_style(delete_account_button, "danger")
	_apply_button_style(close_button)
	_apply_account_dialog_style()
	_apply_privacy_dialog_style()
	_apply_logout_confirm_dialog_style()
	_refresh_navigation_state()


func _apply_styles_recursive(node: Node) -> void:
	if node == storage_confirm_dialog:
		return # Keep the shared confirmation dialog's own readable layout/style.
	if node is Label:
		_apply_label_style(node as Label)
	elif node is CheckBox:
		_apply_checkbox_style(node as CheckBox)
	elif node is HSlider:
		_apply_slider_style(node as HSlider)
	elif node is OptionButton:
		LanguageSelectorStyle.configure(node as OptionButton)
	elif node is Button:
		_apply_button_style(node as Button)

	for child_node: Node in node.get_children():
		_apply_styles_recursive(child_node)


func _apply_label_style(label: Label) -> void:
	label.add_theme_color_override("font_color", UI_MUTED_TEXT)
	if label.name == "TitleLabel":
		label.add_theme_color_override("font_color", UI_TEXT)
		label.add_theme_font_size_override("font_size", 24)
		return
	if bool(label.get_meta("settings_page_title", false)):
		label.add_theme_color_override("font_color", UI_TEXT)
		label.add_theme_font_size_override("font_size", 24)
		return
	if bool(label.get_meta("settings_page_subtitle", false)):
		label.add_theme_color_override("font_color", UI_MUTED_TEXT)
		label.add_theme_font_size_override("font_size", 13)
		return
	if bool(label.get_meta("settings_section_title", false)):
		label.add_theme_color_override("font_color", UI_SECTION_TEXT)
		label.add_theme_font_size_override("font_size", 11)
		return
	if bool(label.get_meta("settings_row_label", false)):
		label.add_theme_color_override("font_color", UI_TEXT)
		label.add_theme_font_size_override("font_size", 14)
		return
	if bool(label.get_meta("settings_saved_dot", false)):
		label.add_theme_color_override("font_color", Color("#54d99b"))
		label.add_theme_font_size_override("font_size", 10)
		return
	var localization_key := str(label.get_meta("i18n_text_key", ""))
	if label.name in [
		"DisplayLabel",
		"ResolutionLabel",
		"WorldPixelScaleLabel",
		"CursorScaleLabel",
		"AudioLabel",
		"BattleMusicLabel",
	] or localization_key in [
		"ui.settings.language",
		"ui.settings.terminology",
		"ui.settings.tab.account",
	]:
		label.add_theme_color_override("font_color", UI_SECTION_TEXT)
		label.add_theme_font_size_override("font_size", 14)


func _apply_checkbox_style(check_box: CheckBox) -> void:
	check_box.add_theme_color_override("font_color", UI_TEXT)
	check_box.add_theme_color_override("font_hover_color", UI_TEXT)
	check_box.add_theme_color_override("font_pressed_color", UI_TEXT)
	check_box.add_theme_color_override("font_disabled_color", Color(UI_MUTED_TEXT.r, UI_MUTED_TEXT.g, UI_MUTED_TEXT.b, 0.45))
	check_box.add_theme_font_size_override("font_size", 13)
	check_box.add_theme_icon_override("unchecked", _settings_checkbox_icon(false, false))
	check_box.add_theme_icon_override("unchecked_hover", _settings_checkbox_icon(false, true))
	check_box.add_theme_icon_override("unchecked_pressed", _settings_checkbox_icon(false, true))
	check_box.add_theme_icon_override("checked", _settings_checkbox_icon(true, false))
	check_box.add_theme_icon_override("checked_hover", _settings_checkbox_icon(true, true))
	check_box.add_theme_icon_override("checked_pressed", _settings_checkbox_icon(true, true))
	check_box.add_theme_icon_override("unchecked_disabled", _settings_checkbox_icon(false, false))
	check_box.add_theme_icon_override("checked_disabled", _settings_checkbox_icon(true, false))


static func _settings_checkbox_icon(checked: bool, highlighted: bool) -> ImageTexture:
	var image := Image.create(44, 24, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var border := UI_BORDER_FOCUS if highlighted else (UI_SECTION_TEXT if checked else Color("#5d7692"))
	var fill := Color("#7650d6") if checked else Color("#091522")
	for y: int in range(24):
		for x: int in range(44):
			var point := Vector2(float(x) + 0.5, float(y) + 0.5)
			var nearest_x := clampf(point.x, 12.0, 32.0)
			var distance := point.distance_to(Vector2(nearest_x, 12.0))
			if distance <= 11.0:
				image.set_pixel(x, y, border if distance > 9.0 else fill)
	var knob_center := Vector2(32.0 if checked else 12.0, 12.0)
	for y: int in range(24):
		for x: int in range(44):
			var point := Vector2(float(x) + 0.5, float(y) + 0.5)
			if point.distance_to(knob_center) <= 7.0:
				image.set_pixel(x, y, Color("#f4f7fb"))
	return ImageTexture.create_from_image(image)


func _apply_slider_style(slider: HSlider) -> void:
	if slider == null:
		return
	slider.custom_minimum_size.y = max(slider.custom_minimum_size.y, 26.0)
	var track := _make_panel_style(Color("#263d56"), Color("#263d56"), 4, 0)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var filled_track := _make_panel_style(UI_BORDER, UI_BORDER, 4, 0)
	filled_track.content_margin_top = 3
	filled_track.content_margin_bottom = 3
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled_track)


func _apply_button_style(button: Button, variant: String = "default") -> void:
	var normal_bg := UI_SLOT_BG
	var hover_bg := Color("#151f36f2")
	var pressed_bg := Color("#080d18f2")
	var border := UI_BORDER_SOFT
	var hover_border := UI_BORDER
	var font_color := UI_TEXT

	if variant == "danger":
		normal_bg = UI_DANGER_BG
		hover_bg = Color("#3a151cee")
		pressed_bg = Color("#19090dee")
		border = Color("#7a2b33")
		hover_border = UI_DANGER
		font_color = UI_DANGER

	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", UI_TEXT)
	button.add_theme_color_override("font_pressed_color", UI_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(UI_MUTED_TEXT.r, UI_MUTED_TEXT.g, UI_MUTED_TEXT.b, 0.45))
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", _make_button_style(normal_bg, border))
	button.add_theme_stylebox_override("hover", _make_button_style(hover_bg, hover_border))
	button.add_theme_stylebox_override("pressed", _make_button_style(pressed_bg, hover_border))
	button.add_theme_stylebox_override("focus", _make_button_style(UI_INPUT_BG, UI_BORDER_FOCUS, 8, 1))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _apply_navigation_button_style(button: Button, selected: bool) -> void:
	if button == null:
		return
	var normal_bg := Color("#1a2442ed") if selected else Color(0, 0, 0, 0)
	button.add_theme_color_override("font_color", UI_TEXT if selected else UI_MUTED_TEXT)
	button.add_theme_color_override("font_hover_color", UI_TEXT)
	button.add_theme_color_override("font_pressed_color", UI_TEXT)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override(
		"normal", _make_navigation_style(normal_bg, UI_PURPLE_HOVER if selected else Color(0, 0, 0, 0), selected)
	)
	button.add_theme_stylebox_override(
		"hover", _make_navigation_style(Color("#13243ae8"), UI_BORDER, true)
	)
	button.add_theme_stylebox_override(
		"pressed", _make_navigation_style(Color("#101a30f2"), UI_PURPLE_HOVER, true)
	)
	button.add_theme_stylebox_override(
		"focus", _make_button_style(Color(0, 0, 0, 0), UI_BORDER_FOCUS, 8, 1)
	)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _apply_line_edit_style(input: LineEdit) -> void:
	input.add_theme_color_override("font_color", UI_TEXT)
	input.add_theme_color_override("font_placeholder_color", Color(UI_MUTED_TEXT.r, UI_MUTED_TEXT.g, UI_MUTED_TEXT.b, 0.7))
	input.add_theme_color_override("caret_color", UI_SECTION_TEXT)
	input.add_theme_font_size_override("font_size", 14)
	input.add_theme_stylebox_override("normal", _make_input_style(UI_INPUT_BG, UI_BORDER_SOFT))
	input.add_theme_stylebox_override("focus", _make_input_style(Color("#071225f2"), UI_BORDER_FOCUS, 2))
	input.add_theme_stylebox_override("read_only", _make_input_style(Color("#090d16d8"), UI_BORDER_SOFT))


func _apply_account_dialog_style() -> void:
	if account_details_dialog == null:
		return

	_apply_styles_recursive(account_details_dialog)
	account_details_dialog.add_theme_stylebox_override("panel", _make_gold_panel_style(10, 1))

	if account_confirm_button != null:
		_apply_button_style(account_confirm_button)
	if account_cancel_button != null:
		_apply_button_style(account_cancel_button, "danger")
	if account_dialog_status_label != null:
		account_dialog_status_label.add_theme_color_override("font_color", UI_MUTED_TEXT)

	for input: LineEdit in [
		account_display_name_input,
		account_current_password_input,
		account_new_password_input,
		account_confirm_password_input,
	]:
		if input != null:
			_apply_line_edit_style(input)


func _apply_logout_confirm_dialog_style() -> void:
	if logout_confirm_dialog == null:
		return

	_apply_styles_recursive(logout_confirm_dialog)
	logout_confirm_dialog.add_theme_stylebox_override("panel", _make_gold_panel_style(10, 1))
	if logout_confirm_return_button != null:
		_apply_button_style(logout_confirm_return_button, "danger")
	if logout_confirm_cancel_button != null:
		_apply_button_style(logout_confirm_cancel_button)


func _apply_privacy_dialog_style() -> void:
	if privacy_dialog == null:
		return
	privacy_dialog.add_theme_stylebox_override("panel", _make_gold_panel_style(10, 1))
	if privacy_confirm_button != null:
		_apply_button_style(
			privacy_confirm_button,
			"danger" if privacy_action == "delete" else "default"
		)


func _make_panel_style(background_color: Color, border_color: Color, corner_radius: int, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = corner_radius
	style.corner_radius_top_right = corner_radius
	style.corner_radius_bottom_left = corner_radius
	style.corner_radius_bottom_right = corner_radius
	return style


func _make_gold_panel_style(corner_radius: int, border_width: int) -> StyleBoxFlat:
	var style := _make_panel_style(UI_BG, UI_BORDER_SOFT, corner_radius, border_width)
	style.shadow_color = Color("#3f2b8a55")
	style.shadow_size = 16
	style.shadow_offset = Vector2(0, 4)
	return style


func _make_glass_panel_style(corner_radius: int, border_width: int) -> StyleBoxFlat:
	var style := _make_panel_style(UI_BG, Color("#506f9acc"), corner_radius, border_width)
	style.shadow_color = Color("#4b2ca866")
	style.shadow_size = 24
	style.shadow_offset = Vector2(0, 8)
	return style


func _make_button_style(background_color: Color, border_color: Color, corner_radius: int = 8, border_width: int = 1) -> StyleBoxFlat:
	var style := _make_panel_style(background_color, border_color, corner_radius, border_width)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style


func _make_navigation_style(background_color: Color, accent_color: Color, accented: bool) -> StyleBoxFlat:
	var style := _make_panel_style(background_color, accent_color, 8, 0)
	style.border_width_left = 3 if accented else 0
	style.content_margin_left = 15
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _make_input_style(background_color: Color, border_color: Color, border_width: int = 1) -> StyleBoxFlat:
	var style := _make_panel_style(background_color, border_color, 7, border_width)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style


func _refresh_account_tab() -> void:
	if account_user_label == null:
		return

	_set_account_status("")
	var display_name: String = AuthService.get_display_name()
	var username: String = str(AuthService.current_user.get("username", ""))
	print("[settings] refresh account tab. display=%s username=%s" % [display_name, username])
	if display_name == "" and username == "":
		account_user_label.text = LocalizationManager.text("ui.settings.account.no_active")
		if account_portal_button != null:
			account_portal_button.disabled = true
		return
	if account_portal_button != null:
		account_portal_button.disabled = AuthService.is_impersonating()
	if username != "" and username != display_name:
		account_user_label.text = LocalizationManager.text(
			"ui.settings.account.logged_in_with_username",
			{"display_name": display_name, "username": username}
		)
		return
	account_user_label.text = LocalizationManager.text(
		"ui.settings.account.logged_in",
		{"display_name": display_name}
	)


func _on_battle_animations_toggled(enabled: bool) -> void:
	if loading_controls:
		return

	SettingsManager.set_battle_animations(enabled)


func _on_weather_effects_toggled(enabled: bool) -> void:
	if loading_controls:
		return

	SettingsManager.set_weather_effects(enabled)


func _on_terrain_effects_toggled(enabled: bool) -> void:
	if loading_controls:
		return

	SettingsManager.set_terrain_effects(enabled)


func _on_display_own_name_toggled(enabled: bool) -> void:
	if loading_controls:
		return

	SettingsManager.set_display_own_name(enabled)
	_refresh_local_player_nameplate()


func _on_hide_other_players_toggled(enabled: bool) -> void:
	if loading_controls:
		return

	SettingsManager.set_hide_other_players(enabled)


func _on_performance_details_toggled(enabled: bool) -> void:
	if not loading_controls:
		SettingsManager.set_performance_details(enabled)


func _on_performance_toggled(enabled: bool) -> void:
	if not loading_controls:
		SettingsManager.set_show_performance(enabled)


func _on_fullscreen_toggled(enabled: bool) -> void:
	resolution_options_button.disabled = enabled or OS.has_feature("web")
	if loading_controls:
		return

	SettingsManager.set_fullscreen(enabled)


func _on_resolution_selected(index: int) -> void:
	if loading_controls:
		return

	var resolution_metadata: Variant = resolution_options_button.get_item_metadata(index)
	if not resolution_metadata is Vector2i:
		return

	SettingsManager.set_window_resolution(resolution_metadata as Vector2i)


func _on_world_pixel_scale_selected(index: int) -> void:
	if loading_controls or OS.has_feature("web") or ArenaCameraPolicy.is_locked(get_tree()):
		return

	var scale_metadata: Variant = world_pixel_scale_options_button.get_item_metadata(index)
	if scale_metadata is String and scale_metadata == SettingsManager.WORLD_PIXEL_SCALE_MODE_AUTO:
		SettingsManager.set_world_pixel_scale_auto()
		return
	if not scale_metadata is float and not scale_metadata is int:
		return

	SettingsManager.set_world_pixel_scale(float(scale_metadata))


func _on_cursor_scale_changed(value: float) -> void:
	_set_percentage_value_label(cursor_scale_value_label, value)
	if loading_controls:
		return

	SettingsManager.set_cursor_scale(value)


func _on_master_volume_changed(value: float) -> void:
	_set_volume_value_label(master_volume_value_label, value)
	if loading_controls:
		return

	SettingsManager.set_master_volume(value)


func _on_music_volume_changed(value: float) -> void:
	_set_volume_value_label(music_volume_value_label, value)
	if loading_controls:
		return

	SettingsManager.set_music_volume(value)


func _on_battle_music_selected(index: int) -> void:
	if loading_controls:
		return

	var track_id: String = str(battle_music_options_button.get_item_metadata(index))
	SettingsManager.set_battle_music_track(track_id)


func _on_battle_sfx_volume_changed(value: float) -> void:
	_set_volume_value_label(battle_sfx_volume_value_label, value)
	if loading_controls:
		return

	SettingsManager.set_battle_sfx_volume(value)


func _on_overworld_sfx_volume_changed(value: float) -> void:
	_set_volume_value_label(overworld_sfx_volume_value_label, value)
	if loading_controls:
		return
	SettingsManager.set_overworld_sfx_volume(value)


func _on_pokemon_cry_volume_changed(value: float) -> void:
	_set_volume_value_label(pokemon_cry_volume_value_label, value)
	if loading_controls:
		return

	SettingsManager.set_pokemon_cry_volume(value)


func _on_ui_volume_changed(value: float) -> void:
	_set_volume_value_label(ui_volume_value_label, value)
	if loading_controls:
		return

	SettingsManager.set_ui_volume(value)


func _on_notification_volume_changed(value: float) -> void:
	_set_volume_value_label(notification_volume_value_label, value)
	if loading_controls:
		return

	SettingsManager.set_notification_volume(value)


func _on_language_selected(index: int) -> void:
	if loading_controls:
		return
	var selected_locale := str(language_options_button.get_item_metadata(index))
	if selected_locale.is_empty():
		return
	SettingsManager.set_locale(selected_locale)


func _on_terminology_selected(index: int) -> void:
	if loading_controls:
		return
	var selected_language := str(terminology_options_button.get_item_metadata(index))
	if selected_language.is_empty():
		return
	SettingsManager.set_content_name_language(selected_language)


func _on_logout_button_pressed() -> void:
	if logging_out or not visible or not _is_account_tab_active():
		return
	_show_logout_confirm_dialog()


func _on_exit_game_button_pressed() -> void:
	if logging_out or not visible or not _is_account_tab_active():
		return
	logging_out = true
	if exit_game_button != null:
		exit_game_button.disabled = true
	if logout_button != null:
		logout_button.disabled = true
	if close_button != null:
		close_button.disabled = true
	await _leave_ranked_queue_before_logout()
	var trade_realtime_service: Object = get_node_or_null("/root/TradeRealtimeService")
	if trade_realtime_service != null and trade_realtime_service.has_method("leave_active_trade_for_exit"):
		await trade_realtime_service.call("leave_active_trade_for_exit")
	var tree := get_tree()
	if tree != null:
		tree.quit()


func _on_credits_button_pressed() -> void:
	if credits_status_label != null:
		credits_status_label.visible = false
	var open_error := OS.shell_open(ExternalLinks.CREDITS_URL)
	if open_error != OK and credits_status_label != null:
		credits_status_label.text = LocalizationManager.text("ui.settings.account.error.credits")
		credits_status_label.add_theme_color_override("font_color", UI_DANGER)
		credits_status_label.visible = true


func _on_view_crash_report_pressed() -> void:
	if not ClientCrashReportService.has_report():
		_refresh_support_report_state()
		return
	ClientCrashReportService.show_report_dialog(false)


func _on_copy_crash_report_pressed() -> void:
	var copied := ClientCrashReportService.copy_latest_report()
	if support_report_status_label == null:
		return
	support_report_status_label.text = LocalizationManager.text(
		"ui.settings.support.copied" if copied else "ui.settings.support.no_report"
	)
	support_report_status_label.add_theme_color_override(
		"font_color",
		Color("#75d69c") if copied else UI_MUTED_TEXT
	)


func _refresh_support_report_state() -> void:
	if support_report_status_label == null:
		return
	var report_available := ClientCrashReportService.has_report()
	if support_view_report_button != null:
		support_view_report_button.disabled = not report_available
	if support_copy_report_button != null:
		support_copy_report_button.disabled = not report_available
	support_report_status_label.text = LocalizationManager.text(
		"ui.settings.support.report_available" if report_available else "ui.settings.support.no_report"
	)
	support_report_status_label.add_theme_color_override(
		"font_color",
		UI_TEXT if report_available else UI_MUTED_TEXT
	)


func _show_logout_confirm_dialog() -> void:
	logout_confirmation_requested = true
	_refresh_impersonation_account_controls()
	if logout_confirm_dialog != null:
		_position_logout_confirm_dialog()
		logout_confirm_dialog.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_ENABLED)
		logout_confirm_dialog.visible = true
		logout_confirm_dialog.z_index = LOGOUT_CONFIRM_Z_INDEX
		logout_confirm_dialog.move_to_front()
	if logout_confirm_return_button != null:
		logout_confirm_return_button.focus_mode = Control.FOCUS_ALL
		call_deferred("_focus_logout_confirm_return_button")


func _focus_logout_confirm_return_button() -> void:
	if (
		logout_confirm_dialog == null
		or not logout_confirm_dialog.is_visible_in_tree()
		or logout_confirm_return_button == null
		or logout_confirm_return_button.disabled
	):
		return
	logout_confirm_return_button.grab_focus()


func _position_logout_confirm_dialog() -> void:
	if logout_confirm_dialog == null:
		return

	var popup_position := global_position + ((size - LOGOUT_CONFIRM_SIZE) * 0.5)
	logout_confirm_dialog.position = popup_position
	logout_confirm_dialog.size = LOGOUT_CONFIRM_SIZE
	logout_confirm_dialog.custom_minimum_size = LOGOUT_CONFIRM_SIZE
	logout_confirm_dialog.offset_left = popup_position.x
	logout_confirm_dialog.offset_top = popup_position.y
	logout_confirm_dialog.offset_right = popup_position.x + LOGOUT_CONFIRM_SIZE.x
	logout_confirm_dialog.offset_bottom = popup_position.y + LOGOUT_CONFIRM_SIZE.y


func _hide_logout_confirm_dialog() -> void:
	logout_confirmation_requested = false
	if logout_confirm_dialog != null:
		logout_confirm_dialog.visible = false


func _is_account_tab_active() -> bool:
	if tab_container == null or account_tab_root == null or not account_tab_root.visible:
		return false
	return tab_container.current_tab == account_tab_root.get_index()


func _on_account_portal_button_pressed() -> void:
	if account_portal_button == null or account_portal_button.disabled:
		return
	if AuthService.is_impersonating():
		_set_account_status_key("ui.settings.account.portal_error_impersonation", {}, true)
		return

	_set_account_controls_disabled(true)
	_set_account_status_key("ui.settings.account.portal_opening")
	var result: Dictionary = await AuthService.create_account_portal_launch(
		LocalizationManager.current_locale
	)
	_set_account_controls_disabled(false)
	if not bool(result.get("success", false)):
		_set_account_status_key("ui.settings.account.portal_error_request", {}, true)
		return

	var launch_url := str(result.get("url", ""))
	if OS.shell_open(launch_url) != OK:
		_set_account_status_key("ui.settings.account.portal_error_open", {}, true)
		return
	_set_account_status_key("ui.settings.account.portal_opened")


func _on_edit_account_button_pressed() -> void:
	print("[settings] edit account pressed. dialog_parent=%s visible=%s disabled=%s" % [
		str(account_details_dialog.get_parent() if account_details_dialog != null else null),
		str(account_details_dialog.visible if account_details_dialog != null else false),
		str(edit_account_button.disabled if edit_account_button != null else true),
	])
	var display_name: String = AuthService.get_display_name()
	var username: String = str(AuthService.current_user.get("username", ""))
	_hide_privacy_dialog()
	account_display_name_input.text = display_name if display_name != "" else username
	account_current_password_input.clear()
	account_new_password_input.clear()
	account_confirm_password_input.clear()
	_set_account_dialog_status("")
	_popup_account_details_dialog()
	account_display_name_input.grab_focus()


func _on_privacy_export_button_pressed() -> void:
	_show_privacy_dialog("export")


func _on_privacy_manage_button_pressed() -> void:
	_show_privacy_dialog("menu")


func _on_delete_account_button_pressed() -> void:
	_show_privacy_dialog("delete")


func _show_privacy_dialog(action: String) -> void:
	if privacy_action_busy or AuthService.is_impersonating():
		return
	_hide_account_details_dialog()
	privacy_action = action
	privacy_password_input.clear()
	privacy_delete_confirmation_input.clear()
	privacy_last_export_path = ""
	privacy_open_folder_button.visible = false
	privacy_export_button.visible = action == "menu"
	delete_account_button.visible = action == "menu"
	privacy_password_input.visible = action != "menu"
	privacy_delete_confirmation_input.visible = action == "delete"
	privacy_confirm_button.visible = action != "menu"
	_set_localized_text(
		privacy_cancel_button,
		"common.close" if action == "menu" else "common.cancel"
	)
	_set_privacy_dialog_status("")
	_refresh_privacy_dialog_copy()
	_apply_privacy_dialog_style()
	privacy_dialog.visible = true
	privacy_dialog.move_to_front()
	if action == "menu":
		privacy_export_button.grab_focus()
	else:
		privacy_password_input.grab_focus()


func _refresh_privacy_dialog_copy() -> void:
	if privacy_dialog_title_label == null or privacy_dialog_message_label == null:
		return
	var suffix := (
		"manage"
		if privacy_action == "menu"
		else ("delete" if privacy_action == "delete" else "export")
	)
	privacy_dialog_title_label.text = LocalizationManager.text("ui.settings.privacy.%s" % suffix)
	privacy_dialog_message_label.text = LocalizationManager.text(
		"ui.settings.privacy.%s_message" % suffix
	)


func _hide_privacy_dialog() -> void:
	if privacy_dialog == null or privacy_action_busy:
		return
	privacy_dialog.visible = false
	privacy_action = ""
	privacy_password_input.clear()
	privacy_delete_confirmation_input.clear()
	privacy_last_export_path = ""
	privacy_open_folder_button.visible = false
	privacy_export_button.visible = false
	delete_account_button.visible = false
	privacy_password_input.visible = false
	privacy_confirm_button.visible = false
	_set_privacy_dialog_status("")


func _privacy_action_confirmed() -> void:
	if privacy_action_busy:
		return
	var current_password := privacy_password_input.text
	if current_password.is_empty():
		_set_privacy_dialog_status_key("ui.settings.privacy.error.password", true)
		return
	if privacy_action == "delete" and privacy_delete_confirmation_input.text != "DELETE":
		_set_privacy_dialog_status_key("ui.settings.privacy.error.confirmation", true)
		return
	if privacy_action == "export":
		privacy_last_export_path = ""
		privacy_open_folder_button.visible = false

	_set_privacy_controls_disabled(true)
	_set_privacy_dialog_status_key("ui.settings.privacy.%s_working" % privacy_action)
	var result: Dictionary
	if privacy_action == "delete":
		result = await AuthService.delete_account(current_password, LocalizationManager.current_locale)
	else:
		result = await AuthService.export_personal_data(current_password, LocalizationManager.current_locale)

	if not bool(result.get("success", false)):
		_set_privacy_controls_disabled(false)
		var error_message := str(result.get("error", "")).strip_edges()
		_set_privacy_dialog_status(
			error_message if not error_message.is_empty() else LocalizationManager.text("ui.settings.privacy.error.request"),
			true
		)
		return

	if privacy_action == "delete":
		AuthService.set_pending_login_notice(LocalizationManager.text("ui.settings.privacy.deleted"))
		var scene_error: Error = get_tree().change_scene_to_file(LOGIN_SCENE_PATH)
		if scene_error != OK:
			_set_privacy_controls_disabled(false)
			_set_privacy_dialog_status(LocalizationManager.text("ui.settings.privacy.error.return_login"), true)
		return

	var export_result := _save_privacy_export(result.get("document", {}))
	_set_privacy_controls_disabled(false)
	if not bool(export_result.get("success", false)):
		_set_privacy_dialog_status_key("ui.settings.privacy.error.save", true)
		return
	_set_privacy_dialog_status_key(
		"ui.settings.privacy.exported",
		false,
		{"path": str(export_result.get("path", ""))}
	)
	privacy_last_export_path = str(export_result.get("path", ""))
	privacy_open_folder_button.visible = not privacy_last_export_path.is_empty()
	privacy_password_input.clear()


func _on_privacy_open_folder_pressed() -> void:
	if privacy_last_export_path.is_empty():
		return
	var open_error := OS.shell_show_in_file_manager(privacy_last_export_path)
	if open_error != OK:
		_set_privacy_dialog_status_key(
			"ui.settings.privacy.error.open_folder",
			true,
			{"path": privacy_last_export_path}
		)


func _save_privacy_export(document_value: Variant) -> Dictionary:
	if not document_value is Dictionary:
		return {"success": false}
	var export_directory := ProjectSettings.globalize_path("user://exports")
	if DirAccess.make_dir_recursive_absolute(export_directory) != OK:
		return {"success": false}
	var timestamp := Time.get_datetime_string_from_system().replace("T", "_").replace(":", "-")
	var request_fragment := str(document_value.get("requestId", "")).validate_filename().left(8)
	var unique_suffix := "-%s" % request_fragment if not request_fragment.is_empty() else ""
	var local_path := "user://exports/pokeaether-personal-data-%s%s.json" % [timestamp, unique_suffix]
	var file := FileAccess.open(local_path, FileAccess.WRITE)
	if file == null:
		return {"success": false}
	file.store_string(JSON.stringify(document_value, "\t"))
	file.close()
	var global_path := ProjectSettings.globalize_path(local_path)
	if OS.get_name() in ["Linux", "macOS"]:
		var owner_only_permissions := FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER
		if FileAccess.set_unix_permissions(global_path, owner_only_permissions) != OK:
			DirAccess.remove_absolute(global_path)
			return {"success": false}
	return {
		"success": true,
		"path": global_path,
	}


func _set_privacy_dialog_status(message: String, is_error: bool = false) -> void:
	if privacy_dialog_status_label == null:
		return
	privacy_dialog_status_label.text = message
	privacy_dialog_status_label.visible = not message.is_empty()
	privacy_dialog_status_label.custom_minimum_size.y = (
		PRIVACY_DIALOG_STATUS_HEIGHT if not message.is_empty() else 0.0
	)
	privacy_dialog_status_label.add_theme_color_override(
		"font_color",
		UI_DANGER if is_error else UI_MUTED_TEXT
	)


func _set_privacy_dialog_status_key(key: String, is_error: bool = false, values: Dictionary = {}) -> void:
	_set_privacy_dialog_status(LocalizationManager.text(key, values), is_error)


func _set_privacy_controls_disabled(disabled: bool) -> void:
	privacy_action_busy = disabled
	for button: Button in [
		privacy_manage_button,
		privacy_export_button,
		delete_account_button,
		privacy_open_folder_button,
		privacy_confirm_button,
		privacy_cancel_button,
	]:
		if button != null:
			button.disabled = disabled
	if privacy_password_input != null:
		privacy_password_input.editable = not disabled
	if privacy_delete_confirmation_input != null:
		privacy_delete_confirmation_input.editable = not disabled
	if close_button != null:
		close_button.disabled = disabled


func _popup_account_details_dialog() -> void:
	if account_details_dialog == null:
		print("[settings] account details popup aborted: dialog is null")
		return

	account_details_dialog.visible = true
	account_details_dialog.move_to_front()
	print("[settings] account details shown inline. parent=%s pos=%s size=%s visible=%s" % [
		str(account_details_dialog.get_parent()),
		str(account_details_dialog.global_position),
		str(account_details_dialog.size),
		str(account_details_dialog.visible),
	])


func _hide_account_details_dialog() -> void:
	if account_details_dialog == null:
		return

	print("[settings] account details hidden")
	account_details_dialog.visible = false


func _account_details_confirmed() -> void:
	var display_name: String = account_display_name_input.text.strip_edges()
	var username: String = str(AuthService.current_user.get("username", "")).strip_edges()
	var current_password: String = account_current_password_input.text
	var new_password: String = account_new_password_input.text
	var confirm_password: String = account_confirm_password_input.text

	if username == "":
		_set_account_dialog_status_key("ui.settings.account.no_active", {}, true)
		return
	if display_name == "":
		_set_account_dialog_status_key("ui.settings.account.error.display_required", {}, true)
		return
	if display_name.to_lower() != username.to_lower():
		_set_account_dialog_status_key("ui.settings.account.error.display_mismatch", {}, true)
		return
	if new_password != "" or confirm_password != "" or current_password != "":
		if current_password == "":
			_set_account_dialog_status_key("ui.settings.account.error.current_password", {}, true)
			return
		if new_password.length() < 8:
			_set_account_dialog_status_key("ui.settings.account.error.password_length", {}, true)
			return
		if new_password != confirm_password:
			_set_account_dialog_status_key("ui.settings.account.error.password_mismatch", {}, true)
			return

	_set_account_controls_disabled(true)
	_set_account_dialog_status_key("ui.settings.account.saving")
	var result: Dictionary = await AuthService.update_account_details(display_name, current_password, new_password)
	_set_account_controls_disabled(false)

	if not bool(result.get("success", false)):
		var error_message := str(result.get("error", "")).strip_edges()
		if error_message.is_empty():
			_set_account_dialog_status_key("ui.settings.account.error.update", {}, true)
		else:
			_set_account_dialog_status(error_message, true)
		return

	PlayerSave.player_name = AuthService.get_display_name()
	var player_node: Node = get_tree().get_first_node_in_group("player")
	if player_node != null and player_node.has_method("set_display_name"):
		player_node.call("set_display_name", PlayerSave.player_name, SettingsManager.display_own_name)

	_refresh_account_tab()
	_hide_account_details_dialog()
	_set_account_status_key("ui.settings.account.updated")


func _refresh_local_player_nameplate() -> void:
	var player_node: Node
	var world := GameState.get_world()
	if world != null:
		player_node = world.get_node_or_null("Player")
	if player_node == null:
		player_node = get_tree().get_first_node_in_group("player")
	if player_node != null and player_node.has_method("set_display_name"):
		player_node.call("set_display_name", PlayerSave.player_name, SettingsManager.display_own_name)


func _set_account_dialog_status(message: String, is_error: bool = false) -> void:
	if account_dialog_status_label == null:
		return

	account_dialog_status_key = ""
	account_dialog_status_values = {}
	account_dialog_status_is_error = is_error
	account_dialog_status_label.text = message
	account_dialog_status_label.add_theme_color_override("font_color", UI_DANGER if is_error else UI_MUTED_TEXT)


func _set_account_dialog_status_key(key: String, values: Dictionary = {}, is_error: bool = false) -> void:
	_set_account_dialog_status(LocalizationManager.text(key, values), is_error)
	account_dialog_status_key = key
	account_dialog_status_values = values.duplicate()
	account_dialog_status_is_error = is_error


func _set_account_controls_disabled(disabled: bool) -> void:
	if account_portal_button != null:
		account_portal_button.disabled = disabled or AuthService.is_impersonating()
	if edit_account_button != null:
		edit_account_button.disabled = disabled
	if logout_button != null:
		logout_button.disabled = disabled
	if exit_game_button != null:
		exit_game_button.disabled = disabled
	if close_button != null:
		close_button.disabled = disabled
	if account_confirm_button != null:
		account_confirm_button.disabled = disabled
	if account_cancel_button != null:
		account_cancel_button.disabled = disabled
	if privacy_manage_button != null:
		privacy_manage_button.disabled = disabled or AuthService.is_impersonating()

	for input: LineEdit in [
		account_display_name_input,
		account_current_password_input,
		account_new_password_input,
		account_confirm_password_input,
	]:
		if input != null:
			input.editable = not disabled


func _set_account_status(message: String, is_error: bool = false) -> void:
	if account_status_label == null:
		return
	account_status_key = ""
	account_status_values = {}
	account_status_is_error = is_error
	account_status_label.text = message
	account_status_label.visible = message != ""
	if is_error:
		account_status_label.add_theme_color_override("font_color", UI_DANGER)
	else:
		account_status_label.add_theme_color_override("font_color", UI_SECTION_TEXT)


func _set_account_status_key(key: String, values: Dictionary = {}, is_error: bool = false) -> void:
	_set_account_status(LocalizationManager.text(key, values), is_error)
	account_status_key = key
	account_status_values = values.duplicate()
	account_status_is_error = is_error


func _logout_confirmed() -> void:
	if logging_out or not logout_confirmation_requested:
		return
	logout_confirmation_requested = false
	logging_out = true
	logout_button.disabled = true
	close_button.disabled = true
	if logout_confirm_return_button != null:
		logout_confirm_return_button.disabled = true
	if logout_confirm_cancel_button != null:
		logout_confirm_cancel_button.disabled = true
	if AuthService.is_impersonating():
		await _stop_impersonation_confirmed()
		return
	await _leave_ranked_queue_before_logout()
	var world := GameState.get_world()
	if world == null or not world.has_method("prepare_for_account_switch"):
		_restore_account_return_controls()
		_set_account_status("Could not save your current game before returning to login.", true)
		return
	var prepare_value: Variant = await world.call("prepare_for_account_switch")
	var prepare_result: Dictionary = (
		prepare_value as Dictionary if prepare_value is Dictionary else {}
	)
	if not bool(prepare_result.get("success", false)):
		_restore_account_return_controls()
		_set_account_status(
			str(prepare_result.get(
				"error",
				"Could not save your current game before returning to login."
			)),
			true
		)
		return
	# This action only returns to the login scene. Keep AuthService and its
	# remember-me session intact; the explicit Logout action on the login screen
	# is responsible for ending the session and clearing the saved token.
	# The jail state is account-specific gameplay UI. It must not remain visible
	# over the login screen while that remembered session waits to continue.
	ThievingService.clear_state()
	var error: Error = get_tree().change_scene_to_file(LOGIN_SCENE_PATH)
	if error != OK:
		if world.has_method("cancel_account_switch"):
			world.call("cancel_account_switch")
		_restore_account_return_controls()
		push_warning("Could not return to login screen: %s" % error_string(error))


func _stop_impersonation_confirmed() -> void:
	var world := GameState.get_world()
	if world == null or not world.has_method("prepare_for_account_switch"):
		_restore_account_return_controls()
		_set_account_status_key("ui.staff.impersonate.return_failed", {}, true)
		return
	var prepare_value: Variant = await world.call("prepare_for_account_switch")
	var prepare_result: Dictionary = (
		prepare_value as Dictionary if prepare_value is Dictionary else {}
	)
	if not bool(prepare_result.get("success", false)):
		_restore_account_return_controls()
		_set_account_status(
			str(prepare_result.get("error", LocalizationManager.text(
				"ui.staff.impersonate.return_failed"
			))),
			true
		)
		return

	var result: Dictionary = await AuthService.stop_impersonating()
	if not bool(result.get("success", false)):
		if world.has_method("cancel_account_switch"):
			world.call("cancel_account_switch")
		_restore_account_return_controls()
		_set_account_status(
			str(result.get("error", LocalizationManager.text(
				"ui.staff.impersonate.return_failed"
			))),
			true
		)
		return

	_hide_logout_confirm_dialog()
	GameState.set_prepared_world_state({})
	var error: Error = get_tree().change_scene_to_file(LOADING_SCENE_PATH)
	if error != OK:
		AuthService.clear_session()
		var login_error: Error = get_tree().change_scene_to_file(LOGIN_SCENE_PATH)
		if login_error != OK:
			push_error("Could not restore the staff account after impersonation.")


func _restore_account_return_controls() -> void:
	logging_out = false
	logout_confirmation_requested = false
	if logout_button != null:
		logout_button.disabled = false
	if close_button != null:
		close_button.disabled = false
	if logout_confirm_return_button != null:
		logout_confirm_return_button.disabled = false
	if logout_confirm_cancel_button != null:
		logout_confirm_cancel_button.disabled = false
	_hide_logout_confirm_dialog()


func _refresh_impersonation_account_controls() -> void:
	var impersonating := AuthService.is_impersonating()
	var button_key := (
		"ui.staff.impersonate.return_account"
		if impersonating
		else "ui.settings.account.return_login"
	)
	var note_key := (
		"ui.staff.impersonate.active_note"
		if impersonating
		else "ui.settings.account.return_note"
	)
	var message_key := (
		"ui.staff.impersonate.return_confirm"
		if impersonating
		else "ui.settings.logout.message"
	)
	if logout_button != null:
		_set_localized_text(logout_button, button_key)
	if account_return_note_label != null:
		_set_localized_text(account_return_note_label, note_key)
	if logout_confirm_title_label != null:
		_set_localized_text(logout_confirm_title_label, button_key)
	if logout_confirm_message_label != null:
		_set_localized_text(logout_confirm_message_label, message_key)
	if account_portal_button != null:
		account_portal_button.disabled = impersonating

func _leave_ranked_queue_before_logout() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group("ui_overlay"):
		if node != null and node.has_method("leave_pvp_queue_for_logout"):
			await node.call("leave_pvp_queue_for_logout")


func _set_volume_control(slider: HSlider, value_label: Label, value: float) -> void:
	slider.value = value
	_set_volume_value_label(value_label, value)


func _set_percentage_control(slider: HSlider, value_label: Label, value: float) -> void:
	slider.value = value
	_set_percentage_value_label(value_label, value)


func _set_percentage_value_label(label: Label, value: float) -> void:
	label.text = "%d%%" % int(roundf(value))


func _set_volume_value_label(label: Label, value: float) -> void:
	label.text = "%d%%" % int(roundf(value))


func _apply_language_options_to_control() -> void:
	if language_options_button == null:
		return
	var was_loading_controls := loading_controls
	loading_controls = true
	language_options_button.clear()
	var selected_index := 0
	var supported_locales: Array[String] = LocalizationManager.get_supported_locales()
	for index: int in range(supported_locales.size()):
		var supported_locale := supported_locales[index]
		LanguageSelectorStyle.add_locale_item(
			language_options_button,
			supported_locale,
			LocalizationManager.get_language_name(supported_locale),
			index
		)
		if supported_locale == SettingsManager.locale:
			selected_index = index
	if language_options_button.item_count > 0:
		language_options_button.select(selected_index)
	loading_controls = was_loading_controls


func _apply_terminology_options_to_control() -> void:
	if terminology_options_button == null:
		return
	var was_loading_controls := loading_controls
	loading_controls = true
	terminology_options_button.clear()
	var options: Array[String] = [
		SettingsManager.CONTENT_NAME_LANGUAGE_ENGLISH,
		SettingsManager.CONTENT_NAME_LANGUAGE_LOCALIZED,
	]
	var translation_keys := {
		SettingsManager.CONTENT_NAME_LANGUAGE_ENGLISH: "ui.settings.terminology.english",
		SettingsManager.CONTENT_NAME_LANGUAGE_LOCALIZED: "ui.settings.terminology.localized",
	}
	var selected_index := 0
	for index: int in range(options.size()):
		var option := options[index]
		terminology_options_button.add_item(
			LocalizationManager.text(str(translation_keys.get(option, ""))),
			index
		)
		terminology_options_button.set_item_metadata(index, option)
		if option == SettingsManager.content_name_language:
			selected_index = index
	if terminology_options_button.item_count > 0:
		terminology_options_button.select(selected_index)
	loading_controls = was_loading_controls


func _apply_battle_music_options_to_control() -> void:
	battle_music_options_button.clear()

	var selected_index: int = 0
	var track_ids: Array[String] = MusicManager.get_battle_music_track_ids()
	for index: int in range(track_ids.size()):
		var track_id: String = track_ids[index]
		battle_music_options_button.add_item(MusicManager.get_battle_music_track_label(track_id), index)
		battle_music_options_button.set_item_metadata(index, track_id)
		if track_id == SettingsManager.battle_music_track:
			selected_index = index

	if battle_music_options_button.item_count > 0:
		battle_music_options_button.select(selected_index)


func _apply_resolution_options_to_control() -> void:
	resolution_options_button.clear()

	var selected_index: int = 0
	for index: int in range(SettingsManager.AVAILABLE_WINDOW_RESOLUTIONS.size()):
		var resolution: Vector2i = SettingsManager.AVAILABLE_WINDOW_RESOLUTIONS[index]
		resolution_options_button.add_item("%dx%d" % [resolution.x, resolution.y], index)
		resolution_options_button.set_item_metadata(index, resolution)
		if resolution == SettingsManager.window_resolution:
			selected_index = index

	if resolution_options_button.item_count > 0:
		resolution_options_button.select(selected_index)


func _apply_world_pixel_scale_options_to_control() -> void:
	if world_pixel_scale_options_button == null:
		return

	var was_loading_controls := loading_controls
	loading_controls = true
	world_pixel_scale_options_button.clear()
	var arena_locked := ArenaCameraPolicy.is_locked(get_tree())
	if OS.has_feature("web") and not arena_locked:
		world_pixel_scale_options_button.disabled = true
		world_pixel_scale_options_button.add_item(LocalizationManager.text("ui.settings.world_pixel_scale_browser"))
		_set_localized_text(world_pixel_scale_hint_label, "ui.settings.world_pixel_scale_browser_hint")
		loading_controls = was_loading_controls
		return
	world_pixel_scale_options_button.disabled = arena_locked
	_set_localized_text(world_pixel_scale_hint_label,
		"ui.settings.world_pixel_scale_arena_hint" if arena_locked else "ui.settings.world_pixel_scale_hint")
	if arena_locked:
		world_pixel_scale_options_button.add_item(LocalizationManager.text("ui.settings.world_pixel_scale_arena"))
		loading_controls = was_loading_controls
		return

	var selected_index := 0
	world_pixel_scale_options_button.add_item(
		LocalizationManager.text("ui.settings.world_pixel_scale_auto"),
		0
	)
	world_pixel_scale_options_button.set_item_metadata(
		0,
		SettingsManager.WORLD_PIXEL_SCALE_MODE_AUTO
	)
	for index: int in range(SettingsManager.AVAILABLE_WORLD_PIXEL_SCALES.size()):
		var scale: float = SettingsManager.AVAILABLE_WORLD_PIXEL_SCALES[index]
		var option_text := _world_pixel_scale_option_text(scale)
		var item_index := index + 1
		world_pixel_scale_options_button.add_item(option_text, item_index)
		world_pixel_scale_options_button.set_item_metadata(item_index, scale)
		if (
			not SettingsManager.is_world_pixel_scale_auto()
			and is_equal_approx(scale, SettingsManager.world_pixel_scale)
		):
			selected_index = item_index

	if world_pixel_scale_options_button.item_count > 0:
		world_pixel_scale_options_button.select(selected_index)
	loading_controls = was_loading_controls


func _world_pixel_scale_option_text(scale: float) -> String:
	if is_equal_approx(scale, 1.0):
		return LocalizationManager.text("ui.settings.world_pixel_scale_overview")
	if is_equal_approx(scale, 1.5):
		return LocalizationManager.text("ui.settings.world_pixel_scale_balanced")
	return LocalizationManager.text("ui.settings.world_pixel_scale_close")


func _refresh_asset_storage_controls() -> void:
	if sprite_storage_button == null or model_storage_button == null:
		return
	var battle_open := _battle_assets_in_use()
	var sprite_bytes: int = DesktopAssetUsageService.sprite_bytes
	var model_bytes: int = DesktopAssetUsageService.model_bytes
	var scanning: bool = DesktopAssetUsageService.is_scanning()
	_update_asset_storage_row(sprite_storage_button, sprite_storage_hint, sprite_bytes,
		_storage_block_reason(sprite_bytes, scanning, battle_open, WebPokemonSpriteService.can_clear_desktop_disk()))
	var model_reason := _storage_block_reason(model_bytes, scanning, battle_open, OnDemand3DBundleService.can_clear_cache())
	if model_reason == "ui.settings.storage.download_busy" and OnDemand3DBundleService.models_held_until_restart():
		model_reason = "ui.settings.storage.restart_models"
	_update_asset_storage_row(model_storage_button, model_storage_hint, model_bytes, model_reason)


func _battle_assets_in_use() -> bool:
	for presenter: Node in get_tree().root.find_children("ExperimentalBattle3D", "", true, false):
		var ancestor: Node = presenter
		while ancestor != null and not ancestor.has_meta("dedicated_battle_screen"):
			ancestor = ancestor.get_parent()
		# A hidden prewarmed host is idle. Mounted battles, including 2D and
		# battles still under their entrance cover, continue to protect their files.
		if ancestor == null or (ancestor is CanvasItem and ancestor.is_visible_in_tree()):
			return true
	return false


func _storage_block_reason(bytes: int, scanning: bool, battle_open: bool, can_remove: bool) -> String:
	if battle_open:
		return "ui.settings.storage.battle_busy"
	if scanning or bytes < 0:
		return "ui.settings.storage.checking"
	if bytes == 0:
		return "ui.settings.storage.empty"
	if not can_remove:
		return "ui.settings.storage.download_busy"
	return ""


func _update_asset_storage_row(button: Button, hint: Label, bytes: int, reason_key: String) -> void:
	button.disabled = not reason_key.is_empty()
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	button.tooltip_text = LocalizationManager.text(reason_key) if button.disabled else ""
	var size_text := "%0.2f GB" % (bytes / 1000000000.0) if bytes >= 1000000000 else "%0.1f MB" % (bytes / 1000000.0)
	hint.text = LocalizationManager.text("ui.settings.storage.used", {"size": size_text}) if bytes >= 0 else ""
	if not reason_key.is_empty():
		hint.text += ("\n" if not hint.text.is_empty() else "") + LocalizationManager.text(reason_key)


func _configure_storage_confirmation(key: String) -> void:
	storage_confirm_dialog.configure(LocalizationManager.text("ui.settings.storage.confirm_title"),
		LocalizationManager.text(key), LocalizationManager.text("ui.settings.storage.remove"),
		LocalizationManager.text("common.cancel"))
	_set_localized_text(storage_confirm_dialog.message_label, key)
	for connection in storage_confirm_dialog.confirmed.get_connections():
		storage_confirm_dialog.confirmed.disconnect(connection.callable)


func _remove_downloaded_assets(models: bool) -> void:
	# Recheck after confirmation: a battle or download may have started while
	# the dialog was open. Opening settings never removes any files by itself.
	_refresh_asset_storage_controls()
	if (model_storage_button if models else sprite_storage_button).disabled:
		return
	var removed: bool = OnDemand3DBundleService.clear_cache() if models else WebPokemonSpriteService.clear_desktop_disk()
	_set_localized_text(storage_feedback_label, "ui.settings.storage.failed")
	storage_feedback_label.visible = not removed
	DesktopAssetUsageService.request_refresh()
	_refresh_asset_storage_controls()


func _confirm_remove_sprites() -> void:
	_refresh_asset_storage_controls()
	if sprite_storage_button.disabled:
		return
	_configure_storage_confirmation("ui.settings.storage.confirm_sprites")
	storage_confirm_dialog.confirmed.connect(_remove_downloaded_assets.bind(false), CONNECT_ONE_SHOT)
	storage_confirm_dialog.popup_centered()
	storage_confirm_dialog.cancel_button.grab_focus.call_deferred()


func _confirm_remove_models() -> void:
	_refresh_asset_storage_controls()
	if model_storage_button.disabled:
		return
	_configure_storage_confirmation("ui.settings.storage.confirm_models")
	storage_confirm_dialog.confirmed.connect(_remove_downloaded_assets.bind(true), CONNECT_ONE_SHOT)
	storage_confirm_dialog.popup_centered()
	storage_confirm_dialog.cancel_button.grab_focus.call_deferred()


func _create_desktop_quality_controls(graphics_tab: VBoxContainer) -> void:
	var label := Label.new()
	_set_localized_text(label, "ui.settings.battle.quality")
	desktop_quality_options = OptionButton.new()
	desktop_quality_options.name = "DesktopBattleQualityOptions"
	desktop_quality_options.disabled = not SettingsManager.supports_3d_presentation()
	for preset: String in SettingsManager.BattleQuality.PRESETS:
		desktop_quality_options.add_item(LocalizationManager.text("ui.settings.android.quality." + preset))
		desktop_quality_options.set_item_metadata(desktop_quality_options.item_count - 1, preset)
	desktop_quality_options.item_selected.connect(func(index):
		if not loading_controls:
			SettingsManager.set_desktop_battle_quality_preset(str(desktop_quality_options.get_item_metadata(index))))
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_localized_text(hint, "ui.settings.android.quality_hint")
	graphics_tab.add_child(_create_labeled_control_row(label, desktop_quality_options, hint))
	var fps_label := Label.new()
	_set_localized_text(fps_label, "ui.settings.android.fps")
	desktop_fps_options = OptionButton.new()
	desktop_fps_options.name = "DesktopFPSOptions"
	for limit: int in SettingsManager.BattleQuality.FPS_LIMITS:
		desktop_fps_options.add_item(LocalizationManager.text("ui.settings.battle.fps_unlimited") if limit == 0 else "%d FPS" % limit, limit)
	desktop_fps_options.item_selected.connect(func(index):
		if not loading_controls:
			SettingsManager.set_desktop_fps_limit(desktop_fps_options.get_item_id(index)))
	graphics_tab.add_child(_create_labeled_control_row(fps_label, desktop_fps_options))
	LanguageSelectorStyle.configure(desktop_quality_options)
	LanguageSelectorStyle.configure(desktop_fps_options)


func _refresh_android_profile_controls() -> void:
	var profile := SettingsManager.android_profile
	var saving := SettingsManager.android_battery_saver
	var manual := profile == "manual" and not saving
	var recommended := LocalizationManager.text("ui.settings.android.profile." + SettingsManager.android_recommendation)
	for index in android_profile_options.item_count:
		var key := str(android_profile_options.get_item_metadata(index))
		android_profile_options.set_item_text(index, LocalizationManager.text("ui.settings.android.profile." + key))
	android_profile_options.select(SettingsManager.AndroidProfile.CHOICES.find(profile))
	android_profile_options.disabled = saving
	android_battery_toggle.set_pressed_no_signal(saving)
	android_adaptive_toggle.set_pressed_no_signal(SettingsManager.android_adaptive)
	var hint_key := "ui.settings.android.profile.hint" if SettingsManager.android_memory_known else "ui.settings.android.profile.unknown"
	android_profile_hint.text = LocalizationManager.text("ui.settings.android.profile.saving" if saving else hint_key, {"recommended": recommended})
	if SettingsManager.android_adaptive:
		android_profile_hint.text += "\n" + LocalizationManager.text("ui.settings.android.adaptive_hint")
	if SettingsManager.android_settings_heavy():
		android_profile_hint.text += "\n" + LocalizationManager.text("ui.settings.android.advice.warning")
	if SettingsManager.is_android_3d_experimental() and battle_presentation_hint != null:
		battle_presentation_hint.text = LocalizationManager.text("ui.visual_choice.android.settings_hint")
		if SettingsManager.android_recommendation == "performance":
			battle_presentation_hint.text += "\n" + LocalizationManager.text("ui.settings.android.advice.warning")
	var quality := SettingsManager.effective_android_quality()
	var fps := SettingsManager.effective_android_fps()
	for index in SettingsManager.AndroidQuality.PRESETS.size():
		android_quality_options.set_item_text(index, LocalizationManager.text("ui.settings.android.quality." + SettingsManager.AndroidQuality.PRESETS[index]))
	var quality_auto := android_quality_options.item_count - 1
	var fps_auto := android_fps_options.item_count - 1
	var follow := LocalizationManager.text("ui.settings.android.profile.follow")
	var active := SettingsManager.active_android_profile
	android_quality_options.set_item_text(quality_auto, "%s (%s)" % [follow, LocalizationManager.text("ui.settings.android.quality." + SettingsManager.AndroidProfile.battle_quality(active))])
	android_fps_options.set_item_text(fps_auto, "%s (%d FPS)" % [follow, SettingsManager.AndroidProfile.fps(active)])
	android_quality_options.set_item_disabled(quality_auto, manual)
	android_fps_options.set_item_disabled(fps_auto, manual)
	android_quality_options.select(SettingsManager.AndroidQuality.PRESETS.find(quality) if manual or (SettingsManager.android_override_quality and not saving) else quality_auto)
	android_fps_options.select(SettingsManager.AndroidQuality.FPS_LIMITS.find(fps) if manual or (SettingsManager.android_override_fps and not saving) else fps_auto)
	android_fps_options.disabled = saving
	android_quality_options.disabled = saving or not SettingsManager.supports_3d_presentation()


func _retest_android() -> void:
	if is_instance_valid(android_advice):
		return
	android_advice = preload("res://scenes/interface/aether_confirmation_dialog.tscn").instantiate()
	android_advice.set_script(preload("res://scripts/ui/android_advice_dialog.gd"))
	add_child(android_advice)
	android_advice.confirmed.connect(_apply_settings_to_controls)
	android_advice.start(false)


func _create_android_quality_controls(graphics_tab: VBoxContainer) -> void:
	var profile_label := Label.new()
	_set_localized_text(profile_label, "ui.settings.android.profile")
	android_profile_options = OptionButton.new()
	android_profile_options.name = "AndroidProfileOptions"
	for choice: String in SettingsManager.AndroidProfile.CHOICES:
		android_profile_options.add_item(choice)
		android_profile_options.set_item_metadata(android_profile_options.item_count - 1, choice)
	android_profile_options.item_selected.connect(func(index):
		if not loading_controls:
			SettingsManager.set_android_profile(str(android_profile_options.get_item_metadata(index)))
			_refresh_android_profile_controls())
	android_profile_hint = Label.new()
	android_profile_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	graphics_tab.add_child(_create_labeled_control_row(profile_label, android_profile_options, android_profile_hint))
	LanguageSelectorStyle.configure(android_profile_options)
	android_retest_button = Button.new()
	android_retest_button.custom_minimum_size.y = 42
	_set_localized_text(android_retest_button, "ui.settings.android.advice.retest")
	android_retest_button.pressed.connect(_retest_android)
	graphics_tab.add_child(android_retest_button)
	android_battery_toggle = CheckBox.new()
	android_battery_toggle.name = "AndroidBatterySaver"
	android_battery_toggle.toggled.connect(func(enabled):
		if not loading_controls:
			SettingsManager.set_android_battery_saver(enabled)
			_refresh_android_profile_controls())
	graphics_tab.add_child(_create_toggle_setting(android_battery_toggle, "ui.settings.android.battery_saver"))
	android_adaptive_toggle = CheckBox.new()
	android_adaptive_toggle.name = "AndroidAdaptive"
	android_adaptive_toggle.toggled.connect(func(enabled):
		if not loading_controls:
			SettingsManager.set_android_adaptive(enabled)
			_refresh_android_profile_controls())
	graphics_tab.add_child(_create_toggle_setting(android_adaptive_toggle, "ui.settings.android.adaptive"))
	var label := Label.new()
	_set_localized_text(label, "ui.settings.android.quality")
	android_quality_options = OptionButton.new()
	android_quality_options.name = "AndroidQualityOptions"
	android_quality_options.disabled = not SettingsManager.supports_3d_presentation()
	for preset: String in SettingsManager.AndroidQuality.PRESETS:
		android_quality_options.add_item(LocalizationManager.text("ui.settings.android.quality." + preset))
		android_quality_options.set_item_metadata(android_quality_options.item_count - 1, preset)
	android_quality_options.add_item("")
	android_quality_options.set_item_metadata(android_quality_options.item_count - 1, "profile")
	android_quality_options.item_selected.connect(func(index):
		if not loading_controls:
			SettingsManager.set_android_quality_preset(str(android_quality_options.get_item_metadata(index)))
			_refresh_android_profile_controls())
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_localized_text(hint, "ui.settings.android.quality_hint")
	graphics_tab.add_child(_create_labeled_control_row(label, android_quality_options, hint))
	var fps_label := Label.new()
	_set_localized_text(fps_label, "ui.settings.android.fps")
	android_fps_options = OptionButton.new()
	android_fps_options.name = "AndroidFPSOptions"
	for limit: int in SettingsManager.AndroidQuality.FPS_LIMITS:
		android_fps_options.add_item("%d FPS" % limit, limit)
	android_fps_options.add_item("", 0)
	android_fps_options.item_selected.connect(func(index):
		if not loading_controls:
			SettingsManager.set_android_fps_limit(android_fps_options.get_item_id(index))
			_refresh_android_profile_controls())
	graphics_tab.add_child(_create_labeled_control_row(fps_label, android_fps_options))
	LanguageSelectorStyle.configure(android_quality_options)
	LanguageSelectorStyle.configure(android_fps_options)
	_refresh_android_profile_controls()


func _create_android_performance_controls(support_tab: VBoxContainer) -> void:
	android_performance_toggle = CheckBox.new()
	android_performance_toggle.name = "ShareAndroidPerformance"
	android_performance_toggle.toggled.connect(func(enabled):
		if not loading_controls:
			SettingsManager.set_share_android_performance(enabled))
	support_tab.add_child(_create_toggle_setting(android_performance_toggle, "ui.settings.android.share_performance"))
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", UI_MUTED_TEXT)
	_set_localized_text(hint, "ui.settings.android.share_hint")
	support_tab.add_child(hint)


func _create_desktop_performance_controls(support_tab: VBoxContainer) -> void:
	desktop_performance_toggle = CheckBox.new()
	desktop_performance_toggle.name = "ShareDesktopPerformance"
	desktop_performance_toggle.toggled.connect(func(enabled):
		if not loading_controls:
			SettingsManager.set_share_desktop_performance(enabled))
	support_tab.add_child(_create_toggle_setting(desktop_performance_toggle, "ui.settings.desktop.share_performance"))
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", UI_MUTED_TEXT)
	_set_localized_text(hint, "ui.settings.desktop.share_hint")
	support_tab.add_child(hint)
