extends SceneTree
## Separate process: preloading the stage in the test itself would mask regressions.
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _sheet(service: Node, width := 8) -> Dictionary:
	var image := Image.create(width, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var frames: SpriteFrames = service._build_frames(
		{"frames": [{"w": 4, "h": 4}, {"x": 4, "w": 4, "h": 4}]}, image)
	return {"frames": frames}

func _run() -> void:
	var typography := preload("res://scripts/battle/battle_ui/immersive_typography.gd")
	_check(typography.warm_android_font_step(0), "Create the battle font in a separate frame")
	_check(typography.warm_android_font_step(1), "Prepare the first battle glyph")
	typography.release_android_font()
	_check(not typography.warm_android_font_step(2) and typography._android_font == null,
		"A memory warning stops preparation without recreating the cache")
	_check(typography.warm_android_font_step(0), "A fresh world can start preparation again")
	var face := typography._battle_font(true)
	var size := Vector2i(face.msdf_size, 0)
	for step in range(1, typography.WARM_GLYPHS.length() + 1):
		var before := face.get_glyph_list(0, size).size() if face.get_cache_count() else 0
		var more := typography.warm_android_font_step(step)
		_check(face.get_glyph_list(0, size).size() <= before + 1, "At most one new glyph per frame")
		_check(more == (step < typography.WARM_GLYPHS.length()), "Stop after the last requested glyph")
	var prepared := face.get_glyph_list(0, size).size()
	face.get_string_size("HP 120/120 Lv. 50", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	_check(prepared > 0 and face.get_glyph_list(0, size).size() == prepared,
		"Measuring HP and level text reuses prepared glyphs")
	_check(not typography.warm_android_font_step(0), "Subsequent worlds reuse the warm font")
	_check(face == typography._battle_font(true), "Android battles share a single font")
	_check(face != load("res://assets/fonts/DejaVuSans.ttf") and face.multichannel_signed_distance_field,
		"Immersive font stays independent from the original font")
	typography.release_android_font()
	_check(face != typography._battle_font(true) and face.has_char(65) and not face.fallbacks.is_empty(),
		"Memory pressure releases the cache without invalidating active battle controls")
	typography.release_android_font()
	var service := root.get_node("WebPokemonSpriteService")
	var settings := root.get_node("SettingsManager")
	settings.battle_presentation_mode = "2d"
	var scene := load("res://scenes/battle/battle.tscn") as PackedScene
	var battle := scene.instantiate()
	root.add_child(battle)
	var library := "res://scripts/battle/battle_ui/move_art_3d.gd"
	_check(not ResourceLoader.has_cached(library), "2D must not import native move art")
	var stage = load("res://scripts/battle/battle_ui/experimental_battle_3d.gd")
	stage.sync_move_art("3d")
	_check(ResourceLoader.has_cached(library), "3D prepares its effects before the first attack")
	var effect: Node = battle.animation_router.model_presenter.new_move_effect("flamethrower")
	_check(effect.get_script() == stage.FireStreamMoveEffect, "3D keeps native move routing")
	stage.sync_move_art("2d")
	_check(is_instance_valid(effect), "switching presentation must not destroy an active effect")
	effect.free()
	battle.free()
	await process_frame
	_check(stage._loaded_art == null, "2D must drop the stage reference to the library")

	service.memory_budget_bytes = 256
	service._remember("animated/front/pikachu", _sheet(service))
	service._remember("animated/front/abra", _sheet(service))
	_check(service._cached_bytes == 256, "count atlas dimensions once per downloaded sheet")
	var loader: Node = load("res://scripts/battle/battle_ui/sprite_box.gd").new()
	var key: String = loader._sprite_cache_key("pikachu", "front", false)
	# Exercise the exact downloaded-sheet path even on desktops with pixel packs.
	var active := AnimatedSprite2D.new()
	active.sprite_frames = service.get_cached_frames("pikachu", "front").frames
	loader._remember_downloaded_frames(key, active.sprite_frames)
	_check(not loader.sprite_frames_cache.has(key) and not loader._shared_sprite_frames_cache.has(key),
		"SpriteBox must not pin reusable Android sheets outside the budget")
	service._remember("animated/front/ditto", _sheet(service))
	_check(service._cache.keys() == ["animated/front/pikachu", "animated/front/ditto"], "reads update LRU")
	service._remember("animated/front/ditto", _sheet(service, 12))
	_check(service._cached_bytes == 192 and service._cache.size() == 1, "replacement charges only new atlas")
	service._remember("large", _sheet(service, 20))
	_check(not service._cache.has("large") and service._cached_bytes == 192, "oversize admission preserves other entries")
	var disposable: WeakRef = weakref(service._cache["animated/front/ditto"].frames)
	service._prefetch_queue.append({"species": "pikachu"})
	service._prefetch_queued_keys["animated/front/pikachu"] = true
	service._notification(Node.NOTIFICATION_OS_MEMORY_WARNING)
	_check(disposable.get_ref() == null, "unreferenced frames are released")
	_check(service._prefetch_queue.is_empty() and service._prefetch_queued_keys.is_empty(), "drop queued prefetch")
	_check(service._cache.is_empty() and service._cached_bytes == 0, "memory warning frees inactive cache")
	_check(active.sprite_frames.get_frame_count("idle") == 2, "visible frames survive eviction and pressure")
	loader.free()
	active.free()
	service.memory_budget_bytes = 0
	for i in 100:
		service._remember(str(i), _sheet(service))
	_check(service._cache.size() == 96, "the desktop count limit remains intact without a byte budget")
	print("android_memory_policy_check: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)
