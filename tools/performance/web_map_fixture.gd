extends SceneTree
## Build a local test module for the offline Web diagnostic. No production maps.
func _init() -> void:
	var directory := OS.get_cmdline_user_args()[0].path_join("modules")
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		quit(1)
		return
	var path := directory.path_join("fixture.pck")
	var pack := PCKPacker.new()
	var scene := directory.path_join("fixture.tscn")
	var file := FileAccess.open(scene, FileAccess.WRITE)
	file.store_string('[gd_scene format=3]\n[node name="CacheFixture" type="Node"]\n')
	file.close()
	if pack.pck_start(path) != OK or pack.add_file("res://cache_fixture.tscn", scene) != OK or pack.flush() != OK:
		quit(1)
		return
	var module := {"file": "fixture.pck", "sha256": FileAccess.get_sha256(path), "version": "fixture"}
	file = FileAccess.open(directory.path_join("manifest.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"modules": {"cache-fixture": module}}))
	file.close()
	quit()
