extends Node
## Typography uses screen-pixel sizes, independent of legacy container transforms.
## Never changes shared font resources, Classic themes, sprites or render targets.
const RICH_FONTS := ["normal_font","bold_font","italics_font","bold_italics_font","mono_font"]
const RICH_SIZES := ["normal_font_size","bold_font_size","italics_font_size","bold_italics_font_size","mono_font_size"]
const SIMPLE_FONTS := ["font"]
const SIMPLE_SIZES := ["font_size"]
var battle: Control
var font: FontFile
# Untyped keys allow a label to be freed between scans.
var labels := {}
var scan_due := 0.0
var chat_originals: Dictionary = {}

# Only the font and its glyph atlas survive Android handoffs. Each battle
# still owns its label list, chat overrides and per-control font sizes.
static var _android_font: FontFile
# Common battle labels, HP, levels and party indicators. Other glyphs and
# the Chinese fallback stay on demand. No player or opponent strings here.
const WARM_GLYPHS := "0123456789/ .-:abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ!?%+()×♀♂éÉáãçêó…"

static func release_android_font() -> void:
	_android_font = null


static func warm_android_font_step(step: int) -> bool:
	# Allocate the shared face in its own frame. Never recreate it halfway
	# through a warmup if Android asked us to release the cache.
	if step == 0:
		if _android_font != null:
			return false
		_battle_font(true)
		return true
	if _android_font == null or step > WARM_GLYPHS.length():
		return false
	var codepoint := WARM_GLYPHS.unicode_at(step - 1)
	_android_font.render_range(0, Vector2i(_android_font.msdf_size, 0), codepoint, codepoint)
	return step < WARM_GLYPHS.length()


static func _battle_font(android: bool) -> FontFile:
	if android and _android_font != null:
		return _android_font
	var face := load("res://assets/fonts/DejaVuSans.ttf").duplicate() as FontFile
	face.multichannel_signed_distance_field = true
	face.fallbacks = [load("res://assets/fonts/NotoSansCJKsc-Regular.otf")]
	if android:
		_android_font = face
	return face

func _ready() -> void:
	process_priority = 200
	font = _battle_font(OS.get_name() == "Android")
	# The first layout scans after the other controls have finished _ready.

func _scan(node: Node) -> void:
	if node is SubViewport or node is Node3D:
		return
	# Preview cards fit their public names and size text in physical screen pixels.
	if node.has_meta("battle_preview_nameplates"):
		return
	if node is Label or node is RichTextLabel or node is BaseButton or node is LineEdit or node is ProgressBar:
		labels[node] = _base_target(node as Control)
	for child in node.get_children():
		_scan(child)

func _target(control: Control) -> int:
	var settings := get_node("/root/SettingsManager")
	return roundi(_base_target(control) * float(settings.get("ui_scale")) / 100.0)


func _base_target(control: Control) -> int:
	var path := str(battle.get_path_to(control))
	if control.name == "PartySwitchLabel":
		return 16
	if "TeamStatusStrip" in path:
		if control.name == "TrainerName":
			return 14
		return 12
	if "StatStage" in path:
		# Larger text also grows PanelContainer badges; keep HP text dominant.
		return 12
	if "CalcPanel" in path:
		return 14
	if "PartyGrid" in path and not "Hover" in path:
		return 12 if control is ProgressBar else 13
	if "Hover" in path:
		return 18 if "NameLabel" in path else 14
	if "CurrentAction" in path:
		return 18
	if "MovesGrid" in path:
		return 18 if "Name" in control.name or "MoveLabel" == control.name else 14
	if "HudPanel" in path:
		return 14
	if "SideFieldEffects" in path or "Timer" in path:
		return 14
	return 16

func _process(delta: float) -> void:
	for key in ["PartyHoverCard","PokemonHoverCard","MoveHoverCard"]:
		var card := battle.get_node_or_null("%"+key) as Control
		if card != null:
			var parent_scale := (card.get_parent() as Control).get_screen_transform().y.length()
			card.scale = Vector2.ONE / maxf(0.1,parent_scale)
	scan_due -= delta
	if scan_due <= 0:
		labels.clear()
		_scan(battle) # Picks up generated Bag rows, badges and popups.
		scan_due = 0.2
	var settings := get_node("/root/SettingsManager")
	var ui_scale := float(settings.get("ui_scale")) / 100.0
	# Keep hidden labels in the scan so the first frame they become visible
	# applies their current scale without waiting for the next scan.
	var visible_only: bool = OS.has_feature("android") and settings.battle_presentation_mode == "2d"
	for control in labels:
		if is_instance_valid(control) and control.is_inside_tree():
			if visible_only and not control.is_visible_in_tree():
				continue
			apply_text(control, font, roundi(labels[control] * ui_scale))
	if battle.has_meta("battle_chat_bridge"):
		var bridge = battle.get_meta("battle_chat_bridge")
		_apply_chat(bridge.panel)
		apply_text(bridge.log_view,font,16)
		apply_text(bridge.log_tab,font,16)
		apply_text(bridge.chat_tab,font,16)
		apply_text(bridge.calculator_button,font,16)

func _apply_chat(node: Node) -> void:
	# Leave the hidden history and message template alone. The visible branch
	# gets its current screen scale as soon as the player opens it.
	if node is CanvasItem and not node.is_visible_in_tree():
		return
	if node is Label or node is RichTextLabel or node is BaseButton or node is LineEdit:
		if not chat_originals.has(node):
			var previous := {}
			for key in (RICH_FONTS if node is RichTextLabel else SIMPLE_FONTS):
				previous[key] = node.get_theme_font(key) if node.has_theme_font_override(key) else null
			for key in (RICH_SIZES if node is RichTextLabel else SIMPLE_SIZES):
				previous[key] = node.get_theme_font_size(key) if node.has_theme_font_size_override(key) else null
			chat_originals[node] = previous
			node.tree_exiting.connect(_restore_chat_control.bind(node), CONNECT_ONE_SHOT)
		apply_text(node,font,16)
	for child in node.get_children():
		_apply_chat(child)

func _restore_chat_control(control: Control) -> void:
	for key in chat_originals[control]:
		var value = chat_originals[control][key]
		if key.ends_with("size"):
			if value == null:
				control.remove_theme_font_size_override(key)
			else:
				control.add_theme_font_size_override(key,value)
		else:
			if value == null:
				control.remove_theme_font_override(key)
			else:
				control.add_theme_font_override(key,value)
	chat_originals.erase(control)

func restore_chat() -> void:
	for control in chat_originals.keys():
		if is_instance_valid(control):
			control.tree_exiting.disconnect(_restore_chat_control.bind(control))
			_restore_chat_control(control)
	chat_originals.clear()

func _exit_tree() -> void:
	restore_chat()

static func apply_text(control: Control, face: Font, pixels: int) -> void:
	var transform := control.get_screen_transform()
	var scale_y := maxf(0.1,transform.y.length())
	var font_size := maxi(8,roundi(pixels / scale_y))
	var sizes := RICH_SIZES if control is RichTextLabel else SIMPLE_SIZES
	var fonts := RICH_FONTS if control is RichTextLabel else SIMPLE_FONTS
	for key in sizes:
		if control.get_theme_font_size(key) != font_size:
			control.add_theme_font_size_override(key,font_size)
	for key in fonts:
		if control.get_theme_font(key) != face:
			control.add_theme_font_override(key,face)
