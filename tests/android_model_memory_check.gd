extends SceneTree
## Offline Android cache checks. Placeholder sizes exercise admission without
## allocating huge textures on the emulator. No login, bundles or downloads.
const Cache := preload("res://scripts/battle/battle_ui/model_resource_cache.gd")
const Budget := preload("res://scripts/battle/battle_ui/model_texture_budget.gd")
var failures := 0
var report := {}

func _init() -> void:
	if OS.get_name() != "Android":
		ProjectSettings.set_setting("_custom_features", "android,android_3d_experimental")
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _texture(side: int) -> Texture2D:
	var texture := PlaceholderTexture2D.new()
	texture.size = Vector2(side, side)
	return texture

func _scene(texture: Texture2D, endpoint: Texture2D = null) -> PackedScene:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.set_meta("pokeaether_material_response", {"endpoint_0": texture, "endpoint_1": endpoint})
	var actor := MeshInstance3D.new()
	actor.mesh = BoxMesh.new()
	actor.mesh.material = material
	actor.material_override = material
	var scene := PackedScene.new()
	_check(scene.pack(actor) == OK, "Pack fixture")
	actor.free()
	return scene

func _run() -> void:
	_check(OS.has_feature("android"), "Android feature required")
	var settings := root.get_node("SettingsManager")
	settings.active_android_profile = "manual"
	settings.android_quality_preset = "low"
	settings.battle_presentation_mode = "3d"
	settings.settings_changed.emit()
	var shared := _texture(2048)
	var first := _scene(shared, _texture(1024))
	var second := _scene(shared)
	var other := _scene(_texture(2048))
	var large := _scene(_texture(4096))
	var small_bytes := 5592404
	var shared_bytes := 22369620
	_check(Budget.inspect(first).size() == 2, "Count both endpoints, once per texture")
	Cache.retain("a", first, 300)
	Cache.retain("b", second, 400)
	report.shared_bytes = Cache.texture_bytes
	_check(Cache.texture_bytes == shared_bytes + small_bytes and Cache.order == ["a", "b"], "Shared pool")
	Cache.retain("large", large, 100)
	_check(Cache.order == ["a", "b"] and Cache.fetch("large") == null, "Reject oversize without eviction")
	_check(Cache.borrow_verified("large") == large and Cache.borrow_verified("other-hash") == null, "Exact live identity")
	var released: WeakRef = weakref(large)
	large = null
	_check(released.get_ref() == null and Cache.borrow_verified("large") == null, "No weak ownership")
	var active := first.instantiate() as MeshInstance3D
	var evicted: WeakRef = weakref(first)
	first = null
	Cache.retain("c", other, 500)
	_check(Cache.order == ["c"] and Cache.texture_bytes == shared_bytes and evicted.get_ref() == null, "Distinct same-size textures")
	report.low_bytes = Cache.texture_bytes
	settings.android_quality_preset = "medium"
	settings.settings_changed.emit()
	Cache.retain("b", second, 400)
	_check(Cache.order == ["c", "b"] and Cache.texture_bytes == 2 * shared_bytes, "Medium holds both")
	report.medium_bytes = Cache.texture_bytes
	Cache.fetch("c")
	settings.android_quality_preset = "low"
	settings.settings_changed.emit()
	_check(Cache.order == ["c"] and Cache.source_bytes == 500, "Trim least recent on downgrade")
	_check(not settings._model_cache_timer.is_stopped(), "Expiry timer enabled")
	Cache.items["c"].used -= 20001
	settings._model_cache_timer.timeout.emit()
	_check(Cache.items.is_empty() and Cache.texture_bytes == 0, "Expired Low entry")
	settings.android_quality_preset = "ultra"
	settings.settings_changed.emit()
	Cache.retain("large", _scene(_texture(4096)), 100)
	Cache.retain("c", other, 500)
	_check(Cache.order == ["large", "c"], "Ultra room for both")
	settings.android_quality_preset = "high"
	settings.settings_changed.emit()
	_check(Cache.order == ["c"], "High trims to 96 MiB")
	settings.battle_presentation_mode = "2d"
	settings.settings_changed.emit()
	Cache.retain("b", second, 400)
	_check(Cache.items.is_empty() and Cache.borrow_verified("c") == null, "2D release and late load")
	settings.battle_presentation_mode = "3d"
	settings.settings_changed.emit()
	Cache.retain("b", second, 400)
	_check(Cache.fetch("b") == second, "3D re-enabled")
	settings.notification(Node.NOTIFICATION_OS_MEMORY_WARNING)
	Cache.retain("c", other, 500)
	_check(Cache.order.is_empty() and Cache.texture_bytes == 0 and Cache.source_bytes == 0, "Memory warning and cooldown")
	Cache._paused_until = Time.get_ticks_msec()
	Cache.retain("c", other, 500)
	_check(Cache.fetch("c") == other, "Admission recovers after cooldown")
	Cache.clear()
	_check(active.material_override.albedo_texture == shared, "Active actor remains intact")
	active.free()
	if OS.get_name() == "Android":
		var metadata := preload("res://scripts/services/battle_model_metadata.gd")
		while not metadata._pending.is_empty():
			await process_frame
		_check(metadata._resources.size() == 2, "3D selection prepares both tables")
		_check(preload("res://scripts/battle/battle_ui/reviewed_model_catalog.gd").supports("pikachu"), "Approved model available")
		_check(not preload("res://scripts/battle/battle_ui/move_attachments_3d.gd").CALIBRATED.data.profiles.is_empty(), "Move data available")
		settings.battle_presentation_mode = "2d"
		settings.settings_changed.emit()
		_check(metadata._resources.is_empty(), "Returning to 2D releases metadata")
	report.failures = failures
	var file := FileAccess.open("user://android-model-memory-details.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print("MODEL_MEMORY ", JSON.stringify(report))
	quit(1 if failures else 0)
