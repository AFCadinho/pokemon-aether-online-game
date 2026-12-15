extends Node
## Injected only into a loopback browser test. Instantiate offline so _ready()
## on the maps cannot start gameplay or make account requests.

func _ready() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	JavaScriptBridge.eval("window.mapResult = {error:" + JSON.stringify(message) + "}", true)


# The core must retain every active 2D variant, including dynamic loads
# whose filenames do not appear in the battle scene's dependency list.
func _check_battle_assets() -> String:
	var catalog = load("res://scripts/battle/battle_environment_catalog.gd")
	for id in catalog.PROFILES:
		var profile = catalog.get_profile(id)
		if profile == null or not profile.is_valid() or not profile.get_2d_profile(true).is_valid():
			return "Missing 2D battle environment: " + str(id)
	var panel = load("res://scripts/battle/battle_ui/side_field_effects_panel.gd")
	for path in panel.EFFECT_ICONS.values():
		if not load(path) is Texture2D:
			return "Missing battle icon: " + path
	var platform = load("res://scenes/battle/battle_platform.tscn").instantiate()
	add_child(platform)
	platform.ensure_default_texture()
	platform.set_side_effects([
		{"effect": "spikes"}, {"effect": "toxicspikes"}, {"effect": "stealthrock"},
		{"effect": "stickyweb"}, {"effect": "reflect"}, {"effect": "lightscreen"},
		{"effect": "auroraveil"},
	])
	for image in [platform.platform_image, platform.spikes_image, platform.toxic_spikes_image,
			platform.stealth_rock_image, platform.sticky_webs_image, platform.player_reflect_image,
			platform.player_light_screen_image, platform.player_aurora_veil_image]:
		if image.texture == null:
			return "Missing battle texture: " + str(image.name)
	platform.free()
	return ""


func _run() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/maps.json"))
	var loader := get_node("/root/WebAssetModuleService")
	ResourceLoader.set_abort_on_missing_resources(true)
	if plan.module == "":
		var error := _check_battle_assets()
		if not error.is_empty():
			_fail(error)
			return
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
