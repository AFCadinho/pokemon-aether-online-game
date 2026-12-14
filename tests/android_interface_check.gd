extends SceneTree
## Measure local menu construction and reuse, excluding any server requests.
var report := {}
var failures := 0

func _init() -> void:
	if OS.get_name() != "Android":
		ProjectSettings.set_setting("_custom_features", "android")
	_run.call_deferred()

func _run() -> void:
	var start := Time.get_ticks_usec()
	var overlay: Node = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	var control: Control = overlay.get_node("Control")
	# The full HUD's _ready starts account requests. Mount only its controls.
	overlay.remove_child(control)
	control.owner = null
	root.add_child(control)
	overlay.root_control = control
	await process_frame
	report.hud_us = Time.get_ticks_usec() - start
	var menu: Node = load("res://scenes/interface/settings/settings_menu.tscn").instantiate()
	root.add_child(menu)
	menu.hide()
	for key in ["pc", "pokedex", "bag", "settings"]:
		var panel: Control
		var samples := []
		for i in 3:
			await process_frame
			start = Time.get_ticks_usec()
			match key:
				"pc":
					overlay._setup_pc_ui()
					panel = overlay.pc_popup
				"pokedex":
					overlay._setup_pokedex_popup()
					panel = overlay.pokedex_popup
				"bag":
					if i == 0:
						overlay._setup_bag_popup()
					panel = overlay.bag_popup
				"settings":
					menu._apply_settings_to_controls()
					panel = menu
			panel.show()
			await process_frame
			samples.append(Time.get_ticks_usec() - start)
			if not panel.is_visible_in_tree() or panel.get_child_count() == 0:
				failures += 1
			panel.hide()
		report[key] = samples
	# Check the exported paths after the timing windows. The optional
	# panels are not mounted here because they can request account data.
	if OS.get_name() == "Android":
		for path in [overlay.DONATOR_STORE_POPUP_SCENE, overlay.SHINY_TRACKER_POPUP_SCENE,
				overlay.BANK_POPUP_SCENE, overlay.AETHER_EXCHANGE_POPUP_SCENE]:
			if ResourceLoader.has_cached(path):
				push_error("Optional panel loaded during HUD startup: " + path)
				failures += 1
			var popup: Node = overlay._optional_scene(path).instantiate()
			if not popup is Control or popup.get_script() == null:
				failures += 1
			popup.free()
	menu.free()
	overlay.free()
	control.free()
	await process_frame
	report.failures = failures
	var file := FileAccess.open("user://android-interface-details.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print("INTERFACE_RESULT ", JSON.stringify(report))
	quit(1 if failures else 0)
