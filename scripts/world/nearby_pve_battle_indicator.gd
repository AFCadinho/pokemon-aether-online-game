extends Node2D

class_name NearbyPveBattleIndicator

signal spectate_requested(target_user_id: int)

const POKE_BALL := preload("res://assets/items/icons/POKEBALL.png")
const GREAT_BALL := preload("res://assets/items/icons/GREATBALL.png")
const DEFAULT_ANCHOR_POSITION := Vector2(0, -92)
const CLICK_RADIUS := 38.0

var target_user_id := 0
var battle_kind := ""
var sprite: Sprite2D
var glow_sprite: Sprite2D
var area: Area2D
var elapsed := 0.0
var hover_amount := 0.0
var anchor_position := DEFAULT_ANCHOR_POSITION


func _ready() -> void:
	add_to_group("world_battle_spectate_indicators")
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	glow_sprite = Sprite2D.new()
	var glow_gradient := Gradient.new()
	glow_gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	glow_gradient.colors = PackedColorArray([
		Color(0.35, 0.72, 1.0, 0.58),
		Color(0.12, 0.42, 0.8, 0.2),
		Color(0.03, 0.16, 0.4, 0.0),
	])
	var glow_texture := GradientTexture2D.new()
	glow_texture.gradient = glow_gradient
	glow_texture.width = 64
	glow_texture.height = 64
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.5)
	glow_texture.fill_to = Vector2(1.0, 0.5)
	glow_sprite.texture = glow_texture
	var glow_material := CanvasItemMaterial.new()
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_sprite.material = glow_material
	add_child(glow_sprite)
	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * 0.56
	add_child(sprite)
	area = Area2D.new()
	area.position = anchor_position
	area.collision_layer = 128
	area.collision_mask = 0
	area.priority = 100.0
	area.monitoring = false
	area.monitorable = false
	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = CLICK_RADIUS
	collision.shape = shape
	area.add_child(collision)
	area.input_event.connect(_on_input)
	area.mouse_entered.connect(func(): hover_amount = 1.0)
	area.mouse_exited.connect(func(): hover_amount = 0.0)
	add_child(area)
	_apply_kind()
	_trace_spectate("indicator_ready", {"physicsPicking": get_viewport().physics_object_picking})


func configure(
	user_id: int,
	kind: String,
	next_anchor_position: Vector2 = DEFAULT_ANCHOR_POSITION
) -> void:
	var changed := target_user_id != user_id or battle_kind != kind.strip_edges().to_lower() or anchor_position != next_anchor_position
	target_user_id = user_id
	battle_kind = kind.strip_edges().to_lower()
	anchor_position = next_anchor_position
	if is_node_ready():
		area.position = anchor_position
		_apply_kind()
	if changed:
		_trace_spectate("indicator_configured", {"visible": visible, "anchor": str(anchor_position)})


func _apply_kind() -> void:
	visible = target_user_id > 0 and battle_kind in ["wild", "trainer"]
	if sprite != null:
		sprite.texture = POKE_BALL if battle_kind == "wild" else GREAT_BALL
	if area != null:
		area.input_pickable = visible
	if not visible:
		hover_amount = 0.0


func _process(delta: float) -> void:
	elapsed += delta
	var wave := sin(elapsed * 3.2)
	var animated_position := anchor_position + Vector2(0, wave * 3.0)
	if sprite != null:
		sprite.position = animated_position
		sprite.rotation = elapsed * 2.4
		sprite.scale = Vector2.ONE * lerpf(0.56, 0.66, hover_amount)
		sprite.modulate = Color.WHITE.lerp(Color(0.82, 0.94, 1.0), hover_amount)
	if glow_sprite != null:
		glow_sprite.position = animated_position
		var pulse_scale := 0.7 + (wave + 1.0) * 0.035
		glow_sprite.scale = Vector2.ONE * pulse_scale * lerpf(1.0, 1.35, hover_amount)
		glow_sprite.modulate = Color(0.72, 0.9, 1.0, lerpf(0.58, 1.0, hover_amount))


func _input(event: InputEvent) -> void:
	# Observe nearby clicks even when a GUI control consumes them afterwards.
	if not is_visible_in_tree() or not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_LEFT or not mouse_event.pressed:
		return
	var local_position := get_global_transform_with_canvas().affine_inverse() * mouse_event.position
	if local_position.distance_to(anchor_position) > CLICK_RADIUS:
		return
	var hovered := get_viewport().gui_get_hovered_control()
	_trace_spectate("pointer_observed", {
		"screenPosition": str(mouse_event.position),
		"localPosition": str(local_position),
		"physicsPicking": get_viewport().physics_object_picking,
		"hoveredControl": str(hovered.get_path()) if hovered != null else "",
		"hoveredMouseFilter": hovered.mouse_filter if hovered != null else -1,
	})


func _unhandled_input(event: InputEvent) -> void:
	# Handle the pointer before physics picking, which can be disabled or lose
	# the indicator to overlapping world objects. GUI controls still get priority.
	if not is_visible_in_tree():
		return
	var screen_position: Vector2
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index != MOUSE_BUTTON_LEFT or not mouse_event.pressed:
			return
		screen_position = mouse_event.position
	elif event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if not touch_event.pressed:
			return
		screen_position = touch_event.position
	else:
		return
	if try_spectate_at_screen_position(screen_position, "indicator_unhandled"):
		get_viewport().set_input_as_handled()


func try_spectate_at_screen_position(screen_position: Vector2, source: String) -> bool:
	if not is_visible_in_tree():
		return false
	var local_position := get_global_transform_with_canvas().affine_inverse() * screen_position
	if local_position.distance_to(anchor_position) > CLICK_RADIUS:
		return false
	_trace_spectate("pointer_unhandled", {"source": source})
	return _request_spectate()


func _request_spectate() -> bool:
	if not is_visible_in_tree() or target_user_id <= 0 or battle_kind not in ["wild", "trainer"]:
		_trace_spectate("indicator_request_rejected", {"visibleInTree": is_visible_in_tree()})
		return false
	_trace_spectate("indicator_request_emitted", {"connections": spectate_requested.get_connections().size()})
	spectate_requested.emit(target_user_id)
	return true


func _on_input(_viewport: Node, event: InputEvent, _shape_index: int) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			_trace_spectate("physics_input")
			if _request_spectate():
				get_viewport().set_input_as_handled()


func _trace_spectate(event: String, fields: Dictionary = {}) -> void:
	var payload := fields.duplicate()
	payload["event"] = event
	payload["ticksMs"] = Time.get_ticks_msec()
	payload["targetUserId"] = target_user_id
	payload["battleKind"] = battle_kind
	print("[NearbyPveSpectate] %s" % JSON.stringify(payload))
