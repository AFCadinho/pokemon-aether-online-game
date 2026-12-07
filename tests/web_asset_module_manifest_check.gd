extends SceneTree
const LOADER := preload("res://scripts/services/web_asset_module_service.gd")


func _init() -> void:
	var failures := 0
	var valid := {"file": "maps.pck", "sha256": "a".repeat(64), "version": "v1"}
	var cases: Array = [null, [], {}, {"modules": []}, {"modules": {LOADER.MISTY_MODULE_NAME: []}}]
	for case: Variant in cases:
		if LOADER.validate_module_manifest(JSON.stringify(case), LOADER.MISTY_MODULE_NAME).success:
			failures += 1
	for property: String in ["file", "sha256", "version"]:
		var invalid := valid.duplicate(true)
		invalid[property] = ""
		if LOADER.validate_module_manifest(JSON.stringify({"modules": {LOADER.MISTY_MODULE_NAME: invalid}}), LOADER.MISTY_MODULE_NAME).success:
			failures += 1
	for file: String in ["../maps.pck", "folder/maps.pck"]:
		var invalid := valid.duplicate(true)
		invalid.file = file
		if LOADER.validate_module_manifest(JSON.stringify({"modules": {LOADER.MISTY_MODULE_NAME: invalid}}), LOADER.MISTY_MODULE_NAME).success:
			failures += 1
	var manifest := {"modules": {LOADER.MISTY_MODULE_NAME: valid}}
	var local_result := LOADER.validate_module_manifest(JSON.stringify(manifest), LOADER.MISTY_MODULE_NAME)
	if not local_result.success or local_result.download_path != "/modules/maps.pck":
		failures += 1
	manifest["buildId"] = "a".repeat(40) + "-123-1"
	var release_result := LOADER.validate_module_manifest(JSON.stringify(manifest), LOADER.MISTY_MODULE_NAME)
	if not release_result.success or release_result.download_path != "/web/releases/%s/modules/maps.pck" % manifest.buildId:
		failures += 1
	if LOADER.module_for_scene("res://scenes/overworld/kanto/routes/kanto_route_5.tscn") != LOADER.EXTENDED_MODULE_NAME:
		failures += 1
	if LOADER.module_for_scene("res://scenes/overworld/kanto/towns/cerulean_city/cerulean_city.tscn") != LOADER.MISTY_MODULE_NAME:
		failures += 1
	var catalog := JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json")) as Dictionary
	for map_id: String in LOADER.MISTY_MAP_SCENES:
		if str(catalog.areas[map_id].scenePath) != LOADER.MISTY_MAP_SCENES[map_id]:
			failures += 1
	for map_id: String in LOADER.EXTENDED_MAP_SCENES:
		if str(catalog.areas[map_id].scenePath) != LOADER.EXTENDED_MAP_SCENES[map_id]:
			failures += 1
	for map_id: String in ["kanto_route_5_daycare", "kanto_route_6", "kanto_vermilion_city", "kanto_rock_tunnel_1f", "kanto_cerulean_cave_b1f", "kanto_cinnabar_island"]:
		if LOADER.module_for_scene(LOADER.scene_for_map(map_id)) != LOADER.EXTENDED_MODULE_NAME:
			failures += 1
	print("web_asset_module_manifest_check: ", "PASS" if failures == 0 else "FAIL")
	quit(failures)
