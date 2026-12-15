extends SceneTree

func _init() -> void:
	ProjectSettings.set_setting("_custom_features", "android")
	_run.call_deferred()


func _run() -> void:
	root.get_node("AndroidMusicPackService")._busy = true
	var settings := root.get_node("SettingsManager")
	settings.battle_presentation_mode = "2d"
	settings.battle_ui_layout = "immersive"
	Engine.max_fps = 30
	var host: Control = load("res://scenes/battle/battle_screen_host.tscn").instantiate()
	assert(host._minimum_fade_frames(true, "2d", 30) == 6)
	for mode in ["2.5d", "3d"]:
		assert(host._minimum_fade_frames(true, mode, 30) == 12)
	for fps in [0, 60]:
		assert(host._minimum_fade_frames(true, "2d", fps) == 12)
	assert(host._minimum_fade_frames(false, "2d", 30) == 12)

	root.add_child(host)
	var battle: Control = load("res://scenes/battle/battle.tscn").instantiate()
	var popup := Control.new()
	popup.hide()
	var label := Label.new()
	label.text = "HP 120/120"
	popup.add_child(label)
	battle.add_child(popup)
	host.mount(battle)
	host.generation += 1 # Hold authoritative preparation while the arena appears.
	var typography := battle.get_node("ImmersiveTypography")
	typography._process(0.0)
	assert(typography.labels.has(label) and not label.has_theme_font_override("font"))
	popup.scale = Vector2.ONE * 0.75
	popup.show()
	typography._process(0.0)
	assert(label.get_theme_font("font") == typography.font)
	var pixels := label.get_theme_font_size("font_size") * label.get_screen_transform().y.length()
	assert(absf(pixels - typography._target(label)) < 1.0)

	host.reveal_pending_entry()
	var previous := 0.0
	var steps := 0
	for frame in 40:
		await process_frame
		var progress: float = host.fade_progress
		assert(progress >= previous and progress - previous <= 1.0 / 6.0 + 0.001)
		if progress > previous:
			steps += 1
		previous = progress
		if progress >= 1.0:
			break
	assert(previous == 1.0 and steps >= 6)
	assert(host.get_node("Cover").visible and battle.has_meta("battle_screen_preparing"))
	host.preparation_ready = true
	host._finish_entry_if_ready()
	assert(not host.get_node("Cover").visible and not battle.has_meta("battle_screen_preparing"))
	host.release()
	host.queue_free()
	await process_frame
	print("android_2d_transition_check: PASS")
	quit()
