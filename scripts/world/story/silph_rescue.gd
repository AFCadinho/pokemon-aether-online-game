extends Node2D

const Mask := preload("res://scripts/world/story/future_self_appearance.gd")
const Portrait := preload("res://scripts/battle/battle_ui/battle_player_trainer_catalog.gd")
const Armor := preload("res://assets/npcs/story/armored_mewtwo.png")
const Sabrina := preload("res://assets/npcs/Ultimate Gen 4 Overworlds Pack/All Official Overworlds/NPC_152_Gym_Leader_Sabrina.png")
const Boss := preload("res://assets/npcs/classes/giovanni_frames.tres")

var running := false
var owns_lock := false
var portrait: Texture2D
var speaking_as_stranger := true


func _ready() -> void:
	StoryService.story_changed.connect(_refresh)
	_refresh(0)


func _refresh(_revision: int) -> void:
	if StoryService.is_requirement_met("silph_finale", "farewell"):
		set_process(false)
		for actor in get_children():
			actor.hide()
			actor.queue_free()
		return
	var rescue := StoryService.is_requirement_met("silph_showdown", "escape", "active")
	var ambush := StoryService.is_requirement_met("silph_showdown", "face_mewtwo", "active")
	var returned := StoryService.is_requirement_met("fuji_z_power", "visit_fuji")
	set_process(rescue)
	if (ambush or rescue or returned) and not has_node("Giovanni"):
		_actor("Giovanni", Boss, Vector2(432, 560), "idle_left")
	if returned:
		_spawn_rescuers(true)
		var freed := StoryService.is_requirement_met("silph_bond")
		if freed != bool($Mewtwo.get_meta("freed", false)):
			$Mewtwo.set_meta("freed", freed)
			var sheet := preload("res://assets/followers/MEWTWO.png") if freed else Armor
			$Mewtwo.sprite_frames = FollowerSpriteService._build_sprite_frames(sheet, "Mewtwo")
			$Mewtwo.play("idle_down")
		modulate.a = 1.0
	# The transition response completes escape before the departure plays.
	elif not ambush and not rescue and not running:
		for actor in get_children():
			actor.queue_free()


func _actor(label: String, frames: SpriteFrames, feet: Vector2, animation: String) -> void:
	var actor := AnimatedSprite2D.new()
	actor.name = label
	actor.sprite_frames = frames
	actor.position = feet - Vector2(0, 16)
	actor.z_index = int(feet.y)
	add_child(actor)
	actor.play(animation)


func _process(_delta: float) -> void:
	if running or GameState.current_map != owner:
		return
	if GameState.is_overworld_input_locked() or GameState.is_ui_input_locked():
		return
	var world := GameState.get_world()
	if not world or world.is_in_battle or world.battle_results_pending or world.wild_battle_resume_pending:
		return
	if world.is_map_transition_in_progress() or world.player.is_tile_moving():
		return
	running = true
	GameState.lock_overworld_input()
	owns_lock = true
	_spawn_rescuers()
	speaking_as_stranger = true
	await create_tween().tween_property(self, "modulate:a", 1.0, 0.35).finished
	var result := await StorySequenceRunner.run_sequence([
		{"type": "dialogue", "dialogueId": "kanto_silph_co_11f_stranger"},
		{"type": "dialogue", "dialogueId": "kanto_silph_co_11f_sabrina"},
	], self, world.player)
	_release_lock()
	if result.get("success", false):
		var warp := owner.get_node("Exits/SabrinaRescue")
		warp.authorized_departure_effect = _cast_teleport
		warp.is_transitioning = true
		await warp._enter_authorized_transition(world.player, world, warp.transition_id, "up")
	if is_inside_tree():
		await get_tree().create_timer(2.0).timeout
		running = false
		_refresh(0)


func _cast_teleport(player: Node2D, world: Node) -> void:
	var caster := get_node_or_null("Alakazam") as AnimatedSprite2D
	if caster:
		var pulse := PsychicPulse.new()
		caster.add_child(pulse)
		pulse.z_as_relative = false
		pulse.z_index = 4095
		pulse.destination = pulse.to_local(player.get_feet_position() - Vector2(0, 18))
		var tween := pulse.create_tween()
		tween.tween_method(pulse.advance, 0.0, 1.0, 0.95)
		await tween.finished
		pulse.queue_free()
	await world.play_authorized_teleport_departure_effect()


class PsychicPulse extends Node2D:
	var destination: Vector2
	var progress := 0.0

	func advance(value: float) -> void:
		progress = value
		queue_redraw()

	func _draw() -> void:
		var violet := Color("bd77ff")
		var core := Color("fff3ff")
		var charge := smoothstep(0.0, 0.32, progress) * (1.0 - smoothstep(0.42, 0.85, progress))
		for i in range(2):
			var radius := lerpf(28.0, 5.0, smoothstep(0.0, 0.52, progress)) + i * 5
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(violet, charge * 0.55), 3.0)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(core, charge), 1.0)
		var control := destination * 0.5 + Vector2.DOWN * 44.0
		for i in range(16):
			var t := smoothstep(0.31, 0.87, progress - i * 0.012)
			var point := Vector2.ZERO.bezier_interpolate(control, control, destination, t)
			var strength := (1.0 - i / 16.0) * smoothstep(0.1, 0.31, progress)
			draw_circle(point, 10.0 * strength, Color(violet, 0.18))
			draw_circle(point, 3.5 * strength, core)
		var arrival := smoothstep(0.75, 1.0, progress)
		draw_arc(destination, 2.0 + 24.0 * arrival, 0, TAU, 48, Color(violet, arrival), 2.0)


func _spawn_rescuers(returned := false) -> void:
	if not has_node("Mewtwo"):
		var state := Mask.build_state(PlayerSave.to_appearance_state())
		_actor("Mewtwo", FollowerSpriteService._build_sprite_frames(Armor, "Mewtwo"), Vector2(368, 560), "idle_down")
		if returned:
			return
		_actor("Stranger", Mask.build_overworld_frames(state), Vector2(304, 592), "idle_right")
		_actor("Sabrina", FollowerSpriteService._build_sprite_frames(Sabrina, "Sabrina"), Vector2(432, 592), "idle_left")
		_actor("Alakazam", FollowerSpriteService._build_sprite_frames(preload("res://assets/followers/ALAKAZAM.png"), "Alakazam"), Vector2(464, 592), "idle_left")
		portrait = Portrait.build_dialogue_portrait(state)
		modulate.a = 0.0


func show_dialogue(lines: Array[String], speaker: String) -> bool:
	var box := get_tree().current_scene.get_node("DialogueBox/Box")
	var actor := get_node("Stranger" if speaking_as_stranger else "Sabrina") as Node2D
	GameState.get_world().player.face_world_position(actor.global_position + Vector2(0, 16))
	var face := portrait if speaking_as_stranger else TrainerPortraitCatalog.get_texture("showdown_sabrina_lgpe")
	box.start_dialogue(lines, speaker, face, true)
	speaking_as_stranger = false
	await box.dialogue_finished
	return true


func _release_lock() -> void:
	if owns_lock:
		owns_lock = false
		GameState.unlock_overworld_input()


func _exit_tree() -> void:
	_release_lock()


func blocks_world_position(point: Vector2) -> bool:
	for actor: Node2D in get_children():
		if not actor.visible or actor.is_queued_for_deletion():
			continue
		var feet := actor.global_position + Vector2(0, 16)
		if Rect2(feet - Vector2(16, 16), Vector2(32, 32)).has_point(point):
			return true
	return false
