extends Node
## Injected only into a loopback browser test. Instantiate offline so _ready()
## on the maps cannot start gameplay or make account requests.

func _ready() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	JavaScriptBridge.eval("window.mapResult = {error:" + JSON.stringify(message) + "}", true)


func _run() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/maps.json"))
	var loader := get_node("/root/WebAssetModuleService")
	ResourceLoader.set_abort_on_missing_resources(true)
	for path: String in plan.scenes:
		if loader.module_for_scene(path) != plan.module:
			_fail("Wrong browser module for " + path)
			return
		if plan.module != "" and ResourceLoader.exists(path):
			_fail("Optional map already present in the core: " + path)
			return
	for path: String in plan.scenes:
		JavaScriptBridge.eval("window.currentMap = " + JSON.stringify(path), true)
		var result: Dictionary = await loader.ensure_scene_available(path)
		if not result.success:
			_fail("Cannot prepare %s: %s" % [path, result.get("error", "")])
			return
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed == null or not packed.can_instantiate():
			_fail("Could not load exported map: " + path)
			return
		var instance := packed.instantiate()
		if instance == null:
			_fail("Could not instantiate exported map: " + path)
			return
		instance.free()
		packed = null
		await get_tree().process_frame
	var sounds: Array = []
	for sound: Dictionary in get_node("/root/SfxManager").SOUND_DATA.values():
		sounds.append(sound.path)
	var report := {"count": plan.scenes.size(), "sounds": sounds}
	JavaScriptBridge.eval("window.mapResult = " + JSON.stringify(report), true)
