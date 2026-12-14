extends "res://tests/android_crowd_benchmark_check.gd"
## Compare the same idle actors with and without resting. Use --120
## to raise the frame limit or --reverse to swap the measurement order.
var start_us := 0
var drawing_us := 0
var before_draw: Array[int] = []
var draw: Array[int] = []
var through_draw: Array[int] = []

func _init() -> void:
	desktop = true
	super._init()

func _before_draw() -> void:
	drawing_us = Time.get_ticks_usec()
	before_draw.append(drawing_us - start_us)

func _after_draw() -> void:
	var end_us := Time.get_ticks_usec()
	draw.append(end_us - drawing_us)
	through_draw.append(end_us - start_us)

func _measure_rendered(count: int) -> Dictionary:
	var queue: Node = world.remote_player_visual_queue
	world._apply_remote_player_states(_states(count, 0))
	while not queue.pending.is_empty():
		queue.drain_frame()
		await process_frame
	var avatars: Array = world.remote_player_avatars.values()
	if avatars.size() != count:
		push_error("Missing remote players")
		failed = true
		return {}
	var samples := {}
	for rest in ([true, false] if "--reverse" in OS.get_cmdline_user_args() else [false, true]):
		for avatar in avatars:
			avatar._can_rest = rest
			avatar._resume_updates()
		samples["rest" if rest else "continuous"] = await _measure_idle(avatars, rest)
	return samples

func _measure_idle(avatars: Array, rest: bool) -> Dictionary:
	var camera := root.get_camera_2d()
	camera.position.x = 640.0
	for i in 30:
		await process_frame
	var active := 0
	var followers := 0
	for avatar in avatars:
		active += int(avatar.is_processing())
		if avatar.pokemon_follower != null and avatar.pokemon_follower.visible:
			followers += 1
			active += int(avatar.pokemon_follower.is_processing())
	if followers * 2 != avatars.size() or active != (0 if rest else avatars.size() + followers):
		push_error("Unexpected number of visible followers or active movement callbacks")
		failed = true
	var frames: Array[int] = []
	before_draw.clear()
	draw.clear()
	through_draw.clear()
	RenderingServer.frame_pre_draw.connect(_before_draw)
	RenderingServer.frame_post_draw.connect(_after_draw)
	for tick in 180:
		start_us = Time.get_ticks_usec()
		camera.position.x = 640.0 + 55.0 * sin(tick / 60.0)
		await process_frame
		frames.append(Time.get_ticks_usec() - start_us)
	RenderingServer.frame_pre_draw.disconnect(_before_draw)
	RenderingServer.frame_post_draw.disconnect(_after_draw)
	if draw.is_empty() or before_draw.is_empty():
		push_error("Expected a rendered desktop crowd")
		failed = true
		return {}
	return {"active": active, "frame_us": _stats(frames), "before_draw_us": _stats(before_draw),
		"draw_us": _stats(draw), "through_draw_us": _stats(through_draw), "max_us": frames.max()}
