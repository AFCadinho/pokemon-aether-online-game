extends Node2D

# Draw in viewport space so the letterbox and fallout cover every aspect ratio.
const IMPACT := 2.45
const DURATION := 4.3
const VIOLET := Color("a16aff")
const CORE := Color("f4eaff")

var target: AnimatedSprite2D
var camera: Camera2D
var original_zoom: Vector2
var original_offset: Vector2
var time := 0.0


func play(actor: AnimatedSprite2D) -> void:
	target = actor
	camera = get_viewport().get_camera_2d()
	if camera:
		original_zoom = camera.zoom
		original_offset = camera.offset
	SfxManager.play("gym_electric_power_off", -4.0, 0.78)
	var timeline := create_tween()
	timeline.tween_method(_advance, 0.0, DURATION, DURATION)
	await timeline.finished
	_restore_camera()


func _advance(seconds: float) -> void:
	if not is_instance_valid(target):
		return
	if time < 0.65 and seconds >= 0.65:
		SfxManager.play("aethernet_teleport", -6.0, 0.65)
	if time < IMPACT and seconds >= IMPACT:
		SfxManager.play("field_move_rock_smash", -5.0, 0.72)
		SfxManager.play_pokemon_cry("Mewtwo", -1.0, 0.87)
	time = seconds
	var age := time - IMPACT
	var push := smoothstep(0.1, 2.3, time) * (1.0 - smoothstep(3.35, DURATION, time))
	if is_instance_valid(camera):
		var shake := Vector2(sin(age * 75.0), sin(age * 53.0)) * 2.3
		shake *= 1.0 - smoothstep(0.0, 0.43, age) if age > 0 else 0.0
		camera.zoom = original_zoom * (1.0 + 0.58 * push)
		camera.offset = original_offset + (target.global_position - camera.global_position).limit_length(64.0) * push + shake
		camera.force_update_scroll()
	# Hold the silhouette through the pause, then let the armor catch the light.
	target.self_modulate = Color("160d28").lerp(Color.WHITE, smoothstep(0.0, 0.33, age))
	target.modulate.a = smoothstep(1.65, 2.08, time)
	queue_redraw()


func _restore_camera() -> void:
	if is_instance_valid(camera):
		camera.zoom = original_zoom
		camera.offset = original_offset
		camera.force_update_scroll()
		camera = null


func _exit_tree() -> void:
	_restore_camera()


func _draw() -> void:
	if not is_instance_valid(target):
		return
	var screen := get_viewport_rect().size
	var transform_on_screen := target.get_global_transform_with_canvas()
	var center := transform_on_screen.origin
	var unit := transform_on_screen.get_scale().abs()
	var age := time - IMPACT
	var envelope := smoothstep(0.0, 0.55, time) * (1.0 - smoothstep(3.2, DURATION, time))
	var darkness := 0.68 - 0.44 * smoothstep(0.0, 0.25, age)
	draw_rect(Rect2(Vector2.ZERO, screen), Color(0.035, 0.018, 0.105, darkness * envelope))
	draw_set_transform(center, 0.0, unit)
	var halo := smoothstep(0.6, 1.9, time) * (1.0 - smoothstep(2.4, 3.45, time))
	var charge := smoothstep(0.42, 2.05, time) * (1.0 - smoothstep(2.07, 2.29, time))
	var burst := smoothstep(-0.04, 0.04, age) * (1.0 - smoothstep(0.04, 0.49, age))
	for i in range(12):
		draw_circle(Vector2.ZERO, 15.0 + i * 6.0, Color(VIOLET, 0.031 * (halo + burst)))
	if charge > 0:
		for i in range(36):
			var phase := fposmod(time * 0.73 + i * 0.217 + i * i * 0.137, 1.0)
			var ray := Vector2.from_angle(i * 2.4 + phase * 0.38)
			var point := ray * lerpf(112, 24, phase)
			draw_line(point, point + ray * (2 + 6 * phase), Color(CORE, charge * sin(phase * PI)), 1.25)
	if burst > 0:
		for width: float in [42.0, 21.0, 9.0, 3.0]:
			draw_rect(Rect2(-width, -screen.y / unit.y, width * 2, screen.y / unit.y + 16), Color(CORE, burst * 0.23))
	draw_set_transform(center + Vector2(0, 21) * unit, 0.0, unit * Vector2(1, 0.46))
	for i in range(2):
		var wave := clampf((age - i * 0.11) / 0.85, 0, 1)
		var radius := 13.0 + i * 6.0 + 190.0 * (1.0 - pow(1.0 - wave, 3.0))
		var intensity := halo if age < 0 else (1.0 - wave)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 96, Color(VIOLET, 0.42 * intensity), 6.0)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 96, Color(CORE, intensity), 1.5)
	draw_set_transform(Vector2.ZERO)
	var height := screen.y * 0.087 * envelope
	draw_rect(Rect2(0, 0, screen.x, height), Color.BLACK)
	draw_rect(Rect2(0, screen.y - height, screen.x, height), Color.BLACK)
