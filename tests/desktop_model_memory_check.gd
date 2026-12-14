extends SceneTree
## Offline desktop check. Run in an empty slot-local XDG data directory
## for the default 2D start. Never write the mode changes to settings.
const Metadata = preload("res://scripts/services/battle_model_metadata.gd")
const Reviewed = preload("res://scripts/battle/battle_ui/reviewed_model_catalog.gd")
const Attachments = preload("res://scripts/battle/battle_ui/move_attachments_3d.gd")
const Pairs = preload("res://scripts/services/model_pair_pilot.gd")
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _snapshot(phase: String) -> void:
	print("DESKTOP_MEMORY ", phase, " ", JSON.stringify({
		"static_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		"peak_bytes": Performance.get_monitor(Performance.MEMORY_STATIC_MAX),
		"models": ResourceLoader.has_cached(Metadata.MODELS),
		"attachments": ResourceLoader.has_cached(Metadata.ATTACHMENTS),
		"lookups": Pairs._lookups.size(),
		"ms": Time.get_ticks_msec(),
	}))

func _run() -> void:
	var settings := root.get_node("SettingsManager")
	var bundles := root.get_node("OnDemand3DBundleService")
	var sprite_mode: bool = settings.battle_presentation_mode == "2d"
	if sprite_mode:
		_check(bundles._history_task == -1, "Sprite mode must not expand the installed model history")
	while bundles._history_task >= 0 or not Metadata._pending.is_empty():
		await process_frame
	await process_frame
	_snapshot("settled")
	var world: Node = load("res://scripts/world/world.gd").new()
	var battle: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(battle)
	await process_frame
	_snapshot("battle")
	battle.free()
	world.free()
	for i in 10:
		await process_frame
	_snapshot("closed")
	if sprite_mode:
		_check(not ResourceLoader.has_cached(Metadata.MODELS) and not ResourceLoader.has_cached(Metadata.ATTACHMENTS),
			"Opening sprite combat should leave both large tables unloaded")
		_check(Pairs._lookups.is_empty(), "No shared model lookups during sprite combat")
		await _exercise_modes(settings)
	else:
		_check(Metadata._resources.size() == 2, "Native combat must prepare both model tables")
	print("DESKTOP_MODEL_MEMORY ", "PASS" if failures == 0 else "FAIL")
	quit(failures)

func _exercise_modes(settings: Node) -> void:
	# Leave while requests are in flight, then re-enter through the other native mode.
	settings.battle_presentation_mode = "3d"
	settings.settings_changed.emit()
	_check(Metadata._pending.size() == 2, "Both tables should start loading")
	settings.battle_presentation_mode = "2d"
	settings.settings_changed.emit()
	while not Metadata._pending.is_empty():
		await process_frame
	_check(Metadata._resources.is_empty(), "Late completions should not retain 3D tables")
	settings.battle_presentation_mode = "2.5d"
	settings.settings_changed.emit()
	while not Metadata._pending.is_empty():
		await process_frame
	_check(Metadata._resources.size() == 2, "2.5D uses the same model data")
	_check(Reviewed.supports("pikachu") and not Attachments.CALIBRATED.data.profiles.is_empty(),
		"Native mode can read the approved models and move profiles")
	settings.battle_presentation_mode = "3d"
	settings.settings_changed.emit()
	_check(Metadata._pending.is_empty(), "Switching native modes should reuse resident data")
	settings.battle_presentation_mode = "2d"
	settings.settings_changed.emit()
	_check(Metadata._resources.is_empty(), "Returning to sprites releases both tables")
	_snapshot("sprites_again")
