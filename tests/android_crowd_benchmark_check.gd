extends SceneTree
## Offline CPU measurements. Drive the real visual queue and avatar scripts with
## fixed steps. Leave rendering and sprite clocks running between sampled ticks.
const CITY := "res://scenes/overworld/kanto/towns/cerulean_city/cerulean_city.tscn"
const ROUNDS := 20
const Appearance = preload("res://scripts/services/character_appearance_service.gd")
var desktop := "--desktop" in OS.get_cmdline_user_args()
var failed := false
var world: Node
var city: Node

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var game := root.get_node("GameState")
	root.get_node("SettingsManager").battle_presentation_mode = "2d"
	world = load("res://scripts/world/world.gd").new()
	city = load(CITY).instantiate()
	# Keep city art and terrain sorting, without NPCs, encounters or transitions.
	city.encounter_area_id = ""
	for child in city.get_children():
		if child.name not in ["CeruleanCityVisual", "MountainDepthZones", "Tiles"]:
			child.free()
	var entities := Node2D.new()
	entities.name = "Entities"
	city.add_child(entities)
	var players := Node2D.new()
	players.name = "Players"
	entities.add_child(players)
	world.player = CharacterBody2D.new()
	players.add_child(world.player)
	game.current_map = city
	root.add_child(city)
	var report := {"platform": OS.get_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(), "groups": {}}
	if desktop:
		Engine.max_fps = 120 if "--120" in OS.get_cmdline_user_args() else 60
		report.limit = Engine.max_fps
		var camera := Camera2D.new()
		camera.position = Vector2(640, 480)
		city.add_child(camera)
		await process_frame
	for count in ([50, 100, 200] if desktop else [10, 25, 50, 100]):
		var data := await _measure_rendered(count) if desktop else await _measure(count)
		report.groups[str(count)] = data
		print("CROWD ", count, " ", JSON.stringify(data))
		for key in world.remote_player_avatars.keys():
			world._remove_remote_player(int(key))
		await process_frame
	game.current_map = null
	city.free()
	world.free()
	var output := FileAccess.open("user://desktop-crowd-details.json" if desktop else "user://android-crowd-details.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "  "))
	output.close()
	print("CROWD_RESULT ", JSON.stringify(report))
	quit(1 if failed else 0)

func _states(count: int, step: int) -> Array:
	var states := []
	for i in count:
		var x := 96 + (i % 10) * 64
		var y := 96 + floori(i / 10.0) * 48
		if desktop:
			x = 160 + (i % 20) * 48
			y = 264 + floori(i / 20.0) * 48
		var target := {"x": x + (32 if step > 0 else 0), "y": y}
		var movement := {"isMoving": step != 0}
		if step != 0:
			movement.merge({"startPosition": {"x": target.x - step * 32, "y": y},
				"targetPosition": target, "duration": 0.22})
		states.append({"userId": i + 1, "mapId": city.map_id, "username": "Trainer%d" % i,
			"displayName": "Trainer%d" % i, "roles": [], "appearance": {"body": "Red"},
			"position": target, "movement": movement, "facingDirection": "right" if step > 0 else "left"})
		if desktop:
			var state: Dictionary = states.back()
			state.gender = "male" if i % 2 == 0 else "female"
			state.appearance = Appearance.get_default_appearance(state.gender)
			state.appearance.top_color = "#ab7272" if i % 3 == 0 else "#7070bb"
			if i % 4 == 0:
				movement.merge({"activityStyle": "ride", "mountId": "cyclizar"})
			elif i % 4 != 2:
				state.follower = {"visible": true, "species": "eevee" if i % 4 == 1 else "pikachu"}
	return states

func _measure(count: int) -> Dictionary:
	var queue: Node = world.remote_player_visual_queue
	var still := _states(count, 0)
	var right := _states(count, 1)
	var left := _states(count, -1)
	world._apply_remote_player_states(still)
	var setup := 0
	while not queue.pending.is_empty():
		var start := Time.get_ticks_usec()
		queue.drain()
		setup += Time.get_ticks_usec() - start
		await process_frame
	var avatars: Array = world.remote_player_avatars.values()
	for avatar in avatars:
		avatar.set_process(false)
	var result := {"spawn_drain_us": setup}
	for walking in [false, true]:
		var batches: Array[int] = []
		var ticks: Array[int] = []
		var drains: Array[int] = []
		for i in ROUNDS + 2:
			var states := (right if i % 2 == 0 else left) if walking else still
			var start := Time.get_ticks_usec()
			world._apply_remote_player_states(states, false)
			var calls := 0
			while not queue.pending.is_empty():
				queue.drain()
				calls += 1
			if i >= 2:
				batches.append(Time.get_ticks_usec() - start)
				drains.append(calls)
			for tick in (7 if walking else 1):
				start = Time.get_ticks_usec()
				for avatar in avatars:
					avatar._process(1.0 / 30.0)
				if i >= 2:
					ticks.append(Time.get_ticks_usec() - start)
				await process_frame
			if avatars.size() != count:
				failed = true
			for avatar in avatars:
				var pos: Dictionary = states[avatar.user_id - 1].position
				if avatar.global_position != Vector2(pos.x, pos.y) or avatar.is_replaying_tile_move:
					failed = true
		result["walking" if walking else "idle"] = {"batch_us": _stats(batches),
			"tick_us": _stats(ticks), "drains": _stats(drains)}
	return result

func _stats(values: Array[int]) -> Dictionary:
	values.sort()
	return {"count": values.size(), "median": values[ceili(values.size() * .5) - 1],
		"p95": values[ceili(values.size() * .95) - 1]}

# Unlike the fixed-step CPU test, let the engine drive animation and drain
# the real visual queue only once a frame. Separate first spawn from walking.
func _measure_rendered(count: int) -> Dictionary:
	var queue: Node = world.remote_player_visual_queue
	var right := _states(count, 1)
	var left := _states(count, -1)
	var initial := _states(count, 0)
	var start := Time.get_ticks_usec()
	world._apply_remote_player_states(initial)
	while not queue.pending.is_empty():
		queue.drain_frame()
		await process_frame
	var spawn_ms := (Time.get_ticks_usec() - start) / 1000.0
	var riders := 0
	var followers := 0
	var outfits := 0
	for avatar in world.remote_player_avatars.values():
		if avatar.mount_sprite.visible and avatar.mount_sprite.sprite_frames != null:
			riders += 1
		if avatar.pokemon_follower != null and avatar.pokemon_follower.visible and avatar.pokemon_follower.sprite.sprite_frames != null:
			followers += 1
		if avatar._get_appearance_sprite("TopSprite").visible:
			outfits += 1
	if riders != ceili(count / 4.0) or followers != floori(count / 2.0) or outfits != count:
		push_error("Unloaded crowd visuals: %d mounts, %d followers, %d outfits" % [riders, followers, outfits])
		failed = true
	var frames: Array[int] = []
	var batches: Array[int] = []
	var drains: Array[int] = []
	var slow := 0
	for i in ROUNDS:
		var states := right if i % 2 == 0 else left
		var begin := Time.get_ticks_usec()
		var previous := begin
		world._apply_remote_player_states(states, false)
		var work := Time.get_ticks_usec() - begin
		var calls := 0
		while Time.get_ticks_usec() - begin < 500000 or not queue.pending.is_empty():
			if not queue.pending.is_empty():
				var tick := Time.get_ticks_usec()
				queue.drain_frame()
				work += Time.get_ticks_usec() - tick
				calls += 1
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append(now - previous)
			if now - previous > 50000:
				slow += 1
			previous = now
		var elapsed := Time.get_ticks_usec() - begin
		batches.append(work)
		drains.append(calls)
		if world.remote_player_avatars.size() != count:
			failed = true
		for avatar in world.remote_player_avatars.values():
			var pos: Dictionary = states[avatar.user_id - 1].position
			if avatar.global_position != Vector2(pos.x, pos.y) or avatar.is_replaying_tile_move:
				push_error("Crowd missed movement deadline at %d players, step %d, player %d, elapsed %d us, work %d us, drains %d, position %s, target %s" % [
					count, i + 1, avatar.user_id, elapsed, work, calls, avatar.global_position, pos])
				failed = true
				break
	return {"spawn_ms": spawn_ms, "batch_us": _stats(batches), "drains": _stats(drains),
		"frame_us": _stats(frames), "max_us": frames.max(), "over_50ms": slow}
