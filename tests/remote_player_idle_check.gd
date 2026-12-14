extends SceneTree
## Offline desktop and browser regression for the real frame callbacks.
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _state(x: int, moving := false) -> Dictionary:
	var position := {"x": x, "y": 192}
	var movement := {"isMoving": moving}
	if moving:
		movement.merge({"startPosition": {"x": x - 32, "y": 192},
			"targetPosition": position, "duration": 0.1})
	return {"userId": 4, "username": "Remote", "appearance": {"body": "Red"},
		"position": position, "movement": movement, "facingDirection": "right",
		"follower": {"visible": true, "species": "eevee"}}

func _run() -> void:
	var avatar: Node = load("res://scripts/world/remote_player_avatar.gd").new()
	root.add_child(avatar)
	avatar.apply_state(_state(128))
	for i in 3:
		await process_frame
	var follower: Node = avatar.pokemon_follower
	_check(not avatar.is_processing(), "Stationary avatar should rest")
	_check(follower != null and follower.visible and not follower.is_processing(), "Settled follower should rest")
	if follower == null:
		avatar.free()
		quit(1)
		return
	avatar.apply_queued_state(_state(160, true))
	_check(avatar.is_processing() and follower.is_processing(), "A movement packet wakes both actors")
	avatar.apply_state(_state(192, true))
	await create_timer(0.65).timeout
	_check(not avatar.is_processing() and not follower.is_processing(), "Both actors settle after two steps")
	_check(avatar.global_position == Vector2(192, 192) and follower.global_position == Vector2(128, 192),
		"Queued steps and follower spacing must survive idle transitions")
	avatar.hide()
	avatar.apply_state(_state(224))
	await create_timer(0.6).timeout
	_check(avatar.global_position == Vector2(224, 192), "Hidden actors finish interpolation")
	avatar.show()
	_check(avatar.is_processing(), "Visibility change restores the pose")
	for i in 3:
		await process_frame
	_check(not avatar._rendered_animation_state.is_empty() and not avatar.is_processing(), "Idle pose restored")
	var state := _state(224)
	state.follower.shiny = true
	avatar.apply_state(state)
	for i in 3:
		await process_frame
	_check(not avatar.is_processing() and follower.is_processing() and follower.shiny_sparkle_time > 0.0,
		"Shiny effects keep their clock")
	state.follower = {}
	state.movement.merge({"activityStyle": "ride", "mountId": "rayquaza"})
	avatar.apply_state(state)
	for i in 3:
		await process_frame
	_check(avatar.is_processing() and avatar.mount_hover_visual != null and avatar.mount_hover_visual.elapsed > 0.0,
		"Hover motion keeps advancing")
	state.movement.mountId = "arcanine"
	avatar.apply_state(state)
	for i in 3:
		await process_frame
	_check(not avatar.is_processing() and avatar.mount_sprite.is_playing(), "Idle mount has its own clock")
	avatar.free()
	print("REMOTE_IDLE ", "PASS" if failures == 0 else "FAIL")
	quit(failures)
