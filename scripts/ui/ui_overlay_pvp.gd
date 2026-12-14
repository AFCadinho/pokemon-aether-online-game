extends RefCounted
## One-shot PvP room builder. The overlay owns the controls and handles signals.
## Keep this separate so Android can compile it on first use, after world entry.

var hud: CanvasLayer


func _init(overlay: CanvasLayer) -> void:
	hud = overlay


func build() -> void:
	hud.pvp_room_popup = PanelContainer.new()
	hud.pvp_room_popup.name = "PvpRoomPopup"
	hud.pvp_room_popup.visible = false
	hud.pvp_room_popup.custom_minimum_size = Vector2(980, 620)
	hud.pvp_room_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.pvp_room_popup.z_index = hud.UI_BASE_Z_INDEX
	hud.pvp_room_popup.anchor_left = 0.5
	hud.pvp_room_popup.anchor_top = 0.5
	hud.pvp_room_popup.anchor_right = 0.5
	hud.pvp_room_popup.anchor_bottom = 0.5
	hud.pvp_room_popup.offset_left = -490
	hud.pvp_room_popup.offset_top = -310
	hud.pvp_room_popup.offset_right = 490
	hud.pvp_room_popup.offset_bottom = 310
	var ranked_shell_style: StyleBoxFlat = hud._make_glass_panel_style(14)
	ranked_shell_style.border_color = Color("#456784cc")
	hud.pvp_room_popup.add_theme_stylebox_override("panel", ranked_shell_style)
	hud.pvp_room_popup.gui_input.connect(hud._on_pvp_room_panel_gui_input)
	hud.root_control.add_child(hud.pvp_room_popup)
	hud.pvp_ai_sparring_hover_card = hud.PC_PARTY_HOVER_CARD_SCENE.instantiate() as PartyHoverCard
	hud.pvp_ai_sparring_hover_card.name = "AiSparringPokemonHoverCard"
	# Keep this root-level card above the entire PvP popup, just like the PC
	# hover card. A small offset above the popup can still be covered by other
	# modal UI layers.
	hud.pvp_ai_sparring_hover_card.z_index = hud.UI_DRAG_Z_INDEX - 1
	hud.pvp_ai_sparring_hover_card.set_show_storage_details(true)
	hud.root_control.add_child(hud.pvp_ai_sparring_hover_card)

	var margin_container := MarginContainer.new()
	margin_container.add_theme_constant_override("margin_left", 16)
	margin_container.add_theme_constant_override("margin_top", 14)
	margin_container.add_theme_constant_override("margin_right", 16)
	margin_container.add_theme_constant_override("margin_bottom", 14)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin_container.add_child(layout)

	var header := HBoxContainer.new()
	header.custom_minimum_size = Vector2(0, 48)
	header.add_theme_constant_override("separation", 8)
	layout.add_child(header)

	var header_accent := Panel.new()
	header_accent.custom_minimum_size = Vector2(3, 0)
	header_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_accent.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(hud.UI_MONEY, hud.UI_MONEY, 2, 0)
	)
	header.add_child(header_accent)

	var header_icon_frame := PanelContainer.new()
	header_icon_frame.custom_minimum_size = Vector2(42, 42)
	header_icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_icon_frame.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(Color("#251d12cc"), Color("#a98b43aa"), 9, 1)
	)
	header.add_child(header_icon_frame)

	var header_icon_center := CenterContainer.new()
	header_icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_icon_frame.add_child(header_icon_center)

	var header_icon := TextureRect.new()
	header_icon.custom_minimum_size = Vector2(34, 34)
	header_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	header_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header_icon.texture = hud.PVP_MODE_RANKED_ICON
	header_icon_center.add_child(header_icon)
	hud.pvp_popup_icon = header_icon

	var header_heading := VBoxContainer.new()
	header_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_heading.alignment = BoxContainer.ALIGNMENT_CENTER
	header_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_heading.add_theme_constant_override("separation", 1)
	header.add_child(header_heading)

	var title := Label.new()
	hud._set_localized_control_property(title, "text", "ui.pvp.mode.ranked")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", hud.UI_TEXT)
	header_heading.add_child(title)
	hud.pvp_popup_title_label = title

	var subtitle := Label.new()
	subtitle.text = LocalizationManager.text(
		"ui.pvp.popup.ranked_subtitle",
		{"format": hud.pvp_active_format_name}
	)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	header_heading.add_child(subtitle)
	hud.pvp_popup_subtitle_label = subtitle

	header.mouse_default_cursor_shape = Control.CURSOR_MOVE
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	header.gui_input.connect(hud._on_pvp_room_header_gui_input)

	var minimize_button := Button.new()
	minimize_button.text = "-"
	hud._set_localized_control_property(minimize_button, "tooltip_text", "ui.pvp.minimize")
	minimize_button.custom_minimum_size = Vector2(30, 30)
	minimize_button.focus_mode = Control.FOCUS_NONE
	minimize_button.pressed.connect(hud._minimize_pvp_room_popup)
	header.add_child(minimize_button)
	hud._apply_button_style(minimize_button)

	var close_button := Button.new()
	close_button.text = "×"
	hud._set_localized_control_property(close_button, "tooltip_text", "common.close")
	close_button.custom_minimum_size = Vector2(30, 30)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(hud._hide_pvp_room_popup)
	header.add_child(close_button)
	hud._apply_button_style(close_button)

	var tabs_margin := MarginContainer.new()
	tabs_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs_margin.add_theme_constant_override("margin_left", 10)
	tabs_margin.add_theme_constant_override("margin_top", 2)
	tabs_margin.add_theme_constant_override("margin_right", 10)
	tabs_margin.add_theme_constant_override("margin_bottom", 2)

	var tabs := TabContainer.new()
	tabs_margin.add_child(tabs)
	layout.add_child(tabs_margin)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.tabs_visible = false
	tabs.add_theme_constant_override("side_margin", 8)
	tabs.add_theme_font_size_override("font_size", 14)
	hud.pvp_root_tabs = tabs

	var ranked_tab := VBoxContainer.new()
	ranked_tab.name = "Ranked"
	ranked_tab.add_theme_constant_override("separation", 10)
	tabs.add_child(ranked_tab)

	var ranked_tabs := TabContainer.new()
	ranked_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ranked_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ranked_tabs.add_theme_font_size_override("font_size", 13)
	ranked_tabs.tab_changed.connect(hud._on_pvp_ranked_tab_changed)
	hud._apply_pvp_ranked_tabs_style(ranked_tabs)
	var ranked_tabs_container := MarginContainer.new()
	ranked_tabs_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ranked_tabs_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ranked_tabs_container.add_theme_constant_override("margin_left", 6)
	ranked_tabs_container.add_theme_constant_override("margin_top", 2)
	ranked_tabs_container.add_theme_constant_override("margin_right", 6)
	ranked_tabs_container.add_theme_constant_override("margin_bottom", 2)
	ranked_tabs_container.add_child(ranked_tabs)
	ranked_tab.add_child(ranked_tabs_container)
	hud.pvp_ranked_tabs = ranked_tabs

	var play_tab_page := _create_pvp_ranked_tab_page("Play")
	ranked_tabs.add_child(play_tab_page)

	var play_tab := HBoxContainer.new()
	play_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	play_tab.add_theme_constant_override("separation", 14)
	play_tab_page.add_child(play_tab)

	var team_panel := PanelContainer.new()
	team_panel.custom_minimum_size = Vector2(515, 0)
	team_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	team_panel.add_theme_stylebox_override("panel", hud._make_panel_style(hud.UI_SURFACE_RAISED, hud.UI_BORDER_SOFT, 11, 1))
	play_tab.add_child(team_panel)

	var team_margin := MarginContainer.new()
	team_margin.add_theme_constant_override("margin_left", 14)
	team_margin.add_theme_constant_override("margin_top", 12)
	team_margin.add_theme_constant_override("margin_right", 14)
	team_margin.add_theme_constant_override("margin_bottom", 12)
	team_panel.add_child(team_margin)

	var team_layout := VBoxContainer.new()
	team_layout.add_theme_constant_override("separation", 11)
	team_margin.add_child(team_layout)

	var team_header := HBoxContainer.new()
	team_header.add_theme_constant_override("separation", 8)
	team_layout.add_child(team_header)
	team_header.add_child(_create_pvp_section_title("ui.pvp.team.selected"))

	var team_header_spacer := Control.new()
	team_header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_header.add_child(team_header_spacer)

	var team_source_badge := PanelContainer.new()
	team_source_badge.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#0b1d30e8"), Color("#456784aa"), 8, 1))
	team_header.add_child(team_source_badge)

	var team_source_badge_margin := MarginContainer.new()
	team_source_badge_margin.add_theme_constant_override("margin_left", 8)
	team_source_badge_margin.add_theme_constant_override("margin_top", 3)
	team_source_badge_margin.add_theme_constant_override("margin_right", 8)
	team_source_badge_margin.add_theme_constant_override("margin_bottom", 3)
	team_source_badge.add_child(team_source_badge_margin)

	var team_source_badge_label := Label.new()
	hud._set_localized_control_property(team_source_badge_label, "text", "ui.pvp.team.current")
	team_source_badge_label.add_theme_font_size_override("font_size", 10)
	team_source_badge_label.add_theme_color_override("font_color", Color("#60d3ff"))
	team_source_badge_margin.add_child(team_source_badge_label)

	hud.pvp_team_source_select = OptionButton.new()
	hud.pvp_team_source_select.visible = false
	hud.pvp_team_source_select.add_item(LocalizationManager.text("ui.pvp.team.current_option"))
	hud.pvp_team_source_select.set_item_metadata(0, "party")
	hud.pvp_team_source_select.item_selected.connect(hud._on_pvp_team_source_selected)
	team_layout.add_child(hud.pvp_team_source_select)

	hud.pvp_team_preview_grid = HBoxContainer.new()
	hud.pvp_team_preview_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_team_preview_grid.add_theme_constant_override("separation", 7)
	team_layout.add_child(hud.pvp_team_preview_grid)
	hud._render_pvp_team_preview()

	hud.pvp_team_validator_panel = PanelContainer.new()
	hud.pvp_team_validator_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_team_validator_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud.pvp_team_validator_panel.add_theme_stylebox_override("panel", hud._make_pvp_validator_panel_style("checking"))
	team_layout.add_child(hud.pvp_team_validator_panel)

	var validator_margin := MarginContainer.new()
	validator_margin.add_theme_constant_override("margin_left", 11)
	validator_margin.add_theme_constant_override("margin_top", 10)
	validator_margin.add_theme_constant_override("margin_right", 11)
	validator_margin.add_theme_constant_override("margin_bottom", 10)
	hud.pvp_team_validator_panel.add_child(validator_margin)

	var validator_layout := VBoxContainer.new()
	validator_layout.add_theme_constant_override("separation", 8)
	validator_margin.add_child(validator_layout)

	var validator_heading := Label.new()
	hud._set_localized_control_property(validator_heading, "text", "ui.pvp.team.validation")
	validator_heading.add_theme_font_size_override("font_size", 10)
	validator_heading.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	validator_layout.add_child(validator_heading)

	hud.pvp_team_validator_status_label = Label.new()
	hud.pvp_team_validator_status_label.text = LocalizationManager.text("ui.pvp.team.checking_current")
	hud.pvp_team_validator_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_team_validator_status_label.add_theme_font_size_override("font_size", 15)
	hud.pvp_team_validator_status_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	validator_layout.add_child(hud.pvp_team_validator_status_label)

	var validator_scroll := ScrollContainer.new()
	validator_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	validator_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	validator_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	validator_layout.add_child(validator_scroll)

	hud.pvp_team_validator_list = VBoxContainer.new()
	hud.pvp_team_validator_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_team_validator_list.add_theme_constant_override("separation", 6)
	validator_scroll.add_child(hud.pvp_team_validator_list)

	var matchmaking_panel := PanelContainer.new()
	matchmaking_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	matchmaking_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	matchmaking_panel.add_theme_stylebox_override("panel", hud._make_panel_style(hud.UI_SURFACE_RAISED, hud.UI_BORDER_SOFT, 11, 1))
	play_tab.add_child(matchmaking_panel)

	var matchmaking_margin := MarginContainer.new()
	matchmaking_margin.add_theme_constant_override("margin_left", 16)
	matchmaking_margin.add_theme_constant_override("margin_top", 12)
	matchmaking_margin.add_theme_constant_override("margin_right", 16)
	matchmaking_margin.add_theme_constant_override("margin_bottom", 12)
	matchmaking_panel.add_child(matchmaking_margin)

	var matchmaking_layout := VBoxContainer.new()
	matchmaking_layout.add_theme_constant_override("separation", 12)
	matchmaking_margin.add_child(matchmaking_layout)
	matchmaking_layout.add_child(_create_pvp_section_title("ui.pvp.matchmaking.title"))

	var format_caption := Label.new()
	hud._set_localized_control_property(format_caption, "text", "ui.pvp.matchmaking.format")
	format_caption.add_theme_font_size_override("font_size", 10)
	format_caption.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	matchmaking_layout.add_child(format_caption)

	hud.pvp_queue_select = OptionButton.new()
	hud.pvp_queue_select.custom_minimum_size = Vector2(0, 38)
	hud.pvp_queue_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_queue_select.focus_mode = Control.FOCUS_NONE
	hud.pvp_queue_select.item_selected.connect(hud._on_pvp_queue_selected)
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_queue_select)
	matchmaking_layout.add_child(hud.pvp_queue_select)

	hud.pvp_mode_select = OptionButton.new()
	hud.pvp_mode_select.visible = false
	hud.pvp_mode_select.add_item(LocalizationManager.text("ui.pvp.mode.ranked"))
	hud.pvp_mode_select.set_item_metadata(0, "ranked")
	hud.pvp_mode_select.item_selected.connect(hud._on_pvp_mode_selected)
	matchmaking_layout.add_child(hud.pvp_mode_select)

	var queues: Array[Dictionary] = [
		{"id": "ranked_queue_v1", "name": "Ranked Queue", "mode": "ranked"},
	]
	hud._populate_pvp_queue_select(queues)

	var queue_note := Label.new()
	hud._set_localized_control_property(queue_note, "text", "ui.pvp.matchmaking.note")
	queue_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	queue_note.add_theme_font_size_override("font_size", 11)
	queue_note.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	matchmaking_layout.add_child(queue_note)

	var queue_status_panel := PanelContainer.new()
	queue_status_panel.add_theme_stylebox_override("panel", hud._make_panel_style(hud.UI_SURFACE_INSET, Color("#2d4b66aa"), 9, 1))
	matchmaking_layout.add_child(queue_status_panel)

	var queue_status_margin := MarginContainer.new()
	queue_status_margin.add_theme_constant_override("margin_left", 10)
	queue_status_margin.add_theme_constant_override("margin_top", 8)
	queue_status_margin.add_theme_constant_override("margin_right", 10)
	queue_status_margin.add_theme_constant_override("margin_bottom", 8)
	queue_status_panel.add_child(queue_status_margin)

	var queue_status_row := HBoxContainer.new()
	queue_status_row.add_theme_constant_override("separation", 7)
	queue_status_margin.add_child(queue_status_row)

	hud.pvp_queue_status_spinner_label = Label.new()
	hud.pvp_queue_status_spinner_label.text = ""
	hud.pvp_queue_status_spinner_label.custom_minimum_size = Vector2(16, 0)
	hud.pvp_queue_status_spinner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.pvp_queue_status_spinner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud.pvp_queue_status_spinner_label.add_theme_font_size_override("font_size", 14)
	hud.pvp_queue_status_spinner_label.add_theme_color_override("font_color", hud.UI_MONEY)
	queue_status_row.add_child(hud.pvp_queue_status_spinner_label)

	hud.pvp_queue_status_label = Label.new()
	hud.pvp_queue_status_label.text = LocalizationManager.text("ui.pvp.queue.ready")
	hud.pvp_queue_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_queue_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_queue_status_label.add_theme_color_override("font_color", hud.UI_TEXT)
	queue_status_row.add_child(hud.pvp_queue_status_label)

	var queue_spacer := Control.new()
	queue_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	matchmaking_layout.add_child(queue_spacer)

	var queue_actions := VBoxContainer.new()
	queue_actions.add_theme_constant_override("separation", 8)
	matchmaking_layout.add_child(queue_actions)

	hud.pvp_join_queue_button = Button.new()
	hud.pvp_join_queue_button.text = LocalizationManager.text("ui.pvp.queue.find")
	hud.pvp_join_queue_button.custom_minimum_size = Vector2(0, 46)
	hud.pvp_join_queue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_join_queue_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_join_queue_button.pressed.connect(hud._on_pvp_join_queue_pressed)
	queue_actions.add_child(hud.pvp_join_queue_button)

	hud.pvp_leave_queue_button = Button.new()
	hud._set_localized_control_property(hud.pvp_leave_queue_button, "text", "ui.pvp.queue.leave")
	hud.pvp_leave_queue_button.custom_minimum_size = Vector2(0, 46)
	hud.pvp_leave_queue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_leave_queue_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_leave_queue_button.visible = false
	hud.pvp_leave_queue_button.disabled = true
	hud._set_localized_control_property(hud.pvp_leave_queue_button, "tooltip_text", "ui.pvp.queue.leave_tooltip")
	hud.pvp_leave_queue_button.pressed.connect(hud._on_pvp_leave_queue_pressed)
	queue_actions.add_child(hud.pvp_leave_queue_button)

	hud.pvp_reconnect_battle_button = Button.new()
	hud._set_localized_control_property(hud.pvp_reconnect_battle_button, "text", "ui.pvp.queue.reconnect")
	hud.pvp_reconnect_battle_button.custom_minimum_size = Vector2(0, 46)
	hud.pvp_reconnect_battle_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_reconnect_battle_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_reconnect_battle_button.visible = false
	hud._set_localized_control_property(hud.pvp_reconnect_battle_button, "tooltip_text", "ui.pvp.queue.reconnect_tooltip")
	hud.pvp_reconnect_battle_button.pressed.connect(hud._on_pvp_reconnect_battle_pressed)
	queue_actions.add_child(hud.pvp_reconnect_battle_button)

	var integrity_note := Label.new()
	hud._set_localized_control_property(integrity_note, "text", "ui.pvp.queue.integrity")
	integrity_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	integrity_note.add_theme_font_size_override("font_size", 10)
	integrity_note.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	matchmaking_layout.add_child(integrity_note)

	var room_tab := VBoxContainer.new()
	room_tab.name = "Custom / Casual"
	room_tab.add_theme_constant_override("separation", 10)
	tabs.add_child(room_tab)

	var room_panel := PanelContainer.new()
	room_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_panel.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#07111ef2"), Color("#42698d"), 10, 1))
	room_tab.add_child(room_panel)

	var room_margin := MarginContainer.new()
	room_margin.add_theme_constant_override("margin_left", 16)
	room_margin.add_theme_constant_override("margin_top", 16)
	room_margin.add_theme_constant_override("margin_right", 16)
	room_margin.add_theme_constant_override("margin_bottom", 16)
	room_panel.add_child(room_margin)

	var room_layout := VBoxContainer.new()
	room_layout.add_theme_constant_override("separation", 12)
	room_margin.add_child(room_layout)

	var room_heading := Label.new()
	hud._set_localized_control_property(room_heading, "text", "ui.pvp.room.title")
	room_heading.add_theme_font_size_override("font_size", 19)
	room_heading.add_theme_color_override("font_color", Color("#f3e1a5"))
	room_layout.add_child(room_heading)

	var room_intro := Label.new()
	hud._set_localized_control_property(room_intro, "text", "ui.pvp.room.intro")
	room_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room_intro.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	room_layout.add_child(room_intro)

	var room_workspace := HBoxContainer.new()
	room_workspace.name = "RoomWorkspace"
	room_workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_workspace.add_theme_constant_override("separation", 12)
	room_layout.add_child(room_workspace)

	var room_setup_card := PanelContainer.new()
	room_setup_card.name = "BattleTypeCard"
	room_setup_card.custom_minimum_size = Vector2(292, 0)
	room_setup_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_setup_card.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(Color("#0a1726e8"), Color("#294968"), 9, 1)
	)
	room_workspace.add_child(room_setup_card)

	var room_setup_margin := MarginContainer.new()
	room_setup_margin.add_theme_constant_override("margin_left", 14)
	room_setup_margin.add_theme_constant_override("margin_top", 14)
	room_setup_margin.add_theme_constant_override("margin_right", 14)
	room_setup_margin.add_theme_constant_override("margin_bottom", 14)
	room_setup_card.add_child(room_setup_margin)

	var room_setup_layout := VBoxContainer.new()
	room_setup_layout.add_theme_constant_override("separation", 10)
	room_setup_margin.add_child(room_setup_layout)

	var room_type_step := Label.new()
	hud._set_localized_control_property(room_type_step, "text", "ui.pvp.room.step_type")
	room_type_step.add_theme_font_size_override("font_size", 10)
	room_type_step.add_theme_color_override("font_color", Color("#79c8ff"))
	room_setup_layout.add_child(room_type_step)

	var room_type_heading := Label.new()
	hud._set_localized_control_property(room_type_heading, "text", "ui.pvp.room.choose_type")
	room_type_heading.add_theme_font_size_override("font_size", 16)
	room_type_heading.add_theme_color_override("font_color", hud.UI_TEXT)
	room_setup_layout.add_child(room_type_heading)

	var room_flow_card := PanelContainer.new()
	room_flow_card.name = "RoomFlowCard"
	room_flow_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_flow_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_flow_card.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(Color("#081421ed"), Color("#35597a"), 9, 1)
	)
	room_workspace.add_child(room_flow_card)

	var room_flow_margin := MarginContainer.new()
	room_flow_margin.add_theme_constant_override("margin_left", 14)
	room_flow_margin.add_theme_constant_override("margin_top", 14)
	room_flow_margin.add_theme_constant_override("margin_right", 14)
	room_flow_margin.add_theme_constant_override("margin_bottom", 14)
	room_flow_card.add_child(room_flow_margin)

	var room_flow_layout := VBoxContainer.new()
	room_flow_layout.add_theme_constant_override("separation", 10)
	room_flow_margin.add_child(room_flow_layout)

	var room_type_selector := VBoxContainer.new()
	room_type_selector.add_theme_constant_override("separation", 8)
	room_setup_layout.add_child(room_type_selector)
	var room_type_group := ButtonGroup.new()
	room_type_group.allow_unpress = false

	hud.pvp_room_casual_type_button = Button.new()
	hud._set_localized_control_property(hud.pvp_room_casual_type_button, "text", "ui.pvp.room.type.casual")
	hud.pvp_room_casual_type_button.toggle_mode = true
	hud.pvp_room_casual_type_button.button_group = room_type_group
	hud.pvp_room_casual_type_button.button_pressed = true
	hud.pvp_room_casual_type_button.custom_minimum_size = Vector2(0, 50)
	hud.pvp_room_casual_type_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_room_casual_type_button.pressed.connect(hud._on_pvp_room_battle_purpose_selected.bind("casual"))
	room_type_selector.add_child(hud.pvp_room_casual_type_button)

	hud.pvp_room_training_type_button = Button.new()
	hud._set_localized_control_property(hud.pvp_room_training_type_button, "text", "ui.pvp.room.type.training")
	hud.pvp_room_training_type_button.toggle_mode = true
	hud.pvp_room_training_type_button.button_group = room_type_group
	hud.pvp_room_training_type_button.custom_minimum_size = Vector2(0, 50)
	hud.pvp_room_training_type_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_room_training_type_button.pressed.connect(hud._on_pvp_room_battle_purpose_selected.bind("training"))
	room_type_selector.add_child(hud.pvp_room_training_type_button)

	hud.pvp_room_type_note = Label.new()
	hud._set_localized_control_property(hud.pvp_room_type_note, "text", "ui.pvp.room.type.casual_note")
	hud.pvp_room_type_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_room_type_note.add_theme_font_size_override("font_size", 11)
	hud.pvp_room_type_note.add_theme_color_override("font_color", Color("#9be7b1"))
	room_setup_layout.add_child(hud.pvp_room_type_note)

	var room_separator := HSeparator.new()
	room_separator.add_theme_constant_override("separation", 4)
	room_setup_layout.add_child(room_separator)

	var room_private_note := Label.new()
	hud._set_localized_control_property(room_private_note, "text", "ui.pvp.room.private_note")
	room_private_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room_private_note.add_theme_font_size_override("font_size", 10)
	room_private_note.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	room_setup_layout.add_child(room_private_note)

	var room_status_card := PanelContainer.new()
	room_status_card.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#0c2033e8"), Color("#3d7096"), 8, 1))
	room_flow_layout.add_child(room_status_card)

	var room_status_margin := MarginContainer.new()
	room_status_margin.add_theme_constant_override("margin_left", 12)
	room_status_margin.add_theme_constant_override("margin_top", 10)
	room_status_margin.add_theme_constant_override("margin_right", 12)
	room_status_margin.add_theme_constant_override("margin_bottom", 10)
	room_status_card.add_child(room_status_margin)

	var room_status_layout := VBoxContainer.new()
	room_status_layout.add_theme_constant_override("separation", 4)
	room_status_margin.add_child(room_status_layout)

	hud.pvp_room_code_label = Label.new()
	hud.pvp_room_code_label.text = LocalizationManager.text("ui.pvp.room.code", {"code": "-"})
	hud.pvp_room_code_label.add_theme_font_size_override("font_size", 15)
	hud.pvp_room_code_label.add_theme_color_override("font_color", Color("#f5df9a"))
	room_status_layout.add_child(hud.pvp_room_code_label)

	var room_status_row := HBoxContainer.new()
	room_status_row.add_theme_constant_override("separation", 8)
	room_status_layout.add_child(room_status_row)

	hud.pvp_room_status_label = Label.new()
	hud.pvp_room_status_label.text = LocalizationManager.text("ui.pvp.room.casual_ready")
	hud.pvp_room_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_room_status_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	hud.pvp_room_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_status_row.add_child(hud.pvp_room_status_label)

	hud.pvp_room_wait_spinner_label = Label.new()
	hud.pvp_room_wait_spinner_label.visible = false
	hud.pvp_room_wait_spinner_label.add_theme_font_size_override("font_size", 20)
	hud.pvp_room_wait_spinner_label.add_theme_color_override("font_color", Color("#79c8ff"))
	room_status_row.add_child(hud.pvp_room_wait_spinner_label)

	hud.pvp_training_team_preview_section = VBoxContainer.new()
	hud.pvp_training_team_preview_section.name = "TrainingTeamPreview"
	hud.pvp_training_team_preview_section.visible = false
	hud.pvp_training_team_preview_section.add_theme_constant_override("separation", 6)
	room_status_layout.add_child(hud.pvp_training_team_preview_section)

	var training_preview_separator := HSeparator.new()
	hud.pvp_training_team_preview_section.add_child(training_preview_separator)

	hud.pvp_training_team_preview_title = Label.new()
	hud.pvp_training_team_preview_title.add_theme_font_size_override("font_size", 10)
	hud.pvp_training_team_preview_title.add_theme_color_override("font_color", Color("#9be7b1"))
	hud.pvp_training_team_preview_section.add_child(hud.pvp_training_team_preview_title)

	hud.pvp_training_team_preview_grid = HBoxContainer.new()
	hud.pvp_training_team_preview_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_training_team_preview_grid.add_theme_constant_override("separation", 6)
	hud.pvp_training_team_preview_section.add_child(hud.pvp_training_team_preview_grid)

	var room_choice_label := Label.new()
	hud._set_localized_control_property(room_choice_label, "text", "ui.pvp.room.step_action")
	room_choice_label.add_theme_font_size_override("font_size", 10)
	room_choice_label.add_theme_color_override("font_color", Color("#79c8ff"))
	room_flow_layout.add_child(room_choice_label)

	var room_action_heading := Label.new()
	hud._set_localized_control_property(room_action_heading, "text", "ui.pvp.room.choose_action")
	room_action_heading.add_theme_font_size_override("font_size", 16)
	room_action_heading.add_theme_color_override("font_color", hud.UI_TEXT)
	room_flow_layout.add_child(room_action_heading)

	hud.pvp_room_mode_selector = HBoxContainer.new()
	hud.pvp_room_mode_selector.add_theme_constant_override("separation", 8)
	room_flow_layout.add_child(hud.pvp_room_mode_selector)

	hud.pvp_room_create_mode_button = Button.new()
	hud._set_localized_control_property(hud.pvp_room_create_mode_button, "text", "ui.pvp.room.create")
	hud.pvp_room_create_mode_button.custom_minimum_size = Vector2(0, 42)
	hud.pvp_room_create_mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_room_create_mode_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_room_create_mode_button.pressed.connect(hud._on_pvp_room_mode_selected.bind("create"))
	hud.pvp_room_mode_selector.add_child(hud.pvp_room_create_mode_button)

	hud.pvp_room_join_mode_button = Button.new()
	hud._set_localized_control_property(hud.pvp_room_join_mode_button, "text", "ui.pvp.room.join")
	hud.pvp_room_join_mode_button.custom_minimum_size = Vector2(0, 42)
	hud.pvp_room_join_mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_room_join_mode_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_room_join_mode_button.pressed.connect(hud._on_pvp_room_mode_selected.bind("join"))
	hud.pvp_room_mode_selector.add_child(hud.pvp_room_join_mode_button)

	hud.pvp_room_ai_mode_button = Button.new()
	hud._set_localized_control_property(hud.pvp_room_ai_mode_button, "text", "ui.pvp.training.ai.mode")
	hud.pvp_room_ai_mode_button.custom_minimum_size = Vector2(0, 42)
	hud.pvp_room_ai_mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_room_ai_mode_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_room_ai_mode_button.visible = false
	hud.pvp_room_ai_mode_button.disabled = true
	hud.pvp_room_ai_mode_button.pressed.connect(hud._on_pvp_room_mode_selected.bind("ai"))
	hud.pvp_room_mode_selector.add_child(hud.pvp_room_ai_mode_button)

	hud.pvp_room_spectate_mode_button = Button.new()
	hud._set_localized_control_property(hud.pvp_room_spectate_mode_button, "text", "ui.pvp.room.spectate")
	hud.pvp_room_spectate_mode_button.custom_minimum_size = Vector2(106, 42)
	hud.pvp_room_spectate_mode_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_room_spectate_mode_button.pressed.connect(hud._on_pvp_room_mode_selected.bind("spectate"))
	hud.pvp_room_mode_selector.add_child(hud.pvp_room_spectate_mode_button)

	hud.pvp_room_flow_hint = Label.new()
	hud._set_localized_control_property(hud.pvp_room_flow_hint, "text", "ui.pvp.room.flow_hint.casual")
	hud.pvp_room_flow_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_room_flow_hint.add_theme_font_size_override("font_size", 12)
	hud.pvp_room_flow_hint.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	hud.pvp_room_flow_hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud.pvp_room_flow_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	room_flow_layout.add_child(hud.pvp_room_flow_hint)

	hud.pvp_room_form = VBoxContainer.new()
	hud.pvp_room_form.add_theme_constant_override("separation", 10)
	hud.pvp_room_form.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud.pvp_room_form.visible = false
	room_flow_layout.add_child(hud.pvp_room_form)

	hud.pvp_room_form_title = Label.new()
	hud.pvp_room_form_title.add_theme_font_size_override("font_size", 11)
	hud.pvp_room_form_title.add_theme_color_override("font_color", Color("#87bce8"))
	hud.pvp_room_form.add_child(hud.pvp_room_form_title)

	hud.pvp_room_tier_row = HBoxContainer.new()
	hud.pvp_room_tier_row.add_theme_constant_override("separation", 8)
	hud.pvp_room_tier_row.visible = false
	hud.pvp_room_form.add_child(hud.pvp_room_tier_row)

	var room_tier_label := Label.new()
	hud._set_localized_control_property(room_tier_label, "text", "ui.pvp.room.tier.label")
	room_tier_label.custom_minimum_size = Vector2(82, 36)
	room_tier_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	room_tier_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	hud.pvp_room_tier_row.add_child(room_tier_label)

	hud.pvp_room_tier_select = OptionButton.new()
	hud.pvp_room_tier_select.custom_minimum_size = Vector2(0, 36)
	hud.pvp_room_tier_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_room_tier_select.focus_mode = Control.FOCUS_NONE
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_room_tier_select, true)
	hud.pvp_room_tier_row.add_child(hud.pvp_room_tier_select)
	hud._refresh_pvp_room_tier_options()

	hud.pvp_training_room_team_input = TextEdit.new()
	hud._set_localized_control_property(hud.pvp_training_room_team_input, "placeholder_text", "ui.pvp.training.paste_placeholder")
	hud.pvp_training_room_team_input.custom_minimum_size = Vector2(0, 116)
	hud.pvp_training_room_team_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	hud.pvp_training_room_team_input.visible = false
	hud.pvp_room_form.add_child(hud.pvp_training_room_team_input)
	hud._apply_text_edit_style(hud.pvp_training_room_team_input)

	hud.pvp_training_room_team_note = Label.new()
	hud._set_localized_control_property(hud.pvp_training_room_team_note, "text", "ui.pvp.training.ephemeral_note")
	hud.pvp_training_room_team_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_training_room_team_note.add_theme_font_size_override("font_size", 11)
	hud.pvp_training_room_team_note.add_theme_color_override("font_color", Color("#9be7b1"))
	hud.pvp_training_room_team_note.visible = false
	hud.pvp_room_form.add_child(hud.pvp_training_room_team_note)

	hud.pvp_training_ai_bot_row = HBoxContainer.new()
	hud.pvp_training_ai_bot_row.add_theme_constant_override("separation", 8)
	hud.pvp_training_ai_bot_row.visible = false
	hud.pvp_room_form.add_child(hud.pvp_training_ai_bot_row)
	var bot_label := Label.new()
	hud._set_localized_control_property(bot_label, "text", "ui.pvp.training.ai.mode_label")
	bot_label.custom_minimum_size = Vector2(82, 36)
	bot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bot_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	hud.pvp_training_ai_bot_row.add_child(bot_label)
	hud.pvp_training_ai_bot_select = OptionButton.new()
	hud.pvp_training_ai_bot_select.custom_minimum_size = Vector2(0, 36)
	hud.pvp_training_ai_bot_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_training_ai_bot_select.fit_to_longest_item = false
	hud.pvp_training_ai_bot_select.clip_text = true
	hud.pvp_training_ai_bot_select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.pvp_training_ai_bot_select.focus_mode = Control.FOCUS_NONE
	hud.pvp_training_ai_bot_select.item_selected.connect(hud._on_pvp_training_ai_bot_selected)
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_training_ai_bot_select, true)
	hud.pvp_training_ai_bot_row.add_child(hud.pvp_training_ai_bot_select)
	hud.pvp_training_ai_mode_row = HBoxContainer.new()
	hud.pvp_training_ai_mode_row.add_theme_constant_override("separation", 8)
	hud.pvp_training_ai_mode_row.visible = false
	hud.pvp_room_form.add_child(hud.pvp_training_ai_mode_row)

	var training_ai_mode_label := Label.new()
	hud._set_localized_control_property(training_ai_mode_label, "text", "ui.pvp.training.ai.difficulty_label")
	training_ai_mode_label.custom_minimum_size = Vector2(82, 36)
	training_ai_mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	training_ai_mode_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	hud.pvp_training_ai_mode_row.add_child(training_ai_mode_label)

	hud.pvp_training_ai_mode_select = OptionButton.new()
	hud.pvp_training_ai_mode_select.custom_minimum_size = Vector2(0, 36)
	hud.pvp_training_ai_mode_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_training_ai_mode_select.fit_to_longest_item = false
	hud.pvp_training_ai_mode_select.clip_text = true
	hud.pvp_training_ai_mode_select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.pvp_training_ai_mode_select.focus_mode = Control.FOCUS_NONE
	hud.pvp_training_ai_mode_select.item_selected.connect(hud._on_pvp_training_ai_mode_selected)
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_training_ai_mode_select, true)
	hud.pvp_training_ai_mode_row.add_child(hud.pvp_training_ai_mode_select)
	hud._refresh_pvp_training_ai_mode_options()

	hud.pvp_training_ai_team_source_row = HBoxContainer.new()
	hud.pvp_training_ai_team_source_row.add_theme_constant_override("separation", 8)
	hud.pvp_training_ai_team_source_row.visible = false
	hud.pvp_room_form.add_child(hud.pvp_training_ai_team_source_row)

	var training_ai_team_source_label := Label.new()
	hud._set_localized_control_property(training_ai_team_source_label, "text", "ui.pvp.training.ai.team_source_label")
	training_ai_team_source_label.custom_minimum_size = Vector2(82, 36)
	training_ai_team_source_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	training_ai_team_source_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	hud.pvp_training_ai_team_source_row.add_child(training_ai_team_source_label)

	hud.pvp_training_ai_team_source_select = OptionButton.new()
	hud.pvp_training_ai_team_source_select.custom_minimum_size = Vector2(0, 36)
	hud.pvp_training_ai_team_source_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_training_ai_team_source_select.fit_to_longest_item = false
	hud.pvp_training_ai_team_source_select.clip_text = true
	hud.pvp_training_ai_team_source_select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.pvp_training_ai_team_source_select.focus_mode = Control.FOCUS_NONE
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_training_ai_team_source_select, true)
	hud.pvp_training_ai_team_source_select.item_selected.connect(hud._on_pvp_training_ai_team_source_selected)
	hud.pvp_training_ai_team_source_row.add_child(hud.pvp_training_ai_team_source_select)
	hud._refresh_pvp_training_ai_team_source_options()

	hud.pvp_training_ai_custom_team_input = TextEdit.new()
	hud.pvp_training_ai_custom_team_input.name = "AiSparringCustomOpponentPaste"
	hud._set_localized_control_property(hud.pvp_training_ai_custom_team_input, "placeholder_text", "ui.pvp.training.ai.custom_paste_placeholder")
	hud.pvp_training_ai_custom_team_input.custom_minimum_size = Vector2(0, 116)
	hud.pvp_training_ai_custom_team_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	hud.pvp_training_ai_custom_team_input.visible = false
	hud.pvp_room_form.add_child(hud.pvp_training_ai_custom_team_input)
	hud._apply_text_edit_style(hud.pvp_training_ai_custom_team_input)

	hud.pvp_training_ai_custom_team_note = Label.new()
	hud._set_localized_control_property(hud.pvp_training_ai_custom_team_note, "text", "ui.pvp.training.ai.custom_paste_note")
	hud.pvp_training_ai_custom_team_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_training_ai_custom_team_note.add_theme_font_size_override("font_size", 11)
	hud.pvp_training_ai_custom_team_note.add_theme_color_override("font_color", Color("#9be7b1"))
	hud.pvp_training_ai_custom_team_note.visible = false
	hud.pvp_room_form.add_child(hud.pvp_training_ai_custom_team_note)

	hud.pvp_training_ai_archetype_row = HBoxContainer.new()
	hud.pvp_training_ai_archetype_row.add_theme_constant_override("separation", 8)
	hud.pvp_training_ai_archetype_row.visible = false
	hud.pvp_room_form.add_child(hud.pvp_training_ai_archetype_row)

	var training_ai_archetype_label := Label.new()
	hud._set_localized_control_property(training_ai_archetype_label, "text", "ui.pvp.training.ai.archetype_label")
	training_ai_archetype_label.custom_minimum_size = Vector2(82, 36)
	training_ai_archetype_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	training_ai_archetype_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	hud.pvp_training_ai_archetype_row.add_child(training_ai_archetype_label)

	hud.pvp_training_ai_archetype_select = OptionButton.new()
	hud.pvp_training_ai_archetype_select.custom_minimum_size = Vector2(0, 36)
	hud.pvp_training_ai_archetype_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_training_ai_archetype_select.fit_to_longest_item = false
	hud.pvp_training_ai_archetype_select.clip_text = true
	hud.pvp_training_ai_archetype_select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.pvp_training_ai_archetype_select.focus_mode = Control.FOCUS_NONE
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_training_ai_archetype_select, true)
	hud.pvp_training_ai_archetype_select.item_selected.connect(hud._on_pvp_training_ai_archetype_selected)
	hud.pvp_training_ai_archetype_row.add_child(hud.pvp_training_ai_archetype_select)
	hud._refresh_pvp_training_ai_archetype_options()

	hud.pvp_training_ai_team_row = HBoxContainer.new()
	hud.pvp_training_ai_team_row.add_theme_constant_override("separation", 8)
	hud.pvp_training_ai_team_row.visible = false
	hud.pvp_room_form.add_child(hud.pvp_training_ai_team_row)

	var training_ai_team_label := Label.new()
	hud._set_localized_control_property(training_ai_team_label, "text", "ui.pvp.training.ai.team_label")
	training_ai_team_label.custom_minimum_size = Vector2(82, 36)
	training_ai_team_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	training_ai_team_label.add_theme_color_override("font_color", Color("#c9beff"))
	hud.pvp_training_ai_team_row.add_child(training_ai_team_label)

	var training_ai_team_controls := VBoxContainer.new()
	training_ai_team_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	training_ai_team_controls.add_theme_constant_override("separation", 5)
	hud.pvp_training_ai_team_row.add_child(training_ai_team_controls)

	hud.pvp_training_ai_team_search = LineEdit.new()
	hud.pvp_training_ai_team_search.name = "AiSparringOpponentTeamSearch"
	hud._set_localized_control_property(
		hud.pvp_training_ai_team_search,
		"placeholder_text",
		"ui.pvp.training.ai.team_search"
	)
	hud.pvp_training_ai_team_search.custom_minimum_size = Vector2(0, 36)
	hud.pvp_training_ai_team_search.clear_button_enabled = true
	hud.pvp_training_ai_team_search.text_changed.connect(hud._on_pvp_training_ai_team_search_changed)
	hud.pvp_training_ai_team_search.focus_entered.connect(hud._show_pvp_training_ai_team_suggestions)
	hud._apply_line_edit_style(hud.pvp_training_ai_team_search)
	training_ai_team_controls.add_child(hud.pvp_training_ai_team_search)

	hud.pvp_training_ai_team_suggestions = PanelContainer.new()
	hud.pvp_training_ai_team_suggestions.name = "AiSparringOpponentTeamSuggestions"
	hud.pvp_training_ai_team_suggestions.top_level = true
	hud.pvp_training_ai_team_suggestions.z_index = hud.UI_MODAL_Z_INDEX + 1
	hud.pvp_training_ai_team_suggestions.visible = false
	hud.pvp_training_ai_team_suggestions.add_theme_stylebox_override("panel", hud._make_pvp_ranked_dropdown_popup_style())
	hud.add_child(hud.pvp_training_ai_team_suggestions)
	var suggestion_scroll := ScrollContainer.new()
	suggestion_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	suggestion_scroll.custom_minimum_size = Vector2(0, 196)
	hud.pvp_training_ai_team_suggestions.add_child(suggestion_scroll)
	hud.pvp_training_ai_team_suggestion_list = VBoxContainer.new()
	hud.pvp_training_ai_team_suggestion_list.name = "AiSparringOpponentTeamSuggestionList"
	hud.pvp_training_ai_team_suggestion_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_training_ai_team_suggestion_list.add_theme_constant_override("separation", 4)
	suggestion_scroll.add_child(hud.pvp_training_ai_team_suggestion_list)
	hud._refresh_pvp_training_ai_team_options()

	hud.pvp_room_code_input = LineEdit.new()
	hud._set_localized_control_property(hud.pvp_room_code_input, "placeholder_text", "ui.pvp.room.enter_code")
	hud.pvp_room_code_input.max_length = 12
	hud.pvp_room_code_input.custom_minimum_size = Vector2(0, 34)
	hud.pvp_room_form.add_child(hud.pvp_room_code_input)
	hud._apply_line_edit_style(hud.pvp_room_code_input)

	hud.pvp_allow_spectators_check = CheckBox.new()
	hud.pvp_allow_spectators_check.button_pressed = false
	hud._set_localized_control_property(hud.pvp_allow_spectators_check, "tooltip_text", "ui.pvp.room.spectators_tooltip")
	hud.pvp_allow_spectators_check.add_theme_constant_override("h_separation", 8)
	hud.pvp_allow_spectators_check.add_theme_icon_override("unchecked", hud._pvp_spectators_checkbox_icon(false, false))
	hud.pvp_allow_spectators_check.add_theme_icon_override("unchecked_hover", hud._pvp_spectators_checkbox_icon(false, true))
	hud.pvp_allow_spectators_check.add_theme_icon_override("unchecked_pressed", hud._pvp_spectators_checkbox_icon(false, true))
	hud.pvp_allow_spectators_check.add_theme_icon_override("checked", hud._pvp_spectators_checkbox_icon(true, false))
	hud.pvp_allow_spectators_check.add_theme_icon_override("checked_hover", hud._pvp_spectators_checkbox_icon(true, true))
	hud.pvp_allow_spectators_check.add_theme_icon_override("checked_pressed", hud._pvp_spectators_checkbox_icon(true, true))
	hud.pvp_allow_spectators_check.toggled.connect(hud._on_pvp_allow_spectators_toggled)
	hud._refresh_pvp_allow_spectators_checkbox(false)
	hud.pvp_room_form.add_child(hud.pvp_allow_spectators_check)

	hud.pvp_timer_enabled_check = CheckBox.new()
	hud.pvp_timer_enabled_check.button_pressed = false
	hud._set_localized_control_property(hud.pvp_timer_enabled_check, "tooltip_text", "ui.pvp.room.timer_tooltip")
	hud.pvp_timer_enabled_check.add_theme_constant_override("h_separation", 8)
	hud.pvp_timer_enabled_check.add_theme_icon_override("unchecked", hud._pvp_spectators_checkbox_icon(false, false))
	hud.pvp_timer_enabled_check.add_theme_icon_override("unchecked_hover", hud._pvp_spectators_checkbox_icon(false, true))
	hud.pvp_timer_enabled_check.add_theme_icon_override("unchecked_pressed", hud._pvp_spectators_checkbox_icon(false, true))
	hud.pvp_timer_enabled_check.add_theme_icon_override("checked", hud._pvp_spectators_checkbox_icon(true, false))
	hud.pvp_timer_enabled_check.add_theme_icon_override("checked_hover", hud._pvp_spectators_checkbox_icon(true, true))
	hud.pvp_timer_enabled_check.add_theme_icon_override("checked_pressed", hud._pvp_spectators_checkbox_icon(true, true))
	hud.pvp_timer_enabled_check.toggled.connect(hud._on_pvp_timer_enabled_toggled)
	hud._refresh_pvp_timer_enabled_checkbox(false)
	hud.pvp_room_form.add_child(hud.pvp_timer_enabled_check)

	hud.pvp_timer_tier_select = OptionButton.new()
	hud.pvp_timer_tier_select.custom_minimum_size = Vector2(0, 36)
	hud.pvp_timer_tier_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_timer_tier_select.focus_mode = Control.FOCUS_NONE
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_timer_tier_select, true)
	for tier: Dictionary in hud.PVP_TIMER_TIERS:
		hud.pvp_timer_tier_select.add_item(LocalizationManager.text(str(tier.get("label", ""))))
		var item_index: int = hud.pvp_timer_tier_select.item_count - 1
		hud.pvp_timer_tier_select.set_item_metadata(item_index, str(tier.get("id", "")))
		if str(tier.get("id", "")) == hud.PVP_DEFAULT_TIMER_TIER_ID:
			hud.pvp_timer_tier_select.select(item_index)
	hud.pvp_timer_tier_select.visible = false
	hud.pvp_room_form.add_child(hud.pvp_timer_tier_select)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	hud.pvp_room_form.add_child(actions)

	hud.pvp_create_room_button = Button.new()
	hud._set_localized_control_property(hud.pvp_create_room_button, "text", "ui.pvp.room.create")
	hud.pvp_create_room_button.custom_minimum_size = Vector2(112, 34)
	hud.pvp_create_room_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._set_localized_control_property(hud.pvp_create_room_button, "tooltip_text", "ui.pvp.room.create_tooltip")
	hud.pvp_create_room_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_create_room_button.pressed.connect(hud._on_pvp_create_room_pressed)
	actions.add_child(hud.pvp_create_room_button)

	hud.pvp_cancel_room_button = Button.new()
	hud._set_localized_control_property(hud.pvp_cancel_room_button, "text", "ui.pvp.room.cancel")
	hud.pvp_cancel_room_button.custom_minimum_size = Vector2(112, 34)
	hud.pvp_cancel_room_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_cancel_room_button.focus_mode = Control.FOCUS_NONE
	hud._set_localized_control_property(hud.pvp_cancel_room_button, "tooltip_text", "ui.pvp.room.cancel_tooltip")
	hud.pvp_cancel_room_button.visible = false
	hud.pvp_cancel_room_button.pressed.connect(hud._on_pvp_cancel_room_pressed)
	actions.add_child(hud.pvp_cancel_room_button)

	hud.pvp_join_room_button = Button.new()
	hud._set_localized_control_property(hud.pvp_join_room_button, "text", "ui.pvp.room.join")
	hud.pvp_join_room_button.custom_minimum_size = Vector2(100, 34)
	hud.pvp_join_room_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._set_localized_control_property(hud.pvp_join_room_button, "tooltip_text", "ui.pvp.room.join_tooltip")
	hud.pvp_join_room_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_join_room_button.pressed.connect(hud._on_pvp_join_room_pressed)
	actions.add_child(hud.pvp_join_room_button)

	hud.pvp_spectate_room_button = Button.new()
	hud._set_localized_control_property(hud.pvp_spectate_room_button, "text", "ui.pvp.room.spectate")
	hud.pvp_spectate_room_button.custom_minimum_size = Vector2(92, 34)
	hud.pvp_spectate_room_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._set_localized_control_property(hud.pvp_spectate_room_button, "tooltip_text", "ui.pvp.room.spectate_tooltip")
	hud.pvp_spectate_room_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_spectate_room_button.pressed.connect(hud._on_pvp_spectate_room_pressed)
	actions.add_child(hud.pvp_spectate_room_button)

	hud.pvp_copy_code_button = Button.new()
	hud._set_localized_control_property(hud.pvp_copy_code_button, "text", "ui.pvp.room.copy")
	hud.pvp_copy_code_button.custom_minimum_size = Vector2(72, 34)
	hud.pvp_copy_code_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_copy_code_button.disabled = true
	hud.pvp_copy_code_button.pressed.connect(hud._on_pvp_copy_code_pressed)
	actions.add_child(hud.pvp_copy_code_button)

	var ai_sparring_tab := _create_pvp_ai_sparring_tab()
	tabs.add_child(ai_sparring_tab)

	var room_spacer := Control.new()
	room_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_setup_layout.add_child(room_spacer)

	var rules_tab_page := _create_pvp_ranked_tab_page("Rules")
	ranked_tabs.add_child(rules_tab_page)

	hud.pvp_ranked_rules_tabs = TabContainer.new()
	hud.pvp_ranked_rules_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ranked_rules_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud.pvp_ranked_rules_tabs.add_theme_font_size_override("font_size", 12)
	hud.pvp_ranked_rules_tabs.tab_changed.connect(hud._on_pvp_ranked_rules_tab_changed)
	hud._apply_pvp_ranked_subtabs_style(hud.pvp_ranked_rules_tabs)
	rules_tab_page.add_child(hud.pvp_ranked_rules_tabs)

	var format_tab_page := _create_pvp_ranked_tab_page("Format", 8)
	hud.pvp_ranked_rules_tabs.add_child(format_tab_page)

	var rules_tab := VBoxContainer.new()
	rules_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rules_tab.add_theme_constant_override("separation", 10)
	format_tab_page.add_child(rules_tab)
	rules_tab.add_child(_create_pvp_ruleset_panel())

	var bans_tab_page := _create_pvp_ranked_tab_page("Banlist", 8)
	hud.pvp_ranked_rules_tabs.add_child(bans_tab_page)

	var bans_tab := VBoxContainer.new()
	bans_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bans_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bans_tab.add_theme_constant_override("separation", 10)
	bans_tab_page.add_child(bans_tab)

	var bans_header := HBoxContainer.new()
	bans_header.add_theme_constant_override("separation", 8)
	bans_tab.add_child(bans_header)

	hud.pvp_bans_status_label = Label.new()
	hud.pvp_bans_status_label.text = LocalizationManager.text("ui.pvp.bans.loading")
	hud.pvp_bans_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_bans_status_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	bans_header.add_child(hud.pvp_bans_status_label)

	hud.pvp_bans_refresh_button = Button.new()
	hud._set_localized_control_property(hud.pvp_bans_refresh_button, "text", "ui.pvp.bans.refresh")
	hud.pvp_bans_refresh_button.custom_minimum_size = Vector2(92, 32)
	hud.pvp_bans_refresh_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_bans_refresh_button.pressed.connect(hud._on_pvp_bans_refresh_pressed)
	bans_header.add_child(hud.pvp_bans_refresh_button)

	var bans_scroll := ScrollContainer.new()
	bans_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bans_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bans_tab.add_child(bans_scroll)

	var bans_content := VBoxContainer.new()
	bans_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bans_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bans_content.add_theme_constant_override("separation", 10)
	bans_scroll.add_child(bans_content)

	hud.pvp_bans_metadata_list = VBoxContainer.new()
	hud.pvp_bans_metadata_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_bans_metadata_list.add_theme_constant_override("separation", 6)
	bans_content.add_child(hud.pvp_bans_metadata_list)

	bans_content.add_child(HSeparator.new())

	hud.pvp_bans_list = VBoxContainer.new()
	hud.pvp_bans_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_bans_list.add_theme_constant_override("separation", 10)
	bans_content.add_child(hud.pvp_bans_list)

	var battles_tab_page := _create_pvp_ranked_tab_page("Battles")
	ranked_tabs.add_child(battles_tab_page)

	hud.pvp_ranked_battles_tabs = TabContainer.new()
	hud.pvp_ranked_battles_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ranked_battles_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud.pvp_ranked_battles_tabs.add_theme_font_size_override("font_size", 12)
	hud.pvp_ranked_battles_tabs.tab_changed.connect(hud._on_pvp_ranked_battles_tab_changed)
	hud._apply_pvp_ranked_subtabs_style(hud.pvp_ranked_battles_tabs)
	battles_tab_page.add_child(hud.pvp_ranked_battles_tabs)

	var live_tab_page := _create_pvp_ranked_tab_page("Live", 8)
	hud.pvp_ranked_battles_tabs.add_child(live_tab_page)

	var live_tab := VBoxContainer.new()
	live_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	live_tab.add_theme_constant_override("separation", 10)
	live_tab_page.add_child(live_tab)

	var live_header := HBoxContainer.new()
	live_header.add_theme_constant_override("separation", 8)
	live_tab.add_child(live_header)

	hud.pvp_live_status_label = Label.new()
	hud._set_localized_control_property(hud.pvp_live_status_label, "text", "ui.pvp.live.title")
	hud.pvp_live_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_live_status_label.add_theme_color_override("font_color", hud.UI_TEXT)
	live_header.add_child(hud.pvp_live_status_label)

	hud.pvp_live_refresh_button = Button.new()
	hud._set_localized_control_property(hud.pvp_live_refresh_button, "text", "ui.pvp.live.refresh")
	hud.pvp_live_refresh_button.custom_minimum_size = Vector2(92, 32)
	hud.pvp_live_refresh_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_live_refresh_button.pressed.connect(hud._on_pvp_live_refresh_pressed)
	live_header.add_child(hud.pvp_live_refresh_button)

	var live_scroll := ScrollContainer.new()
	live_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	live_tab.add_child(live_scroll)

	hud.pvp_live_list = VBoxContainer.new()
	hud.pvp_live_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_live_list.add_theme_constant_override("separation", 6)
	live_scroll.add_child(hud.pvp_live_list)
	hud._render_pvp_live_battles([])

	var leaderboard_tab_page := _create_pvp_ranked_tab_page("Leaderboard")
	ranked_tabs.add_child(leaderboard_tab_page)

	var leaderboard_tab := VBoxContainer.new()
	leaderboard_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leaderboard_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	leaderboard_tab.add_theme_constant_override("separation", 12)
	leaderboard_tab_page.add_child(leaderboard_tab)

	var leaderboard_overview := PanelContainer.new()
	leaderboard_overview.custom_minimum_size = Vector2(0, 82)
	leaderboard_overview.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(hud.UI_SURFACE_RAISED, Color("#456784cc"), 11, 1)
	)
	leaderboard_tab.add_child(leaderboard_overview)

	var leaderboard_overview_margin := MarginContainer.new()
	leaderboard_overview_margin.add_theme_constant_override("margin_left", 14)
	leaderboard_overview_margin.add_theme_constant_override("margin_top", 10)
	leaderboard_overview_margin.add_theme_constant_override("margin_right", 12)
	leaderboard_overview_margin.add_theme_constant_override("margin_bottom", 10)
	leaderboard_overview.add_child(leaderboard_overview_margin)

	var leaderboard_header := HBoxContainer.new()
	leaderboard_header.add_theme_constant_override("separation", 12)
	leaderboard_overview_margin.add_child(leaderboard_header)

	var leaderboard_heading := VBoxContainer.new()
	leaderboard_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leaderboard_heading.alignment = BoxContainer.ALIGNMENT_CENTER
	leaderboard_heading.add_theme_constant_override("separation", 2)
	leaderboard_header.add_child(leaderboard_heading)

	hud.pvp_leaderboard_title_label = Label.new()
	hud.pvp_leaderboard_title_label.text = LocalizationManager.text("ui.pvp.leaderboard.title", {"format": hud.pvp_active_format_name})
	hud.pvp_leaderboard_title_label.add_theme_font_size_override("font_size", 18)
	hud.pvp_leaderboard_title_label.add_theme_color_override("font_color", hud.UI_TEXT)
	leaderboard_heading.add_child(hud.pvp_leaderboard_title_label)

	hud.pvp_leaderboard_status_label = Label.new()
	hud.pvp_leaderboard_status_label.text = LocalizationManager.text(
		"ui.pvp.leaderboard.status",
		{"period": hud._pvp_leaderboard_scope_label("season"), "system": "Elo", "initial": 1000}
	)
	hud.pvp_leaderboard_status_label.add_theme_font_size_override("font_size", 11)
	hud.pvp_leaderboard_status_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	leaderboard_heading.add_child(hud.pvp_leaderboard_status_label)

	var leaderboard_scope_stack := VBoxContainer.new()
	leaderboard_scope_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	leaderboard_scope_stack.add_theme_constant_override("separation", 3)
	leaderboard_header.add_child(leaderboard_scope_stack)

	var leaderboard_scope_caption := Label.new()
	hud._set_localized_control_property(leaderboard_scope_caption, "text", "ui.pvp.leaderboard.period")
	leaderboard_scope_caption.add_theme_font_size_override("font_size", 9)
	leaderboard_scope_caption.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	leaderboard_scope_stack.add_child(leaderboard_scope_caption)

	hud.pvp_leaderboard_scope_select = OptionButton.new()
	hud.pvp_leaderboard_scope_select.custom_minimum_size = Vector2(132, 36)
	hud.pvp_leaderboard_scope_select.focus_mode = Control.FOCUS_NONE
	for scope_index in range(hud.PVP_LEADERBOARD_SCOPES.size()):
		var scope: Dictionary = hud.PVP_LEADERBOARD_SCOPES[scope_index]
		hud.pvp_leaderboard_scope_select.add_item(LocalizationManager.text(str(scope.get("label_key", ""))))
		hud.pvp_leaderboard_scope_select.set_item_metadata(scope_index, str(scope.get("id", "")))
	hud.pvp_leaderboard_scope_select.select(hud._pvp_leaderboard_scope_index(hud.pvp_active_leaderboard_scope))
	hud.pvp_leaderboard_scope_select.item_selected.connect(hud._on_pvp_leaderboard_scope_selected)
	hud._apply_pvp_leaderboard_scope_style(hud.pvp_leaderboard_scope_select)
	leaderboard_scope_stack.add_child(hud.pvp_leaderboard_scope_select)

	hud.pvp_leaderboard_refresh_button = Button.new()
	hud._set_localized_control_property(hud.pvp_leaderboard_refresh_button, "text", "ui.pvp.leaderboard.refresh")
	hud.pvp_leaderboard_refresh_button.custom_minimum_size = Vector2(88, 36)
	hud.pvp_leaderboard_refresh_button.focus_mode = Control.FOCUS_NONE
	hud._set_localized_control_property(hud.pvp_leaderboard_refresh_button, "tooltip_text", "ui.pvp.leaderboard.refresh_tooltip")
	hud.pvp_leaderboard_refresh_button.pressed.connect(hud._on_pvp_leaderboard_refresh_pressed)
	leaderboard_header.add_child(hud.pvp_leaderboard_refresh_button)

	var leaderboard_table := PanelContainer.new()
	leaderboard_table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leaderboard_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	leaderboard_table.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(hud.UI_SURFACE_INSET, hud.UI_BORDER_SUBTLE, 10, 1)
	)
	leaderboard_tab.add_child(leaderboard_table)

	var leaderboard_table_margin := MarginContainer.new()
	leaderboard_table_margin.add_theme_constant_override("margin_left", 8)
	leaderboard_table_margin.add_theme_constant_override("margin_top", 8)
	leaderboard_table_margin.add_theme_constant_override("margin_right", 8)
	leaderboard_table_margin.add_theme_constant_override("margin_bottom", 8)
	leaderboard_table.add_child(leaderboard_table_margin)

	var leaderboard_table_layout := VBoxContainer.new()
	leaderboard_table_layout.add_theme_constant_override("separation", 7)
	leaderboard_table_margin.add_child(leaderboard_table_layout)

	var leaderboard_columns := HBoxContainer.new()
	leaderboard_columns.add_theme_constant_override("separation", 10)
	leaderboard_table_layout.add_child(leaderboard_columns)
	leaderboard_columns.add_child(_create_pvp_leaderboard_header_label("ui.pvp.leaderboard.column.rank", 54, HORIZONTAL_ALIGNMENT_CENTER))
	leaderboard_columns.add_child(_create_pvp_leaderboard_header_label("ui.pvp.leaderboard.column.player", 0, HORIZONTAL_ALIGNMENT_LEFT, true))
	leaderboard_columns.add_child(_create_pvp_leaderboard_header_label("ui.pvp.leaderboard.column.rating", 96, HORIZONTAL_ALIGNMENT_RIGHT))
	leaderboard_columns.add_child(_create_pvp_leaderboard_header_label("ui.pvp.leaderboard.column.record", 104, HORIZONTAL_ALIGNMENT_RIGHT))
	leaderboard_columns.add_child(_create_pvp_leaderboard_header_label("ui.pvp.leaderboard.column.win_rate", 86, HORIZONTAL_ALIGNMENT_RIGHT))

	var leaderboard_scroll := ScrollContainer.new()
	leaderboard_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leaderboard_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	leaderboard_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	leaderboard_table_layout.add_child(leaderboard_scroll)

	hud.pvp_leaderboard_list = VBoxContainer.new()
	hud.pvp_leaderboard_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_leaderboard_list.add_theme_constant_override("separation", 6)
	leaderboard_scroll.add_child(hud.pvp_leaderboard_list)
	hud._render_pvp_leaderboard_state(
		LocalizationManager.text("ui.pvp.leaderboard.not_loaded"),
		LocalizationManager.text("ui.pvp.leaderboard.not_loaded_detail")
	)

	var rewards_tab_page := _create_pvp_ranked_tab_page("Rewards")
	ranked_tabs.add_child(rewards_tab_page)
	rewards_tab_page.add_child(_create_pvp_ranked_rewards_content())

	var history_tab_page := _create_pvp_ranked_tab_page("My History", 8)
	hud.pvp_ranked_battles_tabs.add_child(history_tab_page)

	var history_tab := VBoxContainer.new()
	history_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	history_tab.add_theme_constant_override("separation", 10)
	history_tab_page.add_child(history_tab)

	var history_header := HBoxContainer.new()
	history_header.add_theme_constant_override("separation", 8)
	history_tab.add_child(history_header)

	hud.pvp_history_status_label = Label.new()
	hud.pvp_history_status_label.text = LocalizationManager.text("ui.pvp.history.recent")
	hud.pvp_history_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_history_status_label.add_theme_color_override("font_color", hud.UI_TEXT)
	history_header.add_child(hud.pvp_history_status_label)

	hud.pvp_history_refresh_button = Button.new()
	hud._set_localized_control_property(hud.pvp_history_refresh_button, "text", "ui.pvp.bans.refresh")
	hud.pvp_history_refresh_button.custom_minimum_size = Vector2(92, 32)
	hud.pvp_history_refresh_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_history_refresh_button.pressed.connect(hud._on_pvp_history_refresh_pressed)
	history_header.add_child(hud.pvp_history_refresh_button)

	var history_scroll := ScrollContainer.new()
	history_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	history_tab.add_child(history_scroll)

	hud.pvp_history_list = VBoxContainer.new()
	hud.pvp_history_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_history_list.add_theme_constant_override("separation", 8)
	history_scroll.add_child(hud.pvp_history_list)

	ranked_tabs.move_child(leaderboard_tab_page, 1)
	ranked_tabs.move_child(battles_tab_page, 2)

	var tournaments_tab := VBoxContainer.new()
	tournaments_tab.name = "Tournaments"
	tournaments_tab.add_theme_constant_override("separation", 10)
	tabs.add_child(tournaments_tab)
	tournaments_tab.add_child(_create_pvp_tournaments_placeholder())
	tabs.move_child(tournaments_tab, 1)

	hud._apply_button_style(hud.pvp_create_room_button, "primary")
	hud._apply_button_style(hud.pvp_cancel_room_button, "danger")
	hud._apply_button_style(hud.pvp_join_room_button, "primary")
	hud._apply_button_style(hud.pvp_spectate_room_button)
	hud._apply_button_style(hud.pvp_copy_code_button)
	hud._apply_button_style(hud.pvp_room_create_mode_button, "primary")
	hud._apply_button_style(hud.pvp_room_join_mode_button)
	hud._apply_button_style(hud.pvp_room_ai_mode_button)
	hud._apply_ai_sparring_start_style(hud.pvp_ai_sparring_start_button)
	hud._apply_button_style(hud.pvp_room_spectate_mode_button)
	hud._apply_pvp_room_type_button_style(hud.pvp_room_casual_type_button)
	hud._apply_pvp_room_type_button_style(hud.pvp_room_training_type_button)
	hud._refresh_pvp_room_battle_purpose_ui()
	hud._apply_button_style(hud.pvp_join_queue_button, "primary")
	hud._apply_button_style(hud.pvp_leave_queue_button)
	hud._apply_button_style(hud.pvp_reconnect_battle_button)
	hud._apply_button_style(hud.pvp_bans_refresh_button)
	hud._apply_pvp_live_refresh_button_style(hud.pvp_live_refresh_button)
	hud._apply_button_style(hud.pvp_leaderboard_refresh_button)
	hud._apply_button_style(hud.pvp_history_refresh_button)
	# Attach the finished layout once to avoid updates during construction.
	hud.pvp_room_popup.add_child(margin_container)
	for tab_container: TabContainer in [hud.pvp_ranked_tabs, hud.pvp_ranked_rules_tabs, hud.pvp_ranked_battles_tabs, hud.pvp_ranked_rewards_tabs, hud.pvp_ai_sparring_tabs]:
		hud._refresh_pvp_tab_titles(tab_container)
	hud._render_pvp_banlists()
	hud._render_pvp_banlists.call_deferred()
	hud._refresh_pvp_queue_buttons(hud._current_pvp_queue_status_for_buttons())


# Queue updates must work before the Android player first opens the room.
func _create_pvp_ai_sparring_tab() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = "AI Sparring"
	page.add_theme_constant_override("separation", 12)

	var hero := PanelContainer.new()
	hero.name = "AiSparringPracticeHero"
	hero.custom_minimum_size = Vector2(0, 104)
	hero.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(Color("#101829f2"), Color("#7968c7cc"), 11, 1)
	)

	var hero_margin := MarginContainer.new()
	hero_margin.add_theme_constant_override("margin_left", 16)
	hero_margin.add_theme_constant_override("margin_top", 10)
	hero_margin.add_theme_constant_override("margin_right", 16)
	hero_margin.add_theme_constant_override("margin_bottom", 10)
	hero.add_child(hero_margin)

	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 14)
	hero_margin.add_child(hero_row)

	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(78, 78)
	portrait_frame.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(Color("#17152bd9"), Color("#a896f2cc"), 10, 1)
	)
	hero_row.add_child(portrait_frame)

	var portrait_center := CenterContainer.new()
	portrait_frame.add_child(portrait_center)
	var portrait := TextureRect.new()
	portrait.name = "AiVeteranPortrait"
	hud.pvp_ai_sparring_trainer_portrait = portrait
	portrait.custom_minimum_size = Vector2(72, 72)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = load("res://assets/sprites/trainer_cards/showdown/veteran-gen7.png") as Texture2D
	portrait_center.add_child(portrait)

	var hero_copy := VBoxContainer.new()
	hero_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_copy.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_copy.add_theme_constant_override("separation", 4)
	hero_row.add_child(hero_copy)

	var eyebrow := Label.new()
	hud._set_localized_control_property(eyebrow, "text", "ui.pvp.ai_sparring.eyebrow")
	eyebrow.add_theme_font_size_override("font_size", 10)
	eyebrow.add_theme_color_override("font_color", Color("#b9aaff"))
	hero_copy.add_child(eyebrow)

	var heading := Label.new()
	hud._set_localized_control_property(heading, "text", "ui.pvp.ai_sparring.title")
	heading.add_theme_font_size_override("font_size", 21)
	heading.add_theme_color_override("font_color", hud.UI_TEXT)
	hero_copy.add_child(heading)

	var intro := Label.new()
	intro.name = "AiSparringIntro"
	hud._set_localized_control_property(intro, "text", "ui.pvp.ai_sparring.intro")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 12)
	intro.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	hero_copy.add_child(intro)

	hud.pvp_ai_sparring_tabs = TabContainer.new()
	hud.pvp_ai_sparring_tabs.custom_minimum_size = Vector2(0.0, hud.AI_SPARRING_TAB_MIN_HEIGHT)
	hud.pvp_ai_sparring_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_tabs.add_theme_font_size_override("font_size", 13)
	hud.pvp_ai_sparring_tabs.tab_changed.connect(hud._on_pvp_ai_sparring_tab_changed)
	hud._apply_pvp_ranked_tabs_style(hud.pvp_ai_sparring_tabs)
	page.add_child(hud.pvp_ai_sparring_tabs)

	var practice_page := _create_pvp_ranked_tab_page("Sparring", 14)
	practice_page.set_meta("i18n_tab_key", "ui.pvp.ai_sparring.tab.practice")
	hud.pvp_ai_sparring_tabs.add_child(practice_page)
	var practice_layout := VBoxContainer.new()
	practice_layout.add_theme_constant_override("separation", 12)
	practice_page.add_child(practice_layout)
	practice_layout.add_child(hero)

	var tier_row := VBoxContainer.new()
	tier_row.name = "AiSparringTierRow"
	tier_row.custom_minimum_size = Vector2(190, 0)
	tier_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tier_row.add_theme_constant_override("separation", 4)
	hero_row.add_child(tier_row)
	var tier_label := Label.new()
	hud._set_localized_control_property(tier_label, "text", "ui.pvp.room.tier.label")
	tier_label.custom_minimum_size = Vector2(0, 20)
	tier_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tier_label.add_theme_color_override("font_color", Color("#b9aaff"))
	tier_row.add_child(tier_label)
	hud.pvp_ai_sparring_tier_select = OptionButton.new()
	hud.pvp_ai_sparring_tier_select.name = "AiSparringTierSelect"
	hud.pvp_ai_sparring_tier_select.custom_minimum_size = Vector2(190, 34)
	hud.pvp_ai_sparring_tier_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_tier_select.fit_to_longest_item = false
	hud.pvp_ai_sparring_tier_select.clip_text = true
	hud.pvp_ai_sparring_tier_select.item_selected.connect(hud._on_ai_sparring_tier_selected)
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_ai_sparring_tier_select, true)
	tier_row.add_child(hud.pvp_ai_sparring_tier_select)
	hud._refresh_ai_sparring_tier_options()

	var practice_steps := HBoxContainer.new()
	practice_steps.custom_minimum_size = Vector2(0, hud.AI_SPARRING_OPPONENT_STEP_MIN_HEIGHT)
	practice_steps.add_theme_constant_override("separation", 12)
	practice_layout.add_child(practice_steps)

	var team_card := PanelContainer.new()
	team_card.name = "AiSparringTeamStep"
	team_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	team_card.size_flags_stretch_ratio = 1.0
	team_card.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(Color("#101829d9"), Color("#35597a99"), 10, 1)
	)
	practice_steps.add_child(team_card)
	var team_margin := MarginContainer.new()
	team_margin.add_theme_constant_override("margin_left", 14)
	team_margin.add_theme_constant_override("margin_top", 12)
	team_margin.add_theme_constant_override("margin_right", 14)
	team_margin.add_theme_constant_override("margin_bottom", 12)
	team_card.add_child(team_margin)
	var team_layout := VBoxContainer.new()
	team_layout.add_theme_constant_override("separation", 8)
	team_margin.add_child(team_layout)
	var team_step := Label.new()
	hud._set_localized_control_property(team_step, "text", "ui.pvp.ai_sparring.step.team")
	team_step.add_theme_font_size_override("font_size", 11)
	team_step.add_theme_color_override("font_color", Color("#b9aaff"))
	team_layout.add_child(team_step)

	hud.pvp_ai_sparring_team_source_select = OptionButton.new()
	hud.pvp_ai_sparring_team_source_select.custom_minimum_size = Vector2(0, 34)
	hud.pvp_ai_sparring_team_source_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_team_source_select.fit_to_longest_item = false
	hud.pvp_ai_sparring_team_source_select.clip_text = true
	hud.pvp_ai_sparring_team_source_select.focus_mode = Control.FOCUS_NONE
	hud.pvp_ai_sparring_team_source_select.add_item(LocalizationManager.text("ui.pvp.ai_sparring.team_source.paste"))
	hud.pvp_ai_sparring_team_source_select.set_item_metadata(0, "paste")
	hud.pvp_ai_sparring_team_source_select.add_item(LocalizationManager.text("ui.pvp.team.current_option"))
	hud.pvp_ai_sparring_team_source_select.set_item_metadata(1, "party")
	hud.pvp_ai_sparring_team_source_select.add_item(LocalizationManager.text("ui.pvp.ai_sparring.team_source.catalog"))
	hud.pvp_ai_sparring_team_source_select.set_item_metadata(2, "catalog")
	hud.pvp_ai_sparring_team_source_select.select(0)
	hud.pvp_ai_sparring_team_source_select.item_selected.connect(hud._on_ai_sparring_team_source_selected)
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_ai_sparring_team_source_select, true)
	team_layout.add_child(hud.pvp_ai_sparring_team_source_select)

	hud.pvp_training_team_input = TextEdit.new()
	hud._set_localized_control_property(hud.pvp_training_team_input, "placeholder_text", "ui.pvp.training.paste_placeholder")
	hud.pvp_training_team_input.custom_minimum_size = Vector2(0, 110)
	hud.pvp_training_team_input.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud.pvp_training_team_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	team_layout.add_child(hud.pvp_training_team_input)
	hud._apply_text_edit_style(hud.pvp_training_team_input)

	hud.pvp_training_team_note = Label.new()
	hud._set_localized_control_property(hud.pvp_training_team_note, "text", "ui.pvp.training.ephemeral_note")
	hud.pvp_training_team_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_training_team_note.add_theme_font_size_override("font_size", 11)
	hud.pvp_training_team_note.add_theme_color_override("font_color", Color("#9be7b1"))
	team_layout.add_child(hud.pvp_training_team_note)

	hud.pvp_ai_sparring_party_preview = VBoxContainer.new()
	hud.pvp_ai_sparring_party_preview.name = "AiSparringCurrentPartyPreview"
	hud.pvp_ai_sparring_party_preview.visible = false
	hud.pvp_ai_sparring_party_preview.add_theme_constant_override("separation", 6)
	team_layout.add_child(hud.pvp_ai_sparring_party_preview)

	hud.pvp_ai_sparring_party_preview_title = Label.new()
	hud._set_localized_control_property(
		hud.pvp_ai_sparring_party_preview_title,
		"text",
		"ui.pvp.ai_sparring.party_preview"
	)
	hud.pvp_ai_sparring_party_preview_title.add_theme_font_size_override("font_size", 12)
	hud.pvp_ai_sparring_party_preview_title.add_theme_color_override("font_color", Color("#f5df9a"))
	hud.pvp_ai_sparring_party_preview.add_child(hud.pvp_ai_sparring_party_preview_title)

	hud.pvp_ai_sparring_party_preview_grid = HBoxContainer.new()
	hud.pvp_ai_sparring_party_preview_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_party_preview_grid.add_theme_constant_override("separation", 6)
	hud.pvp_ai_sparring_party_preview.add_child(hud.pvp_ai_sparring_party_preview_grid)
	hud._refresh_ai_sparring_party_preview()

	hud.pvp_ai_sparring_player_catalog_search = LineEdit.new()
	hud.pvp_ai_sparring_player_catalog_search.name = "AiSparringPlayerCatalogTeamSearch"
	hud._set_localized_control_property(
		hud.pvp_ai_sparring_player_catalog_search,
		"placeholder_text",
		"ui.pvp.training.ai.team_search"
	)
	hud.pvp_ai_sparring_player_catalog_search.custom_minimum_size = Vector2(0, 34)
	hud.pvp_ai_sparring_player_catalog_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_player_catalog_search.clear_button_enabled = true
	hud.pvp_ai_sparring_player_catalog_search.visible = false
	hud.pvp_ai_sparring_player_catalog_search.text_changed.connect(hud._on_ai_sparring_player_catalog_search_changed)
	hud.pvp_ai_sparring_player_catalog_search.focus_entered.connect(hud._show_ai_sparring_player_catalog_suggestions)
	hud._apply_line_edit_style(hud.pvp_ai_sparring_player_catalog_search)
	team_layout.add_child(hud.pvp_ai_sparring_player_catalog_search)

	hud.pvp_ai_sparring_use_favorite_team_check = CheckButton.new()
	hud.pvp_ai_sparring_use_favorite_team_check.focus_mode = Control.FOCUS_NONE
	hud.pvp_ai_sparring_use_favorite_team_check.custom_minimum_size = Vector2(0, 26)
	hud.pvp_ai_sparring_use_favorite_team_check.add_theme_font_size_override("font_size", 11)
	hud.pvp_ai_sparring_use_favorite_team_check.add_theme_color_override("font_color", Color("#d6e8f7"))
	hud.pvp_ai_sparring_use_favorite_team_check.add_theme_color_override("font_hover_color", Color("#ffffff"))
	hud.pvp_ai_sparring_use_favorite_team_check.add_theme_color_override("font_pressed_color", Color("#fff1a8"))
	hud.pvp_ai_sparring_use_favorite_team_check.add_theme_constant_override("h_separation", 8)
	hud.pvp_ai_sparring_checkbox_empty_icon = hud._make_ai_sparring_favorite_checkbox_icon(false)
	hud.pvp_ai_sparring_checkbox_checked_icon = hud._make_ai_sparring_favorite_checkbox_icon(true)
	hud.pvp_ai_sparring_use_favorite_team_check.add_theme_icon_override(
		"unchecked", hud.pvp_ai_sparring_checkbox_empty_icon
	)
	hud.pvp_ai_sparring_use_favorite_team_check.add_theme_icon_override(
		"checked", hud.pvp_ai_sparring_checkbox_checked_icon
	)
	hud.pvp_ai_sparring_use_favorite_team_check.add_theme_icon_override(
		"unchecked_disabled", hud.pvp_ai_sparring_checkbox_empty_icon
	)
	hud.pvp_ai_sparring_use_favorite_team_check.add_theme_icon_override(
		"checked_disabled", hud.pvp_ai_sparring_checkbox_checked_icon
	)
	hud.pvp_ai_sparring_use_favorite_team_check.visible = false
	hud.pvp_ai_sparring_use_favorite_team_check.toggled.connect(hud._on_ai_sparring_use_favorite_team_toggled)
	team_layout.add_child(hud.pvp_ai_sparring_use_favorite_team_check)


	hud.pvp_ai_sparring_player_catalog_suggestions = PanelContainer.new()
	hud.pvp_ai_sparring_player_catalog_suggestions.name = "AiSparringPlayerCatalogTeamSuggestions"
	hud.pvp_ai_sparring_player_catalog_suggestions.top_level = true
	hud.pvp_ai_sparring_player_catalog_suggestions.z_index = hud.UI_MODAL_Z_INDEX + 1
	hud.pvp_ai_sparring_player_catalog_suggestions.visible = false
	hud.pvp_ai_sparring_player_catalog_suggestions.add_theme_stylebox_override("panel", hud._make_pvp_ranked_dropdown_popup_style())
	hud.add_child(hud.pvp_ai_sparring_player_catalog_suggestions)
	var player_catalog_suggestion_scroll := ScrollContainer.new()
	player_catalog_suggestion_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	player_catalog_suggestion_scroll.custom_minimum_size = Vector2(0, 196)
	hud.pvp_ai_sparring_player_catalog_suggestions.add_child(player_catalog_suggestion_scroll)
	hud.pvp_ai_sparring_player_catalog_suggestion_list = VBoxContainer.new()
	hud.pvp_ai_sparring_player_catalog_suggestion_list.name = "AiSparringPlayerCatalogTeamSuggestionList"
	hud.pvp_ai_sparring_player_catalog_suggestion_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_player_catalog_suggestion_list.add_theme_constant_override("separation", 4)
	player_catalog_suggestion_scroll.add_child(hud.pvp_ai_sparring_player_catalog_suggestion_list)

	hud.pvp_ai_sparring_catalog_preview = VBoxContainer.new()
	hud.pvp_ai_sparring_catalog_preview.name = "AiSparringPlayerCatalogPreview"
	hud.pvp_ai_sparring_catalog_preview.visible = false
	hud.pvp_ai_sparring_catalog_preview.add_theme_constant_override("separation", 6)
	team_layout.add_child(hud.pvp_ai_sparring_catalog_preview)
	hud.pvp_ai_sparring_catalog_preview_title = Label.new()
	hud.pvp_ai_sparring_catalog_preview_title.add_theme_font_size_override("font_size", 12)
	hud.pvp_ai_sparring_catalog_preview_title.add_theme_color_override("font_color", Color("#f5df9a"))
	hud.pvp_ai_sparring_catalog_preview_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.pvp_ai_sparring_catalog_preview.add_child(hud.pvp_ai_sparring_catalog_preview_title)
	hud.pvp_ai_sparring_catalog_preview_grid = HBoxContainer.new()
	hud.pvp_ai_sparring_catalog_preview_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_catalog_preview_grid.add_theme_constant_override("separation", 6)
	hud.pvp_ai_sparring_catalog_preview.add_child(hud.pvp_ai_sparring_catalog_preview_grid)

	var opponent_card := PanelContainer.new()
	opponent_card.name = "AiSparringOpponentStep"
	opponent_card.custom_minimum_size = Vector2(0, hud.AI_SPARRING_OPPONENT_STEP_MIN_HEIGHT)
	opponent_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opponent_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	opponent_card.size_flags_stretch_ratio = 1.0
	opponent_card.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(Color("#101829d9"), Color("#35597a99"), 10, 1)
	)
	practice_steps.add_child(opponent_card)
	var opponent_margin := MarginContainer.new()
	opponent_margin.add_theme_constant_override("margin_left", 14)
	opponent_margin.add_theme_constant_override("margin_top", 12)
	opponent_margin.add_theme_constant_override("margin_right", 14)
	opponent_margin.add_theme_constant_override("margin_bottom", 12)
	opponent_card.add_child(opponent_margin)
	var opponent_layout := VBoxContainer.new()
	opponent_layout.add_theme_constant_override("separation", 8)
	opponent_margin.add_child(opponent_layout)
	var opponent_step := Label.new()
	hud._set_localized_control_property(opponent_step, "text", "ui.pvp.ai_sparring.step.opponent")
	opponent_step.add_theme_font_size_override("font_size", 11)
	opponent_step.add_theme_color_override("font_color", Color("#b9aaff"))
	opponent_layout.add_child(opponent_step)

	for row: Control in [hud.pvp_training_ai_bot_row, hud.pvp_training_ai_mode_row, hud.pvp_training_ai_team_source_row, hud.pvp_training_ai_archetype_row, hud.pvp_training_ai_team_row, hud.pvp_training_ai_custom_team_input, hud.pvp_training_ai_custom_team_note]:
		row.reparent(opponent_layout)
		row.visible = row != hud.pvp_training_ai_custom_team_input and row != hud.pvp_training_ai_custom_team_note

	hud.pvp_training_ai_opponent_preview = VBoxContainer.new()
	hud.pvp_training_ai_opponent_preview.name = "AiSparringOpponentTeamPreview"
	hud.pvp_training_ai_opponent_preview.visible = false
	hud.pvp_training_ai_opponent_preview.add_theme_constant_override("separation", 6)
	opponent_layout.add_child(hud.pvp_training_ai_opponent_preview)

	hud.pvp_training_ai_opponent_preview_title = Label.new()
	hud.pvp_training_ai_opponent_preview_title.add_theme_font_size_override("font_size", 12)
	hud.pvp_training_ai_opponent_preview_title.add_theme_color_override("font_color", Color("#f5df9a"))
	hud.pvp_training_ai_opponent_preview_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.pvp_training_ai_opponent_preview.add_child(hud.pvp_training_ai_opponent_preview_title)

	hud.pvp_training_ai_opponent_preview_grid = HBoxContainer.new()
	hud.pvp_training_ai_opponent_preview_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_training_ai_opponent_preview_grid.add_theme_constant_override("separation", 6)
	hud.pvp_training_ai_opponent_preview.add_child(hud.pvp_training_ai_opponent_preview_grid)
	hud._refresh_pvp_training_ai_opponent_preview()

	var action_card := PanelContainer.new()
	action_card.name = "AiSparringActionCard"
	action_card.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#101829f2"), Color("#7968c799"), 10, 1))
	practice_layout.add_child(action_card)
	var action_margin := MarginContainer.new()
	for edge: String in ["left", "right"]:
		action_margin.add_theme_constant_override("margin_" + edge, 14)
	for edge: String in ["top", "bottom"]:
		action_margin.add_theme_constant_override("margin_" + edge, 10)
	action_card.add_child(action_margin)
	var action_layout := VBoxContainer.new()
	action_layout.add_theme_constant_override("separation", 8)
	action_margin.add_child(action_layout)
	var action_step := Label.new()
	action_step.name = "AiSparringReadyStep"
	hud._set_localized_control_property(action_step, "text", "ui.pvp.ai_sparring.step.ready")
	action_step.add_theme_font_size_override("font_size", 11)
	action_step.add_theme_color_override("font_color", Color("#b9aaff"))
	action_layout.add_child(action_step)
	var action_row := HBoxContainer.new()
	action_row.name = "AiSparringActionRow"
	action_row.add_theme_constant_override("separation", 14)
	action_layout.add_child(action_row)
	hud.pvp_ai_sparring_allow_spectators = CheckBox.new()
	hud.pvp_ai_sparring_allow_spectators.name = "AiSparringAllowSpectators"
	hud._set_localized_control_property(hud.pvp_ai_sparring_allow_spectators, "text", "ui.pvp.ai_sparring.live.opt_in")
	hud._set_localized_control_property(hud.pvp_ai_sparring_allow_spectators, "tooltip_text", "ui.pvp.ai_sparring.live.opt_in_hint")
	hud.pvp_ai_sparring_allow_spectators.custom_minimum_size = Vector2(0, 46)
	hud.pvp_ai_sparring_allow_spectators.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_allow_spectators.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.pvp_ai_sparring_allow_spectators.add_theme_font_size_override("font_size", 13)
	hud.pvp_ai_sparring_allow_spectators.add_theme_constant_override("h_separation", 12)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var selected := state in ["pressed", "hover_pressed"]
		var hovered := state in ["hover", "hover_pressed"]
		var fill := Color("#292346") if selected else Color("#0b1726")
		var border := Color("#ac96ef") if selected else Color("#456688")
		var style: StyleBoxFlat = hud._make_panel_style(fill.lightened(0.08) if hovered else fill, border, 7, 1)
		style.content_margin_left = 12
		style.content_margin_right = 12
		hud.pvp_ai_sparring_allow_spectators.add_theme_stylebox_override(state, style)
		hud.pvp_ai_sparring_allow_spectators.add_theme_color_override("font_" + ("color" if state == "normal" else state + "_color"), Color("#92a1b5") if state == "disabled" else Color("#f2efff"))
	hud.pvp_ai_sparring_allow_spectators.add_theme_stylebox_override("focus", hud._make_panel_style(Color.TRANSPARENT, Color("#f5df9a"), 7, 2))
	for state: String in ["unchecked", "checked", "unchecked_disabled", "checked_disabled"]:
		hud.pvp_ai_sparring_allow_spectators.add_theme_icon_override(state, hud._make_ai_sparring_favorite_checkbox_icon(state.begins_with("checked")))
	action_row.add_child(hud.pvp_ai_sparring_allow_spectators)
	hud.pvp_ai_sparring_start_button = Button.new()
	hud._set_localized_control_property(hud.pvp_ai_sparring_start_button, "text", "ui.pvp.ai_sparring.start")
	hud.pvp_ai_sparring_start_button.custom_minimum_size = Vector2(220, 46)
	hud.pvp_ai_sparring_start_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud.pvp_ai_sparring_start_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_ai_sparring_start_button.pressed.connect(hud._on_pvp_training_ai_start_pressed)
	action_row.add_child(hud.pvp_ai_sparring_start_button)

	var catalog_page := _create_pvp_ranked_tab_page("Team Catalog", 14)
	var live_page := _create_pvp_ranked_tab_page("Live Battles", 14)
	live_page.set_meta("i18n_tab_key", "ui.pvp.ai_sparring.live.title")
	hud.pvp_ai_sparring_tabs.add_child(live_page)
	var live_list := preload("res://scripts/ui/ai_sparring_live.gd").new()
	live_list.watch_blocked = Callable(hud, "_pvp_live_watch_blocked")
	live_list.watch_requested.connect(hud._start_pvp_battle_from_response)
	live_page.add_child(live_list)
	catalog_page.set_meta("i18n_tab_key", "ui.pvp.ai_sparring.tab.catalog")
	hud.pvp_ai_sparring_tabs.add_child(catalog_page)
	var catalog_layout := VBoxContainer.new()
	catalog_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catalog_layout.add_theme_constant_override("separation", 10)
	catalog_page.add_child(catalog_layout)
	var catalog_intro := Label.new()
	hud._set_localized_control_property(catalog_intro, "text", "ui.pvp.ai_sparring.catalog.intro")
	catalog_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	catalog_intro.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	catalog_layout.add_child(catalog_intro)
	var catalog_filter_row := HBoxContainer.new()
	catalog_filter_row.add_theme_constant_override("separation", 8)
	catalog_layout.add_child(catalog_filter_row)
	hud.pvp_ai_sparring_catalog_search = LineEdit.new()
	hud.pvp_ai_sparring_catalog_search.name = "AiSparringCatalogSearch"
	hud._set_localized_control_property(hud.pvp_ai_sparring_catalog_search, "placeholder_text", "ui.pvp.ai_sparring.catalog.search")
	hud.pvp_ai_sparring_catalog_search.custom_minimum_size = Vector2(280, 34)
	hud.pvp_ai_sparring_catalog_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_catalog_search.text_changed.connect(hud._on_ai_sparring_catalog_filter_changed)
	hud._apply_line_edit_style(hud.pvp_ai_sparring_catalog_search)
	catalog_filter_row.add_child(hud.pvp_ai_sparring_catalog_search)
	hud.pvp_ai_sparring_catalog_archetype = OptionButton.new()
	hud.pvp_ai_sparring_catalog_archetype.custom_minimum_size = Vector2(190, 34)
	hud.pvp_ai_sparring_catalog_archetype.fit_to_longest_item = false
	hud.pvp_ai_sparring_catalog_archetype.item_selected.connect(hud._on_ai_sparring_catalog_archetype_selected)
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_ai_sparring_catalog_archetype, true)
	catalog_filter_row.add_child(hud.pvp_ai_sparring_catalog_archetype)
	hud.pvp_ai_sparring_catalog_tier = OptionButton.new()
	hud.pvp_ai_sparring_catalog_tier.custom_minimum_size = Vector2(155, 34)
	hud.pvp_ai_sparring_catalog_tier.fit_to_longest_item = false
	hud.pvp_ai_sparring_catalog_tier.item_selected.connect(hud._on_ai_sparring_catalog_tier_selected)
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_ai_sparring_catalog_tier, true)
	catalog_filter_row.add_child(hud.pvp_ai_sparring_catalog_tier)
	hud.pvp_ai_sparring_catalog_status = Label.new()
	hud.pvp_ai_sparring_catalog_status.add_theme_font_size_override("font_size", 11)
	hud.pvp_ai_sparring_catalog_status.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	catalog_layout.add_child(hud.pvp_ai_sparring_catalog_status)
	var catalog_split := HSplitContainer.new()
	catalog_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catalog_split.split_offset = 285
	catalog_layout.add_child(catalog_split)
	var catalog_scroll := ScrollContainer.new()
	catalog_scroll.custom_minimum_size = Vector2(270, 0)
	catalog_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catalog_split.add_child(catalog_scroll)
	hud.pvp_ai_sparring_catalog_results = VBoxContainer.new()
	hud.pvp_ai_sparring_catalog_results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_catalog_results.add_theme_constant_override("separation", 7)
	catalog_scroll.add_child(hud.pvp_ai_sparring_catalog_results)
	var detail_panel := PanelContainer.new()
	detail_panel.custom_minimum_size = Vector2(510, 0)
	detail_panel.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#0d1726eb"), Color("#6f5fbaaa"), 10, 1))
	catalog_split.add_child(detail_panel)
	var detail_margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		detail_margin.add_theme_constant_override(side, 12)
	detail_panel.add_child(detail_margin)
	var detail_layout := VBoxContainer.new()
	detail_layout.add_theme_constant_override("separation", 8)
	detail_margin.add_child(detail_layout)
	hud.pvp_ai_sparring_catalog_detail_title = Label.new()
	hud._set_localized_control_property(hud.pvp_ai_sparring_catalog_detail_title, "text", "ui.pvp.ai_sparring.catalog.select_team")
	hud.pvp_ai_sparring_catalog_detail_title.add_theme_font_size_override("font_size", 18)
	hud.pvp_ai_sparring_catalog_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_layout.add_child(hud.pvp_ai_sparring_catalog_detail_title)
	hud.pvp_ai_sparring_catalog_detail_meta = Label.new()
	hud.pvp_ai_sparring_catalog_detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_ai_sparring_catalog_detail_meta.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	detail_layout.add_child(hud.pvp_ai_sparring_catalog_detail_meta)
	hud.pvp_ai_sparring_catalog_team_hint = Label.new()
	hud._set_localized_control_property(hud.pvp_ai_sparring_catalog_team_hint, "text", "ui.pvp.ai_sparring.catalog.choose_hint")
	hud.pvp_ai_sparring_catalog_team_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_ai_sparring_catalog_team_hint.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	detail_layout.add_child(hud.pvp_ai_sparring_catalog_team_hint)
	var team_sets_scroll := ScrollContainer.new()
	team_sets_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_sets_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	team_sets_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_layout.add_child(team_sets_scroll)
	hud.pvp_ai_sparring_catalog_team_grid = GridContainer.new()
	hud.pvp_ai_sparring_catalog_team_grid.columns = 3
	hud.pvp_ai_sparring_catalog_team_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_catalog_team_grid.add_theme_constant_override("h_separation", 7)
	hud.pvp_ai_sparring_catalog_team_grid.add_theme_constant_override("v_separation", 7)
	team_sets_scroll.add_child(hud.pvp_ai_sparring_catalog_team_grid)
	var catalog_actions := HBoxContainer.new()
	catalog_actions.add_theme_constant_override("separation", 8)
	detail_layout.add_child(catalog_actions)
	hud.pvp_ai_sparring_catalog_use_player_button = Button.new()
	hud._set_localized_control_property(hud.pvp_ai_sparring_catalog_use_player_button, "text", "ui.pvp.ai_sparring.catalog.use_player")
	hud.pvp_ai_sparring_catalog_use_player_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_catalog_use_player_button.disabled = true
	hud.pvp_ai_sparring_catalog_use_player_button.pressed.connect(hud._on_ai_sparring_catalog_use_player_pressed)
	hud._apply_button_style(hud.pvp_ai_sparring_catalog_use_player_button)
	catalog_actions.add_child(hud.pvp_ai_sparring_catalog_use_player_button)
	hud.pvp_ai_sparring_catalog_use_opponent_button = Button.new()
	hud._set_localized_control_property(hud.pvp_ai_sparring_catalog_use_opponent_button, "text", "ui.pvp.ai_sparring.catalog.use_opponent")
	hud.pvp_ai_sparring_catalog_use_opponent_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_catalog_use_opponent_button.disabled = true
	hud.pvp_ai_sparring_catalog_use_opponent_button.pressed.connect(hud._on_ai_sparring_catalog_use_opponent_pressed)
	hud._apply_button_style(hud.pvp_ai_sparring_catalog_use_opponent_button)
	catalog_actions.add_child(hud.pvp_ai_sparring_catalog_use_opponent_button)
	hud.pvp_ai_sparring_catalog_export_button = Button.new()
	hud._set_localized_control_property(hud.pvp_ai_sparring_catalog_export_button, "text", "ui.pvp.ai_sparring.catalog.export")
	hud.pvp_ai_sparring_catalog_export_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_catalog_export_button.disabled = true
	hud.pvp_ai_sparring_catalog_export_button.pressed.connect(hud._on_ai_sparring_catalog_export_pressed)
	hud._apply_button_style(hud.pvp_ai_sparring_catalog_export_button)
	catalog_actions.add_child(hud.pvp_ai_sparring_catalog_export_button)

	var history_page := _create_pvp_ranked_tab_page("Match History", 14)
	history_page.set_meta("i18n_tab_key", "ui.pvp.ai_sparring.tab.history")
	hud.pvp_ai_sparring_tabs.add_child(history_page)
	var history_layout := VBoxContainer.new()
	history_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	history_layout.add_theme_constant_override("separation", 10)
	history_page.add_child(history_layout)

	var history_header := HBoxContainer.new()
	history_header.add_theme_constant_override("separation", 8)
	history_layout.add_child(history_header)
	hud.pvp_ai_sparring_history_status = Label.new()
	hud._set_localized_control_property(
		hud.pvp_ai_sparring_history_status,
		"text",
		"ui.pvp.ai_sparring.history.recent"
	)
	hud.pvp_ai_sparring_history_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_history_status.add_theme_color_override("font_color", hud.UI_TEXT)
	history_header.add_child(hud.pvp_ai_sparring_history_status)
	hud.pvp_ai_sparring_history_refresh_button = Button.new()
	hud._set_localized_control_property(
		hud.pvp_ai_sparring_history_refresh_button,
		"text",
		"ui.pvp.bans.refresh"
	)
	hud.pvp_ai_sparring_history_refresh_button.custom_minimum_size = Vector2(92, 32)
	hud.pvp_ai_sparring_history_refresh_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_ai_sparring_history_refresh_button.pressed.connect(
		hud._on_pvp_ai_sparring_history_refresh_pressed
	)
	hud._apply_button_style(hud.pvp_ai_sparring_history_refresh_button)
	history_header.add_child(hud.pvp_ai_sparring_history_refresh_button)
	hud.pvp_ai_sparring_history_clear_button = Button.new()
	hud._set_localized_control_property(
		hud.pvp_ai_sparring_history_clear_button,
		"text",
		"ui.pvp.ai_sparring.history.clear"
	)
	hud.pvp_ai_sparring_history_clear_button.custom_minimum_size = Vector2(118, 32)
	hud.pvp_ai_sparring_history_clear_button.focus_mode = Control.FOCUS_NONE
	hud.pvp_ai_sparring_history_clear_button.disabled = true
	hud.pvp_ai_sparring_history_clear_button.pressed.connect(
		hud._on_pvp_ai_sparring_history_clear_pressed
	)
	hud._apply_button_style(hud.pvp_ai_sparring_history_clear_button, "danger")
	history_header.add_child(hud.pvp_ai_sparring_history_clear_button)

	var history_scroll := ScrollContainer.new()
	history_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	history_layout.add_child(history_scroll)
	hud.pvp_ai_sparring_history_list = VBoxContainer.new()
	hud.pvp_ai_sparring_history_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_history_list.add_theme_constant_override("separation", 8)
	history_scroll.add_child(hud.pvp_ai_sparring_history_list)

	var about_page := _create_pvp_ranked_tab_page("About", 14)
	about_page.set_meta("i18n_tab_key", "ui.pvp.ai_sparring.tab.about")
	hud.pvp_ai_sparring_tabs.add_child(about_page)
	var about_scroll := ScrollContainer.new()
	about_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	about_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	about_page.add_child(about_scroll)
	var about_layout := VBoxContainer.new()
	about_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about_layout.add_theme_constant_override("separation", 18)
	about_scroll.add_child(about_layout)
	for bot_id: String in ["ai4", "ai5"]:
		var accent := Color("#87d5ec") if bot_id == "ai4" else Color("#efd080")
		var card := PanelContainer.new()
		card.name = "AiSparringAboutCard_" + bot_id
		card.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#111c2e"), accent.darkened(0.4), 12, 1))
		about_layout.add_child(card)
		var margin := MarginContainer.new()
		margin.name = "CardPadding"
		for edge: String in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + edge, 18)
		card.add_child(margin)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		margin.add_child(row)
		var bot_portrait_frame := PanelContainer.new()
		bot_portrait_frame.custom_minimum_size = Vector2(96, 116)
		bot_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		bot_portrait_frame.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#091321"), accent.darkened(0.55), 10, 1))
		row.add_child(bot_portrait_frame)
		var bot_portrait_center := CenterContainer.new()
		bot_portrait_frame.add_child(bot_portrait_center)
		var bot_portrait := TextureRect.new()
		bot_portrait.name = "AiSparringAboutPortrait_" + bot_id
		bot_portrait.custom_minimum_size = Vector2(88, 104)
		bot_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bot_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bot_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bot_portrait.texture = load("res://assets/sprites/trainer_cards/showdown/scientist-gen7.png" if bot_id == "ai4" else "res://assets/sprites/trainer_cards/showdown/veteran-gen7.png") as Texture2D
		bot_portrait_center.add_child(bot_portrait)
		var content := VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 10)
		row.add_child(content)
		var bot_title := Label.new()
		bot_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bot_title.add_theme_font_size_override("font_size", 22)
		bot_title.add_theme_color_override("font_color", accent)
		hud._set_localized_control_property(bot_title, "text", "ui.pvp.training.ai.mode_ai4" if bot_id == "ai4" else "ui.pvp.training.ai.mode_active")
		content.add_child(bot_title)
		var tagline := Label.new()
		tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tagline.add_theme_color_override("font_color", Color("#c4cfdf"))
		hud._set_localized_control_property(tagline, "text", "ui.pvp.ai_sparring.about.scholar_tagline" if bot_id == "ai4" else "ui.pvp.ai_sparring.about.grandmaster_tagline")
		content.add_child(tagline)
		var divider := HSeparator.new()
		divider.modulate = Color(1, 1, 1, 0.3)
		content.add_child(divider)
		if bot_id == "ai4":
			var scholar_description := Label.new()
			scholar_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			scholar_description.add_theme_constant_override("line_spacing", 4)
			hud._set_localized_control_property(scholar_description, "text", "ui.pvp.ai_sparring.about.scholar")
			content.add_child(scholar_description)
			var scholar_version := Label.new()
			scholar_version.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			scholar_version.name = "AiSparringVersion_ai4"
			scholar_version.add_theme_font_size_override("font_size", 13)
			content.add_child(scholar_version)
			hud.pvp_ai_sparring_about_versions["ai4"] = scholar_version
			continue
		var grandmaster_description := Label.new()
		grandmaster_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grandmaster_description.add_theme_color_override("font_color", Color("#a8b8cc"))
		hud._set_localized_control_property(grandmaster_description, "text", "ui.pvp.ai_sparring.about.grandmaster")
		content.add_child(grandmaster_description)
		var difficulty_list := VBoxContainer.new()
		difficulty_list.name = "AiSparringDifficultyCards"
		difficulty_list.add_theme_constant_override("separation", 12)
		content.add_child(difficulty_list)
		for mode_id: String in ["intermediate", "ai5", "nightmare"]:
			var mode_accent := Color("#7fc8e8")
			match mode_id:
				"ai5": mode_accent = Color("#efd080")
				"nightmare": mode_accent = Color("#b490f4")
			var difficulty_card := PanelContainer.new()
			difficulty_card.name = "AiSparringDifficultyCard_" + mode_id
			difficulty_card.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#0b1525"), mode_accent.darkened(0.45), 9, 1))
			difficulty_list.add_child(difficulty_card)
			var difficulty_margin := MarginContainer.new()
			for edge: String in ["left", "right", "top", "bottom"]:
				difficulty_margin.add_theme_constant_override("margin_" + edge, 14)
			difficulty_card.add_child(difficulty_margin)
			var difficulty_content := VBoxContainer.new()
			difficulty_content.add_theme_constant_override("separation", 8)
			difficulty_margin.add_child(difficulty_content)
			var difficulty_header := HBoxContainer.new()
			difficulty_header.add_theme_constant_override("separation", 12)
			difficulty_content.add_child(difficulty_header)
			var difficulty_mode: String = "active" if mode_id == "ai5" else mode_id
			var difficulty_title := Label.new()
			difficulty_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			difficulty_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			difficulty_title.add_theme_font_size_override("font_size", 19)
			difficulty_title.add_theme_color_override("font_color", mode_accent)
			hud._set_localized_control_property(difficulty_title, "text", "ui.pvp.training.ai.difficulty_" + difficulty_mode)
			difficulty_header.add_child(difficulty_title)
			var rank_badge := PanelContainer.new()
			rank_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rank_badge.add_theme_stylebox_override("panel", hud._make_panel_style(mode_accent.darkened(0.72), mode_accent.darkened(0.25), 12, 1))
			difficulty_header.add_child(rank_badge)
			var rank_margin := MarginContainer.new()
			rank_margin.add_theme_constant_override("margin_left", 9)
			rank_margin.add_theme_constant_override("margin_right", 9)
			rank_margin.add_theme_constant_override("margin_top", 4)
			rank_margin.add_theme_constant_override("margin_bottom", 4)
			rank_badge.add_child(rank_margin)
			var rank_label := Label.new()
			rank_label.add_theme_font_size_override("font_size", 12)
			rank_label.add_theme_color_override("font_color", mode_accent.lightened(0.16))
			hud._set_localized_control_property(rank_label, "text", "ui.pvp.ai_sparring.about.rank_" + mode_id)
			rank_margin.add_child(rank_label)
			if mode_id in ["intermediate", "ai5"]:
				var recommendation := Label.new()
				recommendation.name = "AiSparringRecommendation_" + mode_id
				recommendation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				recommendation.add_theme_font_size_override("font_size", 13)
				recommendation.add_theme_color_override("font_color", mode_accent.lightened(0.16))
				hud._set_localized_control_property(
					recommendation,
					"text",
					"ui.pvp.ai_sparring.about.recommendation_" + mode_id
				)
				difficulty_content.add_child(recommendation)
			var difficulty_description := Label.new()
			difficulty_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			difficulty_description.add_theme_constant_override("line_spacing", 3)
			hud._set_localized_control_property(difficulty_description, "text", "ui.pvp.ai_sparring.about.difficulty_" + mode_id)
			difficulty_content.add_child(difficulty_description)
			var bot_version := Label.new()
			bot_version.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bot_version.name = "AiSparringVersion_" + mode_id
			bot_version.add_theme_font_size_override("font_size", 13)
			difficulty_content.add_child(bot_version)
			hud.pvp_ai_sparring_about_versions[mode_id] = bot_version
	var about_note := Label.new()
	about_note.add_theme_color_override("font_color", Color("#a8b8cc"))
	about_note.add_theme_font_size_override("font_size", 13)
	about_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._set_localized_control_property(about_note, "text", "ui.pvp.ai_sparring.about.note")
	about_layout.add_child(about_note)
	hud._refresh_ai_sparring_about()
	hud.pvp_ai_sparring_tabs.current_tab = 0
	hud.pvp_ai_sparring_tabs.add_child(_create_ai_sparring_stats_page())
	return page


func _create_ai_sparring_stats_page() -> MarginContainer:
	var page := _create_pvp_ranked_tab_page("Statistics", 14)
	page.set_meta("i18n_tab_key", "ui.pvp.ai_sparring.tab.statistics")
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	page.add_child(layout)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	layout.add_child(header)
	hud.pvp_ai_sparring_stats_status = Label.new()
	hud.pvp_ai_sparring_stats_status.add_theme_font_size_override("font_size", 16)
	hud.pvp_ai_sparring_stats_status.add_theme_color_override("font_color", Color("#c4cfdf"))
	hud.pvp_ai_sparring_stats_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_ai_sparring_stats_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(hud.pvp_ai_sparring_stats_status)
	var refresh := Button.new()
	refresh.custom_minimum_size = Vector2(110, 38)
	refresh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._set_localized_control_property(refresh, "text", "ui.pvp.bans.refresh")
	hud._apply_button_style(refresh)
	refresh.pressed.connect(hud._load_ai_sparring_stats)
	header.add_child(refresh)
	var scope_note := Label.new()
	scope_note.name = "AiSparringStatisticsScope"
	scope_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scope_note.add_theme_font_size_override("font_size", 14)
	scope_note.add_theme_color_override("font_color", Color("#efd080"))
	hud._set_localized_control_property(scope_note, "text", "ui.pvp.ai_sparring.stats.scope")
	layout.add_child(scope_note)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	hud.pvp_ai_sparring_stats_list = VBoxContainer.new()
	hud.pvp_ai_sparring_stats_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ai_sparring_stats_list.add_theme_constant_override("separation", 18)
	scroll.add_child(hud.pvp_ai_sparring_stats_list)
	hud._render_ai_sparring_stats()
	return page


func _create_pvp_ranked_rewards_content() -> TabContainer:
	hud.pvp_ranked_rewards_activation_notes.clear()
	hud.pvp_ranked_battle_reward_status_labels.clear()
	hud.pvp_ranked_battle_reward_detail_labels.clear()
	hud.pvp_ranked_battle_reward_win_value_labels.clear()
	hud.pvp_ranked_battle_reward_loss_value_labels.clear()
	hud.pvp_ranked_rewards_tabs = TabContainer.new()
	hud.pvp_ranked_rewards_tabs.name = "RankedRewardsTabs"
	hud.pvp_ranked_rewards_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.pvp_ranked_rewards_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud.pvp_ranked_rewards_tabs.add_theme_font_size_override("font_size", 12)
	hud._apply_pvp_ranked_subtabs_style(hud.pvp_ranked_rewards_tabs)

	var overview_tab_page := _create_pvp_ranked_tab_page("Overview", 8)
	hud.pvp_ranked_rewards_tabs.add_child(overview_tab_page)
	overview_tab_page.add_child(_create_pvp_ranked_rewards_overview_content())

	var battle_tab_page := _create_pvp_ranked_tab_page("Battle Rewards", 8)
	hud.pvp_ranked_rewards_tabs.add_child(battle_tab_page)
	battle_tab_page.add_child(
		_create_pvp_ranked_reward_detail_content(
			_create_pvp_reward_preview_card(
				"RankedBattleRewardDetailCard",
				"ui.pvp.rewards.battle.title",
				"ui.pvp.rewards.status_planned",
				"ui.pvp.rewards.battle.detail",
				Color("#58c8ef"),
				[
					{"label_key": "ui.pvp.rewards.battle.win", "value_key": "ui.pvp.rewards.battle.win_value"},
					{"label_key": "ui.pvp.rewards.battle.loss", "value_key": "ui.pvp.rewards.battle.loss_value"},
				]
			)
		)
	)

	var placements_tab_page := _create_pvp_ranked_tab_page("Placements", 8)
	hud.pvp_ranked_rewards_tabs.add_child(placements_tab_page)
	placements_tab_page.add_child(
		_create_pvp_ranked_reward_detail_content(
			_create_pvp_reward_preview_card(
				"RankedPlacementRewardDetailCard",
				"ui.pvp.rewards.placements.title",
				"ui.pvp.rewards.status_inactive_short",
				"ui.pvp.rewards.placements.detail",
				Color("#bd8eff")
			)
		)
	)

	var objectives_filter_row := HBoxContainer.new()
	objectives_filter_row.name = "RankedObjectivesFilterRow"
	objectives_filter_row.add_theme_constant_override("separation", 8)
	var objectives_filter_label := Label.new()
	hud._set_localized_control_property(objectives_filter_label, "text", "ui.pvp.rewards.objectives.filter")
	objectives_filter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	objectives_filter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	objectives_filter_label.add_theme_font_size_override("font_size", 11)
	objectives_filter_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	objectives_filter_row.add_child(objectives_filter_label)
	hud.pvp_ranked_objectives_filter = OptionButton.new()
	hud.pvp_ranked_objectives_filter.name = "RankedObjectivesFilter"
	hud.pvp_ranked_objectives_filter.custom_minimum_size = Vector2(150, 34)
	hud.pvp_ranked_objectives_filter.focus_mode = Control.FOCUS_NONE
	for filter_key: String in [
		"ui.pvp.rewards.objectives.filter.daily",
		"ui.pvp.rewards.objectives.filter.weekly",
		"ui.pvp.rewards.objectives.filter.seasonal",
	]:
		hud.pvp_ranked_objectives_filter.add_item(LocalizationManager.text(filter_key))
		hud.pvp_ranked_objectives_filter.set_item_metadata(hud.pvp_ranked_objectives_filter.item_count - 1, filter_key)
	hud._apply_pvp_ranked_dropdown_style(hud.pvp_ranked_objectives_filter, true)
	objectives_filter_row.add_child(hud.pvp_ranked_objectives_filter)

	var objectives_tab_page := _create_pvp_ranked_tab_page("Objectives", 8)
	hud.pvp_ranked_rewards_tabs.add_child(objectives_tab_page)
	objectives_tab_page.add_child(
		_create_pvp_ranked_reward_detail_content(
			_create_pvp_reward_preview_card(
				"RankedObjectivesRewardDetailCard",
				"ui.pvp.rewards.objectives.title",
				"ui.pvp.rewards.objectives.empty",
				"ui.pvp.rewards.objectives.detail",
				Color("#6fd39a")
			),
			objectives_filter_row
		)
	)

	var season_tab_page := _create_pvp_ranked_tab_page("Season", 8)
	hud.pvp_ranked_rewards_tabs.add_child(season_tab_page)
	season_tab_page.add_child(
		_create_pvp_ranked_reward_detail_content(
			_create_pvp_reward_preview_card(
				"RankedSeasonRewardDetailCard",
				"ui.pvp.rewards.season.title",
				"ui.pvp.rewards.season.unconfigured",
				"ui.pvp.rewards.season.detail",
				Color("#efbd58")
			)
		)
	)
	return hud.pvp_ranked_rewards_tabs


func _create_pvp_ranked_rewards_overview_content() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "RankedRewardsScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(margin)

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)

	var overview := PanelContainer.new()
	overview.name = "RankedRewardsOverview"
	overview.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(Color("#0a1b2bea"), Color("#d3a84fcc"), 12, 1)
	)
	layout.add_child(overview)

	var overview_margin := MarginContainer.new()
	overview_margin.add_theme_constant_override("margin_left", 16)
	overview_margin.add_theme_constant_override("margin_top", 14)
	overview_margin.add_theme_constant_override("margin_right", 16)
	overview_margin.add_theme_constant_override("margin_bottom", 14)
	overview.add_child(overview_margin)

	var overview_row := HBoxContainer.new()
	overview_row.add_theme_constant_override("separation", 14)
	overview_margin.add_child(overview_row)

	var overview_copy := VBoxContainer.new()
	overview_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview_copy.add_theme_constant_override("separation", 4)
	overview_row.add_child(overview_copy)

	var title := Label.new()
	hud._set_localized_control_property(title, "text", "ui.pvp.rewards.title")
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color("#f3e1a5"))
	overview_copy.add_child(title)

	hud.pvp_ranked_rewards_intro_label = Label.new()
	hud._set_localized_control_property(hud.pvp_ranked_rewards_intro_label, "text", "ui.pvp.rewards.intro")
	hud.pvp_ranked_rewards_intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.pvp_ranked_rewards_intro_label.add_theme_font_size_override("font_size", 12)
	hud.pvp_ranked_rewards_intro_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	overview_copy.add_child(hud.pvp_ranked_rewards_intro_label)

	var status_panel := PanelContainer.new()
	status_panel.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(Color("#3a2b12dd"), Color("#d3a84f"), 8, 1)
	)
	overview_row.add_child(status_panel)

	var status_margin := MarginContainer.new()
	status_margin.add_theme_constant_override("margin_left", 10)
	status_margin.add_theme_constant_override("margin_top", 6)
	status_margin.add_theme_constant_override("margin_right", 10)
	status_margin.add_theme_constant_override("margin_bottom", 6)
	status_panel.add_child(status_margin)

	hud.pvp_ranked_rewards_status_label = Label.new()
	hud.pvp_ranked_rewards_status_label.name = "RankedRewardsStatus"
	hud._set_localized_control_property(hud.pvp_ranked_rewards_status_label, "text", "ui.pvp.rewards.status_inactive")
	hud.pvp_ranked_rewards_status_label.add_theme_font_size_override("font_size", 10)
	hud.pvp_ranked_rewards_status_label.add_theme_color_override("font_color", Color("#f4d47b"))
	status_margin.add_child(hud.pvp_ranked_rewards_status_label)

	var cards := GridContainer.new()
	cards.name = "RankedRewardsCards"
	cards.columns = 2
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", 12)
	cards.add_theme_constant_override("v_separation", 12)
	layout.add_child(cards)

	cards.add_child(
		_create_pvp_reward_preview_card(
			"RankedBattleRewardCard",
			"ui.pvp.rewards.battle.title",
			"ui.pvp.rewards.status_planned",
			"ui.pvp.rewards.battle.detail",
			Color("#58c8ef"),
			[
				{"label_key": "ui.pvp.rewards.battle.win", "value_key": "ui.pvp.rewards.battle.win_value"},
				{"label_key": "ui.pvp.rewards.battle.loss", "value_key": "ui.pvp.rewards.battle.loss_value"},
			]
		)
	)
	cards.add_child(
		_create_pvp_reward_preview_card(
			"RankedPlacementRewardCard",
			"ui.pvp.rewards.placements.title",
			"ui.pvp.rewards.status_inactive_short",
			"ui.pvp.rewards.placements.detail",
			Color("#bd8eff")
		)
	)
	cards.add_child(
		_create_pvp_reward_preview_card(
			"RankedObjectivesRewardCard",
			"ui.pvp.rewards.objectives.title",
			"ui.pvp.rewards.objectives.empty",
			"ui.pvp.rewards.objectives.detail",
			Color("#6fd39a")
		)
	)
	cards.add_child(
		_create_pvp_reward_preview_card(
			"RankedSeasonRewardCard",
			"ui.pvp.rewards.season.title",
			"ui.pvp.rewards.season.unconfigured",
			"ui.pvp.rewards.season.detail",
			Color("#efbd58")
		)
	)

	var activation_note := Label.new()
	hud._set_localized_control_property(activation_note, "text", "ui.pvp.rewards.activation_note")
	activation_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	activation_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	activation_note.add_theme_font_size_override("font_size", 11)
	activation_note.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	layout.add_child(activation_note)
	hud.pvp_ranked_rewards_activation_notes.append(activation_note)
	return scroll


func _create_pvp_ranked_reward_detail_content(
	card: PanelContainer,
	leading_control: Control = null
) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(margin)

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)
	if leading_control != null:
		layout.add_child(leading_control)
	layout.add_child(card)

	var activation_note := Label.new()
	hud._set_localized_control_property(activation_note, "text", "ui.pvp.rewards.activation_note")
	activation_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	activation_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	activation_note.add_theme_font_size_override("font_size", 11)
	activation_note.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	layout.add_child(activation_note)
	hud.pvp_ranked_rewards_activation_notes.append(activation_note)
	return scroll


func _create_pvp_reward_preview_card(
	card_name: String,
	title_key: String,
	status_key: String,
	detail_key: String,
	accent: Color,
	metrics: Array = []
) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = card_name
	card.custom_minimum_size = Vector2(0, 164)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		hud._make_panel_style(hud.UI_SURFACE_RAISED, Color(accent, 0.72), 11, 1)
	)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	card.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	margin.add_child(layout)

	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	layout.add_child(heading)

	var title := Label.new()
	hud._set_localized_control_property(title, "text", title_key)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", hud.UI_TEXT)
	heading.add_child(title)

	var status := Label.new()
	hud._set_localized_control_property(status, "text", status_key)
	status.add_theme_font_size_override("font_size", 9)
	status.add_theme_color_override("font_color", accent)
	heading.add_child(status)
	var is_battle_reward_card := card_name.begins_with("RankedBattleReward")
	if is_battle_reward_card:
		hud.pvp_ranked_battle_reward_status_labels.append(status)

	if not metrics.is_empty():
		var metrics_row := HBoxContainer.new()
		metrics_row.add_theme_constant_override("separation", 8)
		layout.add_child(metrics_row)
		for metric_value: Variant in metrics:
			var metric := metric_value as Dictionary
			var metric_panel := PanelContainer.new()
			metric_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			metric_panel.add_theme_stylebox_override(
				"panel",
				hud._make_panel_style(hud.UI_SURFACE_INSET, Color(accent, 0.34), 8, 1)
			)
			metrics_row.add_child(metric_panel)

			var metric_margin := MarginContainer.new()
			metric_margin.add_theme_constant_override("margin_left", 6)
			metric_margin.add_theme_constant_override("margin_top", 5)
			metric_margin.add_theme_constant_override("margin_right", 6)
			metric_margin.add_theme_constant_override("margin_bottom", 5)
			metric_panel.add_child(metric_margin)

			var metric_layout := VBoxContainer.new()
			metric_layout.alignment = BoxContainer.ALIGNMENT_CENTER
			metric_layout.add_theme_constant_override("separation", 1)
			metric_margin.add_child(metric_layout)

			var metric_label := Label.new()
			hud._set_localized_control_property(metric_label, "text", str(metric.get("label_key", "")))
			metric_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			metric_label.add_theme_font_size_override("font_size", 9)
			metric_label.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
			metric_layout.add_child(metric_label)

			var metric_value_label := Label.new()
			hud._set_localized_control_property(metric_value_label, "text", str(metric.get("value_key", "")))
			metric_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			metric_value_label.add_theme_font_size_override("font_size", 15)
			metric_value_label.add_theme_color_override("font_color", accent)
			metric_layout.add_child(metric_value_label)
			if is_battle_reward_card:
				var metric_label_key := str(metric.get("label_key", ""))
				if metric_label_key == "ui.pvp.rewards.battle.win":
					hud.pvp_ranked_battle_reward_win_value_labels.append(metric_value_label)
				elif metric_label_key == "ui.pvp.rewards.battle.loss":
					hud.pvp_ranked_battle_reward_loss_value_labels.append(metric_value_label)

	var detail := Label.new()
	hud._set_localized_control_property(detail, "text", detail_key)
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 11)
	detail.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	layout.add_child(detail)
	if is_battle_reward_card:
		hud.pvp_ranked_battle_reward_detail_labels.append(detail)
	return card


func _create_pvp_ranked_tab_page(tab_name: String, top_margin: int = 12) -> MarginContainer:
	var page := MarginContainer.new()
	page.name = tab_name
	var tab_key: String = hud._pvp_tab_key(tab_name)
	if tab_key != "":
		page.set_meta("i18n_tab_key", tab_key)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("margin_top", top_margin)
	return page


func _create_pvp_ruleset_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#07111ee8"), Color("#8aa0b8aa"), 6, 1))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)

	var title := Label.new()
	hud._set_localized_control_property(title, "text", "ui.pvp.rules.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#f5df9a"))
	layout.add_child(title)

	var rules: Array[Dictionary] = [
		{"title": "ui.pvp.rules.format.title", "body": "ui.pvp.rules.format.body"},
		{"title": "ui.pvp.rules.species.title", "body": "ui.pvp.rules.species.body"},
		{"title": "ui.pvp.rules.ohko.title", "body": "ui.pvp.rules.ohko.body"},
		{"title": "ui.pvp.rules.evasion.title", "body": "ui.pvp.rules.evasion.body"},
		{"title": "ui.pvp.rules.timers.title", "body": "ui.pvp.rules.timers.body"},
		{"title": "ui.pvp.rules.disconnects.title", "body": "ui.pvp.rules.disconnects.body"},
	]
	for rule: Dictionary in rules:
		layout.add_child(_create_pvp_ruleset_row(str(rule["title"]), str(rule["body"])))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)

	return panel

func _create_pvp_ruleset_row(title_text: String, body_text: String) -> Control:
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#111926bb"), Color("#c7ced9aa"), 4, 1))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	row.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 2)
	margin.add_child(layout)

	var title := Label.new()
	if LocalizationManager.has_key(title_text, LocalizationManager.DEFAULT_LOCALE):
		hud._set_localized_control_property(title, "text", title_text)
	else:
		title.text = title_text
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("#cfe8ff"))
	layout.add_child(title)

	var body := Label.new()
	if LocalizationManager.has_key(body_text, LocalizationManager.DEFAULT_LOCALE):
		hud._set_localized_control_property(body, "text", body_text)
	else:
		body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", hud.UI_TEXT)
	layout.add_child(body)

	return row

func _create_pvp_section_title(title_text: String) -> Label:
	var label := Label.new()
	if LocalizationManager.has_key(title_text, LocalizationManager.DEFAULT_LOCALE):
		hud._set_localized_control_property(label, "text", title_text)
	else:
		label.text = title_text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#f5df9a"))
	return label

func _create_pvp_info_row(title_text: String, body_text: String) -> Control:
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#111926bb"), Color("#506982aa"), 4, 1))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	row.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 2)
	margin.add_child(layout)

	var title := Label.new()
	if LocalizationManager.has_key(title_text, LocalizationManager.DEFAULT_LOCALE):
		hud._set_localized_control_property(title, "text", title_text)
	else:
		title.text = title_text
	title.add_theme_color_override("font_color", Color("#cfe8ff"))
	layout.add_child(title)

	var body := Label.new()
	if LocalizationManager.has_key(body_text, LocalizationManager.DEFAULT_LOCALE):
		hud._set_localized_control_property(body, "text", body_text)
	else:
		body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", hud.UI_MUTED_TEXT)
	layout.add_child(body)
	return row

func _create_pvp_tournaments_placeholder() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", hud._make_panel_style(Color("#07111ee8"), Color("#8aa0b8aa"), 6, 1))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)

	layout.add_child(_create_pvp_section_title("ui.pvp.mode.tournaments"))
	layout.add_child(_create_pvp_info_row("ui.pvp.tournaments.status", "ui.pvp.tournaments.status_body"))
	layout.add_child(_create_pvp_info_row("ui.pvp.tournaments.foundation", "ui.pvp.tournaments.foundation_body"))
	layout.add_child(_create_pvp_info_row("ui.pvp.tournaments.next", "ui.pvp.tournaments.next_body"))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	return panel

func _create_pvp_leaderboard_header_label(text: String, width: float, alignment: HorizontalAlignment, expand: bool = false) -> Label:
	var label: Label = hud._create_pvp_leaderboard_value_label(text, width, alignment, hud.UI_MUTED_TEXT, expand)
	if LocalizationManager.has_key(text, LocalizationManager.DEFAULT_LOCALE):
		hud._set_localized_control_property(label, "text", text)
	label.add_theme_font_size_override("font_size", 10)
	return label
