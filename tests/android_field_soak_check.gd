extends SceneTree
## Wall-clock offline stress test. No login, network, NPCs or live combat.
const Stats := preload("res://scripts/services/android_performance_window.gd")
const CITIES := ["cerulean_city", "pewter_city"]
const COUNT := 25
var game: Node
var world: Node
var city: Node
var failed := false
var previous := 0
var draw_start := 0
var draw_end := 0
var last_canvas_pipelines := 0
var last_draw_pipelines := 0
var last_draw_calls := 0
var worst_frame := {}
var viewport: RID
var cpu: Array[float] = []
var gpu: Array[float] = []
# The regular histogram groups all intervals between 34 and 50 ms together.
# Keep raw intervals in this offline test only, about 216 KiB for 30 minutes.
var field_intervals := PackedInt32Array()
var battle_intervals := PackedInt32Array()

var desktop := OS.has_feature("pc") and "--desktop" in OS.get_cmdline_user_args()

func _init() -> void:
	if not desktop and OS.get_name() != "Android":
		ProjectSettings.set_setting("_custom_features", "android")
	_run.call_deferred()

func _run() -> void:
	game = root.get_node("GameState")
	var settings := root.get_node("SettingsManager")
	var saved := FileAccess.get_file_as_string(settings.SETTINGS_PATH)
	settings.battle_presentation_mode = "2d"
	if desktop:
		Engine.max_fps = 60
		RenderingServer.frame_pre_draw.connect(_before_draw)
		RenderingServer.frame_post_draw.connect(_after_draw)
	else:
		settings.set_android_profile("performance")
		settings.set_android_fps_limit(30)
	var quick := OS.get_name() != "Android" and "--quick" in OS.get_cmdline_user_args()
	var probe := not desktop and FileAccess.file_exists("user://validation-quick")
	var seconds := 4 if quick else (24 if probe else 60)
	var report := {"platform": OS.get_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(), "cycles": [], "avatars": COUNT,
		"limit": Engine.max_fps, "profile": "desktop" if desktop else settings.active_android_profile}
	report.workload = "probe" if probe or quick else "2d_replay_v1"
	viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	if OS.get_name() == "Android":
		var sprites := root.get_node("WebPokemonSpriteService")
		for pair in [["eevee", "front"], ["pikachu", "back"]]:
			var result: Dictionary = await sprites.load_frames(pair[0], pair[1])
			if result.get("frames") == null:
				push_error("Missing replay actor " + str(pair))
				failed = true
				break
	var start := Time.get_ticks_usec()
	var cycles := 2 if quick or probe else 30
	if desktop and not quick and "--sample" in OS.get_cmdline_user_args():
		cycles = 3
	for index in cycles:
		if failed:
			break
		var name: String = CITIES[index % 2]
		var row := await _cycle(name, seconds)
		row.elapsed_ms = (Time.get_ticks_usec() - start) / 1000.0
		report.cycles.append(row)
		print("FIELD_CYCLE ", index + 1, " ", JSON.stringify(row))
	if desktop:
		RenderingServer.frame_pre_draw.disconnect(_before_draw)
		RenderingServer.frame_post_draw.disconnect(_after_draw)
	RenderingServer.viewport_set_measure_render_time(viewport, false)
	report.field_p95_ms = _p95_ms(field_intervals)
	report.battle_p95_ms = _p95_ms(battle_intervals)
	if not desktop:
		var prefs := FileAccess.open(settings.SETTINGS_PATH, FileAccess.WRITE)
		prefs.store_string(saved)
		prefs.close()
		settings.load_settings()
	report.failed = failed
	var file := FileAccess.open("user://desktop-soak-details.json" if desktop else "user://android-soak-details.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	quit(1 if failed else 0)

func _cycle(map_name: String, seconds: int) -> Dictionary:
	var start := Time.get_ticks_usec()
	world = load("res://scripts/world/world.gd").new()
	city = load("res://scenes/overworld/kanto/towns/%s/%s.tscn" % [map_name, map_name]).instantiate()
	city.encounter_area_id = ""
	for child in city.get_children():
		if child.name not in ["CeruleanCityVisual", "PewterCity", "MountainDepthZones", "Tiles"]:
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
	var camera := Camera2D.new()
	camera.zoom = Vector2(1.5, 1.5)
	camera.position = Vector2(640, 480)
	city.add_child(camera)
	var queue: Node = world.remote_player_visual_queue
	world._apply_remote_player_states(_states(0))
	while not queue.pending.is_empty():
		queue.drain()
		await process_frame
	await process_frame
	var field := Stats.new()
	var combat := Stats.new()
	var ready := Time.get_ticks_usec()
	if seconds >= 24:
		print("FIELD_READY ", Time.get_ticks_msec())
	var next_move := ready
	var step := 1
	_begin_window(ready)
	while Time.get_ticks_usec() - ready < seconds * 750000:
		var now := Time.get_ticks_usec()
		camera.position.x = 640.0 + 55.0 * sin((now - ready) / 1500000.0)
		if now >= next_move and queue.pending.is_empty():
			world._apply_remote_player_states(_states(step), false)
			step = -step
			next_move = now + 500000
		queue.drain()
		var sync_us := Time.get_ticks_usec() - previous
		await process_frame
		_record(field, field_intervals, sync_us, "field")
	if world.remote_player_avatars.size() != COUNT:
		failed = true
	var field_result := _summary(field)
	city.hide()
	camera.enabled = false
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	var mount := Time.get_ticks_usec()
	var recording := preload("res://tests/fixtures/validation_replay.gd").recording()
	var ticket := BattleEnvironmentCatalog.request_profile(BattleEnvironmentCatalog.replay_id(recording))
	var prepared := Time.get_ticks_usec()
	var battle: Node = load("res://scenes/battle/battle.tscn").instantiate()
	var instantiated := Time.get_ticks_usec()
	canvas.add_child(battle)
	var added := Time.get_ticks_usec()
	await process_frame
	var waited := Time.get_ticks_usec()
	BattleEnvironmentCatalog.collect_profile(ticket)
	var collected := Time.get_ticks_usec()
	if not battle.setup_battle_replay(recording):
		failed = true
	var attached := Time.get_ticks_usec()
	if desktop:
		print("BATTLE_MOUNT ", JSON.stringify({"request_us": prepared - mount, "instantiate_us": instantiated - prepared,
			"add_us": added - instantiated, "frame_us": waited - added, "collect_us": collected - waited,
			"setup_us": attached - collected, "total_us": attached - mount}))
	_begin_window(attached)
	while not failed and Time.get_ticks_usec() - attached < seconds * 250000:
		var controls: Node = battle.replay_controls
		var restart: bool = not controls.playing and not controls.busy
		var stage: int = controls.index
		if restart:
			controls._toggle()
		var sync_us := Time.get_ticks_usec() - previous
		await process_frame
		if seconds == 24 and Time.get_ticks_usec() - previous > 50000:
			print("REPLAY_SLOW ", stage, " -> ", controls.index, " restart=", restart, " sync_us=", sync_us, " interval=", Time.get_ticks_usec() - previous)
		_record(combat, battle_intervals, sync_us, "replay")
	var old_city: WeakRef = weakref(city)
	var old_battle: WeakRef = weakref(battle)
	game.current_map = null
	await battle.stop_battle_replay()
	canvas.free()
	city.free()
	world.free()
	await process_frame
	await process_frame
	if old_city.get_ref() != null or old_battle.get_ref() != null:
		failed = true
	return {"map": map_name, "map_ready_ms": (ready - start) / 1000.0,
		"battle_ready_ms": (attached - mount) / 1000.0, "field": field_result, "battle": _summary(combat),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"static_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		"texture_bytes": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)}

func _p95_ms(intervals: PackedInt32Array) -> float:
	if intervals.is_empty():
		return 0.0
	intervals.sort()
	return intervals[ceili(0.95 * intervals.size()) - 1] / 1000.0

func _begin_window(start: int) -> void:
	previous = start
	if desktop:
		# Do not charge loading/transition work to the first gameplay frame.
		last_canvas_pipelines = int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS))
		last_draw_pipelines = int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
		last_draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		worst_frame = {}

func _before_draw() -> void:
	draw_start = Time.get_ticks_usec()

func _after_draw() -> void:
	draw_end = Time.get_ticks_usec()

# Wall-clock segments of the process_frame interval, not GPU timings.
# Rendering may skip a draw, so never attribute a previous frame's signals.
func _draw_breakdown(now: int) -> Dictionary:
	if draw_start < previous or draw_end < draw_start or draw_end > now:
		return {}
	return {"before_draw_us": draw_start - previous, "draw_us": draw_end - draw_start,
		"after_draw_us": now - draw_end}

func _record(stats: Stats, intervals: PackedInt32Array, sync_us: int, phase: String) -> void:
	var now := Time.get_ticks_usec()
	stats.record(now - previous, 60 if desktop else 30)
	intervals.append(now - previous)
	if desktop:
		# Renderer counters can lag the CPU. Correlate changes with stalls
		# without forcing the render thread or GPU to synchronize.
		var canvas := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS))
		var draws := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
		var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var elapsed := now - previous
		if elapsed > 50000 or elapsed == stats.maximum_usec:
			var sample := {"interval_us": elapsed, "sync_us": sync_us, "phases": _draw_breakdown(now),
				"canvas_compilations": canvas - last_canvas_pipelines, "draw_compilations": draws - last_draw_pipelines,
				"draw_calls": calls, "previous_draw_calls": last_draw_calls, "focused": root.has_focus(),
				"viewport_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(viewport),
				"viewport_gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(viewport)}
			if elapsed == stats.maximum_usec:
				worst_frame = sample
			if elapsed > 50000:
				print("SLOW_FRAME ", phase, " t_us=", now, " interval_us=", elapsed, " sync_us=", sync_us,
					" viewport_cpu_ms=", sample.viewport_cpu_ms, " viewport_gpu_ms=", sample.viewport_gpu_ms,
					" phases=", JSON.stringify(sample.phases), " canvas_compilations=", sample.canvas_compilations,
					" draw_compilations=", sample.draw_compilations, " draw_calls=", calls,
					" previous_draw_calls=", last_draw_calls, " focused=", sample.focused)
		last_canvas_pipelines = canvas
		last_draw_pipelines = draws
		last_draw_calls = calls
	previous = now
	if stats.count % 15 == 0:
		var c := RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		var g := RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		if c > 0 and is_finite(c):
			cpu.append(c)
		if g > 0 and is_finite(g):
			gpu.append(g)

func _summary(stats: Stats) -> Dictionary:
	var result := stats.summary()
	if desktop:
		result.worst_frame = worst_frame
	result.viewportCpuMs = _timing(cpu)
	result.viewportGpuMs = _timing(gpu)
	return result

func _timing(samples: Array[float]) -> Dictionary:
	if samples.is_empty():
		return {}
	samples.sort()
	var result := {"count": samples.size(), "median": samples[samples.size() >> 1],
		"p95": samples[ceili(samples.size() * 0.95) - 1]}
	samples.clear()
	return result

func _states(step: int) -> Array:
	return preload("res://tests/fixtures/validation_crowd.gd").states(city.map_id, COUNT, step)
