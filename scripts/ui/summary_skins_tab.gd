extends VBoxContainer
## Card-local preview. Clicking a locked row still shows its art.
const Session = preload("res://scripts/ui/summary_skin_session.gd")
const Catalog = preload("res://scripts/services/pokemon_skin_catalog.gd")
const ACCENT := Color("#69e4cd")
const MUTED := Color("#a5b8d2")
const PREFIX := "ui.pokemon_summary.skins."

signal preview_changed(skin_id: String)
signal change_requested(skin_id: String)

var session: Session
var pokemon: Pokemon
var selected := ""
var rows := {}
var frames_by_id := {}
var walkers := HBoxContainer.new()
var action := Button.new()


func setup(state: Session, subject: Pokemon, selection: String) -> void:
	session = state
	pokemon = subject
	selected = selection
	name = "SummarySkins"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	var skins := Catalog.for_species(pokemon.species)
	var header := HBoxContainer.new()
	add_child(header)
	var heading := "original" if skins.is_empty() else str(Catalog.SKINS[skins[0]].get("collection", "collection"))
	header.add_child(_label(heading, ACCENT))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	_add_choice(list, "", PREFIX + "original")
	for id in skins:
		_add_choice(list, id, Catalog.SKINS[id].name_key)
	if skins.is_empty():
		list.add_child(_label("empty", MUTED))
	if not skins.is_empty():
		add_child(_label("hint", MUTED))
	add_child(_label("directions", MUTED))
	walkers.name = "Walkers"
	walkers.alignment = BoxContainer.ALIGNMENT_CENTER
	walkers.add_theme_constant_override("separation", 8)
	walkers.custom_minimum_size.y = 64
	add_child(walkers)
	action.name = "SkinAction"
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action.custom_minimum_size.y = 31
	action.focus_mode = Control.FOCUS_NONE
	action.add_theme_font_size_override("font_size", 12)
	action.add_theme_color_override("font_color", Color("#07191f"))
	action.add_theme_color_override("font_hover_color", Color("#07191f"))
	action.add_theme_color_override("font_disabled_color", MUTED)
	action.add_theme_stylebox_override("normal", _style(ACCENT, ACCENT))
	action.add_theme_stylebox_override("hover", _style(ACCENT.lightened(0.2), ACCENT))
	action.add_theme_stylebox_override("disabled", _style(Color("#101c2a"), Color("#253345")))
	action.pressed.connect(_on_action)
	add_child(action)
	session.changed.connect(_refresh_status)
	_refresh_status()
	_refresh_followers()


func _label(key: String, color: Color) -> Label:
	var label := Label.new()
	label.text = LocalizationManager.text(PREFIX + key)
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _style(bg: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


func _add_choice(list: VBoxContainer, id: String, key: String) -> void:
	var button := Button.new()
	button.name = id if not id.is_empty() else "original"
	button.text = LocalizationManager.text(key)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var frames := Catalog.follower_frames(pokemon, id)
	frames_by_id[id] = frames
	if frames != null and frames.has_animation("walk_down"):
		button.icon = frames.get_frame_texture("walk_down", 0)
		button.add_theme_constant_override("icon_max_width", 32)
		button.add_theme_constant_override("h_separation", 6)
		button.add_theme_color_override("icon_normal_color", Color.WHITE)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 38
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_stylebox_override("hover", _style(Color("#152b3c"), ACCENT))
	button.pressed.connect(select_skin.bind(id))
	var status := _label("equipped", MUTED)
	status.name = "Status"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.offset_right = -10
	button.tooltip_text = button.text
	list.add_child(button)
	rows[id] = button


func _refresh_status() -> void:
	var equipped := session.equipped(pokemon)
	for id: String in rows:
		var button: Button = rows[id]
		var status := button.get_node("Status") as Label
		var active := selected == id
		button.add_theme_stylebox_override("normal", _style(
			Color("#10303a") if active else Color("#0e1725"),
			ACCENT if active else Color("#29384b")))
		var key := "equipped" if id == equipped else "owned" if session.available(id) else "locked"
		status.text = LocalizationManager.text(PREFIX + key) if id != "" or equipped == "" else ""
		if key == "owned":
			status.text += " ×%d" % session.quantities[id]
		status.add_theme_color_override("font_color", ACCENT if id == equipped else MUTED)
	var key := "equip"
	if selected.is_empty() or selected == equipped:
		key = "remove" if not equipped.is_empty() else "equipped"
	elif not session.available(selected):
		key = "locked"
	if session.pending:
		key = "pending"
	action.disabled = not session.can_change(pokemon, "" if key == "remove" else selected)
	action.text = LocalizationManager.text(PREFIX + key)


func _refresh_followers() -> void:
	for child in walkers.get_children():
		walkers.remove_child(child)
		child.queue_free()
	var frames: SpriteFrames = frames_by_id[selected]
	if not frames:
		walkers.add_child(_label("missing", MUTED))
		return
	for direction in ["down", "left", "right", "up"]:
		var cell := Panel.new()
		cell.custom_minimum_size = Vector2(64, 64)
		cell.add_theme_stylebox_override("panel", _style(Color("#112237"), Color("#243951")))
		walkers.add_child(cell)
		var sprite := AnimatedSprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.sprite_frames = frames
		sprite.position = Vector2(32, 32)
		cell.add_child(sprite)
		sprite.play("walk_" + direction)


func select_skin(id: String) -> void:
	if id == selected or not rows.has(id):
		return
	selected = id
	_refresh_status()
	_refresh_followers()
	preview_changed.emit(id)


func _on_action() -> void:
	if action.disabled:
		return
	var target := "" if selected == session.equipped(pokemon) else selected
	change_requested.emit(target)
