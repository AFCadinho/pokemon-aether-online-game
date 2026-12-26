extends Node2D

const Appearance := preload("res://scripts/world/story/future_self_appearance.gd")
const Portrait := preload("res://scripts/battle/battle_ui/battle_player_trainer_catalog.gd")

var mentor: DialogueNPC
var boss: AnimatedSprite2D
var mewtwo: AnimatedSprite2D
var boss_start: Vector2
var masked_frames: SpriteFrames
var masked_portrait: Texture2D
var mewtwo_portrait: Texture2D
var camera: Camera2D
var zoom: Vector2
var offset: Vector2
var effect := ""
var progress := 0.0
var elapsed := 0.0
var quiet := false
var mask: AnimatedSprite2D
var player_direction: Vector2


func begin(actor: DialogueNPC, rescue: Node) -> void:
	mentor = actor
	player_direction = mentor.facing_direction
	boss = rescue.get_node("Giovanni")
	mewtwo = rescue.get_node("Mewtwo")
	boss_start = boss.position
	masked_frames = mentor.sprite.sprite_frames
	masked_portrait = mentor.mugshot
	# Start loading the on-demand portrait while Giovanni speaks.
	mewtwo_portrait = PokemonAssets.load_home_sprite("Mewtwo")
	mentor.nameplate.hide()
	if mentor.quest_marker:
		mentor.quest_marker.hide()
	z_as_relative = false
	z_index = 2000
	camera = get_viewport().get_camera_2d()
	if camera:
		zoom = camera.zoom
		offset = camera.offset


func present(beat: String, lines: Array[String], speaker: String) -> bool:
	match beat:
		"order":
			mentor.face_world_position(mewtwo.global_position)
			mentor.mugshot = TrainerPortraitCatalog.get_texture("showdown_giovanni_lgpe")
			await _play("focus", 0.55)
		"defiance":
			mentor.mugshot = mewtwo_portrait
			mewtwo.play("idle_right")
		"retreat":
			mewtwo.play("idle_down")
		"mask":
			mentor.mugshot = masked_portrait
			mentor.face_world_position(mentor.global_position + player_direction * 32)
		"farewell":
			SfxManager.play("aethernet_teleport", -9.0, 0.75)
			await _play("open", 1.0)
	if not await mentor.show_dialogue(lines, speaker):
		return false
	match beat:
		"defiance":
			SfxManager.play_pokemon_cry("Mewtwo", -2.0, 0.88)
			await _play("blast", 1.15)
		"retreat":
			SfxManager.play("aethernet_teleport", -5.0, 1.2)
			await _play("retreat", 1.1)
			MusicManager.stop_music()
			quiet = true
			await _play("close_up", 1.1)
		"mask":
			await unmask(PlayerSave.to_appearance_state())
		"farewell":
			await _play("leave", 2.4)
	return true


func unmask(player: Dictionary) -> void:
	var state := Appearance.build_revealed_state(player)
	mask = AnimatedSprite2D.new()
	mask.sprite_frames = Appearance.Appearance.get_part_frames(
		"facegear", "Mysterious_Mask", str(state.get("gender", "male")))
	add_child(mask)
	mask.play(mentor.sprite.animation)
	mentor.sprite.sprite_frames = Appearance.build_overworld_frames(state)
	mentor.sprite.play(mask.animation)
	mentor.mugshot = Portrait.build_dialogue_portrait(state)
	await _play("unmask", 1.1)


func _play(kind: String, duration: float) -> void:
	effect = kind
	progress = 0.0
	await create_tween().tween_method(_advance, 0.0, 1.0, duration).finished


func _advance(t: float) -> void:
	progress = t
	var ease_in_out := smoothstep(0.0, 1.0, t)
	if effect == "blast":
		var impact := smoothstep(0.15, 0.43, t)
		boss.position = boss_start + Vector2(49.0 * impact, -14.0 * sin(PI * impact))
		boss.modulate.a = 1.0 - smoothstep(0.55, 1.0, t)
	elif effect == "retreat":
		mewtwo.modulate.a = 1.0 - smoothstep(0.35, 0.62, t)
	elif effect == "unmask":
		var fall := minf(1.0, t * 1.65)
		mask.position = mentor.sprite_offset + Vector2(-14 * fall, 26 * fall * fall)
		mask.rotation = -1.6 * fall
		mask.modulate.a = 1.0 - smoothstep(0.6, 1.0, t)
	elif effect == "leave":
		mentor.sprite.modulate.a = 1.0 - smoothstep(0.12, 0.62, t)
	if is_instance_valid(camera):
		var focus := mewtwo.global_position.lerp(mentor.sprite.global_position, 0.4)
		var strength := 0.35
		var shake := Vector2.ZERO
		match effect:
			"focus":
				strength *= ease_in_out
			"blast":
				shake = Vector2(sin(t * 91), sin(t * 67)) * 3.0 * sin(PI * t)
			"close_up", "unmask", "open", "leave":
				var close := ease_in_out if effect == "close_up" else 1.0
				focus = focus.lerp(mentor.sprite.global_position, close)
				strength += 0.35 * close
				if effect == "leave":
					strength *= 1.0 - smoothstep(0.6, 1.0, t)
		camera.zoom = zoom * (1.0 + strength)
		camera.offset = offset + (focus - camera.global_position).limit_length(72) * minf(1, strength / 0.35) + shake
		camera.force_update_scroll()
	queue_redraw()


func _process(delta: float) -> void:
	if effect == "open" or effect == "leave":
		elapsed += delta
		queue_redraw()


func _draw() -> void:
	var t := progress
	if effect in ["blast", "retreat"] and t < 1.0:
		var origin := to_local(mewtwo.global_position)
		var power := maxf(0, sin(PI * t))
		var radius := 120.0 * t if effect == "blast" else 44.0 * (1.0 - t)
		for i in range(3):
			draw_arc(origin, radius + i * 5, 0, TAU, 80, Color(0.82, 0.45, 1, power * (1 - i * 0.3)), 3.0 - i)
		draw_circle(origin, 31 * power, Color(0.93, 0.8, 1, power * 0.86))
		if effect == "retreat":
			draw_line(origin + Vector2.UP * 170, origin, Color(1, 1, 1, power), 8 * power)
	elif effect == "open" or effect == "leave":
		var fade := t if effect == "open" else 1.0 - smoothstep(0.55, 0.98, t)
		if fade <= 0.0:
			return
		var center := mentor.sprite_offset
		for i in range(3):
			var angle := elapsed * (1.2 + i * 0.3) + i * TAU / 3
			draw_arc(center, fade * (24 + i * 4), angle, angle + PI * 1.48, 48, Color(0.43, 0.94, 1, fade * 0.8), 1.5)
		for i in range(44):
			var age := fmod(elapsed * 0.58 + i * 0.37, 1.0)
			var point := center + Vector2.from_angle(i * 2.4 + age) * (1 - age) * 55
			draw_circle(point, 1.4 * sin(age * PI), Color(0.8, 0.93, 1, fade))
		if effect == "leave":
			draw_circle(center, 20 * sin(t * PI), Color(0.86, 1, 1, fade * sin(t * PI)))


func finish() -> void:
	if is_instance_valid(camera):
		camera.zoom = zoom
		camera.offset = offset
		camera.force_update_scroll()
		camera = null
	if quiet:
		MusicManager.play_overworld_music()
		quiet = false
	# A failed or interrupted completion can be retried from the same actor.
	mentor.sprite.modulate = Color.WHITE
	mentor.sprite.sprite_frames = masked_frames
	mentor.face_world_position(mentor.global_position + player_direction * 32)
	mentor.mugshot = masked_portrait
	mentor._sync_nameplate()
	mentor._refresh_quest_marker()
	if is_instance_valid(boss):
		boss.position = boss_start
		boss.modulate = Color.WHITE
	if is_instance_valid(mewtwo):
		mewtwo.modulate = Color.WHITE
		mewtwo.play("idle_down")
	queue_free()
