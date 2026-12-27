extends Control

const SLOTS := ["p2", "p4", "p1", "p3"]
const LOCATIONS := {"p1": -1, "p3": -2, "p2": 1, "p4": 2}
const ACCENT := Color("67e8bf")
const ANIMATION_WAIT := preload("res://scripts/battle/battle_animation_wait.gd")
const COOP_EFFECTS := preload("res://scripts/battle/coop_battle_effects.gd")
const NATIVE_MOVE_ROUTER := preload("res://scripts/battle/coop_native_animation_router.gd")
const BATTLE_VOICE_DIRECTOR := preload("res://scripts/battle/battle_voice_director.gd")
const STATUS_CONDITION_OVERLAY := preload("res://scripts/battle/animations/status_condition_overlay.gd")
const TARGET_OUTLINE_SHADER := """shader_type canvas_item;
uniform vec4 glow_color : source_color = vec4(0.42, 0.94, 1.0, 1.0);
void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	vec2 step_size = TEXTURE_PIXEL_SIZE * 2.0;
	float neighbor = min(min(texture(TEXTURE, UV + vec2(step_size.x, 0.0)).a,
		texture(TEXTURE, UV - vec2(step_size.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, step_size.y)).a,
		texture(TEXTURE, UV - vec2(0.0, step_size.y)).a));
	float edge = step(0.1, base.a) * (1.0 - neighbor);
	COLOR = vec4(mix(base.rgb, glow_color.rgb, 0.12 + 0.88 * edge), base.a);
}
"""

# Resolve intersecting silhouettes by proximity, independently of scene tree order.
class BodyTarget extends Button:
	var controller: String
	var pick: Callable

	func _has_point(point: Vector2) -> bool:
		return Rect2(Vector2.ZERO, size).has_point(point) and pick.call(position + point) == controller

var _pointer_target := false
var _available_border := StyleBoxFlat.new()
var _focused_border := StyleBoxFlat.new()
var embedded_hosts: Dictionary = {}
var cards: Dictionary = {}
var selected_move := 0
var selected_target := ""
var displayed_cursor := -1
var displayed_battle := ""
var _decision := ""
var _revision := -1
var _playing := false
# Only the public event currently being played locally, never a future choice.
var _playback_event: Dictionary = {}
var _latest: Dictionary = {}
var _presented_pokemon_names: Dictionary = {}
var _voice_director := BATTLE_VOICE_DIRECTOR.new()
var _header: Label
var _connection: Label
var _prompt: Label
var _capture_status: Label
var _bag_open := false
var _capture_animation_pending := false
var _capture_target_controller := ""
var _capture_feedback_text := ""
var _capture_feedback_until_msec := 0
var _actions: VBoxContainer
var _log: RichTextLabel
var _epoch := 0
var _action_signature := ""
var _finished_return_started := false
var _returning_to_world := false
var _finished_return_retry_available := false
var _loading_overlay: ColorRect
var _loading_label: Label
var _loading_cancel: Button
var _effects: Node
var _native_move_router: RefCounted
var _native_mode := false
var _native_moves: MovesGrid
var _native_log: BattleLogPanel
var _native_pokemon_hover: PokemonHoverCard
var _native_move_hover: MoveHoverCard
var _hovered_controller := ""
var _stat_overlays: Dictionary = {}
var _status_overlays: Dictionary = {}
var _native_utility: Control
var _action_scroll: ScrollContainer
var _decision_overlay: ColorRect
var _decision_eyebrow: Label
var _decision_title: Label
var _decision_subtitle: Label
var _wait_button: Button
var _cancel_target_button: Button
var _native_mechanics: Control
var _mega_evolution_button: TextureButton
var _z_move_button: TextureButton
var _mega_evolution_selected := false
var _z_move_selected := false
var _native_turn: BattleStatusPanel
var _native_vs: BattleVsPanelContainer
var _native_party: PartyGrid
var _allied_party: PartyGrid
var _opponent_party: PartyGrid
var _first_trainer: BattleTrainerSprite
var _second_trainer: BattleTrainerSprite
var _opponent_trainer: BattleTrainerSprite
var _trainer_identity := ""
var _trainer_callout_tokens: Dictionary = {}
var _native_attack_tween: Tween
var _native_animation_sprite: AnimatedSprite2D
var _native_animation_origin := Vector2.ZERO
var _target_sprite_materials: Dictionary = {}
var _target_glow_material: ShaderMaterial
var _native_sprite_origins: Dictionary = {}
var _model_anchored_sprites: Dictionary = {}
var _model_roster_key := ""
var _model_roster_preparing := false
var _model_highlight_active := false
var _native_fainted_models: Dictionary = {}
var _native_captured_controllers: Dictionary = {}


func _ready() -> void:
	_voice_director.configure("", "trainer")
	var field: GridContainer
	var effect_layer: Control
	if embedded_hosts.is_empty():
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var background := ColorRect.new()
		background.color = Color("101b29")
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(background)
		var scroll := ScrollContainer.new()
		scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(scroll)
		var margin := MarginContainer.new()
		margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for side in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 24)
		scroll.add_child(margin)
		var layout := VBoxContainer.new()
		layout.add_theme_constant_override("separation", 14)
		margin.add_child(layout)
		_header = _label(layout, "CO-OP  /  CONNECTING", 28)
		_connection = _label(layout, "", 16)
		field = GridContainer.new()
		field.columns = 2
		field.add_theme_constant_override("h_separation", 24)
		field.add_theme_constant_override("v_separation", 12)
		layout.add_child(field)
		_prompt = _label(layout, "Waiting for the battle…", 22)
		_capture_status = _label(layout, "", 17)
		var deck := HBoxContainer.new()
		deck.add_theme_constant_override("separation", 24)
		layout.add_child(deck)
		_actions = VBoxContainer.new()
		_actions.custom_minimum_size.x = 440
		_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		deck.add_child(_actions)
		_log = RichTextLabel.new()
		_log.custom_minimum_size = Vector2(260, 190)
		_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		deck.add_child(_log)
		effect_layer = Control.new()
		effect_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(effect_layer)
	else:
		_native_mode = true
		var stage: Control = embedded_hosts["stage"]
		var prompt_panel: CurrentActionPanel = embedded_hosts["prompt"]
		var rail: Control = embedded_hosts["rail"]
		var dock_content: Control = embedded_hosts["dock_content"]
		_native_turn = embedded_hosts["turn"] as BattleStatusPanel
		_native_vs = embedded_hosts["vs"] as BattleVsPanelContainer
		_native_party = embedded_hosts["own_party"] as PartyGrid
		_allied_party = embedded_hosts["allied_party"] as PartyGrid
		_opponent_party = embedded_hosts["opponent_party"] as PartyGrid
		_first_trainer = embedded_hosts["trainer"] as BattleTrainerSprite
		_opponent_trainer = embedded_hosts["enemy_trainer"] as BattleTrainerSprite
		_native_party.party_selected.connect(_select_switch)
		_second_trainer = preload("res://scenes/battle/battle_trainer_sprite.tscn").instantiate() as BattleTrainerSprite
		stage.add_child(_second_trainer)
		_first_trainer.scale = Vector2.ONE * 0.75
		_second_trainer.scale = Vector2.ONE * 0.75
		_opponent_trainer.scale = Vector2.ONE * 0.75
		for trainer: BattleTrainerSprite in [_first_trainer, _second_trainer, _opponent_trainer]:
			trainer.callout_rest_scale = trainer.scale
		_position_native_trainers.call_deferred()
		for side: String in ["player", "enemy"]:
			var sprite_box: Control = embedded_hosts[side + "_sprite"]
			sprite_box.set_double_sprite_horizontal_positions(158.0, 92.0)
		for controller: String in SLOTS:
			var sprite := _native_sprite(controller)
			_native_sprite_origins[controller] = sprite.position
			var overlay := STATUS_CONDITION_OVERLAY.new() as StatusConditionOverlay
			overlay.name = "CoopStatusOverlay" + controller
			overlay.z_index = 80
			sprite.get_parent().add_child(overlay)
			_status_overlays[controller] = overlay
		_position_native_targets.call_deferred()
		_log = RichTextLabel.new()
		_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_log.custom_minimum_size.y = 160
		rail.add_child(_log)
		_native_moves = embedded_hosts["moves"] as MovesGrid
		_native_log = embedded_hosts["log"] as BattleLogPanel
		_native_pokemon_hover = embedded_hosts["pokemon_hover"] as PokemonHoverCard
		_native_move_hover = embedded_hosts["move_hover"] as MoveHoverCard
		_native_utility = embedded_hosts["utility"] as Control
		_native_mechanics = stage.get_node("%MechanicsPanel") as Control
		# The compact doubles move grid sits lower than the singles menu. Lift the
		# mechanics cluster so Mega/Z remains visually attached to that grid.
		if _native_mechanics != null:
			_native_mechanics.offset_top = 414.0
			_native_mechanics.offset_bottom = 492.0
		_native_moves.move_selected.connect(_select_move)
		_native_moves.move_hovered.connect(_show_coop_move_hover)
		_native_moves.move_unhovered.connect(_hide_coop_move_hover)
		for party_grid: PartyGrid in [_native_party, _allied_party, _opponent_party]:
			party_grid.set_hover_enabled(true)
			party_grid.pokemon_hovered.connect(_show_coop_party_hover)
			party_grid.pokemon_unhovered.connect(_hide_coop_pokemon_hover)
		_native_utility.action_selected.connect(_on_native_utility_action)
		_mega_evolution_button = stage.get_node("%MegaEvolutionIcon") as TextureButton
		_z_move_button = stage.get_node("%ZMove") as TextureButton
		if _mega_evolution_button != null:
			_disconnect_mechanic_button(_mega_evolution_button)
			_mega_evolution_button.pressed.connect(_toggle_mega_evolution)
			_mega_evolution_button.tooltip_text = "Mega Evolve, then choose a move."
		if _z_move_button != null:
			_disconnect_mechanic_button(_z_move_button)
			_z_move_button.pressed.connect(_toggle_z_move)
			_z_move_button.tooltip_text = "Use a Z-Move, then choose a move."
		var bag: Button = stage.get_node("%BagButton")
		_wait_button = bag.duplicate(0) as Button
		_wait_button.name = "CoopWaitButton"
		_wait_button.text = "Wait"
		_wait_button.tooltip_text = "Skip your action. Your partner and wild Pokémon still act."
		bag.get_parent().add_child(_wait_button)
		bag.get_parent().move_child(_wait_button, 1)
		_wait_button.pressed.connect(func() -> void: _on_native_utility_action("wait"))
		_cancel_target_button = bag.duplicate(0) as Button
		_cancel_target_button.name = "CoopCancelTargetButton"
		_cancel_target_button.text = "Cancel"
		_cancel_target_button.tooltip_text = "Cancel target selection and choose a move again."
		bag.get_parent().add_child(_cancel_target_button)
		_cancel_target_button.pressed.connect(_cancel_target_selection)
		var utility: Control = stage.get_node("%UtilityActions")
		utility.offset_left = -244
		utility.offset_top = -240
		utility.offset_bottom = -204
		_native_moves.offset_top = -202
		_native_moves.offset_bottom = -14
		prompt_panel.offset_top = -70
		prompt_panel.offset_bottom = -14
		_native_vs.max_names_panel_width = 530.0
		for side: String in ["player", "enemy"]:
			var hud: Control = embedded_hosts[side + "_hud"]
			var controllers := ["p1", "p3"] if side == "player" else ["p2", "p4"]
			for row_index in range(hud.active_info_rows.size()):
				var row: Control = hud.active_info_rows[row_index]
				var owner_label := Label.new()
				owner_label.name = "CoopOwnerLabel"
				owner_label.add_theme_font_size_override("font_size", 12)
				owner_label.add_theme_color_override("font_color", ACCENT)
				owner_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				row.add_child(owner_label)
				row.move_child(owner_label, 0)
				var stat_panel := preload("res://scenes/battle/stat_stage_panel.tscn").instantiate() as StatStagePanel
				stat_panel.name = "CoopStatStages" + controllers[row_index]
				stage.add_child(stat_panel)
				stat_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
				stat_panel.z_index = 30
				_stat_overlays[controllers[row_index]] = stat_panel
		stage.resized.connect(_position_coop_stat_overlays)
		var target_shader := Shader.new()
		target_shader.code = TARGET_OUTLINE_SHADER
		_target_glow_material = ShaderMaterial.new()
		_target_glow_material.shader = target_shader
		for border: StyleBoxFlat in [_available_border, _focused_border]:
			border.set_corner_radius_all(9)
			border.set_border_width_all(2 if border == _available_border else 3)
			border.border_color = Color("7cdceba6") if border == _available_border else Color("67ffd1")
			border.bg_color = Color.TRANSPARENT if border == _available_border else Color("67ffd120")
		for controller: String in SLOTS:
			var target := BodyTarget.new()
			target.controller = controller
			target.pick = _pick_body
			var hp_target := Button.new()
			for button: Button in [target, hp_target]:
				stage.add_child(button)
				button.hide()
				button.z_index = 60
				button.focus_mode = Control.FOCUS_NONE
				button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				button.pressed.connect(_select_target.bind(controller))
				button.gui_input.connect(_target_input.bind(controller, button))
				button.mouse_exited.connect(_leave_target.bind(controller))
				var empty := StyleBoxEmpty.new()
				for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
					button.add_theme_stylebox_override(state, empty)
			cards[controller] = {"target": target, "hp_target": hp_target}
			var sprite := _native_sprite(controller)
			_target_sprite_materials[controller] = sprite.material if sprite != null else null
		stage.resized.connect(_position_native_targets)
		_position_native_targets()
		_prompt = prompt_panel.message_label
		_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_prompt.add_theme_font_size_override("font_size", 18)
		# Capture feedback belongs in the battlefield prompt, not below the party slots.
		_decision_overlay = ColorRect.new()
		_decision_overlay.name = "CoopDecisionOverlay"
		_decision_overlay.color = Color(0.02, 0.05, 0.09, 0.78)
		_decision_overlay.z_index = 65
		_decision_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		stage.add_child(_decision_overlay)
		_decision_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_decision_overlay.visible = false
		var decision_center := CenterContainer.new()
		_decision_overlay.add_child(decision_center)
		decision_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var decision_card := PanelContainer.new()
		decision_card.custom_minimum_size.x = 440.0
		var decision_style := StyleBoxFlat.new()
		decision_style.bg_color = Color("101d2d")
		decision_style.border_color = Color("3f91bb")
		decision_style.set_border_width_all(1)
		decision_style.set_corner_radius_all(16)
		decision_style.set_content_margin_all(22)
		decision_style.shadow_color = Color(0, 0, 0, 0.45)
		decision_style.shadow_size = 12
		decision_card.add_theme_stylebox_override("panel", decision_style)
		decision_center.add_child(decision_card)
		var decision_content := VBoxContainer.new()
		decision_content.add_theme_constant_override("separation", 9)
		decision_card.add_child(decision_content)
		_decision_eyebrow = Label.new()
		_decision_eyebrow.add_theme_font_size_override("font_size", 12)
		_decision_eyebrow.add_theme_color_override("font_color", Color("66d8ee"))
		decision_content.add_child(_decision_eyebrow)
		_decision_title = Label.new()
		_decision_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_decision_title.add_theme_font_size_override("font_size", 22)
		_decision_title.add_theme_color_override("font_color", Color("f4f8ff"))
		decision_content.add_child(_decision_title)
		_decision_subtitle = Label.new()
		_decision_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_decision_subtitle.add_theme_font_size_override("font_size", 13)
		_decision_subtitle.add_theme_color_override("font_color", Color("a8bacd"))
		decision_content.add_child(_decision_subtitle)
		var action_scroll := ScrollContainer.new()
		action_scroll.custom_minimum_size = Vector2(394, 46)
		decision_content.add_child(action_scroll)
		_action_scroll = action_scroll
		_actions = VBoxContainer.new()
		_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_actions.add_theme_constant_override("separation", 8)
		action_scroll.add_child(_actions)
		effect_layer = Control.new()
		effect_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(effect_layer)
	if not _native_mode:
		for controller: String in SLOTS:
			_create_card(field, controller)
	effect_layer.move_to_front()
	if _native_mode:
		_log.visible = false
	else:
		_log.scroll_following = true
		_log.bbcode_enabled = false
		_log.add_theme_font_size_override("normal_font_size", 17)
	effect_layer.name = "CoopEffectsLayer"
	effect_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effects = load("res://scripts/battle/coop_battle_effects.gd").new()
	effect_layer.add_child(_effects)
	if _native_mode:
		_native_move_router = NATIVE_MOVE_ROUTER.new()
		_native_move_router.set("model_presenter", _model_presenter())
		_native_move_router.call("setup", embedded_hosts["player_sprite"], embedded_hosts["enemy_sprite"], effect_layer,
			Callable(self, "_native_animation_allowed"))
	if not _native_mode:
		for controller: String in SLOTS:
			_effects.bind_pair(controller, controller, cards).prewarm_common_battle_sounds()
	_bind_session()


func _bind_session() -> void:
	CoopService.state_changed.connect(_sync)
	CoopService.partner_connection_changed.connect(_on_partner_connection_changed)
	CoopService.request_failed.connect(_show_error)
	if _native_mode:
		_setup_loading_overlay()
	LocalizationManager.locale_changed.connect(_on_coop_locale_changed)
	_sync()


func _on_coop_locale_changed(_locale: String) -> void:
	_action_signature = ""
	_update_actions()


func _coop_text(key: String, values: Dictionary = {}) -> String:
	return LocalizationManager.text("battle.coop." + key, values)


func _setup_loading_overlay() -> void:
	_loading_overlay = ColorRect.new()
	_loading_overlay.name = "CoopBattleLoadingOverlay"
	_loading_overlay.color = Color(0.025, 0.07, 0.12, 1.0)
	_loading_overlay.z_index = 100
	_loading_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	get_parent().add_child(_loading_overlay)
	_loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_loading_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 140)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("101c2b")
	card_style.border_color = Color("328dd4")
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(14)
	card_style.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 12)
	card.add_child(content)
	_loading_label = Label.new()
	_loading_label.text = "Starting co-op battle…"
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.add_theme_font_size_override("font_size", 22)
	_loading_label.add_theme_color_override("font_color", Color("d6f2ff"))
	content.add_child(_loading_label)
	var detail := Label.new()
	detail.text = "Syncing both Trainers and Pokémon"
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 15)
	detail.add_theme_color_override("font_color", Color("a8bed2"))
	content.add_child(detail)
	_loading_cancel = Button.new()
	_loading_cancel.text = "Cancel"
	_loading_cancel.custom_minimum_size.y = 36
	var cancel_style := StyleBoxFlat.new()
	cancel_style.bg_color = Color("132b41")
	cancel_style.border_color = Color("456d94")
	cancel_style.set_border_width_all(1)
	cancel_style.set_corner_radius_all(8)
	_loading_cancel.add_theme_stylebox_override("normal", cancel_style)
	_loading_cancel.pressed.connect(func() -> void:
		await CoopService.party_action("cancel", {"reservationId": CoopService.activity.get("reservationId", "")}))
	content.add_child(_loading_cancel)


func _create_card(parent: Control, controller: String) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not embedded_hosts.is_empty():
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1c3040") if controller in ["p1", "p3"] else Color("302a3b")
	if not embedded_hosts.is_empty():
		style.bg_color.a = 0.78
	style.set_corner_radius_all(12)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var name_label := _label(column, controller, 20)
	var canvas := Control.new()
	canvas.custom_minimum_size.y = 110
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.clip_contents = true
	column.add_child(canvas)
	var sprite = load("res://scenes/battle/sprite_box.tscn").instantiate()
	sprite.web_sprite_upgrades_allowed = OS.has_feature("web") or OS.has_feature("mobile")
	canvas.add_child(sprite)
	sprite.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	sprite.size = Vector2(450, 293)
	sprite.scale = Vector2(0.62, 0.62)
	canvas.resized.connect(func() -> void: sprite.position = Vector2(canvas.size.x * 0.5 - 152, canvas.size.y * 0.5 - 90))
	var hp := ProgressBar.new()
	hp.custom_minimum_size.y = 16
	hp.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.set_corner_radius_all(6)
	hp.add_theme_stylebox_override("fill", fill)
	column.add_child(hp)
	var info := _label(column, "Waiting…", 16)
	var target := _button(column, "Select target", func() -> void: _select_target(controller))
	target.visible = false
	cards[controller] = {"panel": panel, "name": name_label, "sprite": sprite, "hp": hp,
		"info": info, "target": target, "details": "", "canvas": canvas}


func _pick_body(point: Vector2) -> String:
	var nearest := ""
	var distance := INF
	for controller: String in SLOTS:
		var card: Dictionary = cards[controller]
		# Even an unavailable HP card must shield the model behind it.
		if card.hp_target.get_rect().has_point(point):
			return ""
		if card.target.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		var rect: Rect2 = card.target.get_rect()
		if not rect.has_point(point):
			continue
		var candidate := point.distance_squared_to(rect.get_center())
		if candidate < distance:
			distance = candidate
			nearest = controller
	return nearest


func _position_native_targets() -> void:
	if not _native_mode or selected_move <= 0:
		return
	var stage: Control = embedded_hosts["stage"]
	var inverse := stage.get_global_transform().affine_inverse()
	var immersive := get_parent().get_node_or_null("ImmersiveHud")
	var model := _model_presenter()
	for controller: String in SLOTS:
		var card: Dictionary = cards.get(controller, {})
		var target := card.get("target") as Button
		if target == null:
			continue
		var allied := controller in ["p1", "p3"]
		var hud: Control = embedded_hosts["player_hud" if allied else "enemy_hud"]
		var row: Control = hud.active_info_rows[1 if controller in ["p3", "p4"] else 0]
		if immersive != null and immersive.coop_huds_active:
			row = immersive.coop_huds[controller]
		var hp: Button = card.hp_target
		var hp_rect := inverse * row.get_global_rect() if row.is_visible_in_tree() else Rect2()
		hp.position = hp_rect.position
		hp.size = hp_rect.size
		hp.visible = target.visible and hp_rect.has_area()

		var rect := Rect2()
		if model != null and model.handles(controller):
			rect = inverse * model.actor_visual_rect(controller)
		else:
			var sprite := _native_sprite(controller)
			if sprite != null and sprite.visible:
				var box: Control = embedded_hosts["player_sprite" if allied else "enemy_sprite"]
				# Sprite bounds are in parent coordinates, including the sprite's own scale.
				rect = inverse * sprite.get_parent().get_global_transform() * box._get_sprite_visual_rect_in_parent(sprite)
		target.mouse_filter = Control.MOUSE_FILTER_STOP if rect.has_area() else Control.MOUSE_FILTER_IGNORE
		if rect.has_area():
			var extent := (rect.size + Vector2(20, 20)).max(Vector2(76, 76))
			target.position = rect.get_center() - extent * 0.5
			target.size = extent
		else:
			target.size = Vector2.ZERO


func _model_presenter() -> Node:
	if not _native_mode:
		return null
	return embedded_hosts.get("model_presenter") as Node


func _prepare_model_roster() -> void:
	if _model_roster_preparing:
		return
	var model: Node = _model_presenter()
	if model == null:
		return
	_model_roster_preparing = true
	while is_inside_tree():
		var requested := _model_roster_key
		await model.await_prepared()
		if requested == _model_roster_key:
			_sync_native_fainted_models()
			break
	_model_roster_preparing = false


func _remember_native_captures(events: Array) -> void:
	for event: Dictionary in events:
		if event.get("kind") == "coopcapture" and bool(event.get("caught", false)):
			var target := str(event.get("target", ""))
			if target in SLOTS:
				_native_captured_controllers[target] = true


func _sync_native_fainted_models() -> void:
	if not is_inside_tree() or SettingsManager.battle_presentation_mode != "3d":
		return
	var model: Node = _model_presenter()
	if model == null:
		return
	for controller: String in _native_fainted_models:
		var index: int = model.actor_index(controller)
		if model.handles(controller) and model._combatant_key(index) == _native_fainted_models[controller]:
			# Ordered playback already holds its faint pose. Reconnects and
			# disabled animations apply that pose once the model is ready.
			model.hold_fainted_pose(controller)


func _sync_model_sprite_anchors() -> void:
	var model: Node = _model_presenter()
	for controller: String in SLOTS:
		var sprite := _native_sprite(controller)
		if sprite == null:
			continue
		if model != null and model.handles(controller):
			sprite.global_position = model.actor_anchor(controller)
			_model_anchored_sprites[controller] = true
		elif _model_anchored_sprites.has(controller) and _native_sprite_origins.has(controller):
			sprite.position = _native_sprite_origins[controller]
			_model_anchored_sprites.erase(controller)


func _sync() -> void:
	_latest = CoopService.view.duplicate(true)
	if _native_mode:
		_update_loading_overlay()
	if _native_mode:
		_sync_native_trainers()
	var battle_id := str(_latest.get("battleId", ""))
	if battle_id != displayed_battle:
		if _native_mode:
			_hide_native_trainers()
		if _native_mode:
			_native_pokemon_hover.hide_card()
			_native_move_hover.hide_card()
			_hovered_controller = ""
		_playback_event = {}
		_finished_return_started = false
		_returning_to_world = false
		_finished_return_retry_available = false
		_native_fainted_models.clear()
		_native_captured_controllers.clear()
		_epoch += 1
		_effects.cancel()
		if _native_move_router != null:
			_native_move_router.call("cancel_render")
		_cancel_native_attack_tween()
		displayed_battle = battle_id
		_voice_director.configure(battle_id, "trainer")
		displayed_cursor = -1
		_revision = -1
		selected_move = 0
		selected_target = ""
		if _native_mode:
			_native_log.clear_log()
		else:
			_log.clear()
			_log.add_text("Recent battle events\n")
		_apply_positions(_latest)
	if str(_latest.get("decisionId", "")) != _decision or _latest.get("locked", true):
		selected_move = 0
		selected_target = ""
		_bag_open = false
	_decision = str(_latest.get("decisionId", ""))
	if _native_mode and not _hovered_controller.is_empty():
		_show_coop_active_hover(_hovered_controller)
	# Establish playback before exposing the next decision controls.
	if not _playing and _revision != int(_latest.get("revision", -1)):
		_present()
	_update_actions()


func _update_loading_overlay() -> void:
	var starting: bool = CoopService.activity.get("status") == "starting"
	_loading_overlay.visible = starting or (CoopService.activity.get("status") == "active" and CoopService.view.is_empty())
	_loading_cancel.visible = starting and CoopService.activity.get("canCancel", false)


func _process(_delta: float) -> void:
	if _native_mode and not _capture_feedback_text.is_empty() and Time.get_ticks_msec() >= _capture_feedback_until_msec:
		_capture_feedback_text = ""
		_action_signature = ""
		_update_actions()
	if _connection == null and not _native_mode:
		return
	if _native_mode:
		# The panel can remain in the process list for one frame while its native
		# overlay is being torn down during the automatic world return.
		if is_instance_valid(_loading_overlay) and _loading_overlay.visible and is_instance_valid(_loading_label):
			_loading_label.text = "Starting co-op battle" + ".".repeat(1 + int(Time.get_ticks_msec() / 500) % 3)
		if is_instance_valid(_native_turn):
			_native_turn.hide_timer()
		_sync_model_sprite_anchors()
		_position_native_targets()
		var model: Node = _model_presenter()
		_sync_coop_camera_focus(model)
		var model_active: bool = model != null and model.active
		if model_active != _model_highlight_active:
			_model_highlight_active = model_active
			_refresh_target_highlight()
		_update_coop_sprite_hover()
		return
	_connection.text = "%s  ·  %s" % [
		"Partner connected" if CoopService.activity.get("partnerConnected", false) else "Partner disconnected — waiting for temporary AI",
		"Partner · " + _coop_text("status." + _trainer_choice_state("p3" if CoopService.view.get("participant") == "p1" else "p1"))]
	if CoopService.activity.get("status") != "active":
		_connection.text = "Both Trainers share this battle. Progress and rewards are saved by the server."
	else:
		var field: Dictionary = CoopService.view.get("field", {})
		for effect in [field.get("weather", ""), field.get("terrain", "")]:
			if not str(effect).is_empty(): _connection.text += "  ·  " + str(effect).capitalize()


func _sync_coop_camera_focus(model: Node) -> void:
	if model == null:
		return
	var controller := str(_latest.get("participant", ""))
	var choosing: bool = (
		CoopService.activity.get("status") == "active"
		and controller in ["p1", "p3"]
		and not _latest.get("locked", true)
		and not _latest.get("ended", false)
		and not _latest.get("legalActions", []).is_empty()
		and CoopService.pending_command.is_empty()
		and not _playing
	)
	model.set_coop_camera_focus(controller, choosing)


func _present() -> void:
	if _playing or _capture_animation_pending:
		return
	_playback_event = {}
	_playing = true
	_update_actions()
	var epoch := _epoch
	while _revision != int(_latest.get("revision", -1)):
		var snapshot := _latest.duplicate(true)
		var revision := int(snapshot.get("revision", -1))
		var cursor := int(snapshot.get("eventCursor", 0))
		var events: Array = snapshot.get("events", [])
		var fresh: Array = events.filter(func(event: Dictionary) -> bool: return int(event.get("seq", 0)) > displayed_cursor)
		# A capture receipt may arrive before the other Trainer commits a choice.
		# Do not consume its shared event cursor or freeze the chooser's controls.
		if fresh.any(func(event: Dictionary) -> bool: return event.get("kind") == "coopcapture" and not _capture_round_ready(snapshot, int(event.get("turn", -1)))):
			_playing = false
			_update_actions()
			return
		# Initial/reconnected snapshots snap directly to authority. Once this
		# client has joined the event stream, preserve every received event in
		# order; a slow client must not lose a final turn to a batch cap.
		var animate := displayed_cursor >= 0
		if displayed_cursor < 0:
			_apply_positions(snapshot)
		for event: Dictionary in fresh:
			if str(event.get("kind", "")) in ["switch", "drag", "replace", "detailschange"]:
				_remember_pokemon_name(str(event.get("actor", "")), str(event.get("details", "")))
			_append_event(event)
			if animate:
				_playback_event = event.duplicate(true)
				_prompt.text = _playback_message()
				await _animate_event(event, fresh)
				if epoch != _epoch:
					_playing = false
					_present.call_deferred()
					return
		_apply_positions(snapshot)
		_update_team_status()
		displayed_cursor = cursor
		_revision = revision
	_playback_event = {}
	_playing = false
	_update_actions()


func _apply_positions(snapshot: Dictionary) -> void:
	_presented_pokemon_names.clear()
	for position: Dictionary in snapshot.get("positions", []):
		_remember_pokemon_name(str(position.get("controller", "")), str(position.get("details", "")))
	if _native_mode:
		_apply_native_positions(snapshot)
		return
	for controller: String in SLOTS:
		var found := false
		for position: Dictionary in snapshot.get("positions", []):
			if position.get("controller") != controller:
				continue
			found = true
			var card: Dictionary = cards[controller]
			if position.get("fainted", false):
				card.sprite.clear_pokemon()
			else:
				_set_details(controller, str(position.get("details", "")))
			var own: bool = controller == snapshot.get("participant")
			var role := "YOU" if own else "PARTNER" if controller in ["p1", "p3"] else "OPPONENT " + ("1" if controller == "p2" else "2")
			card.name.text = role + "  ·  " + str(position.get("details", ""))
			card.name.modulate = ACCENT if own else Color.WHITE
			card.hp.value = float(position.get("hpPercent", 0))
			card.hp.get_theme_stylebox("fill").bg_color = Color("f87171") if card.hp.value <= 20 else Color("facc6b") if card.hp.value <= 50 else ACCENT
			var health := "%s%% HP" % str(position.get("hpPercent", 0))
			if own:
				for pokemon: Dictionary in snapshot.get("ownTeam", []):
					if pokemon.get("active", false):
						health = "%s / %s HP" % [str(pokemon.get("hp", 0)), str(pokemon.get("maxHp", 0))]
			card.info.text = "FAINTED" if position.get("fainted", false) else health + "  " + str(position.get("status", "")).to_upper()
			var boosts: Dictionary = position.get("boosts", {})
			for stat: String in boosts:
				if int(boosts[stat]) != 0 and not position.get("fainted", false):
					card.info.text += "  %s %+d" % [stat.to_upper(), int(boosts[stat])]
			card.sprite.modulate.a = 0.25 if position.get("fainted", false) else 1.0
		if not found:
			cards[controller].sprite.clear_pokemon()
			cards[controller].name.text = _role(controller).to_upper() + "  ·  No active Pokémon"
			cards[controller].info.text = ""
			cards[controller].hp.value = 0
			cards[controller].details = ""


func _remember_pokemon_name(controller: String, details: String) -> void:
	if controller not in SLOTS:
		return
	var name := details.split(",")[0].strip_edges()
	if name.is_empty():
		_presented_pokemon_names.erase(controller)
	else:
		_presented_pokemon_names[controller] = name


func _pokemon_name_for_command(controller: String) -> String:
	var name := str(_presented_pokemon_names.get(controller, ""))
	if not name.is_empty():
		return name
	for position: Dictionary in _latest.get("positions", []):
		if str(position.get("controller", "")) == controller:
			return str(position.get("details", "")).split(",")[0].strip_edges()
	return ""


func _apply_native_positions(snapshot: Dictionary) -> void:
	_native_fainted_models.clear()
	_remember_native_captures(snapshot.get("events", []))
	# Current servers distinguish captures directly; older servers can still
	# use the public event history/cache above. Never retain private receipts.
	for position: Dictionary in snapshot.get("positions", []):
		if position.has("captured"):
			var controller := str(position.get("controller", ""))
			if bool(position.captured):
				_native_captured_controllers[controller] = true
			else:
				_native_captured_controllers.erase(controller)
	_native_turn.set_turn(int(snapshot.get("turn", 0)))
	_apply_native_field(snapshot)
	var own_team: Array = snapshot.get("ownTeam", [])
	_native_party.set_party(own_team)
	_native_party.set_empty_slots_visible(false)
	# Compact slots intentionally keep placeholders in singles. Doubles only
	# exposes this Trainer's actual roster, never their partner's switches.
	for index in range(_native_party.get_child_count()):
		(_native_party.get_child(index) as Control).visible = index < own_team.size()
	var partner_team: Array = snapshot.get("partnerTeam", [])
	# Keep each Trainer's three party slots together even when one roster is short.
	var first_team: Array = own_team if snapshot.get("participant") == "p1" else partner_team
	var second_team: Array = partner_team if snapshot.get("participant") == "p1" else own_team
	var allied_team: Array = []
	for team: Array in [first_team, second_team]:
		for index in range(3):
			allied_team.append(team[index] if index < team.size() else null)
	_allied_party.set_party(allied_team)
	_allied_party.set_empty_slots_visible(true)
	var opponent_team: Array = []
	for index in range(mini(6, int(snapshot.get("opponentPartySize", 0)))):
		opponent_team.append({"unrevealed": true})
	for position: Dictionary in snapshot.get("positions", []):
		var controller := str(position.get("controller", ""))
		if controller not in ["p2", "p4"]:
			continue
		var index := 0 if controller == "p2" else 1
		if index >= opponent_team.size():
			continue
		opponent_team[index] = {"species": str(position.get("details", "")).split(",")[0].strip_edges(),
			"hp": int(position.get("hpPercent", 0)), "maxHp": 100,
			"types": position.get("types", []), "possibleAbilities": position.get("possibleAbilities", []),
			"speed": position.get("speed", {}),
			"fainted": bool(position.get("fainted", false)),
			"active": not bool(position.get("fainted", false)) and int(position.get("hpPercent", 0)) > 0}
		_opponent_party.set_party(opponent_team)
	_opponent_party.set_empty_slots_visible(false)
	var active: Dictionary = {}
	for position: Dictionary in snapshot.get("positions", []):
		active[str(position.get("controller", ""))] = position
	for side: String in ["player", "enemy"]:
		var controllers := ["p1", "p3"] if side == "player" else ["p2", "p4"]
		var sprite_box: Control = embedded_hosts[side + "_sprite"]
		var hud: Control = embedded_hosts[side + "_hud"]
		var species: Array[String] = []
		var shiny: Array[bool] = []
		for row_index in range(2):
			var controller: String = controllers[row_index]
			var owner_label: Label = hud.active_info_rows[row_index].get_node("CoopOwnerLabel")
			owner_label.text = (_trainer_name(controller) + (" · YOU" if controller == snapshot.get("participant") else "")) if side == "player" else "OPPONENT %s" % (row_index + 1)
			var position: Dictionary = active.get(controller, {})
			var stat_panel := _stat_overlays[controller] as StatStagePanel
			stat_panel.set_stat_stages(position.get("boosts", {}) if not position.get("fainted", false) else {})
			var details := str(position.get("details", ""))
			var name := details.split(",")[0].strip_edges() if not details.is_empty() else ""
			var fainted := bool(position.get("fainted", false))
			species.append("" if fainted else name)
			shiny.append(details.to_lower().contains("shiny"))
			if position.is_empty():
				hud.set_double_position(row_index, {})
				continue
			var level := int(position.get("level", 0))
			var gender := ""
			for detail: String in details.split(","):
				var part := detail.strip_edges()
				if level <= 0 and part.begins_with("L") and part.substr(1).is_valid_int():
					level = int(part.substr(1))
				elif part in ["M", "F"]:
					gender = part
			var hp := int(round(float(position.get("hpPercent", 0))))
			var max_hp := 100
			if controller == snapshot.get("participant"):
				for pokemon: Dictionary in snapshot.get("ownTeam", []):
					if pokemon.get("active", false):
						hp = int(pokemon.get("hp", hp))
						max_hp = maxi(1, int(pokemon.get("maxHp", max_hp)))
						break
			hud.set_double_position(row_index, {"species": name, "level": level,
				"gender": gender, "shiny": shiny[row_index], "hp": hp,
				"maxHp": max_hp, "status": str(position.get("status", ""))})
		sprite_box.set_double_pokemon_species(species[0], species[1],
			"back" if side == "player" else "front", shiny[0], shiny[1])
		var model: Node = _model_presenter()
		if model != null:
			for row_index in 2:
				var controller: String = controllers[row_index]
				var position: Dictionary = active.get(controller, {})
				var fainted := bool(position.get("fainted", false))
				var model_species := species[row_index]
				if SettingsManager.battle_presentation_mode == "3d" and fainted:
					# The sprite fallback remains empty; native wild faints stay
					# on the floor until the screen closes or a Trainer switches.
					model_species = str(position.get("details", "")).split(",")[0].strip_edges()
				if _native_captured_controllers.has(controller):
					model_species = "" # Server captures also mark their slot fainted.
				var index: int = model.actor_index(controller)
				model.set_combatant(index, model_species, shiny[row_index], false, str(position.get("skinItemId", "")))
				if fainted and not model_species.is_empty():
					_native_fainted_models[controller] = model._combatant_key(index)
		for controller: String in controllers:
			var position: Dictionary = active.get(controller, {})
			_set_native_status(controller, str(position.get("status", "")) if not position.get("fainted", false) else "")
	var model: Node = _model_presenter()
	if model != null:
		var roster: Array[String] = []
		for controller: String in ["p1", "p2", "p3", "p4"]:
			var index: int = model.actor_index(controller)
			roster.append(model._combatant_key(index))
		var roster_key := "|".join(roster)
		if roster_key != _model_roster_key:
			_model_roster_key = roster_key
			_prepare_model_roster.call_deferred()
	_sync_native_fainted_models()
	_position_coop_stat_overlays.call_deferred()


func _apply_native_field(snapshot: Dictionary) -> void:
	var battle: Control = get_parent() as Control
	if battle == null:
		return
	var field: Dictionary = snapshot.get("field", {})
	var weather := str(field.get("weather", "")).strip_edges()
	var terrain := str(field.get("terrain", "")).strip_edges()
	var effects: Array = []
	if not weather.is_empty() and weather != "none":
		effects.append({"effectType": "weather", "effectId": weather})
	if not terrain.is_empty() and terrain != "none":
		effects.append({"effectType": "fieldCondition", "effectGroup": "terrain", "effectId": terrain})
	battle.field_timers_panel.set_effects(effects, int(snapshot.get("turn", 0)))
	battle.weather_presentation.update_weather(weather)
	battle.weather_presentation.update_terrain(terrain)


func _set_native_status(controller: String, status: String) -> void:
	var overlay: StatusConditionOverlay = _status_overlays.get(controller) as StatusConditionOverlay
	if overlay != null:
		overlay.set_condition(status if SettingsManager.battle_animations else "")
	var model: Node = _model_presenter()
	if model != null and controller in SLOTS:
		model.set_status_condition(model.actor_index(controller), status if SettingsManager.battle_animations else "")


func _position_coop_stat_overlays() -> void:
	if not _native_mode or _stat_overlays.is_empty():
		return
	var stage: Control = embedded_hosts["stage"]
	var immersive: Node = get_parent().get_node_or_null("ImmersiveHud")
	var inverse := stage.get_global_transform().affine_inverse()
	for controller: String in _stat_overlays:
		var panel := _stat_overlays[controller] as StatStagePanel
		if not panel.visible:
			continue
		var hud: Control = embedded_hosts["player_hud"] if controller in ["p1", "p3"] else embedded_hosts["enemy_hud"]
		var row_index := 1 if controller in ["p3", "p4"] else 0
		var row: Control = hud.active_info_rows[row_index]
		panel.reset_size()
		if immersive != null and immersive.coop_huds_active and immersive.coop_huds.has(controller):
			var card: Control = immersive.coop_huds[controller]
			panel.scale = card.scale
			panel.position = card.position + Vector2((card.size.x - panel.size.x) * card.scale.x * 0.5, card.size.y * card.scale.y + 4.0)
			continue
		var row_rect := row.get_global_rect()
		var hud_rect := hud.get_global_rect()
		var center := inverse * Vector2(row_rect.get_center().x, hud_rect.end.y + 5.0)
		panel.position = Vector2(center.x - panel.size.x * 0.5, center.y)


func _set_details(controller: String, details: String, force := false) -> void:
	var card: Dictionary = cards[controller]
	if details.is_empty() or (not force and card.details == details and not card.sprite.current_single_species.is_empty()):
		return
	if force:
		card.sprite.clear_pokemon()
	card.details = details
	card.sprite.modulate = Color.WHITE
	card.sprite.set_single_pokemon_species(details.split(",")[0].strip_edges(), "back" if controller in ["p1", "p3"] else "front", details.contains(", shiny"))


func _own_active_species() -> String:
	for pokemon: Dictionary in CoopService.view.get("ownTeam", []):
		if pokemon.get("active", false):
			return str(pokemon.get("species", "")).strip_edges()
	return ""


func _target_prompt() -> String:
	var species := _own_active_species()
	for move: Dictionary in CoopService.view.get("moves", []):
		if int(move.get("slot", 0)) == selected_move:
			var move_name := str(move.get("name", "")).strip_edges()
			if not species.is_empty() and not move_name.is_empty():
				if _mega_evolution_selected:
					return "%s will Mega Evolve and use %s. Choose a target." % [species, move_name]
				if _z_move_selected:
					return "%s will use a Z-Move with %s. Choose a target." % [species, move_name]
				return "%s will use %s. Choose a target." % [species, move_name]
	return "Choose a target."


func playback_focus_controller() -> String:
	if not _playing:
		return ""
	var controller := str(_playback_event.get("target" if _playback_event.get("kind") == "-miss" else "actor", ""))
	return controller if controller in SLOTS else ""


func _playback_actor_label(controller: String) -> String:
	var species := _pokemon_name_for_command(controller)
	var pokemon := BattleEventTextFormatter.new().format_pokemon_identity("", species)
	if controller in ["p1", "p3"]:
		return _coop_text("actor_owned", {"name": _trainer_name(controller), "pokemon": pokemon})
	if controller in ["p2", "p4"]:
		return _coop_text("actor_wild" if str(CoopService.activity.get("activityId", "")).begins_with("wild_") else "actor_opponent",
			{"slot": 1 if controller == "p2" else 2, "pokemon": pokemon})
	return pokemon


func _playback_message() -> String:
	if _playback_event.is_empty():
		return _coop_text("playing")
	var event := _playback_event
	var controller := str(event.get("actor", ""))
	var actor := _playback_actor_label(controller)
	var formatter := BattleEventTextFormatter.new()
	var text := ""
	match str(event.get("kind", "")):
		"move": text = formatter.format_move_event(actor, str(event.get("move", "")))
		"faint": text = formatter.format_faint_event(actor)
		"cant": text = formatter.format_cant_event({"actor": actor})
		"-miss": text = formatter.format_miss_event({"actor": actor, "target": _playback_actor_label(str(event.target)) if event.has("target") else ""})
		"-damage":
			text = formatter.format_direct_damage_message(actor, float(event.get("damagePercent", 0)), float(event.get("damagePercent", 0)) > 0, false)
			if text.is_empty():
				text = _coop_text("hp_state", {"actor": actor, "percent": event.get("hpPercent", 0)})
		"-heal": text = LocalizationManager.text("battle.event.heal.generic", {"target": actor})
		"-status", "-curestatus":
			text = formatter.format_status_event({"target": actor, "status": event.get("status", ""), "state": "end" if event.kind == "-curestatus" else "start"})
		"-boost", "-unboost":
			text = formatter.format_stat_change_event({"target": actor, "stat": event.get("stat", ""),
				"amount": -abs(int(event.get("amount", 1))) if event.kind == "-unboost" else abs(int(event.get("amount", 1)))})
		"-mega": text = formatter.format_mega_event(actor, str(event.get("species", "")))
		"-primal": text = formatter.format_primal_event(actor, str(event.get("species", "")))
		"switch", "drag", "replace":
			var pokemon := formatter.format_pokemon_identity("", str(event.get("details", "")).split(",")[0].strip_edges())
			if controller in ["p2", "p4"] and str(CoopService.activity.get("activityId", "")).begins_with("wild_"):
				text = LocalizationManager.text("battle.event.wild_appeared", {"pokemon": pokemon})
			else:
				text = formatter.format_opponent_switch_battle_message(_trainer_name(controller) if controller in ["p1", "p3"] else _opponent_title(), pokemon)
		"coopcapture": text = _coop_text("capture_playing", {"name": _trainer_name(controller)})
		"-weather", "-fieldstart", "-fieldend":
			text = formatter.format_field_effect_event({"effect": event.get("effect", ""),
				"state": "end" if event.kind == "-fieldend" or event.get("effect") == "none" else "start", "effectType": "weather" if event.kind == "-weather" else "field"})
		"-start", "-end": text = formatter.format_pokemon_effect_event({"target": actor, "effect": event.get("condition", ""), "state": "end" if event.kind == "-end" else "start"})
	return text if not text.is_empty() else _coop_text("playing")


func _trainer_choice_state(controller: String) -> String:
	var view: Dictionary = CoopService.view
	var local: bool = controller == view.get("participant", "p1")
	var phase := str(CoopService.activity.get("status", "starting"))
	if local and _playing:
		return "playing"
	if not local and CoopService.activity.get("partnerConnected", true):
		var presentation: Dictionary = CoopService.activity.get("partnerPresentation", {})
		if presentation.get("phase") == "playing":
			return "playing"
	if phase == "cancelled" or phase == "finished" or view.get("ended", false):
		return "finished"
	if phase == "starting" or view.is_empty():
		return "connecting"
	if not local and not CoopService.activity.get("partnerConnected", true):
		return "disconnected"
	var exit_request: Dictionary = view.get("exitRequest", {}) if view.get("exitRequest") is Dictionary else {}
	if not exit_request.is_empty():
		return "waiting" if exit_request.get("requestedBy") == controller else "confirming"
	if not local:
		if view.get("partnerReady", false):
			if _native_mode and _playing and _native_turn.current_turn > 0 and int(view.get("turn", 0)) > _native_turn.current_turn:
				return "ready_next"
			return "ready"
		var presentation: Dictionary = CoopService.activity.get("partnerPresentation", {})
		# A new server decision does not mean the other screen finished the turn.
		# Missing, expired or lagging reports stay neutral (including older clients).
		if presentation.get("phase") == "idle" and int(presentation.get("eventCursor", -1)) == int(view.get("eventCursor", 0)):
			return "choosing"
		return "waiting"
	if not CoopService.pending_command.is_empty() or CoopService.command_in_flight:
		return "sending" if CoopService.command_in_flight else "checking"
	if view.get("locked", true):
		# A lock may mean no action is required (e.g. the partner must switch).
		# Only mark a local choice Ready once its acceptance was confirmed.
		return "ready" if not CoopService.confirmed_decision_id.is_empty() and CoopService.confirmed_decision_id == view.get("decisionId") else "waiting"
	return "switching" if view.get("forceSwitch", false) else "choosing"


func _update_team_status() -> void:
	if not _native_mode or not is_instance_valid(_native_vs):
		return
	var trainers: Array = []
	for controller: String in ["p1", "p3"]:
		trainers.append({"name": _trainer_name(controller), "local": controller == CoopService.view.get("participant", "p1"),
			"state": _trainer_choice_state(controller)})
	_native_vs.show_team_status(trainers, [{"name": _opponent_title()}])


func _update_actions() -> void:
	CoopService.report_presentation(displayed_battle, displayed_cursor, _playing)
	_update_team_status()
	var signature := JSON.stringify([CoopService.activity.get("status"), CoopService.view.get("revision"),
		CoopService.pending_command.get("idempotencyKey"), CoopService.command_in_flight,
		CoopService.activity.get("partnerConnected"), CoopService.view.get("partnerReady"), CoopService.activity.get("partnerPresentation"),
		_returning_to_world, selected_move, _playing, _bag_open,
		_mega_evolution_selected, _z_move_selected])
	if signature == _action_signature:
		return
	_action_signature = signature
	if _native_mode:
		_sync_action_scroll.call_deferred()
		_native_moves.set_input_disabled(false)
		_native_moves.visible = false
		_native_utility.set_action_visible("bag", false)
		_native_utility.set_action_visible("run", false)
		_wait_button.visible = false
		_cancel_target_button.visible = false
		_set_native_mechanic_buttons(false, false)
		_native_party.set_selection_enabled(false)
	if not _native_mode:
		var last_capture: Dictionary = CoopService.view.get("lastCapture", {}) if CoopService.view.get("lastCapture") is Dictionary else CoopService.activity.get("lastCapture", {}) if CoopService.activity.get("lastCapture") is Dictionary else {}
		_capture_status.text = ""
		if not last_capture.is_empty():
			_capture_status.text = "Caught! Your Pokémon will be saved when the shared battle finishes." if last_capture.get("caught", false) else "The Pokémon escaped from your ball (%s shakes)." % str(last_capture.get("shakeCount", 0))
		var acquisitions: Array = CoopService.activity.get("captures", CoopService.view.get("captures", []))
		if not acquisitions.is_empty():
			var location: Dictionary = acquisitions[0].get("storageLocation", {})
			_capture_status.text = "Caught Pokémon saved to your party." if location.get("type") == "party" else "Caught Pokémon saved to your PC."
		_capture_status.visible = not _capture_status.text.is_empty()
	for child in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	for card: Dictionary in cards.values():
		card.target.visible = false
		if _native_mode:
			card.hp_target.hide()
	if _native_mode:
		_refresh_target_highlight()
	var phase := str(CoopService.activity.get("status", "starting"))
	if not _native_mode:
		_header.text = "CO-OP  /  TURN %s" % str(CoopService.view.get("turn", 1))
	if phase in ["finished", "cancelled"]:
		var outcomes := {"win": "Victory — both Trainers won.", "loss": "Both teams were defeated.", "draw": "The battle ended in a draw."}
		_prompt.text = "Battle start cancelled." if phase == "cancelled" else str(outcomes.get(CoopService.activity.get("outcome"), "Battle finished."))
		if phase == "finished" and CoopService.activity.get("escaped", false):
			_prompt.text = "Both Trainers fled from the wild battle."
		elif phase == "finished" and CoopService.activity.get("forfeited", false):
			_prompt.text = "Both Trainers forfeited the battle."
		if _playing:
			_prompt.text = _playback_message()
		elif _returning_to_world:
			_prompt.text = _coop_text("returning")
		elif phase == "finished" and _final_event_playback_pending():
			_prompt.text = _coop_text("sync_final")
		if phase == "finished" and not _finished_return_started:
			_finished_return_started = true
			_auto_return_after_finish.call_deferred()
		if phase == "cancelled" or _finished_return_retry_available:
			_button(_actions, "Return to the world", func() -> void:
				var world := GameState.get_world()
				if world != null: await world.call("finish_coop_activity"))
		return


	if phase == "starting" or CoopService.view.is_empty():
		_prompt.text = "Connecting both Trainers…"
		if CoopService.activity.get("canCancel", false) and not _native_mode:
			_button(_actions, "Cancel start", func() -> void: await CoopService.party_action("cancel", {"reservationId": CoopService.activity.reservationId}))
		return
	if _playing:
		_prompt.text = _playback_message()
		_show_capture_feedback_in_prompt()
		return
	if not CoopService.pending_command.is_empty() or CoopService.command_in_flight:
		_prompt.text = _coop_text("sending") if CoopService.command_in_flight else _coop_text("checking")
		if not CoopService.command_in_flight:
			_button(_actions, _coop_text("retry"), func() -> void: await CoopService.retry_command())
		return
	if _capture_animation_pending:
		_prompt.text = _coop_text("preparing")
		return
	var exit_request: Dictionary = CoopService.view.get("exitRequest", {}) if CoopService.view.get("exitRequest") is Dictionary else {}
	if not exit_request.is_empty() and not CoopService.view.get("ended", false):
		var fleeing: bool = exit_request.get("type") == "run"
		if exit_request.get("requestedBy") == CoopService.view.get("participant"):
			if CoopService.activity.get("partnerConnected", true):
				_prompt.text = "Waiting for your partner to agree to flee…" if fleeing else "Waiting for your partner to agree to forfeit…"
			else:
				_prompt.text = "Partner disconnected — ending the battle…"
		else:
			_prompt.text = "Your partner wants to flee. Do you agree?" if fleeing else "Your partner wants to forfeit. Both Trainers will lose. Do you agree?"
			for action: Dictionary in CoopService.view.get("legalActions", []):
				var staying: bool = action.get("type") == "reject-exit"
				var label := "Stay and choose again" if staying else "Agree to flee" if fleeing else "Agree to forfeit"
				if not _native_mode:
					label = "Stay — both choose again" if staying else "Agree — flee together" if fleeing else "Agree — forfeit together"
				_decision_button(label, "secondary" if staying else "primary", func() -> void: await CoopService.submit_action(action))
		return
	if _playing or CoopService.view.get("ended", false) or CoopService.view.get("locked", true):
		if _playing:
			_prompt.text = _playback_message()
		elif CoopService.view.get("ended", false):
			_prompt.text = _coop_text("saving")
		elif not CoopService.activity.get("partnerConnected", true):
			_prompt.text = _coop_text("disconnected", {"name": _trainer_name("p3" if CoopService.view.get("participant") == "p1" else "p1")})
		elif not CoopService.view.get("partnerReady", false):
			var confirmed: bool = not CoopService.confirmed_decision_id.is_empty() and CoopService.confirmed_decision_id == CoopService.view.get("decisionId")
			var partner := "p3" if CoopService.view.get("participant") == "p1" else "p1"
			var partner_state := _trainer_choice_state(partner)
			var message := "waiting_partner_playback" if partner_state == "playing" else "waiting_partner_confirmed" if confirmed else "waiting_partner" if partner_state == "choosing" else "waiting_partner_sync"
			_prompt.text = _coop_text(message, {"name": _trainer_name(partner)})
		else:
			_prompt.text = _coop_text("preparing")
		_show_capture_feedback_in_prompt()
		return
	_prompt.text = "Choose a replacement from your team." if CoopService.view.get("forceSwitch", false) else BattleEventTextFormatter.new().format_action_prompt(_own_active_species())
	if _native_mode:
		var can_mega := _has_mechanic_action("mega")
		var can_z_move := _has_mechanic_action("zMove")
		if not can_mega:
			_mega_evolution_selected = false
		if not can_z_move:
			_z_move_selected = false
		_set_native_mechanic_buttons(can_mega, can_z_move)
		var display_moves: Array = []
		for move: Dictionary in CoopService.view.get("moves", []):
			display_moves.append(_native_move_display_data(move))
		_native_moves.set_moves(display_moves)
		_native_moves.set_input_disabled(selected_move > 0)
		_native_moves.visible = not display_moves.is_empty() and not CoopService.view.get("forceSwitch", false) and not _bag_open
		_native_party.set_selection_enabled(true)
		for slot_index in range(_native_party.get_child_count()):
			var party_slot := _native_party.get_child(slot_index) as Button
			if party_slot == null:
				continue
			var legal := false
			for action: Dictionary in CoopService.view.get("legalActions", []):
				if action.get("type") == "switch" and int(action.get("slot", 0)) == slot_index + 1:
					legal = true
			party_slot.disabled = not legal
	var capture_options: Dictionary = CoopService.view.get("captureOptions", {}) if CoopService.view.get("captureOptions") is Dictionary else {}
	if not capture_options.is_empty():
		if _native_mode:
			_native_utility.set_action_visible("bag", true)
			_native_utility.set_action_label("bag", "BAG")
		else:
			var bag_button := _button(_actions, "Bag — catch your own target", func() -> void:
				_bag_open = not _bag_open
				selected_move = 0
				_update_actions())
			bag_button.tooltip_text = "Only your assigned wild Pokémon can be caught. Either Trainer can attack either target."
		if _bag_open:
			if not capture_options.get("storageAvailable", false):
				_label(_actions, "Your party and PC are full. No ball will be used.", 17)
			elif capture_options.get("balls", []).is_empty():
				_label(_actions, "You have no available Poké Balls.", 17)
			else:
				for ball: Dictionary in capture_options.get("balls", []):
					var item_id: String = str(ball.get("itemId", ""))
					var quantity := maxi(0, int(ball.get("quantity", 0)))
					var item_name := ItemLocalization.display_name(item_id, item_id.replace("-", " ").capitalize())
					if _native_mode:
						_decision_ball_button(item_id, item_name, quantity, func() -> void: await _submit_capture_with_preview(item_id))
					else:
						_button(_actions, "%s ×%d — your target" % [item_name, quantity], func() -> void: await _submit_capture_with_preview(item_id))
			if _native_mode:
				_decision_button("Back to battle", "secondary", func() -> void:
					_bag_open = false
					_action_signature = ""
					_update_actions())
	for action: Dictionary in CoopService.view.get("legalActions", []):
		if action.get("type") == "run":
			if _native_mode:
				_native_utility.set_action_visible("run", true)
				_native_utility.set_action_label("run", "Run")
			else:
				_button(_actions, "Run — ask your partner", func() -> void: await CoopService.submit_action(action))
		elif action.get("type") == "forfeit":
			if _native_mode:
				_native_utility.set_action_visible("run", true)
				_native_utility.set_action_label("run", "Forfeit")
			else:
				var forfeit_button := _button(_actions, "Forfeit — ask your partner", func() -> void: await CoopService.submit_action(action))
				forfeit_button.tooltip_text = "Both Trainers must agree. Forfeiting counts as a loss with the normal defeat penalty."
		elif action.get("type") == "wait":
			if _native_mode:
				_wait_button.visible = true
			else:
				var wait_button := _button(_actions, "Wait — skip my action", func() -> void: await CoopService.submit_action(action))
				wait_button.tooltip_text = "Use no PP and give your partner another catch attempt. Wild Pokémon still act."
	if not _native_mode:
		var moves := GridContainer.new()
		moves.columns = 2
		_actions.add_child(moves)
		for move: Dictionary in CoopService.view.get("moves", []):
			var slot := int(move.get("slot", 0))
			var choices := _move_actions(slot)
			var button := _button(moves, "%s  ·  %s PP" % [str(move.get("name", "")), str(move.get("pp", 0))], func() -> void: _select_move(slot))
			button.disabled = choices.is_empty()
			button.modulate = ACCENT if selected_move == slot else Color.WHITE
	if selected_move > 0:
		_prompt.text = _target_prompt()
		if _native_mode:
			_native_utility.set_action_visible("bag", false)
			_native_utility.set_action_visible("run", false)
			_wait_button.visible = false
			_cancel_target_button.visible = true
			_native_party.set_selection_enabled(false)
		else:
			_button(_actions, "Cancel target selection", _cancel_target_selection)
		var legal_targets: Array[String] = []
		for action: Dictionary in _move_actions(selected_move):
			for controller: String in SLOTS:
				if action.get("target") == LOCATIONS[controller]:
					cards[controller].target.visible = true
					if _native_mode:
						# Later HUD children can intercept input even at a lower z-index.
						cards[controller].target.move_to_front()
						cards[controller].hp_target.move_to_front()
					else:
						cards[controller].target.text = "Target " + _role(controller)
					if not legal_targets.has(controller):
						legal_targets.append(controller)
		if not legal_targets.has(selected_target):
			selected_target = ""
		if _native_mode:
			_hide_coop_pokemon_hover()
			_hide_coop_move_hover()
			_position_native_targets()
		_refresh_target_highlight()
	if not _native_mode:
		var switches := HBoxContainer.new()
		_actions.add_child(switches)
		for action: Dictionary in CoopService.view.get("legalActions", []):
			if action.get("type") != "switch": continue
			var pokemon: Dictionary = CoopService.view.get("ownTeam", [])[int(action.slot) - 1]
			_button(switches, "%s\n%s/%s HP" % [str(pokemon.get("species", "")), str(pokemon.get("hp", 0)), str(pokemon.get("maxHp", 0))], func() -> void: await CoopService.submit_action(action))
	else:
		_show_capture_feedback_in_prompt()


func _show_capture_feedback_in_prompt() -> void:
	if (
		_native_mode and not _playing and not _capture_animation_pending
		and not CoopService.view.get("locked", true) and not CoopService.view.get("ended", false)
		and not _capture_feedback_text.is_empty()
	):
		_prompt.text = _capture_feedback_text


func _submit_capture_with_preview(item_id: String) -> void:
	if _capture_animation_pending:
		return
	var options: Dictionary = CoopService.view.get("captureOptions", {}) if CoopService.view.get("captureOptions") is Dictionary else {}
	_capture_target_controller = str(options.get("targetController", "p2" if CoopService.view.get("participant") == "p1" else "p4"))
	_capture_animation_pending = _native_mode
	await CoopService.submit_capture(item_id)
	if not is_inside_tree():
		return
	_capture_animation_pending = false
	_action_signature = ""
	_update_actions()
	if _revision != int(_latest.get("revision", -1)):
		_present.call_deferred()


func _capture_round_ready(view: Dictionary, chosen_turn: int) -> bool:
	return (bool(view.get("locked", false)) and bool(view.get("partnerReady", false))) or int(view.get("turn", -1)) > chosen_turn or bool(view.get("ended", false))


func _play_native_capture_preview(item_id: String, accepted: Dictionary) -> void:
	var model := _model_presenter()
	if model != null and model.handles(_capture_target_controller):
		await model.capture(_capture_target_controller, str(accepted.get("itemId", item_id)),
			clampi(int(accepted.get("shakeCount", 0)), 0, 3), bool(accepted.get("caught", false)))
		return
	var target := _native_sprite(_capture_target_controller)
	var capture_player: CaptureBallAnimationPlayer = embedded_hosts.get("capture_player") as CaptureBallAnimationPlayer
	if target == null or capture_player == null:
		return
	var center := target.get_global_transform_with_canvas().origin
	await capture_player.play_capture_preview(str(accepted.get("itemId", item_id)),
		clampi(int(accepted.get("shakeCount", 0)), 0, 3), bool(accepted.get("caught", false)),
		Rect2(center - Vector2(48, 48), Vector2(96, 96)))


func set_capture_target_visible(is_visible: bool) -> void:
	var target := _native_sprite(_capture_target_controller)
	if target != null:
		target.visible = is_visible


func _auto_return_after_finish() -> void:
	# A finished receipt can arrive before the last turn's event playback ends.
	# Let a confirmed throw and the final events reach the screen first.
	var playback_deadline := Time.get_ticks_msec() + 30000
	while is_inside_tree() and _final_event_playback_pending() and Time.get_ticks_msec() < playback_deadline:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var world := GameState.get_world()
	if world != null:
		_returning_to_world = true
		_update_actions()
		await world.call("finish_coop_activity")
	if not is_inside_tree():
		return
	if not is_instance_valid(world) or (CoopService.activity.get("status") == "finished" and not bool(world.get("coop_finishing"))):
		_returning_to_world = false
		_finished_return_retry_available = true
		_action_signature = ""
		_update_actions()


func _final_event_playback_pending() -> bool:
	if _capture_animation_pending or _playing:
		return true
	# The settled escape receipt already proves that both Trainers left safely.
	# There is no finishing attack to wait for in a later terminal projection.
	if CoopService.activity.get("status") == "finished" and CoopService.activity.get("escaped", false):
		return false
	# Settlement can reach this client before its poll receives the terminal
	# projection.  Do not leave the scene with an older cursor: the other
	# Trainer's finishing move must play on both clients.
	if CoopService.activity.get("status") == "finished" and not bool(_latest.get("ended", false)):
		return true
	return displayed_cursor < int(_latest.get("eventCursor", 0))


func _native_move_display_data(move: Dictionary) -> Dictionary:
	var prepared := move.duplicate(true)
	prepared["disabled"] = move.get("disabled", false) == true or _move_actions(int(move.get("slot", 0))).is_empty()
	# The public protocol carries Z-Move metadata or null. MoveSlot uses boolean
	# presentation flags; never pass that nullable object through as a UI flag.
	prepared["zMove"] = false
	prepared["zMoveUnavailable"] = false
	if _mega_evolution_selected:
		prepared["name"] = "MEGA · " + str(prepared.get("name", ""))
	elif _z_move_selected:
		var z_move: Variant = move.get("zMove")
		if z_move is Dictionary and not str(z_move.get("name", "")).is_empty():
			prepared["name"] = z_move["name"]
			prepared["id"] = z_move["name"]
			prepared["type"] = z_move.get("type", prepared.get("type", ""))
			prepared["zMove"] = true
		else:
			prepared["disabled"] = true
			prepared["zMoveUnavailable"] = true
	return prepared


func _move_actions(slot: int) -> Array:
	return CoopService.view.get("legalActions", []).filter(func(action: Dictionary) -> bool:
		if action.get("type") != "move" or action.get("slot") != slot:
			return false
		if _mega_evolution_selected:
			return action.get("mega", false)
		if _z_move_selected:
			return action.get("zMove", false)
		return not action.get("mega", false) and not action.get("zMove", false)
	)


func _has_mechanic_action(mechanic: String) -> bool:
	for action: Dictionary in CoopService.view.get("legalActions", []):
		if action.get("type") == "move" and action.get(mechanic, false):
			return true
	return false


func _disconnect_mechanic_button(button: TextureButton) -> void:
	# The single-battle controller owns these scene nodes normally. Co-op has no
	# BattleState request, so replace that handler with the server-view action flow.
	for connection: Dictionary in button.get_signal_connection_list("pressed"):
		var callable: Callable = connection.get("callable") as Callable
		if callable.is_valid():
			button.pressed.disconnect(callable)


func _mechanic_moves() -> Array:
	return CoopService.view.get("moves", [])


func _set_native_mechanic_buttons(can_mega: bool, can_z_move: bool) -> void:
	if _native_mechanics == null:
		return
	var available := (can_mega or can_z_move) and selected_move <= 0 and not _bag_open and not _playing
	_native_mechanics.visible = available
	embedded_hosts["stage"].owner.call("_update_mechanic_glow",
		available and can_z_move, _z_move_selected or _mega_evolution_selected)
	if _mega_evolution_button != null:
		_mega_evolution_button.visible = can_mega
		_mega_evolution_button.disabled = not available or not can_mega
		_mega_evolution_button.modulate = Color(1.0, 0.82, 0.2, 1.0) if _mega_evolution_selected else Color.WHITE
	if _z_move_button != null:
		var available_z_moves: Array = []
		for move: Dictionary in _mechanic_moves():
			if move.get("zMove") is Dictionary:
				available_z_moves.append(move["zMove"])
		# Reuse the ordinary battle icon resolver, including signature fallback.
		if can_z_move:
			embedded_hosts["stage"].owner.call("_update_z_move_button_icon", available_z_moves)
		_z_move_button.visible = can_z_move
		_z_move_button.disabled = not available or not can_z_move
		_z_move_button.modulate = Color(1.0, 0.72, 0.24, 1.0) if _z_move_selected else Color.WHITE


func _toggle_mega_evolution() -> void:
	if not _native_mode or _playing or selected_move > 0 or _bag_open or not _has_mechanic_action("mega"):
		return
	_mega_evolution_selected = not _mega_evolution_selected
	if _mega_evolution_selected:
		_z_move_selected = false
	_action_signature = ""
	_update_actions()


func _toggle_z_move() -> void:
	if not _native_mode or _playing or selected_move > 0 or _bag_open or not _has_mechanic_action("zMove"):
		return
	_z_move_selected = not _z_move_selected
	if _z_move_selected:
		_mega_evolution_selected = false
	_action_signature = ""
	_update_actions()


func _sync_action_scroll() -> void:
	if _native_mode and is_instance_valid(_action_scroll):
		var action_count := _actions.get_child_count()
		_decision_overlay.visible = action_count > 0
		_action_scroll.visible = action_count > 0
		_action_scroll.custom_minimum_size.y = minf(224.0, maxf(46.0, float(action_count) * 56.0 + float(maxi(0, action_count - 1)) * 8.0))
		var exit_request: Dictionary = CoopService.view.get("exitRequest", {}) if CoopService.view.get("exitRequest") is Dictionary else {}
		var capture_options: Dictionary = CoopService.view.get("captureOptions", {}) if CoopService.view.get("captureOptions") is Dictionary else {}
		if _bag_open and not capture_options.is_empty():
			_decision_eyebrow.text = "BAG  /  POKÉ BALLS"
			_decision_title.text = "Choose a Poké Ball"
			_decision_subtitle.text = "Catch your assigned wild Pokémon. Your partner's target stays theirs."
		elif not exit_request.is_empty() and exit_request.get("requestedBy") != CoopService.view.get("participant"):
			_decision_eyebrow.text = "CO-OP  /  PARTNER REQUEST"
			_decision_title.text = "Flee together?" if exit_request.get("type") == "run" else "Forfeit together?"
			_decision_subtitle.text = "Both Trainers leave the battle if you agree." if exit_request.get("type") == "run" else "Both Trainers will lose if you agree."
		else:
			_decision_eyebrow.text = "CO-OP  /  BATTLE"
			_decision_title.text = _prompt.text
			_decision_subtitle.text = ""
		_decision_subtitle.visible = not _decision_subtitle.text.is_empty()


func _select_switch(slot: int) -> void:
	if _playing or selected_move > 0 or CoopService.view.get("locked", true):
		return
	for action: Dictionary in CoopService.view.get("legalActions", []):
		if action.get("type") == "switch" and int(action.get("slot", 0)) == slot:
			await CoopService.submit_action(action)
			return


func _on_native_utility_action(action: String) -> void:
	if not _native_mode or _playing or selected_move > 0 or CoopService.view.get("locked", true):
		return
	if action == "bag":
		_bag_open = not _bag_open
		selected_move = 0
		_update_actions()
	elif action in ["run", "wait"]:
		for choice: Dictionary in CoopService.view.get("legalActions", []):
			if choice.get("type") == action or (action == "run" and choice.get("type") == "forfeit"):
				await CoopService.submit_action(choice)
				return


func _select_move(slot: int) -> void:
	if selected_move > 0:
		return
	var actions := _move_actions(slot)
	if actions.is_empty() or _playing: return
	if actions.size() == 1 and not actions[0].has("target"):
		await CoopService.submit_action(actions[0])
		return
	_pointer_target = false
	selected_move = slot
	selected_target = ""
	_update_actions()


func _cancel_target_selection() -> void:
	if selected_move <= 0 or not CoopService.pending_command.is_empty():
		return
	selected_move = 0
	selected_target = ""
	_update_actions()


func _select_target(controller: String) -> void:
	if _playing or not CoopService.pending_command.is_empty() or selected_move <= 0:
		return
	for action: Dictionary in _move_actions(selected_move):
		if action.get("target") == LOCATIONS.get(controller):
			selected_target = controller
			_refresh_target_highlight()
			await CoopService.submit_action(action)
			return


func _input(event: InputEvent) -> void:
	if not _native_mode or selected_move <= 0 or _playing or not CoopService.pending_command.is_empty():
		return
	var focused_control := get_viewport().gui_get_focus_owner()
	if focused_control is LineEdit or focused_control is TextEdit:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var targets: Array[String] = []
	for controller: String in SLOTS:
		if cards[controller].target.visible:
			targets.append(controller)
	if targets.is_empty():
		return
	match event.keycode:
		KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN:
			var direction := -1 if event.keycode in [KEY_LEFT, KEY_UP] else 1
			var index := targets.find(selected_target)
			if index < 0:
				index = -1 if direction > 0 else 0
			_focus_native_target(targets[posmod(index + direction, targets.size())])
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ENTER:
			get_viewport().set_input_as_handled()
			if selected_target.is_empty():
				_focus_native_target(targets.front())
			else:
				_select_target(selected_target)
		KEY_ESCAPE:
			_cancel_target_selection()
			get_viewport().set_input_as_handled()


func _target_input(event: InputEvent, controller: String, button: Button) -> void:
	if event is InputEventMouseMotion and event.relative.length_squared() > 0.0:
		# Godot keeps sending motion to the pressed button during a drag.
		var inside := Rect2(Vector2.ZERO, button.size).has_point(event.position)
		if button is BodyTarget:
			inside = button._has_point(event.position)
		if not inside:
			_leave_target(controller)
			return
		_focus_native_target(controller, true)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_focus_native_target(controller, true)


func _leave_target(controller: String) -> void:
	if _pointer_target and selected_target == controller:
		selected_target = ""
		_refresh_target_highlight()


func _focus_native_target(controller: String, pointer := false) -> void:
	if not _native_mode or selected_move <= 0 or not cards[controller].target.visible:
		return
	_pointer_target = pointer
	if controller != selected_target:
		selected_target = controller
		_refresh_target_highlight()


func _refresh_target_highlight() -> void:
	if not _native_mode:
		return
	var model: Node = _model_presenter()
	if model != null:
		var model_target := selected_target if selected_target in SLOTS and cards[selected_target].target.visible else ""
		model.set_coop_target_highlight(model_target)
	for controller: String in SLOTS:
		var target: Button = cards[controller].target
		var sprite := _native_sprite(controller)
		var border := _focused_border if controller == selected_target else _available_border
		for state: String in ["normal", "hover", "pressed"]:
			cards[controller].hp_target.add_theme_stylebox_override(state, border)
		if sprite != null:
			sprite.material = _target_glow_material if (model == null or not model.handles(controller)) and target.visible and controller == selected_target else _target_sprite_materials.get(controller)


func _append_event(event: Dictionary) -> void:
	var controller := str(event.get("actor", ""))
	var actor := _combatant_name(controller)
	var text := ""
	match str(event.get("kind", "")):
		"turn": text = "— Turn %s —" % str(event.get("turn", ""))
		"move": text = "%s used %s!" % [actor, str(event.get("move", ""))]
		"coopcapture": text = "%s caught a wild Pokémon!" % _role(controller) if event.get("caught", false) else "The wild Pokémon escaped from %s's ball!" % _role(controller)
		"switch", "drag", "replace": text = _send_out_message(controller, str(event.get("details", "")))
		"faint": text = "%s fainted." % actor
		"-damage":
			if event.has("damagePercent") and float(event.get("damagePercent", 0)) > 0.0:
				text = "%s lost %.1f%% of its health!" % [actor, float(event.get("damagePercent", 0))]
			else:
				text = "%s is at %s%% HP." % [actor, str(event.get("hpPercent", 0))]
		"-heal": text = "%s recovered health!" % actor
		"-status": text = "%s is %s!" % [actor, _status_name(str(event.get("status", "")))]
		"-curestatus": text = "%s recovered from its status!" % actor
		"-mega": text = "%s Mega Evolved!" % actor
		"-primal": text = "%s underwent Primal Reversion!" % actor
		"-zpower": text = "%s surrounded itself with Z-Power!" % actor
		"-boost", "-unboost": text = "%s %s for %s!" % [_stat_name(str(event.get("stat", ""))), "rose" if event.get("kind") == "-boost" else "fell", actor]
		"-setboost": text = "%s changed for %s!" % [_stat_name(str(event.get("stat", ""))), actor]
		"-weather":
			var weather := str(event.get("effect", ""))
			text = "The weather returned to normal." if weather == "none" else "%s began!" % weather
		"-fieldstart", "-fieldend": text = "%s %s." % [str(event.get("effect", "")), "ended" if event.kind == "-fieldend" else "began"]
		"-start", "-end": text = "%s's %s %s." % [actor, str(event.get("condition", "")).capitalize(), "ended" if event.kind == "-end" else "started"]
		"-miss": text = "%s's attack missed!" % actor
		"cant": text = "%s couldn't move!" % actor
		"win", "tie": text = "Battle ended."
	if not text.is_empty():
		if _native_mode:
			if event.get("kind") == "turn":
				_native_log.add_turn_header(int(event.get("turn", 0)))
			else:
				_native_log.add_message(text, _battle_log_kind(str(event.get("kind", ""))))
		else:
			_log.add_text(text + "\n")
			if _log.get_line_count() > 220:
				_log.remove_paragraph(0)


func _on_partner_connection_changed(connected: bool) -> void:
	if not is_inside_tree() or CoopService.activity.get("status") != "active":
		return
	var message := "Your partner reconnected and can choose actions again." if connected else "Your partner disconnected — AI is taking over their actions."
	if _native_mode and _native_log != null:
		_native_log.add_message(message, "warning")
	elif _log != null:
		_log.add_text(message + "\n")
		if _log.get_line_count() > 220:
			_log.remove_paragraph(0)
	get_tree().call_group("ui_overlay", "add_system_message", message)


func _battle_log_kind(event_kind: String) -> String:
	match event_kind:
		"move": return "move"
		"switch", "drag", "replace": return "switch"
		"-damage": return "damage"
		"-heal": return "heal"
		"-status", "-curestatus": return "status"
		"-boost", "-unboost", "-setboost", "-start", "-end", "-weather", "-fieldstart", "-fieldend", "-mega", "-primal", "-zpower": return "effect"
		"-miss", "cant": return "warning"
		"faint": return "faint"
		"coopcapture", "win", "tie": return "result"
	return ""


func _combatant_name(controller: String) -> String:
	for position: Dictionary in _latest.get("positions", []):
		if position.get("controller") != controller:
			continue
		var species := str(position.get("details", "")).split(",")[0].strip_edges()
		if not species.is_empty():
			if controller in ["p2", "p4"] and str(CoopService.activity.get("activityId", "")).begins_with("wild_"):
				return "Wild %s (%s)" % [species, "1" if controller == "p2" else "2"]
			return "%s's %s" % [_role(controller), species]
	return _role(controller)


func _stat_name(stat: String) -> String:
	return {"atk": "Attack", "def": "Defense", "spa": "Sp. Atk", "spd": "Sp. Def", "spe": "Speed", "accuracy": "accuracy", "evasion": "evasiveness"}.get(stat, stat)


func _status_name(status: String) -> String:
	return {"psn": "poisoned", "tox": "badly poisoned", "par": "paralyzed", "brn": "burned", "slp": "asleep", "frz": "frozen"}.get(status, status)


func _send_out_message(controller: String, details: String) -> String:
	var pokemon := details.split(",")[0].strip_edges()
	if pokemon.is_empty():
		return ""
	if controller in ["p2", "p4"]:
		return "A wild %s has appeared!" % pokemon if str(CoopService.activity.get("activityId", "")).begins_with("wild_") else "%s sent out %s!" % [_opponent_title(), pokemon]
	if controller == CoopService.view.get("participant"):
		return "Go! %s!" % pokemon
	if controller in ["p1", "p3"]:
		return "%s sent out %s!" % [_trainer_name(controller), pokemon]
	return ""


func _animate_event(event: Dictionary, batch: Array = []) -> void:
	if _native_mode:
		_show_trainer_for_event(event)
		var model: Node = _model_presenter()
		var controller := str(event.get("actor", ""))
		match str(event.get("kind", "")):
			"coopcapture":
				_remember_native_captures([event])
				_capture_target_controller = str(event.get("target", ""))
				if SettingsManager.battle_animations:
					await _play_native_capture_preview(str(event.get("itemId", "poke-ball")), event)
				if event.get("actor") == CoopService.view.get("participant"):
					_capture_feedback_text = "Caught! Your Pokémon will be saved when the shared battle finishes." if event.get("caught", false) else "The Pokémon escaped from your ball (%s shakes)." % str(event.get("shakeCount", 0))
				else:
					_capture_feedback_text = "%s caught a wild Pokémon!" % _role(str(event.get("actor", ""))) if event.get("caught", false) else "%s's wild Pokémon escaped from the ball." % _role(str(event.get("actor", "")))
				_capture_feedback_until_msec = Time.get_ticks_msec() + 4000
			"move":
				if SettingsManager.battle_animations:
					# The 3D router owns model motion, attachment clocks and VFX as
					# one lifetime. Starting a separate action first repeats the move
					# and leaves its particles bound to an already finished clock.
					if _native_move_router == null or not _native_move_router.call("uses_realtime_3d"):
						await _play_native_attack(controller)
					await _play_native_catalog_move(event, batch)
			"-damage", "-heal":
				if SettingsManager.battle_animations and event.get("kind") == "-damage":
					if _native_move_router != null and float(event.get("damagePercent", 1.0)) > 0.0:
						_native_move_router.call("play_damage_sound")
					if model != null and model.handles(controller):
						await model.play_action(controller, "damage")
					else:
						await _play_native_hit(controller)
				_apply_native_event_hp(event)
			"faint":
				if SettingsManager.battle_animations and model != null and model.handles(controller):
					await model.play_action(controller, "faint_start")
				_set_native_status(controller, "")
			"switch", "drag", "replace":
				_native_fainted_models.erase(controller)
				_native_captured_controllers.erase(controller)
				if model != null and controller in SLOTS:
					var details := str(event.get("details", ""))
					var incoming_species := details.split(",")[0].strip_edges()
					var incoming_shiny := details.to_lower().contains("shiny")
					var skin_item := ""
					for slot: Dictionary in _latest.get("positions", []):
						if slot.get("controller") == controller and slot.get("details") == details:
							skin_item = str(slot.get("skinItemId", ""))
							break
					if SettingsManager.battle_animations and model.handles(controller):
						model.stage_switch_model(controller, incoming_species, incoming_shiny)
						await model.await_switch_model(controller)
						await model.recall(controller)
					model.set_combatant(model.actor_index(controller), incoming_species, incoming_shiny, true, skin_item)
					if SettingsManager.battle_animations:
						model.set_actor_shown(model.actor_index(controller), false)
					await model.await_switch_actor(controller)
					if SettingsManager.battle_animations and model.handles(controller):
						await model.send_out(controller)
				_set_native_status(controller, "")
			"-status":
				_set_native_status(str(event.get("actor", "")), str(event.get("status", "")))
			"-boost", "-unboost":
				if SettingsManager.battle_animations:
					await _play_native_stat_change(str(event.get("actor", "")), -1 if event.get("kind") == "-unboost" else 1)
			"-curestatus":
				_set_native_status(str(event.get("actor", "")), "")
			"-mega", "-primal":
				if SettingsManager.battle_animations:
					# The preceding public detailschange identifies the exact X/Y form.
					var form := str(_presented_pokemon_names.get(controller, "")) if event.kind == "-mega" else ""
					await _play_native_mechanic_effect(controller, "mega_evolution", form)
			"-zpower":
				if SettingsManager.battle_animations:
					await _play_native_mechanic_effect(str(event.get("actor", "")), "z_power")
	return
	var actor := str(event.get("actor", ""))
	if not cards.has(actor): return
	var card: Dictionary = cards[actor]
	match str(event.get("kind", "")):
		"move":
			await _effects.play_move(event, batch, cards)
			return
		"-damage", "-heal":
			card.hp.value = float(event.get("hpPercent", 0))
			await _effects.play_feedback(event, cards)
			return
		"faint", "-boost", "-unboost":
			await _effects.play_feedback(event, cards)
			return
		"switch", "drag", "replace", "detailschange": _set_details(actor, str(event.get("details", "")), true)
		_: return
	await get_tree().create_timer(0.32 if event.get("kind") == "faint" else 0.22).timeout


func _apply_native_event_hp(event: Dictionary) -> void:
	var controller := str(event.get("actor", ""))
	if not event.has("hpPercent") or controller not in SLOTS:
		return
	var hud: Control = embedded_hosts["player_hud"] if controller in ["p1", "p3"] else embedded_hosts["enemy_hud"]
	var row_index := 1 if controller in ["p3", "p4"] else 0
	var hp_bar: ProgressBar = hud.active_info_rows[row_index].get_node_or_null("MarginContainer/VBoxContainer/HPRow/HpBar") as ProgressBar
	if hp_bar != null:
		hp_bar.value = clampf(float(event.get("hpPercent", 0)), 0.0, 100.0)


func _native_sprite(controller: String) -> AnimatedSprite2D:
	if not _native_mode or controller not in SLOTS:
		return null
	var box: Control = embedded_hosts["player_sprite"] if controller in ["p1", "p3"] else embedded_hosts["enemy_sprite"]
	var sprite_path := "DoubleBattleContainer/SpriteSlot/AnimatedPokemonSprite" if controller in ["p1", "p2"] else "DoubleBattleContainer/SpriteSlot2/AnimatedPokemonSprite2"
	return box.get_node_or_null(sprite_path) as AnimatedSprite2D


func _update_coop_sprite_hover() -> void:
	if selected_move > 0:
		return
	var hovered := ""
	var mouse := get_global_mouse_position()
	for controller: String in SLOTS:
		var sprite := _native_sprite(controller)
		if sprite == null or not sprite.visible:
			continue
		var model: Node = _model_presenter()
		if model != null and model.handles(controller):
			if model.actor_visual_rect(controller).grow(12.0).has_point(mouse):
				hovered = controller
				break
			continue
		var box: Control = embedded_hosts["player_sprite"] if controller in ["p1", "p3"] else embedded_hosts["enemy_sprite"]
		if (box.call("_get_sprite_hover_rect", sprite) as Rect2).has_point(mouse):
			hovered = controller
			break
	if hovered != _hovered_controller:
		_hovered_controller = hovered
		if hovered.is_empty():
			_hide_coop_pokemon_hover()
		else:
			_show_coop_active_hover(hovered)
	elif not hovered.is_empty() and _native_pokemon_hover.visible:
		_native_pokemon_hover.position_near_mouse(mouse, get_viewport_rect().size)


func _show_coop_active_hover(controller: String) -> void:
	for position: Dictionary in _latest.get("positions", []):
		if position.get("controller") != controller or position.get("fainted", false):
			continue
		var details := str(position.get("details", ""))
		var data := {"ident": controller + ": " + details.split(",")[0].strip_edges(),
			"species": details.split(",")[0].strip_edges(), "types": position.get("types", []),
			"possibleAbilities": position.get("possibleAbilities", []), "speed": position.get("speed", {}),
			"limitedBattleView": true, "status": position.get("status", ""),
			"hp": int(position.get("hpPercent", 0)), "maxHp": 100}
		var own: bool = controller == _latest.get("participant")
		var ability := ""
		var item := ""
		if own:
			for pokemon: Dictionary in _latest.get("ownTeam", []):
				if pokemon.get("active", false):
					data["hp"] = pokemon.get("hp", 0)
					data["maxHp"] = pokemon.get("maxHp", 1)
					var owned := _owned_hover_details(int(pokemon.get("slot", 0)), str(data.get("species", "")))
					data["possibleAbilities"] = owned.get("possibleAbilities", data.get("possibleAbilities", []))
					ability = str(owned.get("ability", ""))
					item = str(owned.get("item", ""))
					break
		_native_pokemon_hover.show_for_pokemon(data, _latest.get("moves", []) if own else [], item, ability,
			{}, data.get("speed", {}))
		_native_pokemon_hover.position_near_mouse(get_global_mouse_position(), get_viewport_rect().size)
		return


func _show_coop_party_hover(data: Dictionary, slot_rect: Rect2) -> void:
	if selected_move > 0 or data.get("unrevealed", false):
		return
	_hovered_controller = ""
	var display := data.duplicate(true)
	display["limitedBattleView"] = true
	var owned := _owned_hover_details(int(data.get("slot", 0)), str(data.get("species", "")))
	if not owned.is_empty():
		display["types"] = owned.get("types", display.get("types", []))
		display["possibleAbilities"] = owned.get("possibleAbilities", [])
	_native_pokemon_hover.show_for_pokemon(display, owned.get("moves", []),
		str(owned.get("item", "")), str(owned.get("ability", "")), {}, display.get("speed", {}))
	_native_pokemon_hover.position_near_mouse(slot_rect.get_center(), get_viewport_rect().size)


func _owned_hover_details(slot: int, species: String) -> Dictionary:
	if slot < 1 or slot > PlayerSave.party.size():
		return {}
	var saved := PlayerSave.party[slot - 1] as Pokemon
	if saved == null or saved.species.to_lower() != species.to_lower():
		return {}
	return saved.to_battle_dict()


func _hide_coop_pokemon_hover() -> void:
	_hovered_controller = ""
	_native_pokemon_hover.hide_card()


func _show_coop_move_hover(data: Dictionary, slot_rect: Rect2) -> void:
	if selected_move > 0:
		return
	_native_move_hover.show_for_move(data)
	_native_move_hover.position_near_rect(slot_rect, get_viewport_rect().size)


func _hide_coop_move_hover() -> void:
	_native_move_hover.hide_card()


func _cancel_native_attack_tween() -> void:
	if _native_attack_tween != null and _native_attack_tween.is_valid():
		_native_attack_tween.kill()
	if is_instance_valid(_native_animation_sprite):
		_native_animation_sprite.position = _native_animation_origin
		_native_animation_sprite.modulate = Color.WHITE
	_native_attack_tween = null
	_native_animation_sprite = null


func _play_native_attack(controller: String) -> void:
	var sprite := _native_sprite(controller)
	if sprite == null or not sprite.visible:
		return
	_cancel_native_attack_tween()
	_native_animation_sprite = sprite
	_native_animation_origin = sprite.position
	var direction := Vector2(-24.0, 0.0) if controller in ["p2", "p4"] else Vector2(24.0, 0.0)
	_native_attack_tween = create_tween()
	_native_attack_tween.tween_property(sprite, "position", _native_animation_origin + direction, 0.09)
	_native_attack_tween.tween_property(sprite, "position", _native_animation_origin, 0.13)
	await ANIMATION_WAIT.for_tween(self, _native_attack_tween, 1.0)
	_cancel_native_attack_tween()


func _native_animation_allowed(_source: String, _details: Dictionary) -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


func _play_native_catalog_move(event: Dictionary, batch: Array) -> void:
	if _native_move_router == null:
		return
	var move_name := str(event.get("move", ""))
	if not _native_move_router.call("has_move_animation", move_name):
		return
	var plan: Dictionary = COOP_EFFECTS.move_targets(event, batch)
	var targets: Array = plan.get("targets", [])
	var actor := str(event.get("actor", ""))
	if actor not in SLOTS:
		return
	# Move logs provide every affected slot for spread moves. Play each visual
	# against its actual model/sprite in turn; only the first target owns audio.
	# Self and field moves fall back to the actor as their visual anchor.
	if targets.is_empty():
		targets.append(actor)
	var misses: Array = plan.get("misses", [])
	for target_index in range(targets.size()):
		var target := str(targets[target_index])
		if target not in SLOTS:
			continue
		var sprites := {actor: _native_sprite(actor), target: _native_sprite(target)}
		var boxes := {
			actor: embedded_hosts["player_sprite"] if actor in ["p1", "p3"] else embedded_hosts["enemy_sprite"],
			target: embedded_hosts["player_sprite"] if target in ["p1", "p3"] else embedded_hosts["enemy_sprite"],
		}
		var aliases: Dictionary = _native_move_router.call("bind_native_pair", actor, target, sprites, boxes)
		if aliases.is_empty():
			continue
		_native_move_router.set("audible", target_index == 0)
		var options := {"result": "miss" if misses.has(target) else "hit"}
		if not _native_move_router.call("uses_realtime_3d"):
			options["show_impact"] = target in plan.hits
		await _native_move_router.call("play_move_animation", move_name, aliases["actor"], aliases["target"], options)
	_native_move_router.set("audible", true)


func _play_native_hit(controller: String) -> void:
	var sprite := _native_sprite(controller)
	if sprite == null or not sprite.visible:
		return
	_cancel_native_attack_tween()
	_native_animation_sprite = sprite
	_native_animation_origin = sprite.position
	_native_attack_tween = create_tween()
	_native_attack_tween.tween_property(sprite, "modulate", Color(1.0, 0.35, 0.35, 1.0), 0.07)
	_native_attack_tween.tween_property(sprite, "modulate", Color.WHITE, 0.12)
	await ANIMATION_WAIT.for_tween(self, _native_attack_tween, 1.0)
	_cancel_native_attack_tween()


func _play_native_stat_change(controller: String, amount: int) -> void:
	if _native_move_router == null or controller not in SLOTS or amount == 0:
		return
	var sprite := _native_sprite(controller)
	var box: Control = embedded_hosts["player_sprite"] if controller in ["p1", "p3"] else embedded_hosts["enemy_sprite"]
	var aliases: Dictionary = _native_move_router.call("bind_native_pair", controller, controller,
		{controller: sprite}, {controller: box})
	if aliases.is_empty():
		return
	await _native_move_router.call("play_stat_change_presentation_for_target", aliases["target"], amount)


func _play_native_mechanic_effect(controller: String, effect_key: String, form := "") -> void:
	if _native_move_router == null or controller not in SLOTS:
		return
	var model := _model_presenter()
	if form.to_lower().contains("-mega") and model != null and model.handles(controller):
		var index: int = model.actor_index(controller)
		var shiny: bool = model.combatants[index].shiny
		var epoch := _epoch
		var prepared: bool = await model.prepare_mega_form(controller, form, shiny)
		if epoch != _epoch or _native_move_router == null:
			return
		if prepared:
			var reveal := func():
				if epoch == _epoch and is_instance_valid(model):
					model.set_combatant(index, form, shiny)
			await _native_move_router.call("play_effect_animation", effect_key, controller, reveal)
			return
	var sprite := _native_sprite(controller)
	if sprite == null:
		return
	var box: Control = embedded_hosts["player_sprite"] if controller in ["p1", "p3"] else embedded_hosts["enemy_sprite"]
	var aliases: Dictionary = _native_move_router.call("bind_native_pair", controller, controller,
		{controller: sprite}, {controller: box})
	if aliases.is_empty():
		return
	await _native_move_router.call("play_effect_animation", effect_key, aliases["target"])


func _exit_tree() -> void:
	if not displayed_battle.is_empty():
		CoopService.clear_presentation(displayed_battle)
	var model: Node = _model_presenter()
	if model != null:
		model.set_coop_camera_focus("", false)
	_cancel_native_attack_tween()
	if _native_move_router != null:
		_native_move_router.call("dispose")
		_native_move_router = null


func _show_error(message: String) -> void:
	_prompt.text = message


func _role(controller: String) -> String:
	if _native_mode:
		if controller in ["p1", "p3"]:
			return _trainer_name(controller)
		if controller in ["p2", "p4"]:
			return "%s %s" % [_opponent_title(), "1" if controller == "p2" else "2"]
	if controller == CoopService.view.get("participant"): return "you"
	if controller in ["p1", "p3"]: return "partner"
	if controller == "p2": return "opponent 1"
	if controller == "p4": return "opponent 2"
	return "field"


func _party_member_id(controller: String) -> int:
	var leader_id := int(CoopService.party.get("leaderId", 0))
	if controller == "p1":
		return leader_id
	for member_id: Variant in CoopService.party.get("memberIds", []):
		if int(member_id) != leader_id:
			return int(member_id)
	return 0


func _trainer_name(controller: String) -> String:
	var names: Dictionary = CoopService.party.get("memberUsernames", {})
	var name := str(names.get(str(_party_member_id(controller)), "")).strip_edges()
	return name if not name.is_empty() else "Trainer %s" % ("1" if controller == "p1" else "2")


func _opponent_title() -> String:
	var activity_id := str(CoopService.activity.get("activityId", ""))
	if activity_id.begins_with("wild_"):
		return "Wild Pokémon"
	return CoopService.trainer_name_for_activity(activity_id)


func _sync_native_trainers() -> void:
	var wild := str(CoopService.activity.get("activityId", "")).begins_with("wild_")
	var appearances: Dictionary = CoopService.party.get("memberAppearances", {})
	var first: Dictionary = appearances.get(str(_party_member_id("p1")), {})
	var second: Dictionary = appearances.get(str(_party_member_id("p3")), {})
	if CoopService.view.get("participant") == "p1" and first.is_empty():
		first = PlayerSave.to_appearance_state()
	elif CoopService.view.get("participant") == "p3" and second.is_empty():
		second = PlayerSave.to_appearance_state()
	var opponent_npc: BaseNPC = null if wild else _opponent_trainer_npc()
	var opponent_sprite_id := "" if wild else _opponent_trainer_sprite_id(opponent_npc)
	var npc_art_identity := [
		opponent_npc.get_instance_id(),
		opponent_npc.mugshot.get_instance_id() if opponent_npc.mugshot != null else 0,
		opponent_npc.npc_sprite_frames.get_instance_id() if opponent_npc.npc_sprite_frames != null else 0,
	] if opponent_npc != null else []
	var identity := JSON.stringify([first, second, str(CoopService.activity.get("activityId", "")),
		opponent_sprite_id, npc_art_identity])
	if identity == _trainer_identity:
		return
	_trainer_identity = identity
	if not first.is_empty():
		_first_trainer.show_player(first, Vector2.RIGHT)
		_first_trainer.visible = false
	else:
		_first_trainer.clear()
	if not second.is_empty():
		_second_trainer.show_player(second, Vector2.RIGHT)
		_second_trainer.visible = false
	else:
		_second_trainer.clear()
	_show_coop_opponent_trainer(opponent_sprite_id, opponent_npc)
	if _opponent_trainer != null:
		_opponent_trainer.visible = false


func _position_native_trainers() -> void:
	if not _native_mode or _first_trainer == null or _allied_party == null or _opponent_party == null:
		return
	var stage: Control = embedded_hosts["stage"]
	for entry: Dictionary in [
		{"trainer": _first_trainer, "rail": _allied_party, "slot": 0, "side": 1},
		{"trainer": _second_trainer, "rail": _allied_party, "slot": 3, "side": 1},
		{"trainer": _opponent_trainer, "rail": _opponent_party, "slot": 0, "side": -1},
	]:
		var trainer: BattleTrainerSprite = entry["trainer"]
		var rail: Control = entry["rail"]
		if trainer == null or rail.get_child_count() <= int(entry["slot"]):
			continue
		var slot: Control = rail.get_child(int(entry["slot"])) as Control
		if slot == null:
			continue
		var rail_rect := rail.get_global_rect()
		var slot_rect := slot.get_global_rect()
		var side := int(entry["side"])
		var global_anchor := Vector2(rail_rect.end.x + 68.0 if side > 0 else rail_rect.position.x - 68.0,
			slot_rect.end.y + 34.0)
		var local_anchor := stage.get_global_transform().affine_inverse() * global_anchor
		trainer.callout_rest_position = local_anchor
		if not trainer.visible:
			trainer.position = local_anchor


func _trainer_for_controller(controller: String) -> BattleTrainerSprite:
	match controller:
		"p1": return _first_trainer
		"p3": return _second_trainer
		"p2", "p4": return _opponent_trainer
	return null


func _show_trainer_for_event(event: Dictionary) -> void:
	var kind := str(event.get("kind", ""))
	var message := ""
	match kind:
		"move":
			var pokemon := _pokemon_name_for_command(str(event.get("actor", "")))
			var move_name := str(event.get("move", "")).strip_edges()
			if not pokemon.is_empty() and not move_name.is_empty():
				message = LocalizationManager.text("battle.voice.move.use", {"pokemon": pokemon, "move": move_name})
				var player_id := "p2" if str(event.get("actor", "")) in ["p2", "p4"] else "p1"
				var selection: Dictionary = _voice_director.resolve_command({
					"kind": "move", "player_id": player_id, "pokemon": pokemon, "move": move_name,
				}, {"turn": int(event.get("turn", _latest.get("turn", 0)))})
				var text_key := str(selection.get("text_key", ""))
				if not text_key.is_empty() and LocalizationManager.has_key(text_key):
					message = LocalizationManager.text(text_key, selection.get("values", {}))
			elif not move_name.is_empty():
				message = "Use %s!" % move_name
		"switch", "drag", "replace":
			var pokemon := str(event.get("details", "")).split(",")[0].strip_edges()
			if not pokemon.is_empty():
				message = "Go, %s!" % pokemon
		"coopcapture": message = "Poké Ball, go!"
		"-mega", "-primal": message = "Mega Evolve!"
		"-zpower": message = "Use Z-Power!"
	if message.is_empty():
		return
	_hide_native_trainers()
	var trainer := _trainer_for_controller(str(event.get("actor", "")))
	if trainer == null or not trainer.has_trainer_art():
		return
	_position_native_trainers()
	var sprite_id := trainer.get_instance_id()
	var token := int(_trainer_callout_tokens.get(sprite_id, 0)) + 1
	_trainer_callout_tokens[sprite_id] = token
	trainer.reveal_for_command()
	trainer.show_command(message)
	_hide_native_trainer_after_callout(trainer, token)


func _hide_native_trainer_after_callout(trainer: BattleTrainerSprite, token: int) -> void:
	await get_tree().create_timer(TrainerCommandCallout.DISPLAY_SECONDS).timeout
	if not is_instance_valid(trainer) or _trainer_callout_tokens.get(trainer.get_instance_id(), 0) != token:
		return
	trainer.hide_after_command()


func _hide_native_trainers() -> void:
	for trainer: BattleTrainerSprite in [_first_trainer, _second_trainer, _opponent_trainer]:
		if trainer == null:
			continue
		_trainer_callout_tokens[trainer.get_instance_id()] = int(_trainer_callout_tokens.get(trainer.get_instance_id(), 0)) + 1
		trainer.visible = false
		trainer.get_node("TrainerCommandCallout").call("clear_command")


func _opponent_trainer_npc() -> BaseNPC:
	var current_map := GameState.current_map
	if current_map == null or not is_instance_valid(current_map):
		return null
	var trainer_id := CoopService.trainer_for_activity(str(CoopService.activity.get("activityId", "")))
	var npc_id := CoopService.trainer_entity(trainer_id)
	var npc_root := current_map.get_node_or_null("Entities/NPCs")
	if npc_root == null:
		npc_root = current_map
	for candidate in npc_root.find_children("*", "", true, false):
		if candidate is BaseNPC and (candidate as BaseNPC).npc_id == npc_id:
			return candidate as BaseNPC
	return null


func _opponent_trainer_sprite_id(opponent_npc: BaseNPC = null) -> String:
	var activity_id := str(CoopService.activity.get("activityId", ""))
	var trainer_id := CoopService.trainer_for_activity(activity_id)
	var npc_id := CoopService.trainer_entity(trainer_id)
	var catalog := get_node_or_null("/root/TrainerPortraitCatalog")
	if catalog == null or not catalog.has_method("resolve_battle_sprite_id"):
		return ""
	if opponent_npc != null:
		return str(catalog.call("resolve_battle_sprite_id", opponent_npc.battle_sprite_id,
			opponent_npc.portrait_id, opponent_npc.npc_id, opponent_npc.npc_definition_id))
	if activity_id.contains("gary"):
		return "showdown_blue_lgpe"
	return str(catalog.call("resolve_battle_sprite_id", "", "", npc_id, ""))


func _show_coop_opponent_trainer(sprite_id: String, opponent_npc: BaseNPC = null) -> void:
	if _opponent_trainer == null:
		return
	var catalog := get_node_or_null("/root/TrainerPortraitCatalog")
	var texture: Texture2D = opponent_npc.mugshot if opponent_npc != null else null
	if texture == null and catalog != null and catalog.has_method("get_texture"):
		texture = catalog.call("get_texture", sprite_id) as Texture2D
	if texture != null:
		_opponent_trainer.show_catalog_sprite(texture, Vector2.LEFT)
		return
	if opponent_npc != null and opponent_npc.npc_sprite_frames != null:
		_opponent_trainer.show_npc(opponent_npc._get_directional_sprite_frames(opponent_npc.npc_sprite_frames),
			Vector2.LEFT, opponent_npc.sprite_offset)
		return
	_opponent_trainer.clear()


func _label(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(190, 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _decision_button(text: String, variant: String, callback: Callable) -> Button:
	var button := _button(_actions, text, callback)
	if not _native_mode:
		return button
	button.custom_minimum_size.y = 50
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT if variant == "item" else HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color("eff8ff"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var base := Color("174f61") if variant == "primary" else Color("142637") if variant == "item" else Color("11202f")
	var border := Color("65d9df") if variant == "primary" else Color("315d77") if variant == "item" else Color("29445b")
	button.add_theme_stylebox_override("normal", _decision_button_style(base, border))
	button.add_theme_stylebox_override("hover", _decision_button_style(base.lightened(0.16), Color("8ce7ee")))
	button.add_theme_stylebox_override("pressed", _decision_button_style(base.darkened(0.15), Color("8ce7ee")))
	button.add_theme_stylebox_override("focus", _decision_button_style(Color.TRANSPARENT, Color("b4f1ff")))
	return button


func _decision_ball_button(item_id: String, item_name: String, quantity: int, callback: Callable) -> Button:
	var button := _decision_button("", "item", callback)
	button.custom_minimum_size.y = 58
	button.tooltip_text = "%s ×%d" % [item_name, quantity]
	button.disabled = quantity <= 0
	var padding := MarginContainer.new()
	padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "right"]:
		padding.add_theme_constant_override("margin_" + edge, 12)
	for edge: String in ["top", "bottom"]:
		padding.add_theme_constant_override("margin_" + edge, 7)
	button.add_child(padding)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	padding.add_child(row)
	var icon := TextureRect.new()
	var icon_key := item_id.strip_edges().to_lower().replace("_", "-").replace(" ", "-").replace("-", "").to_upper()
	var icon_path := "res://assets/items/icons/%s.png" % icon_key
	if ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path) as Texture2D
	icon.custom_minimum_size = Vector2(36, 36)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var name_label := Label.new()
	name_label.text = item_name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", Color("e5f3ff"))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", _decision_button_style(Color("102e43"), Color("315d77")))
	row.add_child(badge)
	var count_label := Label.new()
	count_label.text = "×%d" % quantity
	count_label.custom_minimum_size.x = 36
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.add_theme_font_size_override("font_size", 14)
	count_label.add_theme_color_override("font_color", Color("78dfff"))
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(count_label)
	return button


func _decision_button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.set_content_margin_all(12)
	return style
