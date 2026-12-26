extends Control

const NewsLocalizationService := preload("res://scripts/services/news_localization_service.gd")
const LanguageSelectorStyle := preload("res://scripts/ui/language_selector_style.gd")
const MobileKeyboardAvoidance := preload("res://scripts/ui/mobile_keyboard_avoidance.gd")
const AETHER_CONFIRMATION_DIALOG_SCENE: PackedScene = preload("res://scenes/interface/aether_confirmation_dialog.tscn")
const BattleVisualChoice := preload("res://scripts/ui/battle_visual_choice.gd")

signal login_submitted(username: String, password: String)

const REGISTER_URL := "https://pokeaether.com/register"
const FORGOT_PASSWORD_URL := "https://pokeaether.com/forgot-password"
const NEWS_URL := "https://updates.pokeaether.com/data/news.json"
const LOADING_SCENE_PATH := "res://scenes/interface/loading_screen.tscn"
const USER_AGENT_HEADER := "User-Agent: PokeAether/1.0"
const ONLINE_COLOR := Color(0.16, 0.94, 0.66)
const OFFLINE_COLOR := Color(1.0, 0.42, 0.42)
const CHECKING_COLOR := Color(0.847, 0.706, 0.416)
const NEWS_LINK_COLOR := "#bd8cff"
const PLAYER_PREVIEW_SCENE: PackedScene = preload("res://scenes/player.tscn")
const CharacterAppearanceService := preload("res://scripts/services/character_appearance_service.gd")
const PLAYER_PREVIEW_VIEWPORT_SIZE := Vector2i(190, 154)
const PLAYER_PREVIEW_POSITION := Vector2(95, 92)
const PLAYER_PREVIEW_SCALE := Vector2(2.0, 2.0)
const SERVER_HEALTH_RETRY_SECONDS := 10.0
const STARTUP_HEALTH_RETRY_SECONDS := 1.0
const STARTUP_HEALTH_MAX_RETRIES := 2

@onready var username_input: LineEdit = $Background/Shell/MainSplit/LoginColumn/LoginCard/LoginMargin/LoginLayout/FormFields/UsernameInput
@onready var password_input: LineEdit = $Background/Shell/MainSplit/LoginColumn/LoginCard/LoginMargin/LoginLayout/FormFields/PasswordInput
@onready var remember_me_checkbox: CheckBox = $Background/Shell/MainSplit/LoginColumn/LoginCard/LoginMargin/LoginLayout/FormFields/RememberMeCheckbox
@onready var login_button: Button = $Background/Shell/MainSplit/LoginColumn/LoginCard/LoginMargin/LoginLayout/LoginButton
@onready var status_label: Label = $Background/Shell/MainSplit/LoginColumn/LoginCard/LoginMargin/LoginLayout/StatusLabel
@onready var register_link_button: LinkButton = $Background/Shell/MainSplit/LoginColumn/LoginCard/LoginMargin/LoginLayout/RegisterLinkButton
@onready var forgot_password_link_button: LinkButton = $Background/Shell/MainSplit/LoginColumn/LoginCard/LoginMargin/LoginLayout/ForgotPasswordLinkButton
@onready var login_card: PanelContainer = $Background/Shell/MainSplit/LoginColumn/LoginCard
@onready var saved_session_card: PanelContainer = $Background/Shell/MainSplit/LoginColumn/SavedSessionCard
@onready var client_version_label: Label = $Background/Shell/MainSplit/LoginColumn/ClientVersionLabel
@onready var saved_display_name_label: Label = $Background/Shell/MainSplit/LoginColumn/SavedSessionCard/SavedSessionMargin/SavedSessionLayout/TrainerCard/TrainerMargin/TrainerLayout/TrainerInfoLayout/SavedDisplayNameLabel
@onready var saved_username_label: Label = $Background/Shell/MainSplit/LoginColumn/SavedSessionCard/SavedSessionMargin/SavedSessionLayout/TrainerCard/TrainerMargin/TrainerLayout/TrainerInfoLayout/SavedUsernameLabel
@onready var saved_status_label: Label = $Background/Shell/MainSplit/LoginColumn/SavedSessionCard/SavedSessionMargin/SavedSessionLayout/SavedStatusLabel
@onready var continue_button: Button = $Background/Shell/MainSplit/LoginColumn/SavedSessionCard/SavedSessionMargin/SavedSessionLayout/ContinueButton
@onready var logout_button: Button = $Background/Shell/MainSplit/LoginColumn/SavedSessionCard/SavedSessionMargin/SavedSessionLayout/LogoutButton
@onready var player_preview_viewport: SubViewport = $Background/Shell/MainSplit/LoginColumn/SavedSessionCard/SavedSessionMargin/SavedSessionLayout/TrainerCard/TrainerMargin/TrainerLayout/PlayerPreviewViewportContainer/PlayerPreviewViewport
@onready var server_status_value: Label = $Background/Shell/MainSplit/BrandPanel/BrandMargin/BrandLayout/StatusCard/StatusMargin/StatusLayout/StatusValue
@onready var online_players_value: Label = $Background/Shell/MainSplit/BrandPanel/BrandMargin/BrandLayout/StatusCard/StatusMargin/StatusLayout/OnlinePlayersValue
@onready var login_news_label: RichTextLabel = $Background/Shell/MainSplit/BrandPanel/BrandMargin/BrandLayout/NewsCard/NewsMargin/NewsLayout/LoginNewsLabel
var _mobile_video_path := ""

@onready var hero_background: TextureRect = $Background/HeroBackground
@onready var background_video_player: VideoStreamPlayer = $Background/VideoBackground
@onready var news_request: HTTPRequest = $NewsRequest
@onready var language_options_button: OptionButton = $Background/ScreenActions/LanguageOptionsButton
@onready var options_button: Button = $Background/ScreenActions/OptionsButton
@onready var quit_button: Button = $Background/ScreenActions/QuitButton
@onready var settings_menu: PanelContainer = $Background/LoginSettingsMenu

var _touch_login_column: VBoxContainer
var _touch_login_scroll: ScrollContainer

var server_online := false
var server_in_maintenance := false
var server_staff_only := false
var server_health_check_in_progress := false
var server_health_confirmed := false
var startup_health_failures := 0
var saved_session_restore_in_progress := false
var saved_session_restore_pending := false
var server_health_retry_timer: Timer
var last_server_health_error := ""
var server_access_notice_active := false
var server_access_notice_message := ""
var server_access_notice_key := ""
var is_loading := false
var player_preview_instance: Node2D
var news_items: Array[Dictionary] = []
var raw_news_data: Dictionary = {}
var status_translation_key := ""
var status_translation_values: Dictionary = {}
var status_is_error := false
var saved_status_translation_key := ""
var saved_status_translation_values: Dictionary = {}
var saved_status_is_error := false
var server_status_translation_key := "ui.login.checking_server"
var online_players_translation_key := "ui.login.checking_players"
var online_players_translation_values: Dictionary = {}
var loading_language_options := false
var web_preview: AetherConfirmationDialog
var login_return_notice := ""
var android_advice: Control
var battle_visual_choice: Control
var required_name_dialog: RequiredNameChangeDialog

func _ready() -> void:
	if OS.has_feature("android"):
		add_to_group("performance_menu")
	var keyboard_avoidance := MobileKeyboardAvoidance.new()
	keyboard_avoidance.surface = $Background/Shell
	keyboard_avoidance.inputs.assign([username_input, password_input])
	add_child(keyboard_avoidance)
	_apply_responsive_layout()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	MusicManager.play_login_music()
	_apply_remember_me_style()
	LanguageSelectorStyle.configure_login_compact(language_options_button)
	language_options_button.item_selected.connect(_on_language_selected)
	login_button.pressed.connect(_on_login_button_pressed)
	register_link_button.pressed.connect(_on_register_link_pressed)
	forgot_password_link_button.pressed.connect(_on_forgot_password_link_pressed)
	continue_button.pressed.connect(_on_continue_button_pressed)
	logout_button.pressed.connect(_on_logout_button_pressed)
	options_button.pressed.connect(_on_options_button_pressed)
	quit_button.pressed.connect(_on_quit_button_pressed)
	if OS.has_feature("web"):
		quit_button.hide()
		# Registration stays on this origin. Password recovery remains a visible,
		# deliberate link to the existing HTTPS account flow.
	news_request.request_completed.connect(_on_news_request_completed)
	login_news_label.meta_clicked.connect(_on_news_meta_clicked)
	if settings_menu.has_signal("closed"):
		settings_menu.closed.connect(_on_settings_menu_closed)
	background_video_player.finished.connect(_on_background_video_finished)
	username_input.text_submitted.connect(_on_username_submitted)
	password_input.text_submitted.connect(_on_password_submitted)
	if not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)
	LocalizationManager.localize_tree(self)
	_update_client_version_label()
	_apply_language_options_to_control()
	_set_server_status_checking()
	_setup_background_video()
	_render_news_items([])
	_show_login_form()
	login_return_notice = AuthService.take_pending_login_notice()
	_apply_login_return_notice()
	server_health_retry_timer = Timer.new()
	server_health_retry_timer.name = "ServerHealthRetryTimer"
	server_health_retry_timer.one_shot = true
	server_health_retry_timer.wait_time = SERVER_HEALTH_RETRY_SECONDS
	server_health_retry_timer.timeout.connect(_refresh_server_health)
	add_child(server_health_retry_timer)
	_setup_player_preview()
	if not WindowFit.is_touch_ui():
		username_input.grab_focus()
	_apply_responsive_layout.call_deferred()
	_center_settings_menu.call_deferred()
	_refresh_server_health.call_deferred()
	_fetch_news.call_deferred()
	_restore_saved_session.call_deferred()
	_show_battle_visual_choice.call_deferred()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.pokeaetherPreview.loginReady = true", true)


func _apply_remember_me_style() -> void:
	remember_me_checkbox.add_theme_icon_override("unchecked", _checkbox_icon(false, false))
	remember_me_checkbox.add_theme_icon_override("unchecked_hover", _checkbox_icon(false, true))
	remember_me_checkbox.add_theme_icon_override("unchecked_pressed", _checkbox_icon(false, true))
	remember_me_checkbox.add_theme_icon_override("checked", _checkbox_icon(true, false))
	remember_me_checkbox.add_theme_icon_override("checked_hover", _checkbox_icon(true, true))
	remember_me_checkbox.add_theme_icon_override("checked_pressed", _checkbox_icon(true, true))


func _checkbox_icon(checked: bool, highlighted: bool) -> ImageTexture:
	var image := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	var border := Color("#7aa7f4") if highlighted or checked else Color("#426384")
	var fill := Color("#315ca8") if checked else Color("#0d1c30")
	for y: int in range(20):
		for x: int in range(20):
			var is_border := x < 2 or x > 17 or y < 2 or y > 17
			image.set_pixel(x, y, border if is_border else fill)
	if checked:
		var check_pixels := [
			Vector2i(5, 10), Vector2i(6, 11), Vector2i(7, 12), Vector2i(8, 13),
			Vector2i(9, 12), Vector2i(10, 11), Vector2i(11, 10), Vector2i(12, 9),
			Vector2i(13, 8), Vector2i(14, 7),
		]
		for point: Vector2i in check_pixels:
			image.set_pixelv(point, Color.WHITE)
			if point.y + 1 < 18:
				image.set_pixel(point.x, point.y + 1, Color.WHITE)
	return ImageTexture.create_from_image(image)


func set_loading(is_loading: bool) -> void:
	self.is_loading = is_loading
	username_input.editable = not is_loading
	password_input.editable = not is_loading
	remember_me_checkbox.disabled = is_loading
	login_button.disabled = is_loading or not server_online or saved_session_restore_in_progress
	continue_button.disabled = is_loading or not server_online
	logout_button.disabled = is_loading
	language_options_button.disabled = is_loading
	login_button.text = (
		LocalizationManager.text("ui.login.signing_in")
		if is_loading
		else _get_idle_login_button_text()
	)
	continue_button.text = LocalizationManager.text(
		"ui.login.entering" if is_loading else _get_saved_session_button_key()
	)

	if is_loading:
		show_status_key("ui.login.connecting")


func show_status(message: String, is_error: bool = false) -> void:
	status_translation_key = ""
	status_translation_values = {}
	status_is_error = is_error
	status_label.text = message
	status_label.visible = not message.strip_edges().is_empty()
	if is_error:
		status_label.add_theme_color_override("font_color", OFFLINE_COLOR)
	else:
		status_label.add_theme_color_override("font_color", ONLINE_COLOR)


func show_status_key(key: String, values: Dictionary = {}, is_error: bool = false) -> void:
	show_status(LocalizationManager.text(key, values), is_error)
	status_translation_key = key
	status_translation_values = values.duplicate()
	status_is_error = is_error


func show_saved_status(message: String, is_error: bool = false) -> void:
	saved_status_translation_key = ""
	saved_status_translation_values = {}
	saved_status_is_error = is_error
	saved_status_label.text = message
	saved_status_label.visible = not message.strip_edges().is_empty()
	if is_error:
		saved_status_label.add_theme_color_override("font_color", OFFLINE_COLOR)
	else:
		saved_status_label.add_theme_color_override("font_color", ONLINE_COLOR)


func show_saved_status_key(key: String, values: Dictionary = {}, is_error: bool = false) -> void:
	show_saved_status(LocalizationManager.text(key, values), is_error)
	saved_status_translation_key = key
	saved_status_translation_values = values.duplicate()
	saved_status_is_error = is_error


func _on_locale_changed(_locale: String) -> void:
	if is_instance_valid(android_advice):
		android_advice.refresh_locale()
	if is_instance_valid(battle_visual_choice):
		battle_visual_choice.refresh_locale()
	LocalizationManager.localize_tree(self)
	_update_client_version_label()
	_apply_language_options_to_control()
	login_button.text = (
		LocalizationManager.text("ui.login.signing_in")
		if is_loading
		else _get_idle_login_button_text()
	)
	continue_button.text = LocalizationManager.text(
		"ui.login.entering" if is_loading else _get_saved_session_button_key()
	)
	if not status_translation_key.is_empty():
		show_status_key(status_translation_key, status_translation_values, status_is_error)
	if not saved_status_translation_key.is_empty():
		show_saved_status_key(
			saved_status_translation_key,
			saved_status_translation_values,
			saved_status_is_error
		)
	server_status_value.text = LocalizationManager.text(server_status_translation_key)
	online_players_value.text = LocalizationManager.text(
		online_players_translation_key,
		online_players_translation_values
	)
	if raw_news_data.is_empty():
		_render_news_items([])
	else:
		_render_localized_news()


func _update_client_version_label() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	client_version_label.text = (
		LocalizationManager.text("ui.settings.about.version", {"version": version})
		if version != "" and version != "dev"
		else LocalizationManager.text("ui.settings.about.alpha_build")
	)


func _on_language_selected(index: int) -> void:
	if loading_language_options or index < 0 or index >= language_options_button.item_count:
		return
	SettingsManager.set_locale(str(language_options_button.get_item_metadata(index)))


func _apply_language_options_to_control() -> void:
	if language_options_button == null:
		return
	var was_loading_options := loading_language_options
	loading_language_options = true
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
		LanguageSelectorStyle.apply_compact_label(
			language_options_button,
			str(language_options_button.get_item_metadata(selected_index))
		)
	loading_language_options = was_loading_options


func clear_form() -> void:
	_clear_login_return_notice()
	username_input.clear()
	password_input.clear()
	remember_me_checkbox.button_pressed = false
	show_status("")
	username_input.grab_focus()


func _on_username_submitted(_text: String) -> void:
	password_input.grab_focus()


func _on_password_submitted(_text: String) -> void:
	_submit_login()


func _on_login_button_pressed() -> void:
	_submit_login()


func _on_continue_button_pressed() -> void:
	if is_loading:
		return
	if _show_battle_visual_choice():
		return
	_clear_login_return_notice()
	_enter_world()


func _show_web_demo_notice() -> void:
	if is_instance_valid(web_preview):
		return
	var dialog := AETHER_CONFIRMATION_DIALOG_SCENE.instantiate() as AetherConfirmationDialog
	web_preview = dialog
	dialog.configure(
		LocalizationManager.text("ui.login.preview.title"),
		LocalizationManager.text("ui.login.preview.message"),
		LocalizationManager.text("ui.login.preview.play"),
		LocalizationManager.text("ui.login.preview.download")
	)
	add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		# Changing the root scene from inside the dialog's pressed-signal can be
		# dropped by the Web input frame. Queue it on SceneTree itself after the
		# dialog has finished dispatching and left the tree, otherwise a successful
		# first browser login remains on the login screen with no world request.
		get_tree().call_deferred("change_scene_to_file", LOADING_SCENE_PATH)
	)
	dialog.cancel_button.pressed.connect(func():
		OS.shell_open("https://pokeaether.com/download")
	)
	dialog.canceled.connect(func():
		dialog.queue_free()
	)
	var preview := TextureRect.new()
	preview.texture = preload("res://assets/ui/browser_battle_preview.webp")
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	dialog.add_custom_control(preview)
	dialog.message_panel.hide()
	dialog.confirm_button.get_parent().hide()
	dialog.message_label.reparent(dialog.custom_content)
	dialog.message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialog.title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := BoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	dialog.add_custom_control(actions)
	dialog.cancel_button.reparent(actions)
	dialog.confirm_button.reparent(actions)
	dialog.cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog.confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog.popup_centered(Vector2i(960, 0))
	dialog.resized.connect(_fit_web_preview.bind(dialog, preview))
	_fit_web_preview(dialog, preview)


func _fit_web_preview(dialog: AetherConfirmationDialog, preview: TextureRect) -> void:
	var width := minf(960.0, dialog.size.x - 32.0)
	dialog.panel.custom_minimum_size = Vector2(width, 0)
	var actions := dialog.confirm_button.get_parent() as BoxContainer
	actions.vertical = width < 500
	var reserved := 310.0 if actions.vertical else 220.0
	preview.custom_minimum_size.y = minf(
		(width - 44.0) / preview.texture.get_size().aspect(), maxf(64.0, dialog.size.y - reserved)
	)


func _on_logout_button_pressed() -> void:
	if is_loading:
		return

	set_loading(true)
	show_saved_status_key("ui.login.signing_out")
	await AuthService.logout()
	set_loading(false)

	clear_form()
	_show_login_form()


func _on_register_link_pressed() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.pokeaetherOpenRegistration()", true)
		return
	OS.shell_open(REGISTER_URL)


func _on_forgot_password_link_pressed() -> void:
	OS.shell_open(FORGOT_PASSWORD_URL)


func _on_options_button_pressed() -> void:
	_center_settings_menu()
	if settings_menu.has_method("open"):
		settings_menu.call("open", "login")
	else:
		settings_menu.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(android_advice):
		return
	if is_instance_valid(battle_visual_choice) and battle_visual_choice.visible:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
		return
	if (
		not event.is_action_pressed("ui_cancel")
		or is_loading
		or settings_menu == null
		or settings_menu.visible
	):
		return

	_on_options_button_pressed()
	get_viewport().set_input_as_handled()


func _on_quit_button_pressed() -> void:
	get_tree().quit()


func _on_settings_menu_closed() -> void:
	if OS.has_feature("android") and _show_battle_visual_choice():
		return
	options_button.grab_focus()


func _setup_background_video() -> void:
	if OS.has_feature("web"):
		background_video_player.hide()
		hero_background.hide()
		($Background as ColorRect).color.a = 0.0
		get_viewport().transparent_bg = true
		JavaScriptBridge.eval("window.pokeaetherLoginVideo?.start()", true)
		return
	if OS.has_feature("mobile"):
		background_video_player.hide()
		hero_background.show()
		_load_mobile_video()
		return
	background_video_player.stream = load("res://assets/video/login_background.ogv") as VideoStream
	var has_video := background_video_player.stream != null
	background_video_player.visible = has_video
	hero_background.visible = not has_video
	if has_video:
		background_video_player.play()


func _on_background_video_finished() -> void:
	if background_video_player.stream == null:
		return

	background_video_player.play()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_center_settings_menu()


func _apply_responsive_layout() -> void:
	if not WindowFit.is_mobile_browser_ui():
		return
	var shell := $Background/Shell as PanelContainer
	if _touch_login_scroll == null:
		var split := $Background/Shell/MainSplit as HBoxContainer
		_touch_login_column = split.get_node("LoginColumn") as VBoxContainer
		split.get_node("BrandPanel").hide()
		split.get_node("FormSpacerRight").hide()
		_touch_login_scroll = ScrollContainer.new()
		_touch_login_scroll.name = "TouchLoginScroll"
		_touch_login_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_touch_login_scroll.follow_focus = true
		shell.remove_child(split)
		shell.add_child(_touch_login_scroll)
		_touch_login_scroll.add_child(split)
		split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		split.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var actions := HBoxContainer.new()
		actions.name = "TouchLoginActions"
		$Background.add_child(actions)
		actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		actions.offset_left = 16
		actions.offset_right = -16
		actions.offset_top = -72
		actions.offset_bottom = -8
		actions.add_theme_constant_override("separation", 12)
		for button: Control in [language_options_button, options_button]:
			button.reparent(actions)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		$Background/ScreenActions.hide()
	_touch_login_column.custom_minimum_size.x = 0
	_touch_login_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	login_card.custom_minimum_size.x = 0
	saved_session_card.custom_minimum_size.x = 0
	for card: PanelContainer in [login_card, saved_session_card]:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.offset_left = 16
	shell.offset_right = -16
	shell.offset_top = 12
	shell.offset_bottom = -88
	_touch_login_column.get_node("TextLogo").custom_minimum_size.y = 80
	var margin := login_card.get_node("LoginMargin") as MarginContainer
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	for control: Control in [username_input, password_input, login_button, continue_button, logout_button, options_button, language_options_button, remember_me_checkbox]:
		control.custom_minimum_size.y = 64
		control.add_theme_font_size_override("font_size", 20)
	for link: LinkButton in [register_link_button, forgot_password_link_button]:
		link.custom_minimum_size.y = 48
		link.add_theme_font_size_override("font_size", 18)


func _center_settings_menu() -> void:
	if settings_menu == null:
		return

	var menu_size: Vector2 = settings_menu.size
	if menu_size.x <= 0.0 or menu_size.y <= 0.0:
		menu_size = settings_menu.custom_minimum_size
	if menu_size.x <= 0.0 or menu_size.y <= 0.0:
		menu_size = Vector2(440, 540)

	var viewport_size: Vector2 = get_viewport_rect().size
	settings_menu.position = (viewport_size - menu_size * settings_menu.scale) * 0.5


func _fetch_news() -> void:
	if NEWS_URL.is_empty():
		_render_news_items([])
		return

	var request_url := NEWS_URL
	if OS.has_feature("web"):
		request_url = str(JavaScriptBridge.eval("window.location.origin", true)) + "/news.json"
	var error_code: Error = news_request.request(
		request_url,
		[
			USER_AGENT_HEADER,
			"Accept-Language: %s, en;q=0.8" % LocalizationManager.get_http_locale(),
		]
	)
	if error_code != OK:
		_render_news_items([])


func _on_news_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_render_news_items([])
		return

	var news_text: String = body.get_string_from_utf8()
	var parsed_json: Variant = JSON.parse_string(news_text)
	if typeof(parsed_json) != TYPE_DICTIONARY:
		_render_news_items([])
		return

	raw_news_data = parsed_json as Dictionary
	_render_localized_news()


func _render_localized_news() -> void:
	_render_news_items(NewsLocalizationService.resolve_items(
		raw_news_data,
		LocalizationManager.get_http_locale()
	))


func _render_news_items(items: Array[Dictionary]) -> void:
	news_items = items
	login_news_label.clear()
	if news_items.is_empty():
		login_news_label.append_text(
			"[color=#cfd2df]%s[/color]" % LocalizationManager.text("ui.login.latest_empty")
		)
		return

	for index: int in range(mini(news_items.size(), 3)):
		var item: Dictionary = news_items[index]
		var title: String = _escape_bbcode(str(item.get("title", "")))
		var description: String = _escape_bbcode(str(item.get("description", "")))
		var url: String = str(item.get("url", ""))
		if not url.is_empty():
			login_news_label.append_text("[url=%d][color=%s]%s[/color][/url]\n" % [index, NEWS_LINK_COLOR, title])
		else:
			login_news_label.append_text("[color=%s]%s[/color]\n" % [NEWS_LINK_COLOR, title])

		if not description.is_empty():
			login_news_label.append_text("[color=#cfd2df]%s[/color]\n" % description)

		if index < mini(news_items.size(), 3) - 1:
			login_news_label.append_text("\n")


func _on_news_meta_clicked(meta: Variant) -> void:
	var index: int = int(meta)
	if index < 0 or index >= news_items.size():
		return

	var url: String = str(news_items[index].get("url", "")).strip_edges()
	if url.is_empty():
		return

	OS.shell_open(url)


func _escape_bbcode(text: String) -> String:
	return text.replace("[", "\\[").replace("]", "\\]")


func _submit_login() -> void:
	if is_loading or saved_session_restore_in_progress:
		return
	if _show_battle_visual_choice():
		return
	_clear_login_return_notice()

	var username := username_input.text.strip_edges()
	var password := password_input.text

	if username.is_empty():
		show_status_key("ui.login.error.enter_username", {}, true)
		username_input.grab_focus()
		return

	if AuthService.is_authenticated() and password.is_empty():
		var current_username: String = str(AuthService.current_user.get("username", ""))
		if username == current_username:
			_enter_world()
			return

	if password.is_empty():
		show_status_key("ui.login.error.enter_password", {}, true)
		password_input.grab_focus()
		return

	if not server_online:
		if server_access_notice_active:
			_apply_server_access_notice()
		else:
			show_status_key("ui.login.error.offline", {}, true)
		_refresh_server_health.call_deferred()
		return

	show_status("")
	set_loading(true)
	saved_session_restore_pending = false
	var result: Dictionary = await AuthService.login(username, password, remember_me_checkbox.button_pressed)
	set_loading(false)

	if not bool(result.get("success", false)):
		var login_error_code := BackendErrorLocalizationService.error_code(result)
		if int(result.get("status", 0)) == 503 or login_error_code == "server_maintenance":
			await _refresh_server_health()
			if server_in_maintenance:
				password_input.select_all()
				password_input.grab_focus()
				return
		show_status(_get_login_error_message(result), true)
		password_input.select_all()
		password_input.grab_focus()
		return

	_apply_authenticated_player_profile()
	await _apply_saved_session_preview_state()

	if _show_required_name_change():
		return
	login_submitted.emit(username, password)
	_enter_world()


func _request_server_health() -> Dictionary:
	return await ServerHealthService.check_async(self)


func _refresh_server_health() -> void:
	if server_health_check_in_progress:
		return
	server_health_check_in_progress = true
	if is_instance_valid(server_health_retry_timer):
		server_health_retry_timer.stop()
	var result: Dictionary = await _request_server_health()
	server_online = bool(result.get("online", false))
	server_in_maintenance = bool(result.get("maintenance", false))
	server_staff_only = bool(result.get("staff_only", false))
	var retry_delay := SERVER_HEALTH_RETRY_SECONDS
	if bool(result.get("reachable", false)) or server_online or server_in_maintenance:
		server_health_confirmed = true
	if server_online:
		last_server_health_error = ""
		if server_staff_only:
			_set_server_status("ui.login.server_staff_only", CHECKING_COLOR)
			_set_server_access_notice(str(result.get("message", "")).strip_edges())
		else:
			_set_server_status("ui.login.server_online", ONLINE_COLOR)
			_clear_server_access_notice()
		if saved_session_restore_pending and not is_loading and not AuthService.is_authenticated():
			_restore_saved_session.call_deferred()
		await _refresh_online_players()
	elif server_in_maintenance:
		# A valid closed/draining access status is an expected server state, not
		# a failed health request. Clear any prior failure so it can be logged if
		# the next request actually fails.
		last_server_health_error = ""
		_set_server_status("ui.login.server_maintenance", CHECKING_COLOR)
		_set_online_players_status("ui.login.players_unavailable", {}, CHECKING_COLOR)
		var maintenance_message := str(result.get("message", "")).strip_edges()
		if maintenance_message.is_empty():
			_set_server_access_notice("", "ui.login.error.maintenance")
		else:
			_set_server_access_notice(maintenance_message)
	elif not server_health_confirmed and startup_health_failures < STARTUP_HEALTH_MAX_RETRIES and int(result.get("status", 0)) in [0, 408, 429, 500, 502, 503, 504]:
		# A tablet may still be establishing its first connection. Keep the
		# initial status honest while retrying before declaring it offline.
		startup_health_failures += 1
		retry_delay = STARTUP_HEALTH_RETRY_SECONDS
		_set_server_status("ui.login.checking_server", CHECKING_COLOR)
		_set_online_players_status("ui.login.checking_players", {}, CHECKING_COLOR)
		_clear_server_access_notice()
	else:
		_log_server_health_error(result)
		_set_server_status("ui.login.server_offline", OFFLINE_COLOR)
		_set_online_players_status("ui.login.players_unavailable", {}, CHECKING_COLOR)
		_set_server_access_notice("", "ui.login.error.offline")
	_apply_server_access_controls()
	server_health_check_in_progress = false
	if (not server_online or server_staff_only or saved_session_restore_pending) and is_inside_tree() and is_instance_valid(server_health_retry_timer):
		server_health_retry_timer.start(retry_delay)


func _log_server_health_error(result: Dictionary) -> void:
	var error_message := str(result.get("error", "Server access is unavailable."))
	var response_code := int(result.get("status", 0))
	var error_key := "%d:%s" % [response_code, error_message]
	if error_key == last_server_health_error:
		return
	last_server_health_error = error_key
	push_warning("Server health check failed (HTTP %d): %s" % [response_code, error_message])


func _set_server_access_notice(message: String = "", key: String = "") -> void:
	server_access_notice_active = true
	server_access_notice_message = message
	server_access_notice_key = key
	_apply_server_access_notice()


func _apply_server_access_notice() -> void:
	if not login_return_notice.is_empty():
		_apply_login_return_notice()
		return
	if not server_access_notice_active:
		return
	if not server_access_notice_key.is_empty():
		show_status_key(server_access_notice_key, {}, true)
		show_saved_status_key(server_access_notice_key, {}, true)
	else:
		show_status(server_access_notice_message, true)
		show_saved_status(server_access_notice_message, true)


func _clear_server_access_notice() -> void:
	if not server_access_notice_active:
		return
	server_access_notice_active = false
	server_access_notice_message = ""
	server_access_notice_key = ""
	show_status("")
	show_saved_status("")
	_apply_login_return_notice()


func _apply_login_return_notice() -> void:
	if login_return_notice.is_empty():
		return
	show_status(login_return_notice, true)
	show_saved_status(login_return_notice, true)


func _clear_login_return_notice() -> void:
	if login_return_notice.is_empty():
		return
	login_return_notice = ""
	show_status("")
	show_saved_status("")


func _apply_server_access_controls() -> void:
	login_button.disabled = is_loading or not server_online or saved_session_restore_in_progress
	continue_button.disabled = is_loading or not server_online


func _set_server_status(key: String, color: Color) -> void:
	server_status_translation_key = key
	server_status_value.text = LocalizationManager.text(key)
	server_status_value.add_theme_color_override("font_color", color)


func _set_online_players_status(key: String, values: Dictionary, color: Color) -> void:
	online_players_translation_key = key
	online_players_translation_values = values.duplicate()
	online_players_value.text = LocalizationManager.text(key, values)
	online_players_value.add_theme_color_override("font_color", color)


func _set_server_status_checking() -> void:
	server_online = false
	server_in_maintenance = false
	server_staff_only = false
	_set_server_status("ui.login.checking_server", CHECKING_COLOR)
	_set_online_players_status("ui.login.checking_players", {}, CHECKING_COLOR)
	_apply_server_access_controls()


func _refresh_online_players() -> void:
	var result: Dictionary = await ServerHealthService.check_presence_async(self)
	if not bool(result.get("success", false)):
		_set_online_players_status("ui.login.players_unavailable", {}, CHECKING_COLOR)
		return

	var online_players: int = int(result.get("onlineUsers", 0))
	online_players_translation_key = (
		"ui.login.player_online" if online_players == 1 else "ui.login.players_online"
	)
	_set_online_players_status(
		online_players_translation_key,
		{"count": online_players},
		ONLINE_COLOR
	)


func _request_saved_session_restore() -> Dictionary:
	return await AuthService.restore_saved_session()


func _restore_saved_session() -> void:
	if saved_session_restore_in_progress or is_loading:
		return
	saved_session_restore_in_progress = true
	saved_session_restore_pending = false
	_apply_server_access_controls()
	var result: Dictionary = await _request_saved_session_restore()
	if not bool(result.get("success", false)):
		saved_session_restore_in_progress = false
		saved_session_restore_pending = bool(result.get("retryable", false))
		_apply_server_access_controls()
		if saved_session_restore_pending and is_instance_valid(server_health_retry_timer):
			server_health_retry_timer.start(STARTUP_HEALTH_RETRY_SECONDS)
		var restore_error_code := BackendErrorLocalizationService.error_code(result)
		if int(result.get("status", 0)) == 503 or restore_error_code == "server_maintenance":
			await _refresh_server_health()
		return

	var username: String = str(AuthService.current_user.get("username", ""))
	var display_name: String = AuthService.get_display_name()
	if username != "":
		username_input.text = username
	_apply_authenticated_player_profile()
	await _apply_saved_session_preview_state()

	password_input.clear()
	remember_me_checkbox.button_pressed = AuthService.remember_me_enabled
	login_button.text = _get_idle_login_button_text()
	_show_saved_session_card()
	saved_session_restore_in_progress = false
	_apply_server_access_controls()
	_show_required_name_change()


func _apply_saved_session_preview_state() -> void:
	# Login and /auth/me already carry the freshly equipped look. A full game
	# profile is only needed by the loading screen after story recovery.
	var appearance := _dictionary_from_value(AuthService.current_user.get("appearance", {}))
	if not appearance.is_empty():
		PlayerSave.apply_appearance_state(appearance)
		_refresh_player_preview()
		return
	# Keep older servers and accounts without a saved look compatible.
	var preview_session := AuthService.session_token
	var preview_user_id := AuthService.get_user_id_text()
	var profile_response: Dictionary = await _load_preview_profile()
	if preview_session != AuthService.session_token or preview_user_id != AuthService.get_user_id_text():
		return
	var profile_user_id := AuthService.get_user_id_text_from(_dictionary_from_value(profile_response.get("user", {})))
	if profile_user_id != "" and profile_user_id != preview_user_id:
		return
	if not bool(profile_response.get("success", false)):
		return

	var position_response: Dictionary = _dictionary_from_value(profile_response.get("position", {}))
	if not bool(position_response.get("hasState", false)):
		return

	var saved_state: Dictionary = _dictionary_from_value(position_response.get("state", {}))
	appearance = _dictionary_from_value(saved_state.get("appearance", {}))
	if appearance.is_empty():
		return

	PlayerSave.apply_appearance_state(appearance)
	_refresh_player_preview()


func _load_preview_profile() -> Dictionary:
	return await PlayerGameStateService.load_player_profile()


func _show_required_name_change() -> bool:
	if not bool(AuthService.current_user.get("nameChangeRequired", false)):
		return false
	if is_instance_valid(required_name_dialog):
		return true
	var dialog := AETHER_CONFIRMATION_DIALOG_SCENE.instantiate()
	dialog.set_script(preload("res://scripts/ui/required_name_change_dialog.gd"))
	required_name_dialog = dialog
	add_child(required_name_dialog)
	required_name_dialog.name_changed.connect(func():
		required_name_dialog.queue_free()
		required_name_dialog = null
		username_input.text = str(AuthService.current_user.get("username", ""))
		_apply_authenticated_player_profile()
		_enter_world()
	)
	required_name_dialog.canceled.connect(func():
		await AuthService.logout()
		required_name_dialog.queue_free()
		required_name_dialog = null
		_show_login_form()
	)
	required_name_dialog.popup_centered(Vector2i(540, 310))
	return true


func _enter_world() -> void:
	if _show_required_name_change():
		return
	if _show_battle_visual_choice():
		return
	if OS.has_feature("web"):
		_show_web_demo_notice()
		return
	_apply_authenticated_player_profile()

	var error: Error = get_tree().change_scene_to_file(LOADING_SCENE_PATH)
	if error != OK:
		show_status_key("ui.login.error.enter_world", {}, true)
		push_error("LoginScreen: failed to load loading scene: %s" % error_string(error))


func _show_battle_visual_choice() -> bool:
	if OS.has_feature("android") and (settings_menu.visible or is_instance_valid(android_advice)):
		return true
	if SettingsManager.needs_android_advice() and not ClientCrashReportService.new_interrupted_session_detected:
		android_advice = AETHER_CONFIRMATION_DIALOG_SCENE.instantiate()
		android_advice.set_script(preload("res://scripts/ui/android_advice_dialog.gd"))
		add_child(android_advice)
		android_advice.confirmed.connect(func():
			android_advice = null
			_focus_login_control(continue_button if saved_session_card.visible else username_input)
		)
		android_advice.canceled.connect(func():
			android_advice = null
			_on_options_button_pressed()
			settings_menu.show_graphics_tab()
		)
		android_advice.start(true)
		return true
	if not SettingsManager.needs_battle_visual_choice():
		return false
	if is_instance_valid(battle_visual_choice):
		return true
	battle_visual_choice = AETHER_CONFIRMATION_DIALOG_SCENE.instantiate()
	battle_visual_choice.set_script(BattleVisualChoice)
	add_child(battle_visual_choice)
	battle_visual_choice.confirmed.connect(func():
		battle_visual_choice.queue_free()
		battle_visual_choice = null
		if saved_session_card.visible:
			continue_button.grab_focus()
		else:
			username_input.grab_focus()
	)
	battle_visual_choice.popup_centered(Vector2i(850, 620))
	battle_visual_choice.choices["2d"].grab_focus()
	return true


func _apply_authenticated_player_profile() -> void:
	var display_name: String = AuthService.get_display_name()
	if display_name != "":
		PlayerSave.player_name = display_name
	var user_id_text: String = AuthService.get_user_id_text()
	if user_id_text != "":
		PlayerSave.player_id = user_id_text
	var join_date_text: String = AuthService.get_created_at_text()
	if join_date_text != "":
		PlayerSave.flags["join_date"] = join_date_text
	PlayerSave.gender = AuthService.get_gender()
	PlayerSave.ensure_body_matches_gender()


func _get_idle_login_button_text() -> String:
	return LocalizationManager.text(
		"ui.login.continue" if AuthService.is_authenticated() else "ui.login.sign_in"
	)


func _get_saved_session_button_key() -> String:
	# Browser sessions use the normal sign-in action and shared gameplay notice.
	return "ui.login.sign_in" if OS.has_feature("web") else "ui.login.continue"


func _show_login_form() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.pokeaetherPreview.authenticated = false", true)
	login_card.visible = true
	saved_session_card.visible = false
	show_saved_status("")
	_focus_login_control(username_input)


func _show_saved_session_card() -> void:
	var username: String = str(AuthService.current_user.get("username", ""))
	var display_name: String = AuthService.get_display_name()
	saved_display_name_label.text = display_name if display_name != "" else username
	saved_username_label.text = "@%s" % username if username != "" else ""
	login_card.visible = false
	saved_session_card.visible = true
	_refresh_player_preview()
	show_status("")
	show_saved_status("")
	_apply_server_access_notice()
	_apply_login_return_notice()
	_focus_login_control(continue_button)
	if OS.has_feature("web"):
		continue_button.disabled = is_loading or not server_online
		continue_button.text = LocalizationManager.text(_get_saved_session_button_key())
		JavaScriptBridge.eval("window.pokeaetherPreview.authenticated = true", true)


func _focus_login_control(control: Control) -> void:
	if is_instance_valid(android_advice):
		var dialog := android_advice
		(dialog.cancel_button if dialog.confirm_button.disabled else dialog.confirm_button).grab_focus()
		return
	if is_instance_valid(battle_visual_choice) and battle_visual_choice.visible:
		battle_visual_choice.choices["2d"].grab_focus()
	else:
		control.grab_focus()


func _setup_player_preview() -> void:
	var preview_container := player_preview_viewport.get_parent() as SubViewportContainer
	if preview_container != null:
		preview_container.stretch = false
	player_preview_viewport.transparent_bg = true
	player_preview_viewport.size = PLAYER_PREVIEW_VIEWPORT_SIZE
	player_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	player_preview_instance = _create_player_preview_visual()
	if player_preview_instance == null:
		return

	player_preview_viewport.add_child(player_preview_instance)
	player_preview_instance.position = PLAYER_PREVIEW_POSITION
	player_preview_instance.scale = PLAYER_PREVIEW_SCALE
	_disable_preview_processing(player_preview_instance)
	_set_preview_idle_frame(player_preview_instance)
	_apply_player_preview_body(player_preview_instance)


func _refresh_player_preview() -> void:
	if player_preview_viewport == null:
		return
	for child: Node in player_preview_viewport.get_children():
		child.queue_free()

	player_preview_instance = _create_player_preview_visual()
	if player_preview_instance == null:
		return

	player_preview_viewport.add_child(player_preview_instance)
	player_preview_instance.position = PLAYER_PREVIEW_POSITION
	player_preview_instance.scale = PLAYER_PREVIEW_SCALE
	_disable_preview_processing(player_preview_instance)
	_set_preview_idle_frame(player_preview_instance)
	_apply_player_preview_body(player_preview_instance)


func _create_player_preview_visual() -> Node2D:
	var source_player: Node2D = PLAYER_PREVIEW_SCENE.instantiate() as Node2D
	if source_player == null:
		return null

	var visual_root := Node2D.new()
	var source_look: Node2D = source_player.get_node_or_null("Look") as Node2D
	if source_look != null:
		var visual_look: Node2D = source_look.duplicate() as Node2D
		if visual_look != null:
			visual_look.position = Vector2.ZERO
			visual_root.add_child(visual_look)

	source_player.free()
	if visual_root.get_child_count() == 0:
		visual_root.free()
		return null

	return visual_root


func _disable_preview_processing(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	node.set_process_input(false)
	node.set_process_unhandled_input(false)
	node.set_process_unhandled_key_input(false)

	for child_node: Node in node.get_children():
		_disable_preview_processing(child_node)


func _set_preview_idle_frame(node: Node) -> void:
	if node is AnimatedSprite2D:
		var sprite: AnimatedSprite2D = node as AnimatedSprite2D
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"idle_down"):
			sprite.animation = &"idle_down"
		sprite.frame = 0
		sprite.stop()

	for child_node: Node in node.get_children():
		_set_preview_idle_frame(child_node)


func _apply_player_preview_body(node: Node) -> void:
	if node is AnimatedSprite2D:
		var sprite: AnimatedSprite2D = node as AnimatedSprite2D
		if sprite.name == "BodySprite":
			var body_frames: SpriteFrames = CharacterAppearanceService.get_skin_tinted_body_frames(
				PlayerSave.appearance_body_id,
				PlayerSave.gender,
				CharacterAppearanceService.BODY_MOVEMENT_DEFAULT,
				PlayerSave.appearance_skin_tone
			)
			if body_frames != null:
				sprite.sprite_frames = body_frames
				sprite.modulate = Color.WHITE
				_set_preview_sprite_idle_down(sprite)
		else:
			_apply_player_preview_part(sprite)

	for child_node: Node in node.get_children():
		_apply_player_preview_body(child_node)

func _apply_player_preview_part(sprite: AnimatedSprite2D) -> void:
	var category_id: String = _get_player_preview_category_for_sprite(sprite.name)
	if category_id == "":
		return
	if not CharacterAppearanceService.body_supports_layered_parts(PlayerSave.appearance_body_id, PlayerSave.gender):
		sprite.visible = false
		sprite.sprite_frames = null
		sprite.material = null
		return

	var part_id: String = _get_player_preview_part_id(category_id)
	if part_id == "":
		sprite.visible = false
		sprite.sprite_frames = null
		sprite.material = null
		return

	var part_frames: SpriteFrames = _get_player_preview_part_frames(category_id, part_id)
	if part_frames == null:
		sprite.visible = false
		sprite.sprite_frames = null
		sprite.material = null
		return

	sprite.sprite_frames = part_frames
	_apply_player_preview_part_visuals(sprite, category_id)
	sprite.visible = true
	_set_preview_sprite_idle_down(sprite)

func _set_preview_sprite_idle_down(sprite: AnimatedSprite2D) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(&"idle_down"):
		return
	sprite.animation = &"idle_down"
	sprite.frame = 0
	sprite.stop()

func _get_player_preview_category_for_sprite(sprite_name: String) -> String:
	match sprite_name:
		"HairSprite":
			return "hair"
		"HeadgearSprite":
			return "headgear"
		"CapeSprite":
			return "cape"
		"CapeOverlaySprite":
			return "cape_overlay"
		"FacialHairSprite":
			return "facial_hair"
		"FaceGearSprite":
			return "facegear"
		"TopSprite":
			return "top"
		"BottomSprite":
			return "bottom"
		"ShoesSprite":
			return "shoes"
		"EyesSprite":
			return "eyes"
		"EyebrowsSprite":
			return "eyebrows"
		_:
			return ""

func _get_player_preview_part_id(category_id: String) -> String:
	match CharacterAppearanceService.normalize_part_category(category_id):
		"hair":
			return CharacterAppearanceService.deserialize_part_id(
				PlayerSave.appearance_hair_id
			)
		"headgear":
			return PlayerSave.appearance_headgear_id
		"cape", "cape_overlay":
			return PlayerSave.appearance_cape_id
		"facial_hair":
			return PlayerSave.appearance_facial_hair_id
		"facegear":
			return PlayerSave.appearance_facegear_id
		"top":
			return PlayerSave.appearance_top_id
		"bottom":
			return PlayerSave.appearance_bottom_id
		"shoes":
			return PlayerSave.appearance_shoes_id
		"eyes":
			return CharacterAppearanceService.get_default_part_id("eyes", PlayerSave.gender)
		"eyebrows":
			return CharacterAppearanceService.get_eyebrows_for_hair(PlayerSave.appearance_hair_id, PlayerSave.gender)
		_:
			return ""

func _get_player_preview_body_modulate() -> Color:
	if CharacterAppearanceService.body_supports_layered_parts(PlayerSave.appearance_body_id, PlayerSave.gender):
		return _parse_player_preview_color(PlayerSave.appearance_skin_tone, Color.WHITE)
	return Color.WHITE

func _get_player_preview_part_modulate(category_id: String) -> Color:
	return Color.WHITE

func _apply_player_preview_part_visuals(sprite: AnimatedSprite2D, category_id: String) -> void:
	var normalized_category: String = CharacterAppearanceService.normalize_part_category(category_id)
	sprite.material = null
	sprite.modulate = _get_player_preview_part_modulate(normalized_category)

func _get_player_preview_part_frames(category_id: String, part_id: String) -> SpriteFrames:
	var normalized_category: String = CharacterAppearanceService.normalize_part_category(category_id)
	if normalized_category == "eyes":
		return CharacterAppearanceService.get_tinted_part_frames(
			category_id,
			part_id,
			PlayerSave.gender,
			CharacterAppearanceService.BODY_MOVEMENT_DEFAULT,
			_parse_player_preview_color(PlayerSave.appearance_eye_color, Color.WHITE)
		)
	if normalized_category == "eyebrows" or (
		normalized_category == "hair"
		and CharacterAppearanceService.is_tintable_part(category_id, part_id)
	):
		return CharacterAppearanceService.get_tinted_part_frames(
			category_id,
			part_id,
			PlayerSave.gender,
			CharacterAppearanceService.BODY_MOVEMENT_DEFAULT,
			_parse_player_preview_color(PlayerSave.appearance_hair_color, Color.WHITE),
			true
		)
	if normalized_category == "facial_hair" and CharacterAppearanceService.is_tintable_part(category_id, part_id):
		return CharacterAppearanceService.get_tinted_part_frames(
			category_id,
			part_id,
			PlayerSave.gender,
			CharacterAppearanceService.BODY_MOVEMENT_DEFAULT,
			_parse_player_preview_color(PlayerSave.appearance_facial_hair_color, Color.WHITE),
			true
		)
	if normalized_category == "facegear" and CharacterAppearanceService.is_tintable_part(category_id, part_id):
		return CharacterAppearanceService.get_tinted_part_frames(
			category_id,
			part_id,
			PlayerSave.gender,
			CharacterAppearanceService.BODY_MOVEMENT_DEFAULT,
			_parse_player_preview_color(PlayerSave.appearance_facegear_color, Color.WHITE),
			true
		)
	if normalized_category == "top" and CharacterAppearanceService.is_tintable_part(category_id, part_id):
		return CharacterAppearanceService.get_tinted_part_frames(
			category_id,
			part_id,
			PlayerSave.gender,
			CharacterAppearanceService.BODY_MOVEMENT_DEFAULT,
			_parse_player_preview_color(PlayerSave.appearance_top_color, Color.WHITE),
			true
		)
	if normalized_category == "bottom" and CharacterAppearanceService.is_tintable_part(category_id, part_id):
		return CharacterAppearanceService.get_tinted_part_frames(
			category_id,
			part_id,
			PlayerSave.gender,
			CharacterAppearanceService.BODY_MOVEMENT_DEFAULT,
			_parse_player_preview_color(PlayerSave.appearance_bottom_color, Color.WHITE),
			true
		)
	if normalized_category == "shoes" and CharacterAppearanceService.is_tintable_part(category_id, part_id):
		return CharacterAppearanceService.get_tinted_part_frames(
			category_id,
			part_id,
			PlayerSave.gender,
			CharacterAppearanceService.BODY_MOVEMENT_DEFAULT,
			_parse_player_preview_color(PlayerSave.appearance_shoes_color, Color.WHITE),
			true
		)
	return CharacterAppearanceService.get_part_frames(category_id, part_id, PlayerSave.gender)

func _parse_player_preview_color(color_text: String, fallback: Color) -> Color:
	var normalized_color: String = color_text.strip_edges()
	if normalized_color == "" or not normalized_color.begins_with("#"):
		return fallback
	return Color(normalized_color)


func _dictionary_from_value(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value as Dictionary
	return {}


func _get_login_error_message(result: Dictionary) -> String:
	var status: int = int(result.get("status", 0))
	var body: Dictionary = _dictionary_from_value(result.get("body", {}))
	var detail: Dictionary = _dictionary_from_value(body.get("detail", {}))
	var code := BackendErrorLocalizationService.error_code(result)
	if code in ["account_login_blocked", "server_maintenance"]:
		var public_message := str(detail.get("message", "")).strip_edges()
		if public_message != "":
			return public_message
	# A rejected credential submission is different from an expired saved session.
	if status == 401:
		return LocalizationManager.text("ui.login.error.invalid_credentials")
	if code != "":
		return BackendErrorLocalizationService.message(result, "ui.login.error.sign_in")
	if status >= 500:
		return LocalizationManager.text("ui.login.error.unavailable")
	return LocalizationManager.text("ui.login.error.sign_in")


func _exit_tree() -> void:
	if _mobile_video_path != "":
		background_video_player.stop()
		get_tree().root.get_node("MobileAssetService").cache.pins.erase(_mobile_video_path)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.pokeaetherLoginVideo?.stop()", true)
		get_viewport().transparent_bg = false

func _load_mobile_video() -> void:
	var path: String = await get_tree().root.get_node("MobileAssetService").fetch("login-media/world.ogv")
	if not is_inside_tree() or path == "":
		return
	get_tree().root.get_node("MobileAssetService").cache.pins[path] = true
	_mobile_video_path = path
	var stream := VideoStreamTheora.new()
	stream.file = path
	background_video_player.stream = stream
	background_video_player.show()
	hero_background.hide()
	background_video_player.play()
