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
	var rescue := StoryService.is_requirement_met("silph_showdown", "escape", "active")
	var ambush := StoryService.is_requirement_met("silph_showdown", "face_mewtwo", "active")
	var returned := StoryService.is_requirement_met("fuji_z_power", "visit_fuji")
	set_process(rescue)
	if (ambush or rescue or returned) and not has_node("Giovanni"):
		_actor("Giovanni", Boss, Vector2(432, 560), "idle_left")
	if returned:
		_spawn_rescuers(true)
		modulate.a = 1.0
	elif not ambush and not rescue:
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
		warp.is_transitioning = true
		await warp._enter_authorized_transition(world.player, world, warp.transition_id, "up")
	if is_inside_tree():
		await get_tree().create_timer(2.0).timeout
		running = false


func _spawn_rescuers(returned := false) -> void:
	if not has_node("Stranger"):
		var state := Mask.build_state(PlayerSave.to_appearance_state())
		_actor("Mewtwo", FollowerSpriteService._build_sprite_frames(Armor, "Mewtwo"), Vector2(368, 560), "idle_down")
		_actor("Stranger", Mask.build_overworld_frames(state), Vector2(304, 592), "idle_right")
		if not returned:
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
		var feet := actor.global_position + Vector2(0, 16)
		if Rect2(feet - Vector2(16, 16), Vector2(32, 32)).has_point(point):
			return true
	return false
