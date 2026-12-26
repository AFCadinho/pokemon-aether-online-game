extends Node2D
## Short, local-only release effect. Its 3D pieces reuse the live plate meshes.
const RELEASE := 0.88
const DURATION := 2.26
const VIOLET := Color("af6aff")
const ICE := Color("94f6ff")
const PEARL := Color("fff5ff")

var elapsed := 0.0
var released := false
var stage
var box
var actor: Node3D
var debris: Node3D
var fragments: Array[Dictionary] = []
var center: Vector3
var unit: float
var sprite_center: Vector2
var sprite_height: float

func play(sprite_box: Control, presenter: Node, reveal: Callable, speed: float) -> void:
	box = sprite_box
	z_index = 12
	# The supplied 170px image includes a sweeping tail. Keep the flash on
	# the breastplate even when the replacement sprite has a different pivot.
	var sprite: AnimatedSprite2D = box.double_sprite_1 if box.double_container.visible else box.single_sprite
	var frame := get_global_transform().affine_inverse() * sprite.global_transform
	sprite_center = frame * (sprite.offset + Vector2(102, 80) - Vector2(85, 85))
	sprite_height = frame.y.length() * 140.0
	if is_instance_valid(presenter) and presenter.active and is_instance_valid(presenter._story_armor):
		stage = presenter
		actor = stage.actors[1]
		unit = actor.scale.y
		var rig := actor.find_child("Skeleton3D", true, false) as Skeleton3D
		center = rig.global_transform * rig.get_bone_global_pose(rig.find_bone("waist")).origin
		stage.armor_break_effect = self
	var tween := create_tween().set_speed_scale(maxf(speed, 0.1))
	tween.tween_method(_advance.bind(reveal), 0.0, DURATION, DURATION)
	await tween.finished

func _exit_tree() -> void:
	if is_instance_valid(debris):
		debris.queue_free()
	if is_instance_valid(stage) and stage.armor_break_effect == self:
		stage.armor_break_effect = null

func focus_camera(camera: Camera3D) -> void:
	if not is_instance_valid(actor):
		return
	var mix_in := smoothstep(0.0, 0.72, elapsed) * (1.0 - smoothstep(1.48, DURATION, elapsed))
	var front := actor.global_basis.orthonormalized() * Vector3(0, 0.11, 1).rotated(Vector3.UP, -0.46)
	var distance := unit * 2.19 / tan(deg_to_rad(camera.fov * 0.5))
	# Interpolate the look point too, so the actor stays in frame on the
	# approach from an oblique player camera.
	var start := camera.global_position
	var aim := start - camera.global_basis.z * start.distance_to(center)
	var target := center - Vector3.UP * unit * 0.13
	# Orbit around the subject even when the player starts on the far side.
	var start_offset := start - target
	var end_offset := front * distance
	var initial := Vector2(start_offset.x, start_offset.z)
	var final := Vector2(end_offset.x, end_offset.z)
	var yaw := lerp_angle(initial.angle(), final.angle(), mix_in)
	var horizontal := Vector2.from_angle(yaw) * lerpf(initial.length(), final.length(), mix_in)
	var elevation := lerpf(start_offset.y, end_offset.y, mix_in)
	camera.global_position = target + Vector3(horizontal.x, elevation, horizontal.y)
	camera.look_at(aim.lerp(target, mix_in))

func _advance(time: float, reveal: Callable) -> void:
	elapsed = time
	if elapsed >= RELEASE and not released:
		released = true
		if is_instance_valid(stage) and is_instance_valid(stage._story_armor) and stage._story_armor.is_visible_in_tree():
			_scatter_plates(stage._story_armor)
		reveal.call()
	if is_instance_valid(debris):
		var age := elapsed - RELEASE
		for fragment in fragments:
			var start: Transform3D = fragment.start
			var spin := Basis(fragment.axis, age * fragment.rate)
			var scale_factor := 1.0 - smoothstep(0.36, 0.91, age)
			var basis := (spin * start.basis).scaled(Vector3.ONE * maxf(0.001, scale_factor))
			var displacement: Vector3 = (fragment.velocity * age + Vector3.DOWN * 2.9 * age * age) * unit
			var centroid: Vector3 = start * fragment.pivot + displacement
			var offset: Vector3 = centroid - basis * fragment.pivot
			fragment.piece.global_transform = Transform3D(basis, offset)
			fragment.piece.visible = scale_factor > 0.01 and centroid.y > center.y - unit
	queue_redraw()

func _scatter_plates(armor: Node3D) -> void:
	debris = Node3D.new()
	stage.world.add_child(debris)
	for mount in armor.get_children():
		var plate: MeshInstance3D = mount.get_child(0)
		var piece := MeshInstance3D.new()
		piece.mesh = plate.mesh
		debris.add_child(piece)
		var pivot := piece.mesh.get_aabb().get_center()
		var outward := (plate.global_transform * pivot - center) / unit
		var angle := mount.get_index() * 2.4
		var drift := Vector3(cos(angle), 0.0, sin(angle))
		var direction := (Vector3(outward.x, 0, outward.z) + drift * 0.23).normalized()
		fragments.append({
			"piece": piece, "start": plate.global_transform, "pivot": pivot,
			"axis": drift.cross(Vector3.UP), "rate": 3.8 + 1.8 * cos(angle),
			"velocity": direction * (2.1 + 0.6 * sin(angle)) + Vector3.UP * (1.7 + outward.y),
		})
	armor.hide()

func _draw() -> void:
	if not is_instance_valid(box):
		return
	var origin := sprite_center
	var height := sprite_height
	if is_instance_valid(stage) and is_instance_valid(actor) and stage.active:
		origin = to_local(stage._project_to_ui(center))
		height = 2.0 * origin.distance_to(to_local(stage._project_to_ui(center + Vector3.UP * unit)))
	if height <= 1.0:
		return
	var radius := height * 0.52
	var age := elapsed - RELEASE
	var charge := smoothstep(0.0, RELEASE, elapsed)
	var glow := charge * (1.0 - smoothstep(0.0, 0.36, age))
	for i in 12:
		draw_circle(origin, radius * (0.25 + 0.085 * i), Color(VIOLET, glow * 0.054))
	if age < 0:
		_draw_charge(origin, radius, charge)
	else:
		_draw_burst(origin, radius, age)

func _draw_charge(origin: Vector2, radius: float, t: float) -> void:
	for i in 24:
		var phase := fmod(elapsed * 2.4 + i * 0.618, 1.0)
		var ray := Vector2.from_angle(i * 2.4 + phase * 0.4)
		var tip := origin + ray * radius * (1.5 - phase) * Vector2(0.75, 1.0)
		_streak(tip, tip + ray * radius * 0.10, radius, t * sin(phase * PI))
	for i in 5:
		var angle := i * TAU / 5 + elapsed * 1.8
		var points := PackedVector2Array()
		for j in 10:
			var noise := sin(floorf(elapsed * 18) * 112 + j * 43.1 + i * 91)
			var ray := Vector2.from_angle(angle + j * 0.14)
			points.append(origin + ray * Vector2(0.69, 1.0) * radius * (0.91 + noise * 0.13))
		draw_polyline(points, Color(VIOLET, t * 0.42), maxf(2, radius * 0.052), true)
		draw_polyline(points, Color(ICE, t), maxf(1, radius * 0.012), true)

func _draw_burst(origin: Vector2, radius: float, age: float) -> void:
	var flare := 1.0 - smoothstep(0, 0.23, age)
	draw_circle(origin, radius * (1.15 - flare * 0.4), Color(PEARL, flare * 0.84))
	for i in 3:
		var t := (age - 0.11 * i) / 0.91
		if t < 0.0 or t > 1.0:
			continue
		var r := radius * (0.35 + (1.0 - pow(1.0 - t, 3)) * (3.15 - 0.54 * i))
		var alpha := (1.0 - t) * (1.0 - t)
		draw_set_transform(origin, 0.12 * (i - 1), Vector2(1.0, 0.53 if i == 1 else 0.92))
		for width in [0.21, 0.11, 0.045]:
			draw_arc(Vector2.ZERO, r, 0, TAU, 96, Color(VIOLET, alpha * 0.36), maxf(1, radius * width), true)
		draw_arc(Vector2.ZERO, r, 0, TAU, 96, Color(PEARL if i != 1 else ICE, alpha), maxf(1, radius * 0.021), true)
	draw_set_transform(Vector2.ZERO)
	var fade := 1.0 - smoothstep(0.12, 1.1, age)
	for i in 44:
		var ray := Vector2.from_angle(i * 2.4)
		var distance := 0.35 + age * (2.6 + sin(i * 91.0))
		var tip := origin + (ray * distance + Vector2.DOWN * age * age) * radius
		_streak(tip, tip - ray * radius * 0.19 * fade, radius, fade)
	if not is_instance_valid(debris) and fade > 0:
		for i in 13:
			var angle := i * 2.4
			var ray := Vector2.from_angle(angle)
			var pos := origin + (ray * (0.34 + (2.1 + 0.72 * sin(i * 42.0)) * age) + Vector2.DOWN * age * (2.3 * age - 1.1)) * radius
			draw_set_transform(pos, angle + age * (5 + i % 4), Vector2.ONE * radius * fade * (1.0 + i % 3 * 0.25))
			var shard := PackedVector2Array([Vector2(-0.15, 0), Vector2(0.03, -0.1), Vector2(0.15, 0.04), Vector2(0, 0.08)])
			draw_colored_polygon(shard, Color("433961"))
			draw_colored_polygon(shard.slice(0, 3), Color("a1abd1"))
		draw_set_transform(Vector2.ZERO)

func _streak(a: Vector2, b: Vector2, radius: float, alpha: float) -> void:
	draw_line(a, b, Color(VIOLET, alpha * 0.42), maxf(3, radius * 0.047), true)
	draw_line(a, b, Color(ICE, alpha), maxf(1.2, radius * 0.013), true)
