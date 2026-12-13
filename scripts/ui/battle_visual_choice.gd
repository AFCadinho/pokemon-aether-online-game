extends "res://scripts/ui/aether_confirmation_dialog.gd"
## One-time device choice. Static examples need no model download or 3D scene.
const DOWNLOAD_INFO = preload("res://data/battle_visual_download_info.json")
const EXAMPLE_PATHS := {
	"2d": "res://assets/ui/presentation/2d-battle.png",
	"3d": "res://assets/ui/presentation/3d.png",
}
var selected_mode := ""
var choices := {}
var descriptions := {}
var sizes := {}
var hint: Label
var error_label: Label

func _ready() -> void:
	super._ready()
	name = "BattleVisualChoice"
	close_button.hide()
	cancel_button.hide()
	confirm_button.disabled = true
	# A short introduction keeps room for readable examples on smaller windows.
	var introduction := message_label.get_parent().get_parent() as PanelContainer
	introduction.custom_minimum_size.y = 0
	introduction.size_flags_vertical = Control.SIZE_FILL
	introduction.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for edge: String in ["left", "right", "top", "bottom"]:
		message_label.get_parent().add_theme_constant_override("margin_" + edge, 0)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 18)
	var group := ButtonGroup.new()
	for mode: String in ["2d", "3d"]:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_style(COLOR_SURFACE, COLOR_BORDER, 10, 1))
		cards.add_child(card)
		var margin := MarginContainer.new()
		for edge: String in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + edge, 14)
		card.add_child(margin)
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 10)
		margin.add_child(content)
		var example := TextureRect.new()
		example.name = "Example" + mode.to_upper()
		example.texture = _load_example(EXAMPLE_PATHS[mode])
		# Both examples are complete battle screenshots, including UI text.
		example.texture_filter = Control.TEXTURE_FILTER_LINEAR
		example.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		example.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		example.custom_minimum_size = Vector2(0, 196)
		content.add_child(example)
		var description := _label()
		descriptions[mode] = description
		content.add_child(description)
		var footprint := _label()
		footprint.add_theme_font_size_override("font_size", 14)
		footprint.add_theme_color_override("font_color", COLOR_MUTED)
		sizes[mode] = footprint
		content.add_child(footprint)
		var button := Button.new()
		button.name = "Choose" + mode.to_upper()
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size.y = 44
		_style_button(button, "primary")
		button.pressed.connect(func():
			selected_mode = mode
			confirm_button.disabled = false
			error_label.hide()
		)
		choices[mode] = button
		content.add_child(button)
	add_custom_control(cards)
	hint = _label()
	add_custom_control(hint)
	error_label = _label()
	error_label.add_theme_color_override("font_color", Color("ff9393"))
	error_label.hide()
	add_custom_control(error_label)
	# Keep keyboard navigation within the chooser while login stays behind it.
	var focus_order: Array[Control] = [choices["2d"], choices["3d"], confirm_button]
	for index in focus_order.size():
		var button := focus_order[index]
		button.focus_next = button.get_path_to(focus_order[(index + 1) % focus_order.size()])
		button.focus_previous = button.get_path_to(focus_order[(index + focus_order.size() - 1) % focus_order.size()])
	refresh_locale()

static func _load_example(path: String) -> Texture2D:
	# Exported builds use imported textures; a newly updated checkout may only
	# have the source PNG until the editor's next filesystem scan.
	if ResourceLoader.exists(path, "Texture2D"):
		var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
		if texture != null:
			return texture
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)

func _label() -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", COLOR_TEXT)
	return label

func _is_android_experimental() -> bool:
	return SettingsManager.is_android_3d_experimental()

func refresh_locale() -> void:
	var experimental: bool = _is_android_experimental()
	configure(LocalizationManager.text("ui.visual_choice.title"),
		LocalizationManager.text("ui.visual_choice.intro"),
		LocalizationManager.text("ui.visual_choice.confirm"), "")
	for mode: String in ["2d", "3d"]:
		var description_key := "ui.visual_choice.android.description." if experimental else "ui.visual_choice.description."
		descriptions[mode].text = LocalizationManager.text(description_key + mode)
		choices[mode].text = LocalizationManager.text("ui.visual_choice.android.choose.3d" if experimental and mode == "3d" else "ui.visual_choice.choose." + mode)
		var info: Dictionary = DOWNLOAD_INFO.data[mode]
		# Show the size of the collection actually selected by this client.
		if mode == "3d" and DOWNLOAD_INFO.data.has("3d_v10"):
			var downloader := get_tree().root.get_node_or_null("OnDemand3DBundleService")
			var revision := "" if downloader == null else str(downloader._selected_release().revision)
			if revision == "approved-pokemon-3d-v16":
				info = DOWNLOAD_INFO.data["3d_v16"]
			elif revision == "approved-pokemon-3d-v15":
				info = DOWNLOAD_INFO.data["3d_v15"]
			elif revision == "approved-pokemon-3d-v14":
				info = DOWNLOAD_INFO.data["3d_v14"]
			elif revision in ["approved-pokemon-3d-v11", "approved-pokemon-3d-v12"]:
				info = DOWNLOAD_INFO.data["3d_v11"]
			elif revision != "approved-pokemon-3d-v13":
				info = DOWNLOAD_INFO.data["3d_v10"]
		sizes[mode].text = LocalizationManager.text("ui.visual_choice.size", {
			"installed": _space(int(info.installed_bytes))})
	hint.text = LocalizationManager.text("ui.visual_choice.android.hint" if experimental else "ui.visual_choice.hint")
	if experimental and SettingsManager.android_recommendation == "performance":
		hint.text += " " + LocalizationManager.text("ui.settings.android.advice.warning")
	error_label.text = LocalizationManager.text("ui.visual_choice.save_error")

static func _space(bytes: int) -> String:
	if bytes >= 1000000000:
		return "%.0f GB" % (bytes / 1000000000.0)
	return "%.0f MB" % snappedf(bytes / 1000000.0, 10.0)

func _confirm() -> void:
	if selected_mode.is_empty():
		return
	if not SettingsManager.confirm_battle_visual_choice(selected_mode):
		error_label.show()
		return
	hide()
	confirmed.emit()

func _cancel() -> void:
	# Escape/outside clicks cannot accept an implicit renderer preference.
	pass
