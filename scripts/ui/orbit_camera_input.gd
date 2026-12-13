extends Node
## Shared pointer gestures. The battle checks its HUD globally, while a preview
## forwards only the events delivered to its Control by Godot.
signal orbit(delta: Vector2)
signal zoom(distance_factor: float)

const ZOOM_LIMITS := Vector2(0.30, 1.60)

var dragging := false
var touches := {}
var touch_active := false
var pinch_distance := 0.0

static func angles(yaw: float, pitch: float, delta: Vector2) -> Vector2:
	return Vector2(wrapf(yaw - delta.x * 0.006, -PI, PI),
			clampf(pitch - delta.y * 0.004, -0.12, 0.65))

func _can_start(_point: Vector2, _check_hover := true) -> bool:
	return true

func _can_drag() -> bool:
	return true

func _clear_pointer() -> void:
	dragging = false
	touches.clear()
	touch_active = false
	pinch_distance = 0.0

func handle_pointer(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var owned := touch_active and touches.has(event.index)
		dragging = false
		if event.pressed and not event.canceled:
			touches[event.index] = event.position
			if touches.size() == 1:
				touch_active = _can_start(event.position, false)
			elif touches.size() == 2:
				touch_active = touch_active and _can_start(event.position, false)
				var positions: Array = touches.values()
				pinch_distance = positions[0].distance_to(positions[1])
			else:
				touch_active = false
				pinch_distance = 0.0
		else:
			touches.erase(event.index)
			# Lifting either finger ends the gesture; the remaining one must not
			# suddenly rotate the camera or turn a UI press into a camera drag.
			touch_active = false
			pinch_distance = 0.0
		return owned or touch_active
	if event is InputEventScreenDrag:
		if not touches.has(event.index): return false
		var previous: Vector2 = touches[event.index]
		touches[event.index] = event.position
		if not touch_active: return false
		if not _can_start(event.position, false):
			touch_active = false
			return false
		if touches.size() == 1:
			orbit.emit(event.position - previous)
		elif touches.size() == 2:
			var positions: Array = touches.values()
			var distance: float = positions[0].distance_to(positions[1])
			if pinch_distance >= 24.0 and distance >= 24.0:
				zoom.emit(pinch_distance / distance)
			pinch_distance = distance
		return true
	# Godot also synthesizes mouse events for touches. Processing both would
	# double the one-finger rotation and fight the two-finger zoom.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not event.pressed or not _can_start(event.position):
			return false
		var step := 0.90 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.90
		zoom.emit(step)
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			dragging = false
		elif _can_start(event.position):
			dragging = true
	elif event is InputEventMouseMotion and dragging:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			dragging = false
			return false
		if not _can_drag():
			dragging = false
			return false
		orbit.emit(event.relative)
		return true
	return false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_pointer()
