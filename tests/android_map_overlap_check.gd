extends SceneTree
## Use the production map loader without starting the online world. Replace
## only the visual tween with its wall-clock duration to isolate disk waits.
func _init() -> void:
	if OS.get_name() != "Android" and "--desktop" not in OS.get_cmdline_user_args():
		ProjectSettings.set_setting("_custom_features", "android")
	_run.call_deferred()

func _run() -> void:
	var probe: Variant = Node2D.new()
	root.add_child(probe)
	probe.set_script(load("res://tests/fixtures/validation_map_loader.gd"))
	var report := {"failures": 0, "serial_ms": [], "overlap_ms": []}
	for i in 4:
		var city := "cerulean_city" if i % 2 == 0 else "pewter_city"
		probe.expected = "res://scenes/overworld/kanto/towns/%s/%s.tscn" % [city, city]
		for parallel in ([false, true] if i < 2 else [true, false]):
			probe.covered = false
			var start := Time.get_ticks_usec()
			var packed: PackedScene
			if parallel:
				packed = await probe._cover_and_load_map(probe.expected)
			else:
				await probe._fade_map_transition(probe.MAP_TRANSITION_COVER_ALPHA, probe.MAP_FADE_OUT_SECONDS)
				packed = await probe._load_map_scene_threaded(probe.expected)
			var key := "overlap_ms" if parallel else "serial_ms"
			report[key].append((Time.get_ticks_usec() - start) / 1000.0)
			if not probe.covered or probe.started != parallel or packed == null or packed.resource_path != probe.expected:
				report.failures += 1
			packed = null
			await process_frame
			await process_frame
	probe.free()
	var file := FileAccess.open("user://android-transitions-details.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print("TRANSITIONS ", JSON.stringify(report))
	quit(1 if report.failures else 0)
