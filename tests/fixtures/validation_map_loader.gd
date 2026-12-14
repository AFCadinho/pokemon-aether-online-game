extends "res://scripts/world/world.gd"

var expected := ""
var started := false
var covered := false
func _process(_delta: float) -> void:
	pass
func _fade_map_transition(_alpha: float, duration: float) -> void:
	started = ResourceLoader.load_threaded_get_status(expected) in [
		ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]
	await get_tree().create_timer(duration).timeout
	covered = true
