extends SceneTree

var loader: GDScript
var failed := false
var stages: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	loader = load("res://scripts/ui/loading_screen.gd")
	var base := await loader._prepare_resource(self, loader.OVERLAY_BASE_PATH, "GDScript") as Script
	_check(base != null, "The base script loads independently")
	_check(not ResourceLoader.has_cached(loader.OVERLAY_SCRIPT_PATH), "The base cannot pull in the overlay")
	var scene: PackedScene = await loader.prepare_android_overlay(self, _stage)
	_check(stages == ["hud_script", "hud_scene"], "Script preparation precedes HUD scene loading")
	if scene != null:
		var overlay := scene.instantiate()
		var script := overlay.get_script() as Script
		_check(script != null and script.get_base_script() == base, "The overlay reuses the prepared base")
		overlay.free()
	else:
		_check(false, "The HUD scene loads")
	_check(not ResourceLoader.has_cached("res://scripts/ui/ui_overlay_pvp.gd"), "The PvP room remains lazy")
	quit(1 if failed else 0)


func _stage(stage: String) -> void:
	stages.append(stage)
	if stage == "hud_scene":
		_check(ResourceLoader.has_cached(loader.OVERLAY_SCRIPT_PATH), "The script is held until the scene loads")
		_check(not ResourceLoader.has_cached(loader.OVERLAY_SCENE_PATH), "Script preparation does not load the scene")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)
