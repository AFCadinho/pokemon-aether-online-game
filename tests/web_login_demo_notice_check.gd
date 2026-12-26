extends SceneTree

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/ui/login_screen.gd")
	_check(source.contains("dialog.cancel_button.pressed.connect"), "only Download client opens the client download page")
	_check(source.contains("dialog.canceled.connect(func():"), "the browser notice retains a close-only dismissal path")
	_check(source.contains('get_tree().call_deferred("change_scene_to_file", LOADING_SCENE_PATH)'), "browser confirmation queues the world hand-off on SceneTree after dialog input is complete")
	_check(not source.contains('continue_button.text = "Enter browser demo"'), "browser saved-session action no longer labels itself as a demo")
	_check(source.contains('return "ui.login.sign_in" if OS.has_feature("web") else "ui.login.continue"'), "browser saved-session action uses the normal Sign in label")
	var preview_function := _function(source, "_apply_saved_session_preview_state")
	_check(not preview_function.contains('OS.has_feature("web")'), "browser saved sessions hydrate the canonical outfit")
	_check(preview_function.contains("PlayerSave.apply_appearance_state(appearance)"), "login preview applies the saved outfit")
	var password_login := _function(source, "_submit_login")
	_check(password_login.find("await _apply_saved_session_preview_state()") < password_login.rfind("_enter_world()"), "fresh browser login hydrates the outfit before its notice")
	_check(_function(source, "_enter_world").contains('if OS.has_feature("web"):\n\t\t_show_web_demo_notice()'), "all browser logins show the preview")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var login := (load("res://scenes/interface/login_screen.tscn") as PackedScene).instantiate()
	login.set_script(load("res://tests/fixtures/offline_visual_choice_login.gd"))
	viewport.add_child(login)
	login._show_web_demo_notice()
	var dialog: Control = login.web_preview
	login._show_web_demo_notice()
	_check(login.web_preview == dialog, "only one preview appears")
	for dimensions in [Vector2i(1280, 720), Vector2i(360, 640), Vector2i(640, 360)]:
		viewport.size = dimensions
		await process_frame
		await process_frame
		var preview: TextureRect = dialog.custom_content.get_child(0)
		_check(preview.texture != null and preview.size.y > 0, "battle preview loaded")
		for control: Control in [preview, dialog.confirm_button, dialog.cancel_button]:
			_check(control.is_visible_in_tree() and Rect2(Vector2.ZERO, dimensions).encloses(control.get_global_rect()), "%s fits %s at %s" % [control.name, dimensions, control.get_global_rect()])
	dialog.close_button.pressed.emit()
	await process_frame
	_check(not is_instance_valid(login.web_preview), "closing releases preview")
	login._show_web_demo_notice()
	_check(is_instance_valid(login.web_preview), "next login can show the preview again")
	viewport.queue_free()
	await process_frame
	print("web_login_demo_notice_check: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(failures)


func _check(ok: bool, label: String) -> void:
	if ok:
		return
	failures += 1
	push_error(label)


func _function(source: String, name: String) -> String:
	var start := source.find("func " + name + "(")
	var end := source.find("\nfunc ", start + 1)
	return source.substr(start, end - start if end >= 0 else -1)
