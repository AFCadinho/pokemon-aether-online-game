extends Node2D
## Draw in the same 512 x 384 space as imported move sheets. Reuse the
## move's element, choreography markers and cues, never a 3D viewport.
const Recipes = preload("res://scripts/battle/battle_ui/move_recipe_3d.gd")
const WebAudio = preload("res://scripts/services/web_audio_bridge.gd")
const BUBBLES := {
	"motif": "bubbles", "target": "target", "attachment": "mouth", "type": "water",
	"damaging": true, "color": "50bbef", "duration_seconds": 1.55,
	"launch_fraction": 0.16, "impact_fraction": 0.62, "scale": 1.0, "count": 18,
}


static func config_for(key: String) -> Dictionary:
	var recipe: Dictionary = BUBBLES if key == "bubblebeam" else Recipes.EXTENSIONS.data.moves.get(key, {})
	if recipe.is_empty():
		return {}
	var duration := float(recipe.duration_seconds)
	var plan := Recipes.audio_plan({"move_key": key, "frames": duration * 60.0,
		"launch_frame": duration * 60.0 * recipe.launch_fraction,
		"impact_frame": duration * 60.0 * recipe.impact_fraction})
	if key == "bubblebeam":
		plan = {"duration_seconds": duration, "sound_paths": {"bubble": "res://assets/battles/animations/bubble/PRSFX- Bubble.wav"},
			"cues": [{"at_seconds": 0.2, "event": {"name": "bubble"}}]}
	return {"template": "procedural_2d", "key": key, "recipe": recipe, "plan": plan, "sound_paths": plan.sound_paths}

var key: String
var motif: String
var recipe: Dictionary
var origin: Vector2
var aim: Vector2
var field: Rect2
var tint: Color
var light: Color
var shade: Color
var size_factor: float
var duration: float
var elapsed := 0.0
var audio: Node
var speed := 1.0:
	set(value):
		speed = maxf(value, 0)
		if is_instance_valid(audio):
			audio.speed = speed
var hit := false
var travel := 0.0
var after := 0.0
var progress := 0.0
var phase := 0.0
var web_plan := {}
var web_cursor := 0


func configure(config: Dictionary, source: Vector2, target: Vector2, canvas: Rect2, options: Dictionary) -> void:
	key = config.key
	recipe = config.recipe
	motif = "hammer" if key in ["icehammer", "hammerarm"] else recipe.motif
	field = canvas
	origin = source
	aim = target
	var result := str(options.get("result", "")).to_lower()
	var self_move: bool = recipe.target == "actor" or recipe.get("gameplay_target", "") in ["allies", "allySide", "allyTeam"]
	if self_move:
		aim = source
	elif result == "miss":
		aim += Vector2(0, -38)
	hit = recipe.damaging and result in ["", "hit"] and bool(options.get("show_impact", true))
	duration = recipe.duration_seconds
	tint = Color(recipe.color)
	light = tint.lerp(Color.WHITE, 0.82)
	shade = tint.darkened(0.55)
	size_factor = recipe.scale
	phase = float(key.hash() % 360) * PI / 180.0


func attach_audio(plan: Dictionary, streams: Dictionary, bus: String) -> void:
	if OS.has_feature("web"):
		web_plan = plan
		return
	audio = preload("res://scripts/battle/animations/battle_audio_player.gd").new()
	audio.speed = speed
	audio.plan = plan
	audio.bus = bus
	audio.streams = streams
	audio.confirmed_hit = hit
	audio.clock = seconds
	add_child(audio)
	audio.begin()


func seconds() -> float:
	return elapsed


func _process(delta: float) -> void:
	if speed <= 0.0: return
	elapsed += delta * speed
	if elapsed >= duration:
		queue_free()
		return
	if not web_plan.is_empty():
		while web_cursor < web_plan.cues.size() and web_plan.cues[web_cursor].at_seconds <= elapsed:
			var cue: Dictionary = web_plan.cues[web_cursor].event
			web_cursor += 1
			var path: String = web_plan.sound_paths[cue.name]
			if (hit or not cue.get("requires_hit", false)) and WebAudio.has_resource(path):
				var settings := get_node("/root/SettingsManager")
				var volume: float = settings.master_volume * settings.battle_sfx_volume / 10000.0
				WebAudio.play_sfx(path, volume * float(cue.get("volume", 100)) / 100.0, float(cue.get("pitch", 100)) / 100.0)
	queue_redraw()


func _draw() -> void:
	progress = elapsed / duration
	var launch := float(recipe.launch_fraction)
	var impact := float(recipe.impact_fraction)
	travel = clampf((progress - launch) / (impact - launch), 0.0, 1.0)
	after = clampf((progress - impact) / (1.0 - impact), 0.0, 1.0)
	modulate.a = smoothstep(0.0, 0.09, progress) * (1.0 - smoothstep(0.78, 1.0, progress))
	if progress < launch:
		var charge := progress / launch
		for i in 8:
			var offset := Vector2.from_angle(phase + i * TAU / 8 + charge) * (40 - 32 * charge)
			_star(origin + offset, 3.8 * charge, light)
		_glow(origin, 10.0 * charge, tint)
		return
	match motif:
		"beam", "lightning", "firestar", "wave", "cutwave", "pulse", "sound", "statussound", "statuswave", "bubbles":
			_stream()
		"orb", "bomb", "boomerang", "shard", "swarm", "max", "prism", "drain", "exchange":
			_projectiles()
		"ram", "rush", "punch", "pierce", "slash", "kick", "lash", "grip", "hammer", "fang", "spin", "vanish":
			_contact()
		"rain", "eruption", "burst", "vortex", "mist", "statuscloud", "cage":
			_area()
		"room", "weather":
			_field()
		"heal", "boost", "ritual", "shield", "heart", "seal":
			_status()
	if hit and after > 0.0:
		_impact()


func _star(at: Vector2, radius: float, color: Color, angle := 0.0, points := 4, inset := 0.29) -> void:
	if radius < 0.15: return
	var shape := PackedVector2Array()
	for i in points * 2:
		shape.append(at + Vector2.from_angle(angle + PI * i / points) * radius * (inset if i % 2 else 1.0))
	draw_colored_polygon(shape, color)


func _glow(at: Vector2, radius: float, color: Color) -> void:
	for i in 4:
		draw_circle(at, radius * (1.85 - i * 0.3), Color(color, 0.07 + i * 0.04))
	draw_circle(at, radius * 0.65, color)
	draw_circle(at - Vector2.ONE * radius * 0.18, radius * 0.33, light)


func _ring(at: Vector2, radius: float, squash: float, angle: float, color: Color, width := 2.0) -> void:
	draw_set_transform(at, angle, Vector2(1, squash))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, color, width, true)
	draw_set_transform(Vector2.ZERO)


func _trail(path: PackedVector2Array, width: float, color: Color) -> void:
	draw_polyline(path, Color(color, 0.2), width * 1.7, true)
	draw_polyline(path, color, width, true)
	draw_polyline(path, light, width * 0.42, true)


func _impact() -> void:
	var r := size_factor * sqrt(after)
	_ring(aim, 52 * r, 0.92, 0, Color(light, 1.0 - after), 2.6)
	_star(aim, 34 * size_factor * pow(1.0 - after, 3), light, phase, 9, 0.44)
	for i in 14:
		var ray := Vector2.from_angle(phase + i * TAU / 14)
		var point := aim + ray * (30 + (i * 17) % 42) * r + Vector2.DOWN * 22 * after * after
		draw_line(point, point - ray * 13 * (1.0 - after), light if i % 2 else tint, 2.4, true)


func _stream() -> void:
	var delta := aim - origin
	var side := delta.normalized().orthogonal()
	var head := origin.lerp(aim, travel)
	var fade := 1.0 - after
	match motif:
		"beam", "lightning":
			var start := origin if motif == "beam" else Vector2(aim.x, field.position.y)
			head = start.lerp(aim, travel)
			var path := PackedVector2Array()
			for i in 25:
				var u := i / 24.0
				var jitter := sin(i * 13.7 + floor(elapsed * 18) * 3.1 + phase) * 12.0 if motif == "lightning" else sin(u * 14 - elapsed * 23) * 2.6
				path.append(start.lerp(head, u) + (Vector2.RIGHT if motif == "lightning" else side) * jitter * sin(PI * u))
			var width := (8.0 if motif == "lightning" else 14.0) * size_factor * fade + 1.0
			_trail(path, width, tint)
			for i in 8:
				var u := fmod(i / 8.0 + elapsed * 1.7, 1.0)
				_ring(start.lerp(head, u), width * (0.6 + 0.5 * u), 0.33, (head - start).angle() + PI / 2, Color(light, 0.75))
			_glow(head, width, tint)
		"firestar":
			var radius := 18.0 + travel * 40 + after * 18
			for i in 11:
				var tail := head - delta.normalized() * i * 7.0 + Vector2.UP * sin(elapsed * 14 + i) * 6.0
				draw_circle(tail, radius * (0.5 - i * 0.04), Color(tint, 0.37 * fade))
			_star(head, radius, tint, -PI / 2, 5, 0.46)
			_star(head, radius * 0.68, Color("ffe678"), -PI / 2, 5, 0.38)
			for i in 20:
				var ray := Vector2.from_angle(-PI / 2 + (i % 5) * TAU / 5)
				var u := fmod(elapsed * 2 + i * 0.23, 1.0)
				_glow(head + ray * radius * u + Vector2.UP * 14 * u * u, 6 * (1 - u) + 1, tint)
		"wave":
			var direction := 1.0 if delta.x >= 0 else -1.0
			for layer in 3:
				var crest := PackedVector2Array()
				var base := head + Vector2(-direction * layer * 17, 32 + layer * 5)
				# Curl the lip forward, drawing the translucent back first.
				var height := (82.0 + 8.0 * sin(phase + elapsed * 9 + layer)) * fade
				for i in 41:
					var u := i / 40.0
					var x := 170.0 * u - 144.0
					# Keep the crest above the returning lip at every fade level.
					var ripple := 0.06 * sin(u * 24.0 - elapsed * 12.0) * (1.0 - smoothstep(0.55, 0.75, u))
					var y := height * (sin(u * u * PI * 0.72) + ripple) * u
					crest.append(base + Vector2(direction * x, -y))
				var fill := crest.duplicate()
				for i in range(1, 17):
					var u := i / 16.0
					fill.append(base + Vector2(direction * (26 - 28 * sin(u * PI)), lerpf(crest[-1].y - base.y, 5, u)))
				fill.append(crest[0] + Vector2.DOWN * 5)
				var water := shade.lerp(tint, 0.27 + layer * 0.34)
				draw_colored_polygon(fill, Color(water, 0.89))
				draw_polyline(crest, light, 4, true)
				for i in 13:
					var foam := crest[40 - i] + Vector2(direction * sin(i) * 6, -fmod(elapsed * 43 + i * 7, 19))
					draw_circle(foam, 1 + i % 4, light)
		"bubbles":
			for i in int(recipe.count):
				var u := clampf(travel * 1.18 + after - i * 0.045, 0, 1)
				if u <= 0 or u >= 1: continue
				var p := origin.lerp(aim, u) + side * sin(phase + i * 3.1 + u * 5) * (6 + i)
				var radius := 5.0 + i % 8
				draw_circle(p, radius, Color(tint, 0.42))
				_ring(p, radius, 1, 0, light, 1.2)
				draw_circle(p - Vector2.ONE * radius * 0.36, 1.6, Color.WHITE)
		_:
			for i in 6:
				var u := travel + after * 0.6 - i * 0.103
				if u <= 0 or u > 1: continue
				var p := origin.lerp(aim, u)
				var radius := (9.0 + 26 * u) * size_factor
				if motif in ["sound", "statussound", "cutwave"]:
					var sweep := delta.angle() if delta.length() > 1 else -PI / 2
					var color := tint if i % 2 else light
					draw_arc(p, radius, sweep - 1.13, sweep + 1.13, 32, color, 4.0 if motif == "cutwave" else 2.5, true)
					if motif == "cutwave":
						draw_line(p - side * radius, p + side * radius, Color(light, 0.6), 2, true)
				else:
					_ring(p, radius, 0.42, delta.angle() + PI / 2, tint, 4.5)
					_ring(p, radius - 3, 0.42, delta.angle() + PI / 2, light)
					if motif == "statuswave": _star(p, 6, light, elapsed * 6)


func _projectiles() -> void:
	var axis := (aim - origin).normalized()
	var count := int(recipe.count)
	if motif == "swarm": count = 9
	if motif in ["drain", "prism", "exchange"]: count = 6
	for i in count:
		var lag := float(i) / count
		var u := clampf(travel * 1.12 + after * 0.52 - lag * 0.6, 0, 1)
		var arc := sin(u * PI)
		var p := origin.lerp(aim, u) + Vector2.UP * (float(recipe.get("arc", 0)) * 77 * arc)
		var radius := size_factor * (14 if count == 1 else 7)
		if motif == "drain" and hit:
			p = aim.lerp(origin, clampf(travel + after * 0.7 - lag * 0.6, 0, 1)) + axis.orthogonal() * sin(lag * TAU) * 28 * arc
		elif motif == "exchange":
			p = (origin.lerp(aim, u) if i % 2 else aim.lerp(origin, u)) + Vector2.from_angle(lag * TAU + elapsed * 5) * 22
		elif motif == "boomerang":
			p = origin.lerp(aim, travel - after) + axis.orthogonal() * sin((travel + after) * PI) * 45
		else:
			p += axis.orthogonal() * sin(lag * TAU) * arc * 34
		var color := tint
		if key == "terablast":
			for j in 6:
				var ray := Vector2.from_angle(j * PI / 3 + elapsed * 5)
				var crystal := p + ray * radius * 1.85
				var hue := Color.from_hsv(j / 6.0, 0.7, 1)
				draw_colored_polygon([crystal + ray * 10, crystal + ray.orthogonal() * 5, crystal - ray * 10, crystal - ray.orthogonal() * 5], hue)
				draw_line(crystal, crystal + ray * 9, Color.WHITE, 1.4)
		if motif == "prism" or key == "terablast": color = Color.from_hsv(fmod(elapsed + lag, 1), 0.66, 1)
		match motif:
			"shard":
				var blade := axis * radius * 1.85
				var wing := axis.orthogonal() * radius * 0.57
				draw_colored_polygon([p + blade, p + wing, p - blade, p - wing], color)
				draw_colored_polygon([p + blade, p + wing, p - blade], light)
			"boomerang":
				var arm := Vector2.from_angle(elapsed * 18) * 22
				_trail([p + arm, p, p + arm.orthogonal()], 7, color)
			"swarm":
				for sign_value: int in [-1, 1]:
					draw_circle(p + Vector2(sign_value * 4, sin(elapsed * 38) * 4), 4, light)
				draw_circle(p, 3, shade)
			"bomb":
				draw_circle(p, radius, shade)
				draw_circle(p - Vector2.ONE * 1.5, radius * 0.87, color)
				draw_arc(p, radius * 0.63, 3.55, 4.65, 10, light, 2, true)
			_:
				if motif == "max": radius *= 1.8
				_glow(p, radius, color)
				for j in 3:
					_ring(p, radius * 1.3, 0.42, elapsed * 4 + j * PI / 3, Color(light, 0.8), 1.3)
				if key == "terablast": _star(p, radius * 1.75, light, elapsed * 4, 6)


func _contact() -> void:
	var angle := (aim - origin).angle()
	var head := origin.lerp(aim, travel)
	var strength := 1.0 - after
	var radius := (12.0 + 18.0 * travel) * strength * size_factor
	if motif == "rush":
		var path := PackedVector2Array()
		for i in 18:
			var u := travel * (0.55 + i * 0.45 / 17.0)
			var bend := sin(u * PI) * sin(u * TAU + phase) * 38.0
			path.append(origin.lerp(aim, u) + Vector2.UP * bend)
		head = path[-1]
		_trail(path, 14 * strength + 1, tint)
	if motif == "vanish":
		for p: Vector2 in [origin, aim]:
			_ring(p + Vector2.DOWN * 25, 33 * strength, 0.31, 0, tint, 5)
		head.y += (1.0 if key in ["dig", "dive"] else -1.0) * sin(PI * travel) * 83
	if motif == "ram":
		head += Vector2.UP * sin(PI * travel) * (18.0 + 14.0 * sin(phase))
	for i in 7:
		var offset := Vector2.from_angle(angle + PI / 2) * (i - 3) * 5.0
		var tip := head + offset - Vector2.from_angle(angle) * (i % 3) * 7.0
		var streak := Vector2.from_angle(angle) * (16 + i % 4 * 9) * strength
		draw_line(tip - streak, tip, Color(light if i % 2 else tint, 0.65), 1.7, true)
	var turn := angle + float(recipe.rotation) * sin(PI * travel)
	var axis := Vector2.from_angle(turn)
	var side := axis.orthogonal()
	match motif:
		"fang", "grip":
			for sign_value: int in [-1, 1]:
				var jaw := head + Vector2.DOWN * sign_value * radius * (1.4 - travel)
				draw_arc(jaw, radius, 0 if sign_value == 1 else PI, PI if sign_value == 1 else TAU, 28, tint, 5, true)
				if radius < 0.4: continue
				for i in 5:
					var root := jaw + Vector2.RIGHT * radius * (i - 2) * 0.4
					var half := Vector2.RIGHT * radius * 0.19
					var point := root + Vector2.UP * sign_value * radius * (0.6 if i % 2 else 0.87)
					draw_colored_polygon([root - half, root + half, point], light)
		"slash", "lash", "kick", "spin":
			var cuts := 3 if motif == "slash" else 1
			for i in cuts:
				var path := PackedVector2Array()
				for j in 25:
					var u := j / 24.0
					var sweep := turn + (u - 0.5) * 2.65 + (elapsed * 10 if motif == "spin" else 0.0)
					var p := head + Vector2.from_angle(sweep) * radius * (0.4 + u)
					if motif == "lash": p = origin.lerp(head, u) + side * 19 * sin(u * TAU + elapsed * 12) * sin(u * PI)
					path.append(p + side * (i - 1) * 7)
				_trail(path, 4 if cuts == 3 else 8, tint)
		"punch", "hammer":
			draw_set_transform(head, turn if motif == "punch" else -PI / 2 + travel * PI, Vector2.ONE * maxf(radius / 26, 0.01))
			if motif == "punch":
				draw_circle(Vector2.ZERO, 18, shade)
				for i in 4:
					var finger := Vector2(9.0 - absf(i - 1.5) * 2, i * 9 - 14)
					draw_circle(finger, 7, tint)
					draw_circle(finger + Vector2(2, -2), 3, light)
				draw_circle(Vector2(-4, 12), 8, tint)
			else:
				draw_line(Vector2(-32, 0), Vector2.ZERO, shade, 7)
				draw_rect(Rect2(-8, -21, 23, 42), tint)
				draw_rect(Rect2(-8, -21, 23, 7), light)
				draw_rect(Rect2(-8, 14, 23, 7), shade)
			draw_set_transform(Vector2.ZERO)
		"pierce":
			if radius > 0.5:
				draw_colored_polygon([head + axis * radius, head + (side - axis * 3) * radius * 0.54, head - (side + axis * 3) * radius * 0.54], tint)
				draw_line(head - axis * radius * 1.6, head + axis * radius, light, 3, true)
		_:
			for i in 3:
				var p := head - axis * i * 12
				_ring(p, radius * (1.0 - 0.18 * i), 0.38, angle + PI / 2, light if i == 0 else tint, 3)
			_star(head, radius * 0.8, tint, turn, 7 if motif == "ram" else 4)


func _area() -> void:
	var strength := 1.0 - after
	match motif:
		"rain", "eruption":
			for i in 9:
				var u := clampf(travel * 1.35 + after * 0.65 - i * 0.08, 0, 1)
				if u <= 0: continue
				var p := aim + Vector2((i * 37) % 109 - 54, (i * 13) % 35 - 17)
				if motif == "rain":
					var height := clampf(p.y - field.position.y - 14.0, 12.0, 146.0)
					p += Vector2(31, -height) * (1 - u * u)
					var r := (7 + i % 4 * 3) * strength
					if recipe.type == "rock":
						_star(p, r, shade, phase + i + elapsed, 6, 0.84)
						_star(p - Vector2.ONE * r * 0.12, r * 0.8, tint, phase + i + elapsed, 6, 0.79)
						draw_line(p - Vector2.ONE * r * 0.6, p + Vector2(0, -r * 0.68), light, 2)
					else:
						_trail([p + Vector2(6, -28), p], r * 0.64, tint)
						_star(p, r, light, phase + elapsed * 6, 5)
				else:
					p.y += 28
					var spike := Vector2((i % 3 - 1) * 14, -u * (48 + i % 4 * 14)) * strength
					if spike.length() < 1 or strength < 0.01: continue
					draw_colored_polygon([p + Vector2.LEFT * 11, p + spike, p + Vector2.RIGHT * 11], tint)
					draw_line(p, p + spike, light, 2, true)
		"cage":
			for i in 6:
				_ring(aim, 48 - 13 * travel, 0.32, elapsed + i * PI / 6, tint, 2)
			_ring(aim, 48 - 13 * travel, 1, 0, light)
		"vortex":
			for i in 12:
				var u := i / 12.0
				var p := aim + Vector2(sin(elapsed * 9 + u * 5) * 9, 40 - u * 91)
				_ring(p, (12 + u * 40) * travel, 0.29, 0.15 * sin(elapsed * 6 + u), light if i % 3 == 0 else tint)
		"burst":
			var p := origin.lerp(aim, travel)
			_glow(p, 28 * travel * strength, tint)
			for i in 14:
				var axis := Vector2.from_angle(phase + i * TAU / 14)
				var tip := p + axis * (9 + travel * 35 + after * 31)
				_trail([tip - axis * 24 * strength, tip], 5, tint)
		_:
			for i in 21:
				var offset := Vector2.from_angle(i * 2.4 + elapsed * 0.85) * sqrt(i) * 10
				var p := origin.lerp(aim, travel) + offset * travel + Vector2.UP * after * 31
				draw_circle(p, 12 + i % 7, Color(tint, 0.23))
				if motif == "statuscloud": _star(p, 3.5, light, elapsed * 2 + i)


func _field() -> void:
	var center := field.get_center()
	var extent := field.size
	var strength := minf(1.0, travel * 3.0)
	draw_rect(field, Color(tint, 0.12 * strength))
	if key == "sunnyday":
		var sun := center + Vector2.UP * (extent.y * 0.32)
		_glow(sun, 28 * strength, tint)
		for i in 12:
			var ray := Vector2.from_angle(i * TAU / 12 + elapsed * 0.43)
			draw_line(sun + ray * 31, sun + ray * (80 + 17 * sin(i + elapsed * 4)), Color(light, 0.7), 4, true)
	elif motif == "weather" or key in ["tailwind", "whirlwind", "mist"]:
		for i in 68:
			var uv := Vector2(fposmod(i * 0.618 + phase, 1.0), fposmod(i * 0.373 + elapsed * 0.87, 1.0))
			var p := field.position + uv * extent
			if key == "raindance":
				draw_line(p, p + Vector2(-7, 21), Color(light, 0.78), 1.6, true)
			elif key in ["hail", "snowscape"]:
				_star(p + Vector2.RIGHT * sin(elapsed * 3 + i) * 8, 3 + i % 3, light, elapsed + i, 6)
			else:
				p = field.position + Vector2(fposmod(uv.x + elapsed, 1), fposmod(i * 0.439, 1)) * extent
				draw_line(p, p + Vector2(12 + i % 29, 3 * sin(i + elapsed * 8)), Color(light, 0.56), 1.3, true)
	else:
		var spacing := extent * 0.12
		for i in range(-6, 7):
			var u := i + fmod(elapsed * 1.6, 1)
			var skew := sin(elapsed * 4) * u * 6
			draw_line(center + Vector2(spacing.x * u - skew, -extent.y / 2), center + Vector2(spacing.x * u + skew, extent.y / 2), Color(light, 0.46), 1.2, true)
			draw_line(center + Vector2(-extent.x / 2, spacing.y * u), center + Vector2(extent.x / 2, spacing.y * u), Color(light, 0.46), 1.2, true)
		if key in ["trickroom", "magicroom", "wonderroom"]:
			_ring(center, 45, 1, 0, tint, 6)
			for i in 12:
				var ray := Vector2.from_angle(i * TAU / 12)
				draw_line(center + ray * 36, center + ray * 43, light, 3, true)
			for rate: float in [-6.0, -1.7]:
				draw_line(center, center + Vector2.from_angle(elapsed * rate) * (-rate * 2 + 19), light, 4, true)


func _status() -> void:
	var center := aim
	if key == "aquaring":
		for i in 3:
			_ring(center + Vector2.UP * (i - 1) * 21, 44, 0.31, sin(elapsed * 5 + i) * 0.3, tint, 3)
	var spread := 0.4 + travel * 0.6
	match motif:
		"shield":
			for i in 3:
				var r := (31 + i * 6) * spread
				_star(center, r, Color(tint, 0.12), -PI / 2, 6, 0.87)
				var rim := PackedVector2Array()
				for j in 7: rim.append(center + Vector2.from_angle(j * PI / 3 - PI / 2) * r)
				draw_polyline(rim, light if i == 1 else tint, 2, true)
			_star(center + Vector2.from_angle(-elapsed * 4) * 37 * spread, 11, light)
		"seal":
			var r := 47 - 16 * travel
			_ring(center, r, 1, 0, shade, 6)
			_ring(center, r, 1, 0, tint, 3)
			for i in 2:
				var ray := Vector2.from_angle(travel * PI + PI / 4 + i * PI / 2) * r
				_trail([center - ray, center + ray], 5, tint)
		"heart":
			for i in 5:
				var u := clampf(travel * 1.5 + after - i * 0.19, 0, 1)
				var p := origin.lerp(aim, u) + Vector2(sin(elapsed * 6 + i) * 16, -i * 9 - u * 12)
				var color := Color("ff6898")
				draw_circle(p + Vector2(-4, 0), 5, color)
				draw_circle(p + Vector2(4, 0), 5, color)
				draw_colored_polygon([p + Vector2(-8, 3), p + Vector2(8, 3), p + Vector2(0, 12)], color)
				draw_circle(p + Vector2(-5, -2), 1.7, Color.WHITE)
		_:
			_ring(center + Vector2.DOWN * 29, 44 * spread, 0.31, 0, tint, 3)
			_ring(center + Vector2.DOWN * 29, 37 * spread, 0.31, 0, light, 1.3)
			for i in 12:
				var u := fposmod(i * 0.38 + elapsed * 0.93, 1.0)
				var p := center + Vector2(sin(i * 2.4 + phase + elapsed) * 38, 33 - 87 * u)
				var r := 6 * sin(u * PI)
				if key == "rest" and i % 3 == 0:
					_trail([p + Vector2(-r, -r), p + Vector2(r, -r), p + Vector2(-r, r), p + Vector2(r, r)], 2, light)
				elif motif == "heal" and i % 2 == 0:
					draw_line(p - Vector2.RIGHT * r, p + Vector2.RIGHT * r, light, 3, true)
					draw_line(p - Vector2.UP * r, p + Vector2.UP * r, light, 3, true)
				elif motif == "boost":
					_trail([p + Vector2(-r, r), p, p + Vector2(r, r)], 3, tint)
				else:
					_star(p, r, light if i % 2 else tint, elapsed * 3 + i)
