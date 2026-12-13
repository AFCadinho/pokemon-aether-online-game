extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var backgrounds = load("res://scripts/ui/summary_arena_background.gd")
	assert(backgrounds.arena_for_types(["Dragon", "Flying"]) == "forest")
	assert(backgrounds.arena_for_types(["GROUND", "Dragon"]) == "cave")
	assert(backgrounds.arena_for_types(["Rock", "Water"]) == "sea")
	assert(backgrounds.arena_for_types([]) == "forest")
	var settings := root.get_node("SettingsManager")
	var old_mode: String = settings.battle_presentation_mode
	var old_catalog: String = settings.battle_3d_catalog_path
	var old_manual: bool = settings._manual_model_catalog_this_session
	settings.battle_presentation_mode = "3d"
	settings.battle_3d_catalog_path = OS.get_environment("SUMMARY_MODEL_CATALOG")
	settings._manual_model_catalog_this_session = true
	assert(FileAccess.file_exists(settings.battle_3d_catalog_path))
	var overlay = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	var host := Control.new()
	host.size = Vector2(1280,720)
	root.add_child(host)
	overlay.root_control = host
	overlay._setup_pokemon_summary_popup("model_preview_check")
	overlay.pokemon_summary_popup.show()
	var sprite: TextureRect = overlay.pokemon_summary_sprite
	var stage: Control = sprite.get_parent()
	var animated: AnimatedSprite2D = overlay.pokemon_summary_animated_sprite
	var species := OS.get_environment("SUMMARY_MODEL_SPECIES")
	var pokemon := Pokemon.new(species if not species.is_empty() else "garchomp", 100)
	pokemon.shiny = OS.get_environment("SUMMARY_MODEL_SHINY") == "1"
	overlay._set_pokemon_summary_sprite(pokemon)
	var preview = stage.get_node("SummaryModelPreview")
	assert(not animated.visible and not sprite.visible)
	for frame in 1200:
		await process_frame
		if preview.configured_player != null:
			break
	var button := animated.get_meta("preview_animation_button") as MenuButton
	var menu := button.get_popup()
	assert(preview.player != null and menu.item_count >= 7)
	assert(button.visible and not button.disabled)
	assert(button.offset_top == -66.0, "reuse play menu above level")
	assert(preview.find_child("ModelAnimations", true, false) == null)
	assert(not preview.preview_floor.visible, "no artificial floor cutting through faint")
	if not OS.get_environment("POKEAETHER_FOREST_MANIFEST").is_empty():
		for frame in 2400:
			await process_frame
			if preview.arena_background.arena != null:
				break
		assert(preview.arena_background.arena != null, "default grassfield loads independently of battles")
		assert(preview.arena_background.arena.name == "GenericGrassfield")
	var original_actor = preview.actor
	var point: Vector2 = preview.get_global_rect().get_center()
	var home: Transform3D = preview.camera.transform
	var scenery: Transform3D = preview.arena_background.camera.transform
	var original_pose: Transform3D = preview.actor.transform
	_scroll(point, MOUSE_BUTTON_WHEEL_UP)
	assert(is_equal_approx(preview.zoom_factor, 1.0 / 0.90), "wheel reaches the preview")
	assert(preview.arena_background.camera.fov < 40.0)
	overlay._set_pokemon_summary_sprite(pokemon)
	assert(is_equal_approx(preview.zoom_factor, 1.0 / 0.90), "refresh preserves fine zoom")
	_scroll(point, MOUSE_BUTTON_WHEEL_DOWN)
	assert(is_equal_approx(preview.zoom_factor, 1.0))
	var press := InputEventMouseButton.new()
	press.pressed = true
	press.position = point
	press.button_index = MOUSE_BUTTON_LEFT
	root.push_input(press, true)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(50, -30)
	drag.position = point + drag.relative
	root.push_input(drag, true)
	press.pressed = false
	press.position = drag.position
	root.push_input(press, true)
	assert(is_equal_approx(preview.yaw, -0.3) and is_equal_approx(preview.pitch, 0.12), "same drag sensitivity as battle")
	assert(preview.actor.transform == original_pose)
	assert(not preview.camera.transform.is_equal_approx(home))
	assert(not preview.arena_background.camera.transform.is_equal_approx(scenery))
	assert(preview.reset_button.visible)
	await process_frame
	press.position = preview.reset_button.get_global_rect().get_center()
	press.pressed = true
	root.push_input(press, true)
	press.pressed = false
	root.push_input(press, true)
	assert(preview.camera.transform.is_equal_approx(home) and not preview.reset_button.visible)
	assert(preview.arena_background.camera.transform.is_equal_approx(scenery))
	_touch(0, point - Vector2(32, 0), true)
	_touch(1, point + Vector2(32, 0), true)
	_drag_touch(1, point + Vector2(64, 0))
	assert(is_equal_approx(preview.zoom_factor, 1.5) and is_zero_approx(preview.yaw), "pinch zooms without orbiting")
	_touch(1, point + Vector2(64, 0), false)
	_drag_touch(0, point)
	_touch(0, point, false)
	assert(is_zero_approx(preview.yaw), "no jump after pinch")
	_touch(0, point, true)
	_drag_touch(0, point + Vector2(30, 20))
	_touch(0, point + Vector2(30, 20), false)
	assert(is_equal_approx(preview.yaw, -0.18) and is_equal_approx(preview.pitch, -0.08))
	for step in 24:
		_scroll(point, MOUSE_BUTTON_WHEEL_UP)
	assert(is_equal_approx(preview.zoom_factor, 1.0 / 0.30))
	for step in 24:
		_scroll(point, MOUSE_BUTTON_WHEEL_DOWN)
	assert(is_equal_approx(preview.zoom_factor, 1.0 / 1.60))
	preview.reset_camera()
	overlay._set_pokemon_summary_sprite(pokemon)
	assert(preview.actor == original_actor, "card refresh must not restart model loading")
	for index in menu.item_count:
		overlay._on_preview_animation_selected(menu.get_item_id(index), button, animated, null)
		assert(preview.player.current_animation == str(menu.get_item_metadata(index)))
		preview.toggle_pause()
		assert(not preview.player.is_playing())
		preview.toggle_pause()
		assert(preview.player.is_playing())
		preview.play_clip(preview.selected_clip)
		assert(is_zero_approx(preview.player.current_animation_position))
	preview.play_clip("damage")
	preview.player.seek(0.1, true)
	var damage_pose := _pose(preview.actor)
	preview.play_clip("faint_loop")
	preview.player.seek(0.3, true)
	preview.play_clip("damage")
	preview.player.seek(0.1, true)
	assert(_pose(preview.actor) == damage_pose, "faint must not contaminate damage pose")
	preview.play_clip("idle")
	# Inspect every side at the card's actual aspect; refitting must not change
	# the selected animation or the actor's approved scale.
	var approved_scale: Vector3 = preview.actor.scale
	preview.player.speed_scale = 0.0
	for quarter in 4:
		preview.rotate_by((PI * 0.5) / 0.006)
		assert(preview.actor.scale.is_equal_approx(approved_scale))
		assert(preview.camera.position.distance_to(preview.camera_target) > 0.01)
		assert(preview.player.current_animation == "idle")
		if DisplayServer.get_name() != "headless":
			var rendered_size: Vector2i = preview.viewport.size
			var envelope := Rect2i()
			var camera_pose: Transform3D = preview.camera.transform
			for sample in 16:
				preview.player.seek(preview.player.current_animation_length * sample / 16.0, true, true)
				await process_frame
				await RenderingServer.frame_post_draw
				var occupied: Rect2i = preview.viewport.get_texture().get_image().get_used_rect()
				assert(occupied.has_area(), "idle model must stay visible")
				assert(preview.camera.transform == camera_pose, "camera must stay still during idle")
				envelope = occupied if sample == 0 else envelope.merge(occupied)
			assert(envelope.position.x > 0 and envelope.position.y > 0 and envelope.end.x < rendered_size.x and envelope.end.y < rendered_size.y, "full idle loop must fit inside the card")
			if quarter == 3:
				assert(maxf(float(envelope.size.y) / rendered_size.y, float(envelope.size.x) / rendered_size.x) >= 0.55, "model must be readable at normal card zoom")
	preview.player.speed_scale = 1.0
	preview.play_clip("idle")
	var zoom := stage.find_child("PreviewZoomButton", true, false) as Button
	var distance: float = preview.camera.position.distance_to(preview.camera_target)
	var normal_height: float = preview.camera.size
	zoom.button_pressed = true
	assert(is_equal_approx(preview.camera.position.distance_to(preview.camera_target), distance / 2))
	assert(is_equal_approx(preview.camera.size, normal_height / 2))
	zoom.button_pressed = false
	assert(is_equal_approx(preview.camera.size, normal_height))
	stage.hide()
	await process_frame
	await process_frame
	assert(preview.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	assert(preview.arena_background.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	stage.show()
	await process_frame
	await process_frame
	assert(preview.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	var second = load("res://scripts/ui/summary_model_preview.gd").new()
	root.add_child(second)
	var second_species := OS.get_environment("SUMMARY_SECOND_SPECIES")
	assert(second.show_species(second_species if not second_species.is_empty() else "azumarill", false))
	for frame in 1200:
		await process_frame
		if second.configured_player != null:
			break
	assert(second.player != null and second.player != preview.player)
	preview.toggle_pause()
	assert(second.player.is_playing(), "each card owns its playback state")
	second.free()
	preview.play_clip("idle")
	var capture := OS.get_environment("SUMMARY_CAPTURE")
	if not capture.is_empty():
		for frame in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture) == OK)
		for types in [["rock"], ["water"], ["flying"]]:
			pokemon.types = types
			overlay._set_pokemon_summary_sprite(pokemon)
			for frame in 12:
				await process_frame
			await RenderingServer.frame_post_draw
			assert(preview.arena_background.arena != null)
			assert(root.get_texture().get_image().save_png(capture + "." + preview.arena_background.arena_id + ".png") == OK)
		for action in ["faint_loop", "damage"]:
			preview.play_clip(action)
			preview.player.seek(0.1, true)
			preview.player.pause()
			for frame in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(capture + "." + action + ".png") == OK)
	preview.set_pokemon_types(["rock"])
	assert(preview.arena_background.arena.name == "KantoCaveStudy")
	preview.set_pokemon_types(["water"])
	assert(preview.arena_background.arena.name == "SeaSandbarStudy")
	assert(preview.actor == original_actor, "background refresh preserves model and playback")
	var original_bounds: AABB = preview.idle_bounds
	preview.free()
	overlay._set_pokemon_summary_sprite(pokemon)
	preview = stage.get_node("SummaryModelPreview")
	for frame in 1200:
		await process_frame
		if preview.configured_player != null:
			break
	assert(preview.configured_player != null and preview.idle_bounds.is_equal_approx(original_bounds), "reopening the card preserves idle framing")
	pokemon.shiny = true
	settings.battle_presentation_mode = "2d"
	# The 2D fallback prefetches both sides. Seed those frames so this camera
	# test can finish offline without leaving sprite requests in flight.
	var sprites := root.get_node("WebPokemonSpriteService")
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	for side in ["front", "back"]:
		var identity: Dictionary = sprites._sprite_identity(pokemon.species, side, true, settings.get_active_sprite_style())
		if not identity.is_empty():
			var frames: SpriteFrames = sprites._build_frames({"frames": [{"w": 8, "h": 8}]}, image)
			sprites._remember(identity.cache_key, {"frames": frames})
	overlay._set_pokemon_summary_sprite(pokemon)
	assert(not preview.visible and preview.actor == null)
	assert(animated.visible or sprite.visible, "classic presentation retains the sprite fallback")
	assert(sprites.can_clear_desktop_disk(), "summary fallback reuses cached sprites without a download")
	stage.free()
	host.free()
	overlay.free()
	settings.battle_presentation_mode = old_mode
	settings.battle_3d_catalog_path = old_catalog
	settings._manual_model_catalog_this_session = old_manual
	print("SUMMARY_MODEL_PREVIEW_OK: automatic grass/cave/water, original menu, idle framing, orbit, wheel, pinch, reset, faint→damage baseline, replay, hidden passes, independent cards, fallback")
	quit()

func _pose(actor: Node3D) -> Array:
	var result: Array = []
	for node in actor.find_children("*", "Node3D", true, false):
		result.append(node.transform)
		if node is Skeleton3D:
			for bone in node.get_bone_count():
				result.append(node.get_bone_pose(bone))
	return result

func _touch(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	root.push_input(event, true)

func _drag_touch(index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	root.push_input(event, true)

func _scroll(point: Vector2, direction: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = direction
	event.position = point
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)
