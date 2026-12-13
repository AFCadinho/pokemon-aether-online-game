extends SceneTree
## Offline CPU measurements. Drive the real visual queue and avatar scripts with
## fixed steps. Leave rendering and sprite clocks running between sampled ticks.
const CITY := "res://scenes/overworld/kanto/towns/cerulean_city/cerulean_city.tscn"
const ROUNDS := 20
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
	for count in [10, 25, 50, 100]:
		var data := await _measure(count)
		report.groups[str(count)] = data
		print("CROWD ", count, " ", JSON.stringify(data))
		for key in world.remote_player_avatars.keys():
			world._remove_remote_player(int(key))
		await process_frame
	game.current_map = null
	city.free()
	world.free()
	var output := FileAccess.open("user://android-crowd-details.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "  "))
	output.close()
	print("CROWD_RESULT ", JSON.stringify(report))
	quit(1 if failed else 0)

func _states(count: int, step: int) -> Array:
	var states := []
	for i in count:
		var x := 96 + (i % 10) * 64
		var y := 96 + floori(i / 10.0) * 48
		var target := {"x": x + (32 if step > 0 else 0), "y": y}
		var movement := {"isMoving": step != 0}
		if step != 0:
			movement.merge({"startPosition": {"x": target.x - step * 32, "y": y},
				"targetPosition": target, "duration": 0.22})
		states.append({"userId": i + 1, "mapId": city.map_id, "username": "Trainer%d" % i,
			"displayName": "Trainer%d" % i, "roles": [], "appearance": {"body": "Red"},
			"position": target, "movement": movement, "facingDirection": "right" if step > 0 else "left"})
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
