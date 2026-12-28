extends Control

const GOLD := Color("ffdb88")
const IVORY := Color("fff9e6")
const MINT := Color("98e3e1")
const NAVY := Color("09152c")
const SPRITES := preload("res://scripts/data/pokemon_assets.gd")

var gallery: Control
var heading: Label
var name_line: Label
var details: Label
var portraits: Array[TextureRect] = []
var spotlight := -1
var backdrop: ColorRect


func present(entry: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop = ColorRect.new()
	backdrop.color = NAVY
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gallery = Control.new()
	add_child(gallery)
	gallery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gallery.draw.connect(_draw_stage)
	var locale := get_node("/root/LocalizationManager")
	var title: String = locale.text("league.ceremony.title")
	var date := str(entry.wonAt).left(10)
	heading = _label(title, GOLD, 0.06, 0.10, 0.062)
	_label("K A N T O     •     " + date, MINT, 0.16, 0.05, 0.027)
	name_line = _label("", IVORY, 0.67, 0.09, 0.058)
	details = _label("", GOLD, 0.76, 0.06, 0.034)
	var team: Array = entry.team
	for member: Dictionary in team:
		var portrait := TextureRect.new()
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture = SPRITES.load_home_sprite(member.species, member.shiny)
		if portrait.texture == null:
			portrait.texture = SPRITES.load_texture(SPRITES.UNKNOWN_HOME_SPRITE_PATH)
		portrait.visible = false
		gallery.add_child(portrait)
		portraits.append(portrait)
	modulate.a = 0.0
	await _fade(self, 1.0, 0.4)
	for index in team.size():
		var member: Dictionary = team[index]
		if index > 0:
			_place(index - 1, false)
		spotlight = index
		_place(index, true)
		var nickname := str(member.nickname)
		var species := str(member.species)
		name_line.text = species if nickname.is_empty() else nickname
		details.text = ("★  " if member.shiny else "") + (species + "   •   " if not nickname.is_empty() else "") \
				+ locale.text("league.ceremony.level", {"level": member.level})
		gallery.queue_redraw()
		var portrait := portraits[index]
		portrait.visible = true
		portrait.modulate.a = 0.0
		portrait.pivot_offset = portrait.size * 0.5
		portrait.scale = Vector2.ONE * 0.72
		var tween := create_tween().set_parallel()
		tween.tween_property(portrait, "modulate:a", 1.0, 0.28)
		tween.tween_property(portrait, "scale", Vector2.ONE, 0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await get_tree().create_timer(1.85).timeout
	spotlight = -1
	for index in team.size():
		_place(index, false, true)
	heading.text = locale.text("league.ceremony.champion")
	name_line.text = get_node("/root/PlayerSave").player_name
	details.text = locale.text("league.ceremony.congratulations")
	gallery.queue_redraw()
	await get_tree().create_timer(3.2).timeout
	await _fade(gallery, 0.0, 0.55)
	backdrop.color = Color.BLACK


func reveal() -> void:
	await _fade(self, 0.0, 0.45)


func _fade(control: Control, alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(control, "modulate:a", alpha, seconds)
	await tween.finished


func _label(text: String, color: Color, top: float, height: float, scale_factor: float) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", maxi(12, roundi(minf(size.y, size.x * 0.8) * scale_factor)))
	label.add_theme_color_override("font_color", color)
	gallery.add_child(label)
	label.anchor_top = top
	label.anchor_bottom = top + height
	label.anchor_right = 1.0
	return label


func _place(index: int, featured: bool, finale := false) -> void:
	var portrait := portraits[index]
	var spacing := minf(size.x * 0.145, size.y * 0.23) if finale else minf(size.x * 0.115, size.y * 0.13)
	var edge := minf(size.x * 0.6, size.y * 0.405) if featured else spacing
	var center := size * Vector2(0.5, 0.44 if featured or finale else 0.91)
	if not featured:
		center.x += (index - (portraits.size() - 1) * 0.5) * spacing
	portrait.size = Vector2.ONE * edge
	portrait.position = center - portrait.size * 0.5


func _draw_stage() -> void:
	var center := size * Vector2(0.5, 0.44)
	var radius := minf(size.x * 0.34, size.y * 0.21)
	for i in range(48, 0, -1):
		gallery.draw_circle(center, radius * i / 25.0, NAVY.lerp(Color("205477"), pow(1.0 - i / 48.0, 2)))
	for factor in [1.0, 1.045]:
		gallery.draw_arc(center, radius * factor, 0, TAU, 120, Color("687d92"), 1.5, true)
	for i in 16:
		var tip := center + Vector2.from_angle(i * TAU / 16) * radius * 1.022
		gallery.draw_circle(tip, 2.5, GOLD)
	if spotlight >= 0:
		var spacing := minf(size.x * 0.115, size.y * 0.13)
		for index in portraits.size():
			var x := size.x * 0.5 + (index - (portraits.size() - 1) * 0.5) * spacing
			var point := Vector2(x, size.y * 0.91)
			gallery.draw_circle(point, spacing * 0.45, Color("162d49"))
			gallery.draw_arc(point, spacing * 0.45, 0, TAU, 48, GOLD if index == spotlight else MINT, 1.8, true)
			if index == spotlight:
				gallery.draw_circle(point, spacing * 0.08, GOLD)
