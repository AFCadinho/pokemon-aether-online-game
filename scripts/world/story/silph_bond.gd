extends CanvasLayer

# A two-turn story encounter. Sabrina's two server interactions own progression.
const Mask := preload("res://scripts/world/story/future_self_appearance.gd")
const Armor := preload("res://assets/npcs/story/armored_mewtwo.png")
const Background := preload("res://assets/background/battle/pvp_stadium_fallback.jpg")
const SIZE := Vector2(1280, 720)
const FOE := Vector2(925, 231)
const LEAD := Vector2(203, 402)
const ALLY := Vector2(475, 368)
const SHIELD := Vector2(575, 310)
const GOLD := Color("ffdb79")
const ICE := Color("74edff")
const INK := Color("10192e")
const MOVES := {
	"normalium": ["breakneck-blitz", "eee0cb"], "firium": ["inferno-overdrive", "ff713b"],
	"waterium": ["hydro-vortex", "41bfff"], "electrium": ["gigavolt-havoc", "ffdb42"],
	"grassium": ["bloom-doom", "71f19a"], "icium": ["subzero-slammer", "87f9ff"],
	"fightinium": ["all-out-pummeling", "ff644a"], "poisonium": ["acid-downpour", "d883ff"],
	"groundium": ["tectonic-rage", "e99f64"], "flyinium": ["supersonic-skystrike", "9fbdff"],
	"psychium": ["shattered-psyche", "ff80be"], "buginium": ["savage-spin-out", "c4eb51"],
	"rockium": ["continental-crush", "eac584"], "ghostium": ["never-ending-nightmare", "ae92ff"],
	"dragonium": ["devastating-drake", "8f83ff"], "darkinium": ["black-hole-eclipse", "c2aafa"],
	"steelium": ["corkscrew-crash", "c3e6ee"], "fairium": ["twinkle-tackle", "ffa7df"]
}

var stage := Control.new()
var turn := Label.new()
var speaker := Label.new()
var words := Label.new()
var command := Button.new()
var enemy: TextureRect
var enemy_title: Label
var fx := Node2D.new()
var crystal: String
var z_name: String
var tint: Color
var ring: TextureRect
var phase := ""
var progress := 0.0
var broken := false


func _text(key: String) -> String:
	return LocalizationManager.text("story.kanto.silph_bond." + key)


func setup(data: Dictionary) -> void:
	layer = 90
	crystal = str(data.crystalName).get_slice(" ", 0).to_lower()
	var move: Array = MOVES[crystal]
	z_name = ContentLocalization.display_name("moves", move[0] + "--physical", str(move[0]).capitalize())
	tint = Color(move[1])
	var cover := ColorRect.new()
	cover.color = Color("050919")
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	stage.size = SIZE
	get_viewport().size_changed.connect(_layout)
	_layout()
	var backdrop := _art(Background, Vector2(640, 360), SIZE)
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.modulate = Color(0.52, 0.55, 0.69)
	var ground := Node2D.new()
	stage.add_child(ground)
	ground.draw.connect(func():
		for point: Vector2 in [FOE, LEAD, ALLY]:
			ground.draw_set_transform(point + Vector2(0, 65), 0, Vector2(1, 0.23))
			ground.draw_circle(Vector2.ZERO, 127, Color(0.02, 0.07, 0.15, 0.68))
			ground.draw_arc(Vector2.ZERO, 127, 0, TAU, 64, Color("b18dff") if point == FOE else ICE, 4)
	)
	var armor := AtlasTexture.new()
	armor.atlas = Armor
	armor.region = Rect2(0, 0, 64, 64)
	enemy = _art(armor, FOE, Vector2(256, 256))
	enemy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art(PokemonAssets.load_home_sprite(data.starterSpeciesName), LEAD, Vector2(178, 178)).flip_h = true
	_art(PokemonAssets.load_home_sprite(data.partnerSpeciesName), ALLY, Vector2(190, 190)).flip_h = true
	_chip(LEAD + Vector2(0, 101), data.starterSpeciesName)
	_chip(ALLY + Vector2(0, 101), data.partnerSpeciesName)
	enemy_title = _chip(FOE - Vector2(0, 131), "Armored Mewtwo")
	_panel(Rect2(0, 0, 1280, 56), INK)
	_label(Label.new(), Rect2(36, 0, 860, 56), _text("title").to_upper(), 23, ICE)
	_label(turn, Rect2(945, 0, 296, 56), "", 23, GOLD)
	turn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stage.add_child(fx)
	ring = _art(ItemIconResolver.load_icon("z-ring"), LEAD, Vector2(108, 108))
	ring.visible = false
	fx.draw.connect(_draw_effect)
	_panel(Rect2(0, 537, 1280, 183), INK)
	_panel(Rect2(0, 537, 1280, 3), ICE)
	var portrait := BattlePlayerTrainerCatalog.build_dialogue_portrait(Mask.build_state(PlayerSave.to_appearance_state()))
	_art(portrait, Vector2(91, 632), Vector2(153, 160))
	_label(speaker, Rect2(182, 557, 665, 34), "", 23, ICE)
	_label(words, Rect2(182, 595, 670, 106), "", 25, Color.WHITE)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage.add_child(command)
	command.position = Vector2(875, 582)
	command.expand_icon = true
	command.add_theme_constant_override("icon_max_width", 68)
	command.add_theme_constant_override("h_separation", 6)
	command.size = Vector2(373, 96)
	command.add_theme_font_size_override("font_size", 23)
	command.add_theme_color_override("font_color", INK)
	command.add_theme_color_override("font_hover_color", INK)
	command.add_theme_color_override("font_focus_color", INK)
	command.add_theme_color_override("font_pressed_color", INK)
	command.visible = false


func _layout() -> void:
	var area := get_viewport().get_visible_rect().size
	stage.scale = Vector2.ONE * minf(area.x / SIZE.x, area.y / SIZE.y)
	stage.position = (area - SIZE * stage.scale) / 2


func _panel(rect: Rect2, color: Color) -> void:
	var panel := ColorRect.new()
	stage.add_child(panel)
	panel.position = rect.position
	panel.size = rect.size
	panel.color = color


func _label(label: Label, rect: Rect2, value: String, font_size: int, color: Color) -> void:
	stage.add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)


func _chip(center: Vector2, value: String) -> Label:
	var rect := Rect2(center - Vector2(128, 20), Vector2(256, 40))
	_panel(rect, Color("121c35ed"))
	var label := Label.new()
	_label(label, rect, value, 21, Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _art(texture: Texture2D, center: Vector2, dimensions: Vector2) -> TextureRect:
	var art := TextureRect.new()
	stage.add_child(art)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = texture
	art.size = dimensions
	art.position = center - dimensions / 2
	return art


func _choose(caption: String, color: Color, icon: Texture2D = null) -> void:
	command.add_theme_font_size_override("font_size", 20 if caption.length() > 25 else 23)
	command.text = caption
	command.icon = icon
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(16)
		style.bg_color = color if state == "normal" else color.lightened(0.32)
		command.add_theme_stylebox_override(state, style)
	command.size = Vector2(373, 96)
	command.visible = true
	command.grab_focus()
	await command.pressed
	command.visible = false


func play_turn(strike: bool, line: String) -> void:
	turn.text = "%s   %d / 2" % [_text("turn"), 2 if strike else 1]
	speaker.text = _text("partner")
	words.text = line
	if not strike:
		await _choose(_text("fight"), ICE)
		speaker.text = "Mewtwo"
		words.text = ContentLocalization.display_name("moves", "expanding-force", "Expanding Force")
		SfxManager.play_pokemon_cry("Mewtwo")
		await _animate("charge", 0.8)
		speaker.text = _text("partner")
		words.text = ContentLocalization.display_name("moves", "wide-guard", "Wide Guard")
		SfxManager.play("aethernet_teleport", -6.0)
		await _animate("shield", 1.4)
		words.text = _text("blocked")
		await get_tree().create_timer(1.1).timeout
		return
	SfxManager.play("item_received", -4.0)
	ring.visible = true
	await _animate("ring", 0.95)
	ring.visible = false
	await _choose(LocalizationManager.text("battle.mechanic.z_move") + "\n" + z_name, GOLD,
		ItemIconResolver.load_icon(crystal + "-z--held"))
	words.text = z_name + "!"


func break_armor() -> void:
	# The player has pressed Z-Move and the server has committed the strike.
	SfxManager.play("aethernet_teleport", -4.0, 0.78)
	await _animate("strike", 1.55)
	SfxManager.play("field_move_rock_smash")
	enemy.texture = PokemonAssets.load_home_sprite("Mewtwo")
	enemy.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	enemy_title.text = "Mewtwo"
	broken = true
	await _animate("break", 1.2)
	speaker.text = _text("broken")
	words.text = _text("free")
	await _choose(_text("continue"), ICE)


func _animate(mode: String, duration: float) -> void:
	phase = mode
	var tween := create_tween()
	tween.tween_method(_advance, 0.0, 1.0, duration)
	await tween.finished
	phase = ""
	fx.queue_redraw()


func _advance(value: float) -> void:
	progress = value
	fx.queue_redraw()


func _draw_effect() -> void:
	var t := progress
	var violet := Color("d38fff")
	if phase == "charge" or phase == "ring":
		var center := FOE if phase == "charge" else LEAD
		var hue := violet if phase == "charge" else tint
		for i in range(24):
			var ray := Vector2.from_angle(i * TAU / 24 + t)
			var radius := 165.0 - 129.0 * t
			fx.draw_line(center + ray * radius, center + ray * (radius + 18), hue, 4)
		fx.draw_arc(center, 95 + t * 38, 0, TAU, 64, Color(hue, sin(PI * t)), 7)
	elif phase == "shield":
		var beam := FOE.lerp(SHIELD, smoothstep(0.14, 0.51, t))
		var power := 1.0 - smoothstep(0.7, 1.0, t)
		fx.draw_line(FOE, beam, Color(violet, 0.6 * power), 41)
		fx.draw_line(FOE, beam, Color(Color.WHITE, power), 10)
		for i in range(3):
			fx.draw_arc(SHIELD - Vector2(184, 0), 184 + 10 * i, -1.34, 1.34, 64, Color(ICE, power), 6)
		if t > 0.5:
			fx.draw_circle(SHIELD, 155 * (t - 0.5), Color(Color.WHITE, power))
	elif phase == "strike":
		var aim := FOE - LEAD
		var tip := LEAD + aim * smoothstep(0.36, 0.81, t)
		for i in range(10):
			fx.draw_circle(LEAD, (i + 1) * 12 * smoothstep(0.0, 0.4, t), Color(tint, 0.115))
		for width in [96, 59, 27]:
			fx.draw_line(LEAD, tip, Color(tint, 0.38), width)
		fx.draw_line(LEAD, tip, Color.WHITE, 16)
		for i in range(3):
			var pos := LEAD.lerp(tip, float(i + 1) / 4.0)
			fx.draw_set_transform(pos, aim.angle(), Vector2(0.3, 1))
			fx.draw_arc(Vector2.ZERO, 85 * t, 0, TAU, 64, GOLD, 9)
	elif phase == "break":
		fx.draw_circle(FOE, 160, Color(Color.WHITE, 1.0 - smoothstep(0.0, 0.42, t)))
		for i in range(26):
			var ray := Vector2.from_angle(i * 2.4)
			var point := FOE + ray * (26 + (150 + i * 6) * t) + Vector2.DOWN * t * t * 225
			fx.draw_colored_polygon(PackedVector2Array([point, point + ray * 26, point + ray.orthogonal() * 12]),
				Color(Color("bacce4") if i % 2 else Color("566481"), 1.0 - t))
