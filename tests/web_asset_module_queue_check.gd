extends SceneTree

class FakeLoader extends "res://scripts/services/web_asset_module_service.gd":
	var downloads := 0
	var fail_next := false
	var available := false
	func _is_browser() -> bool:
		return true
	func _scene_exists(_path: String) -> bool:
		return available
	func _download_and_mount(_module: String, _scene: String) -> Dictionary:
		downloads += 1
		await get_tree().process_frame
		await get_tree().process_frame
		if fail_next:
			fail_next = false
			return {"success": false, "error": "Fixture failure"}
		available = true
		return {"success": true}

class PackLoader extends "res://scripts/services/web_asset_module_service.gd":
	var downloads := 0
	var payload := PackedByteArray()
	func _download_pack(_url: String, path: String) -> Dictionary:
		downloads += 1
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(payload)
		file.close()
		return {"success": true}

func _pack_cache() -> bool:
	var service := PackLoader.new()
	root.add_child(service)
	service.payload.resize(1024 * 1024 + 1)
	service.payload.fill(42)
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(service.payload)
	var hash := context.finish().hex_encode()
	var folder := "user://test-map-cache-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var cache := DirAccess.open(folder)
	var current := "test-" + hash + ".pck"
	var path := folder.path_join(current)
	var first := await service._prepare_pack("", path, hash)
	var second := await service._prepare_pack("", path, hash)
	var ok: bool = first.success and not first.cached and second.success and second.cached and service.downloads == 1
	var corrupt := FileAccess.open(path, FileAccess.WRITE)
	corrupt.store_string("partial")
	corrupt.close()
	var repaired := await service._prepare_pack("", path, hash)
	ok = ok and repaired.success and not repaired.cached and service.downloads == 2
	var old := "test-" + "0".repeat(64) + ".pck"
	var invalid := await service._prepare_pack("", folder.path_join(old), "0".repeat(64))
	ok = ok and not invalid.success
	var other := "other-" + hash + ".pck"
	FileAccess.open(folder.path_join(other), FileAccess.WRITE).close()
	service._retire_previous_packs(folder, "test", current)
	ok = ok and not cache.file_exists(old) and cache.file_exists(current) and cache.file_exists(other)
	for name in cache.get_files():
		cache.remove(name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	service.free()
	return ok


var results: Array = []
var loader: FakeLoader

func _init() -> void:
	_run.call_deferred()

func _start() -> void:
	results.append(await loader.ensure_scene_available(loader.MISTY_MODULE_SCENE))

func _run() -> void:
	loader = FakeLoader.new()
	root.add_child(loader)
	loader.fail_next = true
	_start.call_deferred()
	_start.call_deferred()
	while results.size() < 2:
		await process_frame
	var ok: bool = loader.downloads == 1 and not results[0].success and not results[1].success
	var retry := await loader.ensure_scene_available(loader.MISTY_MODULE_SCENE)
	ok = ok and retry.success and loader.downloads == 2
	var cached := await loader.ensure_scene_available(loader.MISTY_MODULE_SCENE)
	ok = ok and cached.success and loader.downloads == 2
	loader.queue_free()
	ok = await _pack_cache() and ok
	print("web_asset_module_queue_check: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
