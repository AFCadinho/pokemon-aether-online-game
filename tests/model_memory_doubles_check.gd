extends SceneTree
## Four distinct reviewed entries in one field, separate from the co-op HUD test.
const Cache := preload("res://scripts/battle/battle_ui/model_resource_cache.gd")
const Renderer := preload("res://scripts/battle/battle_ui/experimental_battle_3d.gd")
const SPECIES := ["dragonite", "roaring-moon", "charmander", "gliscor"]

func _init() -> void:
	_run.call_deferred()

func _load_field(catalog: String) -> Control:
	var stage := Renderer.new()
	stage.set_double_mode(true)
	for slot in SPECIES.size():
		stage.set_combatant(slot, SPECIES[slot])
	stage._load_catalog(catalog)
	var deadline := Time.get_ticks_msec() + 20000
	while stage._models_pending():
		stage._import_next_model()
		assert(Time.get_ticks_msec() < deadline)
		await process_frame
	assert(stage.packed.size() == 4, str(stage.packed.keys()) + stage.catalog_problem)
	return stage

func _run() -> void:
	var catalog := OS.get_environment("MODEL_FOUR")
	assert(FileAccess.file_exists(catalog), "Set MODEL_FOUR to a reviewed local catalog")
	# The unchanged desktop policy is the original source-only baseline.
	assert(not OS.has_feature("android"))
	var baseline := await _load_field(catalog)
	var textures := {}
	for item in Cache.items.values():
		textures.merge(Cache.Budget.inspect(item.scene))
	var before := Cache.Budget.total(textures)
	print("MODEL_FIELD baseline=", before, " source=", Cache.source_bytes)
	baseline.free()
	Cache.clear()
	Cache.configure_android("low", true)
	var first := await _load_field(catalog)
	assert(Cache.texture_bytes <= 32 * 1048576 and Cache.order.size() <= 2)
	assert(Cache.texture_bytes < before)
	print("MODEL_FIELD retained=", Cache.order.size(), " textures=", Cache.texture_bytes, " source=", Cache.source_bytes)
	var second := await _load_field(catalog)
	assert(second.model_cache_hits == 4)
	for species in SPECIES:
		assert(first.packed[species] == second.packed[species])
	first.free()
	Cache.memory_warning()
	assert(Cache.order.is_empty() and Cache.texture_bytes == 0)
	var actors := []
	for species in SPECIES:
		var actor: Node = second.packed[species].instantiate()
		assert(actor != null)
		actors.append(actor)
	second.set_combatant(3, SPECIES[0])
	second._prune_models()
	assert(second.packed.size() == 3 and not second.packed.has(SPECIES[3]))
	second.free()
	for actor in actors:
		assert(actor.get_child_count() > 0)
		actor.free()
	print("MODEL_MEMORY_DOUBLES_OK")
	quit()
