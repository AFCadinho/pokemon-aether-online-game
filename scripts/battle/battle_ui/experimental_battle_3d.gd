extends Control
const Skins = preload("res://scripts/services/pokemon_skin_catalog.gd")
const BattleQuality := preload("res://scripts/services/battle_quality_policy.gd")
var quality_preset := "ultra"
const ModelPlatform = preload("res://scripts/battle/battle_ui/model_platform.gd")
## Desktop presentation: explicit combatants/actions/transitions from battle host.
## Missing reviewed models fall back as a whole battle; Substitute has a bundled 3D model.

static var BallEffect: GDScript:
	get: return _move_art.BallEffect
var ball_effects: Array = [null, null, null, null]
var ball_restore: Array = [{}, {}, {}, {}]
var actor_transition_offsets := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
signal ball_cue(ident: String, key: String)

const SUPPORTED := ["dragonite", "roaring-moon"]
const MegaEvolutionEffect = preload("res://scripts/battle/battle_ui/mega_evolution_effect_3d.gd")
const MoveEffect = preload("res://scripts/battle/battle_ui/move_effect_3d.gd")
var android_move_warmup := preload("res://scripts/battle/battle_ui/android_move_warmup.gd").new()
var android_move_preparation_metrics := {"elapsed_ms": 0, "effects": 0, "rounds": []}
var android_move_preparation_request: Array[String] = []
var android_move_preparation_generation := -1
# The stage is also created for 2D context, even when no models are shown.
# Keep the renderer API for the camera, effects and isolated stage fixtures.
static var _loaded_art: GDScript
static var _move_art: GDScript:
	get:
		if _loaded_art == null:
			sync_move_art("3d")
		return _loaded_art

static var SourceMoveEffect: GDScript:
	get: return _move_art.SourceMoveEffect
static var ContactMoveEffect: GDScript:
	get: return _move_art.ContactMoveEffect
static var ElectricMoveEffect: GDScript:
	get: return _move_art.ElectricMoveEffect
static var ThunderboltMoveEffect: GDScript:
	get: return _move_art.ThunderboltMoveEffect
static var FireStreamMoveEffect: GDScript:
	get: return _move_art.FireStreamMoveEffect
static var BubbleMoveEffect: GDScript:
	get: return _move_art.BubbleMoveEffect
static var IceBeamMoveEffect: GDScript:
	get: return _move_art.IceBeamMoveEffect
const MoveRecipes = preload("res://scripts/battle/battle_ui/move_recipe_3d.gd")
static var ZMoveEffect: GDScript:
	get: return _move_art.ZMoveEffect
const SkystrikePath = preload("res://scripts/battle/battle_ui/skystrike_path_3d.gd")
const ElementalBatchEffect = preload("res://scripts/battle/battle_ui/elemental_batch_effect_3d.gd")
const ElementalMoveEffect = preload("res://scripts/battle/battle_ui/elemental_move_effect_3d.gd")
const ExtendedMoveEffect = preload("res://scripts/battle/battle_ui/extended_move_effect_3d.gd")
static var StagedMoveEffect: GDScript:
	get: return _move_art.StagedMoveEffect
static var BattlefieldMoveEffect: GDScript:
	get: return _move_art.BattlefieldMoveEffect
static var DracoMeteorEffect: GDScript:
	get: return _move_art.DracoMeteorEffect
static var BatchFourMoveEffect: GDScript:
	get: return _move_art.BatchFourMoveEffect
static var LeafMoveEffect: GDScript:
	get: return _move_art.LeafMoveEffect
const CommonBattleEffect = preload("res://scripts/battle/battle_ui/common_battle_effect_3d.gd")
var common_effects: Array[Node] = []
var move_command_holds := [false, false, false, false]
var move_dodges: Array[Dictionary] = [{}, {}, {}, {}]
var dodge_offsets := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var move_contacts: Array[Dictionary] = [{}, {}, {}, {}]
var contact_offsets := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var contact_yaws := [0.0, 0.0, 0.0, 0.0]
const StatusEffect = preload("res://scripts/battle/battle_ui/status_effect_3d.gd")
var status_conditions := ["", "", "", ""]
var status_effects: Array = [null, null, null, null]
static var SubstituteModel: GDScript:
	get: return _move_art.SubstituteModel
var substitute_models: Array = [null, null, null, null]
var fallback_effect_bounds := {}
const ModelPlacement = preload("res://scripts/battle/battle_ui/model_placement.gd")
const ModelCache = preload("res://scripts/battle/battle_ui/model_resource_cache.gd")
const MoveAttachments = preload("res://scripts/battle/battle_ui/move_attachments_3d.gd")
const ReviewedModels = preload("res://scripts/battle/battle_ui/reviewed_model_catalog.gd")
const ActionMap = preload("res://scripts/battle/animations/model_action_map.gd")
const AttackSelection = preload("res://scripts/battle/animations/model_attack_selection.gd")
const MotionPlacement = preload("res://scripts/battle/battle_ui/model_motion_placement.gd")
const MOTION_PROFILES = preload("res://scripts/battle/battle_ui/reviewed_motion_placement.json")
const MaterialResponse = preload("res://scripts/battle/battle_ui/material_response.gd")
const ArenaCatalog = preload("res://scripts/battle/arenas/arena_catalog.gd")
const ForestPool = preload("res://scripts/battle/arenas/shared/environment_pool.gd")
const COOP_TARGET_OUTLINE_SHADER := """shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;
uniform vec4 outline_color : source_color = vec4(0.36, 0.97, 0.78, 1.0);
uniform float outline_width = 0.07;
void vertex() {
	float model_scale = (length(MODEL_MATRIX[0].xyz) + length(MODEL_MATRIX[1].xyz) + length(MODEL_MATRIX[2].xyz)) / 3.0;
	VERTEX += NORMAL * outline_width / max(model_scale, 0.001);
}
void fragment() {
	float pulse = 0.78 + 0.22 * sin(TIME * 4.0);
	ALBEDO = outline_color.rgb * pulse;
	EMISSION = outline_color.rgb * pulse;
}
"""
var forest_lease := {}
var forest_pool: Node
var user_camera_yaw := 0.0
var user_camera_pitch := 0.0
var user_camera_zoom := 1.0
var spectator_broadcast := false
const BROADCAST_DISTANCE_FACTOR := 1.22
var pre_broadcast_fov := 0.0
var broadcast_zoom := 0.0
var broadcast_pan := 0.0
const OverviewCamera = preload("res://scripts/battle/battle_ui/overview_camera_3d.gd")
var move_camera := preload("res://scripts/battle/battle_ui/move_camera_3d.gd").new()
var move_atmosphere := preload("res://scripts/battle/battle_ui/draco_meteor_atmosphere_3d.gd").new()
var coop_camera_focus_enabled := false
var coop_camera_focus_index := -1
var coop_camera_focus_weight := 0.0
var coop_target_highlight_index := -1
var coop_target_highlight_actor: Node3D
var coop_target_original_overlays: Dictionary = {}
var coop_target_outline_material: ShaderMaterial
const SINGLE_CAMERA_YAW := -35.0 * PI / 180.0
const OrbitInput = preload("res://scripts/ui/orbit_camera_input.gd")
const USER_CAMERA_ZOOM_MIN := OrbitInput.ZOOM_LIMITS.x
const USER_CAMERA_ZOOM_MAX := OrbitInput.ZOOM_LIMITS.y
const USER_CAMERA_ZOOM_DEFAULT := 0.70
const USER_CAMERA_YAW_DEFAULT := -0.164250014305115
const USER_CAMERA_PITCH_DEFAULT := -0.0156436738967895
const ANDROID_CAMERA_ZOOM_DEFAULT := 0.60
const ANDROID_CAMERA_YAW_DEFAULT := -0.235828125
const ANDROID_CAMERA_PITCH_DEFAULT := -0.12
const ENTRY_OVERVIEW_DISTANCE_FACTOR := 4.0 / 3.0

func uses_android_camera() -> bool:
	return OS.has_feature("android")

func camera_zoom_limits() -> Vector2:
	return Vector2(USER_CAMERA_ZOOM_MIN, USER_CAMERA_ZOOM_MAX)

func camera_zoom_default() -> float:
	return ANDROID_CAMERA_ZOOM_DEFAULT if uses_android_camera() else USER_CAMERA_ZOOM_DEFAULT

func camera_yaw_default() -> float:
	return ANDROID_CAMERA_YAW_DEFAULT if uses_android_camera() else USER_CAMERA_YAW_DEFAULT

func camera_pitch_default() -> float:
	return ANDROID_CAMERA_PITCH_DEFAULT if uses_android_camera() else USER_CAMERA_PITCH_DEFAULT

func reset_user_camera() -> void:
	user_camera_yaw = camera_yaw_default()
	user_camera_pitch = camera_pitch_default()
	user_camera_zoom = camera_zoom_default()
	if uses_android_camera():
		camera_phase = 0.0

func _release_forest() -> void:
	if forest_lease.is_empty():
		return
	if is_instance_valid(material_response):
		material_response._drop()
	if is_instance_valid(forest_pool):
		forest_pool.release(self)
	forest_lease.clear()
var arena_id := "classic"
var environment_id: StringName = &"grass"
var battle_kind := "trainer"
var story_mewtwo_armor := false
var _story_armor: Node3D
var armor_break_effect: Node2D
var _incompatible_armor_actor: Node3D
var arena_root: Node3D
var arena_problem := ""
var ground_offsets := {}
var placements := {}
var motion_clips := {}
var visual_bounds := {}
var motion_offsets := [0.0, 0.0, 0.0, 0.0]
var hover_offsets := [0.0, 0.0, 0.0, 0.0]
var arena_preparing := false
var entry_arena_requested := false
var entry_arena_visible := false
var entry_camera_points: Array[Vector3] = []
var material_response: Node
var boxes: Array = []
var platforms: Array = []
var viewport: SubViewport
var render_surface: TextureRect
var world: Node3D
var camera: Camera3D
var entries := {}
var catalog_entries := {}
var catalog_calibration := {}
var validated_entries := {}
var failed_models := {}
var packed := {}
var actors: Array = [null, null, null, null]
var players: Array = [null, null, null, null]
var staged_mega_species := ["", "", "", ""]
var staged_switch_species := ["", "", "", ""]
var switch_preparing := [false, false, false, false]
var switch_generation := [0, 0, 0, 0]
var mega_effects := [null, null, null, null]
var identities := ["", "", "", ""]
var restoring := ["idle", "idle", "idle", "idle"]
var loaded_path := "!unloaded"
var active := false

static func sync_move_art(mode: String) -> void:
	if mode in ["2.5d", "3d"]:
		if _loaded_art == null:
			_loaded_art = load("res://scripts/battle/battle_ui/move_art_3d.gd")
	else:
		_loaded_art = null
		MoveEffect.MoveResources.clear()


func _ready() -> void:
	sync_move_art(get_tree().root.get_node("SettingsManager").battle_presentation_mode)
	add_to_group("performance_3d_stage")
	quality_preset = get_tree().root.get_node("SettingsManager").get_battle_quality_preset()
	reset_user_camera()
	if OS.has_feature("android") and OS.has_feature("android_3d_performance_probe"):
		var probe := preload("res://scripts/battle/battle_ui/android_3d_performance_probe.gd").new()
		probe.stage = self
		add_child(probe)

const WeatherEffect = preload("res://scripts/battle/battle_ui/weather_effect_3d.gd")
var weather_condition := ""
var weather_effect: Node3D
const TerrainEffect = preload("res://scripts/battle/battle_ui/terrain_effect_3d.gd")
var terrain_condition := ""
var trick_room_active := false
var terrain_effect: Node3D
var trick_room_effect: Node3D
const SideConditions = preload("res://scripts/battle/battle_ui/side_conditions_3d.gd")
const TeamPreview = preload("res://scripts/battle/battle_ui/team_preview_3d.gd")
var side_conditions: Array[Dictionary] = [{}, {}]
var side_condition_visuals: Array = [null, null]
var preview_teams: Array = [[], []]
var preview_skins: Array = [[], []]
var preview_names: Array = [[], []]
var preview_layers: Array = []
var preview_enabled := false
var preview_generation := 0
var preview_download_generation := -1
var preview_download_config := ""
var preview_problem := ""
var preview_visual: Node3D

func set_side_conditions(player_effects: Array, enemy_effects: Array) -> void:
	side_conditions = [SideConditions.snapshot(player_effects), SideConditions.snapshot(enemy_effects)]
	_sync_side_conditions()

func _sync_side_conditions() -> void:
	for side in 2:
		if not owns_field_effects() or not is_instance_valid(world) or side_conditions[side].is_empty():
			if is_instance_valid(side_condition_visuals[side]): side_condition_visuals[side].cancel()
			side_condition_visuals[side] = null
			continue
		if not is_instance_valid(side_condition_visuals[side]):
			side_condition_visuals[side] = SideConditions.new()
			world.add_child(side_condition_visuals[side])
		var origin := _position(side)
		if double_mode: origin = origin.lerp(_position(side + 2), 0.5)
		var facing := _position(1 - side) - _position(side)
		side_condition_visuals[side].configure(origin, facing, double_mode, common_effect_speed)
		side_condition_visuals[side].reconcile(side_conditions[side])

func set_team_preview(player_team: Array, enemy_team: Array, layers: Array = []) -> void:
	var skins := [[], []]
	var teams := [_preview_identities(player_team, skins[0]), _preview_identities(enemy_team, skins[1])]
	preview_names = [_preview_species_names(player_team), _preview_species_names(enemy_team)]
	preview_layers = layers.duplicate()
	if preview_enabled and teams == preview_teams and skins == preview_skins:
		if is_instance_valid(preview_visual): preview_visual.set_names(preview_names)
		_sync_preview_layers()
		return
	_clear_preview_visual()
	preview_teams = teams
	preview_skins = skins
	preview_enabled = true
	preview_generation += 1
	preview_problem = ""
	_sync_preview_layers()
	_queue_preview_download()

func _preview_identities(team: Array, skins: Array = []) -> Array[String]:
	var result: Array[String] = []
	for value in team.slice(0, 6):
		if not value is Dictionary: continue
		var species := _preview_species(value)
		if species.is_empty(): continue
		var shiny_value: Variant = value.get("shiny", value.get("isShiny", value.get("is_shiny", false)))
		var shiny := str(shiny_value).to_lower() in ["true", "1", "yes"]
		var skin := Skins.equipped_id(species, str(value.get("skinItemId", "")))
		skins.append(skin)
		result.append(ReviewedModels.key(species, shiny))
	return result

func _preview_species(value: Dictionary) -> String:
	var species := str(value.get("displaySpecies", "")).strip_edges()
	if species.is_empty(): species = str(value.get("species", "")).strip_edges()
	if species.is_empty(): species = str(value.get("ident", "")).get_slice(": ", 1).strip_edges()
	return species

func _preview_species_names(team: Array) -> Array[String]:
	var result: Array[String] = []
	for value in team.slice(0, 6):
		if not value is Dictionary: continue
		var species := _preview_species(value)
		if not species.is_empty(): result.append(species)
	return result

func _preview_wants_3d() -> bool:
	return preview_enabled and get_tree().root.get_node("SettingsManager").battle_presentation_mode == "3d" and ModelPlatform.supported()

func _preview_keys() -> Array[String]:
	var result: Array[String] = []
	for team in preview_teams:
		for identity: String in team:
			if identity not in result: result.append(identity)
	return result

func _preview_supported() -> bool:
	return _unsupported_preview_keys().is_empty()

func _unsupported_preview_keys() -> Array[String]:
	var unsupported: Array[String] = []
	for identity in _preview_keys():
		if not _supports_combatant(identity, false, false, false): unsupported.append(identity)
	return unsupported

func _preview_blocked() -> bool:
	return not _preview_supported() or not preview_problem.is_empty() or _preview_keys().any(func(identity): return failed_models.has(identity))

func _download_preview_models(generation: int) -> void:
	if generation != preview_generation or not _preview_wants_3d() or not _preview_supported(): return
	await _ensure_downloaded_models(true, generation)

func _queue_preview_download() -> void:
	if not _preview_wants_3d() or not _preview_supported(): return
	var settings := get_tree().root.get_node("SettingsManager")
	var config := str(settings.battle_3d_catalog_path) + ":" + str(settings.has_manual_battle_3d_catalog_selection())
	if config != preview_download_config:
		preview_download_config = config
		preview_generation += 1
		preview_problem = ""
	if preview_download_generation == preview_generation: return
	preview_download_generation = preview_generation
	_download_preview_models.call_deferred(preview_generation)

func clear_team_preview() -> void:
	preview_enabled = false
	preview_generation += 1
	preview_teams = [[], []]
	preview_skins = [[], []]
	preview_names = [[], []]
	preview_problem = ""
	_clear_preview_visual()
	for layer in preview_layers:
		if is_instance_valid(layer): layer.visible = false
	preview_layers.clear()
	# Keep verified scenes until the next actor reconciliation: the host binds
	# selected leads after clearing preview, and can reuse those exact scenes.

func _clear_preview_visual() -> void:
	if is_instance_valid(preview_visual): preview_visual.cancel()
	preview_visual = null

func _sync_preview_layers() -> void:
	# Keep the legacy layer populated for an unsupported catalog or mode change.
	for layer in preview_layers:
		if is_instance_valid(layer): layer.visible = preview_enabled and not (_preview_wants_3d() and active)

func _upgrade_legacy_preview() -> void:
	for layer in preview_layers:
		if is_instance_valid(layer) and layer.has_method("enable_sprite_upgrades"):
			layer.enable_sprite_upgrades()

func camera_target_for_preview() -> Vector3:
	return ArenaCatalog.camera_target(arena_id)

func material_response_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in actors.size():
		result.append({"actor": actors[index], "identity": identities[index]})
	if is_instance_valid(preview_visual):
		result.append_array(preview_visual.slots)
	return result

func _process_team_preview() -> void:
	_queue_preview_download()
	if not _preview_supported() or not preview_problem.is_empty():
		reason = preview_problem if not preview_problem.is_empty() else "Unsupported Team Preview Pokémon/form: " + ", ".join(_unsupported_preview_keys())
		_set_active(false)
		_upgrade_legacy_preview()
		return
	for identity in _preview_keys():
		if failed_models.has(identity) or not catalog_entries.has(identity) or not packed.has(identity):
			reason = "Prepared Team Preview model unavailable: " + identity
			_set_active(false)
			_upgrade_legacy_preview()
			return
	if not _prepare_arena(): return
	_set_active(true)
	for actor in actors:
		if is_instance_valid(actor): actor.hide()
	if not is_instance_valid(preview_visual):
		preview_visual = TeamPreview.new()
		world.add_child(preview_visual)
		preview_visual.build(self, preview_teams)
	preview_visual.show()
	preview_visual.animate(playback_speed)
	_update_camera(0.0)
	preview_visual.update_nameplates(self)
	reason = "3D Team Preview active"
	_prune_models()

func owns_field_effects() -> bool:
	return active and not _is_hybrid_presentation()

func set_terrain_condition(condition: String) -> void:
	terrain_condition = TerrainEffect.normalize(condition)
	_sync_field_effects()

func set_trick_room(enabled: bool) -> void:
	trick_room_active = enabled
	_sync_field_effects()

func _sync_field_effects() -> void:
	var enabled: bool = owns_field_effects() and get_tree().root.get_node("SettingsManager").terrain_effects and is_instance_valid(world)
	terrain_effect = _sync_field_effect(terrain_effect, terrain_condition if enabled else "")
	trick_room_effect = _sync_field_effect(trick_room_effect, "trickroom" if enabled and trick_room_active else "")

func _sync_field_effect(current: Node3D, key: String) -> Node3D:
	if is_instance_valid(current):
		if not key.is_empty() and current.key == key and current.get_parent() == world:
			return current
		current.cancel()
	if key.is_empty(): return null
	var effect := TerrainEffect.new()
	world.add_child(effect)
	var origin := ArenaCatalog.battle_origin(arena_id)
	if is_instance_valid(arena_root): origin.y = float(arena_root.get_meta("surface_height", 0.0))
	effect.start(key, origin, common_effect_speed)
	return effect

func owns_weather() -> bool:
	return active and not _is_hybrid_presentation()

func set_weather_condition(condition: String) -> void:
	weather_condition = WeatherEffect.normalize(condition)
	_sync_weather()

func _clear_weather() -> void:
	if is_instance_valid(weather_effect):
		move_atmosphere.suspend()
		weather_effect.cancel()
	weather_effect = null

func _sync_weather() -> void:
	var enabled: bool = owns_weather() and get_tree().root.get_node("SettingsManager").weather_effects and not weather_condition.is_empty()
	if not enabled or not is_instance_valid(world) or not is_instance_valid(camera):
		_clear_weather()
		move_atmosphere.apply(self)
		return
	if is_instance_valid(weather_effect):
		if weather_effect.key == weather_condition and weather_effect.get_parent() == world:
			return
		_clear_weather()
	move_atmosphere.suspend()
	weather_effect = WeatherEffect.new()
	world.add_child(weather_effect)
	var origin := ArenaCatalog.battle_origin(arena_id)
	if is_instance_valid(arena_root): origin.y = float(arena_root.get_meta("surface_height", 0.0))
	weather_effect.start(weather_condition, world, camera, origin, common_effect_speed)
	move_atmosphere.apply(self)

var saved_colors := {}
var reason := "2D selected"
var last_fallback_reason := ""
var catalog_problem := ""
var current_actions := ["idle", "idle", "idle", "idle"]
var resting := [true, true, true, true]
var mode_label: Label
var pending_entries: Array = []
var import_times_ms := {}
var model_cache_hits := 0
var download_verified_files := {}
var verified_model_cache_hits := 0
var verified_pair_handoff_hits := 0
var catalog_read_ms := 0.0
var model_validation_ms := 0.0
var arena_build_ms := 0.0
var actor_build_ms := 0.0
var loading_path := ""
var loading_entry := {}
var loading_started := 0
var integrity_read: IntegrityRead
var loading_scene: PackedScene

func _models_pending() -> bool:
	return not pending_entries.is_empty() or not loading_entry.is_empty() or not loading_path.is_empty()

class IntegrityRead extends RefCounted:
	const PairPack = preload("res://scripts/services/model_pair_pack.gd")
	const PairPilot = preload("res://scripts/services/model_pair_pilot.gd")
	var task := -1
	var path: String
	var digest := ""
	var bytes := 0
	var elapsed_ms := 0.0
	var pair_asset := {}
	var pair_check := {}
	var pair_entry := {}
	func start_model(entry: Dictionary) -> void:
		if entry.has("pair_asset"):
			pair_asset = PairPilot.entry_asset(entry)
			pair_entry = entry.duplicate(true)
			path = str(entry.get("pack_path", ""))
			task = WorkerThreadPool.add_task(_read_pair)
		else:
			start(str(entry.runtime_path))
	func _read_pair() -> void:
		var started := Time.get_ticks_usec()
		pair_check = PairPack.inspect_entry(pair_entry, pair_asset)
		if str(pair_check.get("error", "invalid")).is_empty():
			digest = str(pair_entry.runtime_sha256)
			bytes = int(pair_entry.bytes)
		elapsed_ms = (Time.get_ticks_usec() - started) / 1000.0
	func start(source: String) -> void:
		path = source
		task = WorkerThreadPool.add_task(_read)
	func _read() -> void:
		var started := Time.get_ticks_usec()
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null:
			bytes = file.get_length()
			if bytes <= 134217728:
				digest = FileAccess.get_sha256(path)
		elapsed_ms = (Time.get_ticks_usec() - started) / 1000.0
	func ready() -> bool:
		if task < 0:
			return true
		if not WorkerThreadPool.is_task_completed(task):
			return false
		WorkerThreadPool.wait_for_task_completion(task) # Completed only: never joins pending I/O.
		task = -1
		return true

class IntegrityDrain extends Node:
	var job: IntegrityRead
	func _process(_delta: float) -> void:
		if job.ready():
			queue_free()

class LoadDrain extends Node:
	var path: String
	func _process(_delta: float) -> void:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if status in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_FAILED]:
			ResourceLoader.load_threaded_get(path)
		queue_free()

func _cancel_load() -> void:
	if integrity_read != null:
		var drain := IntegrityDrain.new()
		drain.job = integrity_read
		get_tree().root.add_child.call_deferred(drain)
		integrity_read = null
	if not loading_path.is_empty():
		# ResourceLoader has no cancellation API. Drain without joining/blocking.
		if loading_scene == null:
			var drain := LoadDrain.new()
			drain.path = loading_path
			get_tree().root.add_child.call_deferred(drain)
		loading_path = ""
	loading_entry.clear()
	loading_scene = null

var preparation_cancelled := false
var preparation_failed := false
var warming_render := false
var preparation_phase := "Loading model catalog"
var preparation_metrics := {}
var model_downloader: Node
signal preparation_stopped

class ModelDownloadRequest extends Node:
	signal completed
	var finished := false
	var result: Dictionary = {}
	func run(service: Node, needed: Array[String], catalog_path: String) -> void:
		# A shared download can outlive the battle that requested it. Keep its
		# completion outside the scene so leaving cannot resume a freed presenter.
		result = await service.ensure_models(needed, catalog_path)
		finished = true
		completed.emit()
		queue_free()

class ModelDownloadCompletion extends RefCounted:
	signal completed
	func finish() -> void:
		completed.emit()

func _preparation_progress() -> Array:
	var progress: Array = []
	if not loading_path.is_empty() and loading_scene == null:
		ResourceLoader.load_threaded_get_status(loading_path,progress)
	preparation_phase = "Loading Pokémon models"
	if arena_preparing:
		preparation_phase = "Loading forest terrain and textures"
	elif active:
		preparation_phase = "Preparing lighting and shaders"
	var pool := ForestPool.get_current()
	return [loaded_path,pending_entries.size(),loading_path,progress,ArenaCatalog.forest_progress(),pool.phase if pool != null else -1,active,identities.duplicate(),_blocking_pipelines()]

func cancel_preparation() -> void:
	android_move_warmup.clear()
	preparation_cancelled = true
	warming_render = false
	entry_arena_requested = false
	entry_arena_visible = false
	_cancel_load()
	pending_entries.clear()
	preparation_stopped.emit()


func begin_entry_arena() -> void:
	# The host may show the empty arena before the response/models.
	# This never claims a combatant is ready and never exposes sprite placeholders.
	entry_arena_requested = true
	if is_instance_valid(mode_label):
		mode_label.hide()
	_set_active(active)

func _entry_camera_reference() -> Dictionary:
	# Framing only: reserve both slots using the known local lead's compiled
	# envelope. No disk asset is admitted and no opponent is guessed or drawn.
	var reference := {"placement": {"scale": 1.0, "yaw_degrees": 0.0}, "bounds": {}}
	var save := get_node_or_null("/root/PlayerSave")
	if save == null: return reference
	for pokemon: Pokemon in save.party:
		if pokemon == null or pokemon.current_hp <= 0: continue
		var identity := ReviewedModels.canonical_identity(ReviewedModels.key(pokemon.species, pokemon.shiny))
		var model: Dictionary = ReviewedModels.DATA.data.models.get(identity, ReviewedModels.SCREENED.data.models.get(identity, {}))
		var digest := str(model.get("sha256", ""))
		var reviewed: Dictionary = ReviewedModels.resolve(identity, digest) if not digest.is_empty() else {}
		if not reviewed.is_empty():
			reference.bounds = reviewed.get("bounds", {})
			reference.placement = ModelPlacement.resolve({"species": identity, "placement": reviewed.placement}, reviewed.get("grounding", {}), digest)
		break
	return reference


func finish_entry_arena() -> void:
	entry_arena_requested = false
	entry_arena_visible = false
	_set_active(active and not preparation_failed and not preparation_cancelled)

func _blocking_pipelines() -> Array:
	# Specialization compiles in the background and is not a blocking gate.
	return [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)]

func battle_download_progress() -> Dictionary:
	if not is_instance_valid(model_downloader) or not model_downloader.has_method("battle_download_progress"):
		return {}
	return model_downloader.battle_download_progress()


func entry_effect_enabled() -> bool:
	return OS.has_feature("android") and OS.has_feature("android_3d_experimental") \
		and RenderingServer.get_current_rendering_method() == "mobile" and not move_preparation_enabled()

func await_prepared(render_under_cover := false, timeout_ms := 10000, available: Array = []) -> void:
	# Only the opaque screen host may temporarily expose hidden summon actors.
	# Reuse these exact viewports/materials after reveal; do not rebuild them.
	var entry_started := Time.get_ticks_usec()
	var entry_key := android_move_warmup.entry_key(available) if not available.is_empty() and entry_effect_enabled() else ""
	var try_rock_slide := false
	if render_under_cover:
		warming_render = true
	if _preview_wants_3d():
		# The deferred roster request also serves host readiness. Do not issue a
		# second download while the same preview is already being prepared.
		_queue_preview_download()
		await get_tree().process_frame
		while is_inside_tree() and is_instance_valid(model_downloader) and not preparation_cancelled and not preparation_failed:
			await get_tree().process_frame
	else:
		await _ensure_downloaded_models()
	var download_check_ms := (Time.get_ticks_usec() - entry_started) / 1000.0
	if preparation_cancelled or preparation_failed or not is_inside_tree():
		warming_render = false
		return
	var deadline := Time.get_ticks_msec() + timeout_ms
	var started := Time.get_ticks_msec()
	var hard_deadline := started + maxi(timeout_ms,120000)
	var last_progress: Array = []
	var last_sample: Array = []
	var quiet_frames := 0
	var last_draw := -1
	var pipeline_start := _blocking_pipelines()
	var warm_started := 0
	var warm_max_frame_ms := 0.0
	var frame_tick := Time.get_ticks_usec()
	_queue_needed_models()
	while is_inside_tree():
		var now := Time.get_ticks_usec()
		if active and not _models_pending() and _actors_resolved():
			move_camera.clearance.prepare(arena_root)
			if is_instance_valid(forest_pool) and not forest_lease.is_empty() and not _preview_wants_3d() and not _needed_species().is_empty():
				# Prepare once under the battle cover, after actual actor framing.
				forest_pool.prepare_grass_order(camera)
			if warm_started == 0:
				warm_started = now
			else:
				warm_max_frame_ms = maxf(warm_max_frame_ms, (now - frame_tick) / 1000.0)
		frame_tick = now
		var progress := _preparation_progress()
		if progress != last_progress and timeout_ms > 0:
			deadline = Time.get_ticks_msec() + timeout_ms
			last_progress = progress.duplicate(true)
		preparation_metrics = {"elapsed_ms":Time.get_ticks_msec()-started,"phase":preparation_phase,"forest_load_ms":ArenaCatalog.forest_load_ms,
			"model_cache_hits": model_cache_hits, "catalog_read_ms": catalog_read_ms, "model_validation_ms": model_validation_ms,
			"arena_build_ms": arena_build_ms, "actor_build_ms": actor_build_ms, "model_import_ms": import_times_ms.duplicate(),
			"download_check_ms": download_check_ms, "entry_elapsed_ms": (now - entry_started) / 1000.0,
			"verified_pair_handoff_hits": verified_pair_handoff_hits, "cached_assets": not download_verified_files.is_empty()}
		var pipeline_delta := _blocking_pipelines()
		for index in pipeline_delta.size():
			pipeline_delta[index] -= pipeline_start[index]
		preparation_metrics["blocking_pipeline_delta"] = pipeline_delta
		preparation_metrics["render_warm_ms"] = (now - warm_started) / 1000.0 if warm_started > 0 else 0.0
		preparation_metrics["render_warm_max_frame_ms"] = warm_max_frame_ms
		if preparation_cancelled or preparation_failed:
			warming_render = false
			return
		var settings := get_tree().root.get_node("SettingsManager")
		if settings.battle_presentation_mode not in ["2.5d", "3d"] or not ModelPlatform.supported():
			warming_render = false
			return
		if _preview_wants_3d() and _preview_blocked():
			# An unsupported roster or failed preview does not need an arena or
			# catalog to finish loading before revealing its deliberate 2D fallback.
			_process_team_preview()
			warming_render = false
			return
		var requested: String = settings.get_battle_3d_catalog_path()
		if requested.is_empty():
			requested = OS.get_environment("POKEAETHER_3D_STAGE_REPORT")
		if loaded_path == requested and not _models_pending() and not arena_preparing:
			if not entry_key.is_empty() and active and _actors_resolved() and settings.battle_animations:
				android_move_warmup.prepare_entry(self, entry_key)
				# Use at most one more existing covered frame for the costly rock mesh.
				try_rock_slide = render_under_cover and entry_key != "rockslide" and quality_preset != "low"
				entry_key = ""
			elif try_rock_slide:
				try_rock_slide = false
				if settings.battle_animations and not settings.android_battery_saver and settings.android_session != null and not settings.android_session.policy.reduced():
					for move in available:
						if android_move_warmup.entry_key([move]) == "rockslide":
							android_move_warmup.prepare_entry(self, "rockslide", true)
							break
			if not render_under_cover and not warming_render:
				await get_tree().process_frame
				await get_tree().process_frame
				if not _models_pending() and _actors_resolved():
					return
			if render_under_cover:
				var has_combatants := _preview_wants_3d() and not _preview_keys().is_empty()
				for index in _slot_count():
					has_combatants = has_combatants or not combatants[index].species.is_empty()
				if not catalog_problem.is_empty() or (not active and has_combatants):
					# Give _process time to resolve combatants before accepting fallback.
					quiet_frames += 1
					if quiet_frames >= 5:
						warming_render = false
						return
				elif active:
					var sample := _blocking_pipelines()
					sample.append(viewport.size)
					sample.append(identities.duplicate())
					var drawn := Engine.get_frames_drawn()
					if sample != last_sample:
						quiet_frames = 0
					elif drawn != last_draw or DisplayServer.get_name() == "headless":
						quiet_frames += 1
					last_draw = drawn
					last_sample = sample
					var warm_reuse := _reuses_rendered_models()
					var required_frames := (1 if uses_android_camera() else 2) if warm_reuse else 5
					if quiet_frames >= required_frames:
						if DisplayServer.get_name() != "headless":
							for identity: String in identities:
								var entry: Dictionary = entries.get(identity, {})
								ModelCache.mark_rendered(str(entry.get("_resource_cache_key", "")), _render_reuse_key())
						preparation_metrics["warm_reuse"] = warm_reuse
						preparation_metrics["verified_model_cache_hits"] = verified_model_cache_hits
						warming_render = false
						# Restore actual send-out visibility before fading the cover.
						await get_tree().process_frame
						return
		if Time.get_ticks_msec() >= deadline or Time.get_ticks_msec() >= hard_deadline:
			_cancel_load()
			pending_entries.clear()
			warming_render = false
			reason = "3D preparation stalled: " + preparation_phase
			if _preview_wants_3d():
				# Only abandon this roster. Selected leads still get their own
				# download/validation attempt after clear_team_preview().
				preview_problem = reason
			else:
				preparation_failed = true
			_set_active(false)
			return
		await get_tree().process_frame

func move_preparation_enabled() -> bool:
	var renderer := RenderingServer.get_current_rendering_method()
	return android_move_warmup.allows(OS.has_feature("android"), OS.has_feature("android_3d_experimental"), renderer == "mobile", OS.has_feature("android_3d_move_warmup")) or (OS.has_feature("pc") and not OS.has_feature("android") and OS.has_feature("desktop_3d_move_warmup") and renderer in ["forward_plus", "mobile"])

func android_move_preparation_enabled() -> bool:
	return move_preparation_enabled() # Compatibility for the existing Android trial.

func prepare_android_move_effects(available: Array = []) -> void:
	await prepare_move_effects(available)

func prepare_move_effects(available: Array = []) -> void:
	if not move_preparation_enabled(): return
	if _preview_wants_3d() or preparation_cancelled or preparation_failed or not active: return
	var request: Array[String] = android_move_warmup.selected_moves(available)
	# A late intro check can overlap the screen host's preparation. Let the
	# current owner finish; never release first-turn input over a busy sample.
	var tree := get_tree()
	var owned: int = android_move_warmup.generation
	while android_move_warmup.busy:
		await tree.process_frame
		if not is_inside_tree() or preparation_cancelled or preparation_failed or owned != android_move_warmup.generation: return
	if not active or _preview_wants_3d(): return
	# Do not restart a bounded attempt (or refill a consumed node) for the
	# same request. A cleared pool or newly available moves gets its own pass.
	if request == android_move_preparation_request and owned == android_move_preparation_generation: return
	# The S25 control found no extra benefit from drawing these samples.
	var metrics: Dictionary = await android_move_warmup.prepare(self, available, "hidden")
	if not is_instance_valid(self) or not is_inside_tree() or preparation_cancelled or owned != android_move_warmup.generation: return
	android_move_preparation_request = request
	android_move_preparation_generation = owned
	android_move_preparation_metrics.elapsed_ms += metrics.elapsed_ms
	android_move_preparation_metrics.effects += metrics.effects
	preparation_metrics["move_warm_ms"] = android_move_preparation_metrics.elapsed_ms
	preparation_metrics["move_warm_effects"] = android_move_preparation_metrics.effects
	var rounds: Array = android_move_preparation_metrics.rounds
	if rounds.size() == 4: rounds.pop_front()
	rounds.append(metrics)
	preparation_metrics["move_warmup_rounds"] = rounds
	if metrics.effects > 0 or not preparation_metrics.has("move_warmup"):
		preparation_metrics["move_warmup"] = metrics
	if OS.has_feature("android_3d_performance_probe"):
		print("ANDROID_3D_MOVE_WARM ", JSON.stringify(metrics))


func _reuses_rendered_models() -> bool:
	# A pooled arena and these exact resources have already drawn together.
	# New models, new viewports, evictions and a changed render size stay cold.
	if forest_lease.is_empty() or viewport == null or not _actors_resolved():
		return false
	var needed := _needed_species()
	if needed.is_empty():
		return false
	for identity in needed:
		var key := str(entries.get(identity, {}).get("_resource_cache_key", ""))
		if key.is_empty() or not ModelCache.was_rendered(key, _render_reuse_key()):
			return false
	return true


func _render_reuse_key() -> String:
	return "%s:%s:%s" % [viewport.get_instance_id(), viewport.size, viewport.msaa_3d]


func _ensure_downloaded_models(preserve_actors := false, request_preview_generation := -1) -> void:
	download_verified_files.clear()
	if not ModelPlatform.supported() or OS.has_environment("POKEAETHER_3D_STAGE_REPORT"):
		return
	var settings := get_tree().root.get_node("SettingsManager")
	if settings.is_android_3d_experimental() and settings.battle_presentation_mode == "3d":
		preparation_phase = "Downloading the 3D battlefield…"
		var environment_error: String = await get_tree().root.get_node("Android3DEnvironmentService").ensure_ready()
		if preparation_cancelled or not is_inside_tree():
			return
		if request_preview_generation >= 0 and (request_preview_generation != preview_generation or not _preview_wants_3d()): return
		if not environment_error.is_empty():
			if request_preview_generation >= 0:
				preview_problem = environment_error
				return
			preparation_failed = true
			reason = environment_error
			return
	if settings.battle_presentation_mode not in ["2.5d", "3d"] or settings.has_manual_battle_3d_catalog_selection():
		return
	if not settings.battle_3d_catalog_path.is_empty() and not OS.has_environment("POKEAETHER_MODEL_CATALOG"):
		return
	while is_instance_valid(model_downloader):
		await get_tree().process_frame
	if request_preview_generation >= 0 and (request_preview_generation != preview_generation or not _preview_wants_3d()): return
	var needed: Array[String] = []
	if _preview_wants_3d():
		if not _preview_supported(): return
		needed = _preview_keys()
	for index in (0 if _preview_wants_3d() else _slot_count()):
		var box: Node = boxes[index] if index < boxes.size() else null
		if box != null and (box.double_container.visible and not double_mode):
			return
		if str(combatants[index].species).is_empty():
			continue
		if not _supports_combatant(combatants[index].species, combatants[index].shiny, double_mode, false):
			return
		var identity := _combatant_key(index)
		if not identity.is_empty() and identity not in needed:
			needed.append(identity)
	for identity in ([] if _preview_wants_3d() else _anticipated_form_keys()):
		if identity not in needed:
			needed.append(identity)
	for identity: String in staged_mega_species:
		if not identity.is_empty() and identity not in needed:
			needed.append(identity)
	for identity: String in staged_switch_species:
		if not identity.is_empty() and identity not in needed:
			needed.append(identity)
	if needed.is_empty():
		return
	model_downloader = get_tree().root.get_node("OnDemand3DBundleService")
	preparation_phase = "Checking approved 3D models…"
	var old_path: String = settings.get_battle_3d_catalog_path()
	var request := ModelDownloadRequest.new()
	model_downloader.add_child(request)
	request.run(model_downloader, needed, old_path)
	if not request.finished:
		var completion := ModelDownloadCompletion.new()
		request.completed.connect(completion.finish, CONNECT_ONE_SHOT)
		preparation_stopped.connect(completion.finish, CONNECT_ONE_SHOT)
		await completion.completed
		if preparation_stopped.is_connected(completion.finish):
			preparation_stopped.disconnect(completion.finish)
		if request.completed.is_connected(completion.finish):
			request.completed.disconnect(completion.finish)
	var result := request.result
	model_downloader = null
	if preparation_cancelled or not is_inside_tree():
		return
	if request_preview_generation >= 0 and (request_preview_generation != preview_generation or not _preview_wants_3d()): return
	if not str(result.get("error", "")).is_empty():
		if request_preview_generation >= 0:
			preview_problem = str(result.error)
			return
		preparation_failed = true
		reason = str(result.error)
		return
	var new_path := str(result.get("path", ""))
	var refresh_catalog: bool = bool(result.get("catalog_changed", false))
	for identity in needed:
		refresh_catalog = refresh_catalog or not catalog_entries.has(identity)
	if not new_path.is_empty() and (new_path != old_path or refresh_catalog):
		OS.set_environment("POKEAETHER_MODEL_CATALOG", new_path)
		_load_catalog(new_path, preserve_actors)
	# Ephemeral full-SHA results from this entry only; catalogs cannot supply them.
	download_verified_files = result.get("verified_models", {}).duplicate(true)
var action_generation := [0, 0, 0, 0]
var camera_phase := 0.0
var combatants := [{"species": "", "shiny": false}, {"species": "", "shiny": false},
	{"species": "", "shiny": false}, {"species": "", "shiny": false}]
var actor_shown := [true, true, true, true]
var actor_scale := [1.0, 1.0, 1.0, 1.0]
var transition_generation := [0, 0, 0, 0]
var lifecycle := ["empty", "empty", "empty", "empty"]
var double_mode := false
var playback_speed := 1.0
var move_categories := {}
const CAMERA_HOME := Vector3(4, 5.5, 12)

func _slot_count() -> int:
	return 4 if double_mode else 2

func set_double_mode(enabled: bool) -> void:
	if double_mode == enabled:
		return
	set_coop_target_highlight("")
	coop_camera_focus_enabled = false
	coop_camera_focus_index = -1
	coop_camera_focus_weight = 0.0
	_set_active(false)
	if viewport != null:
		_clear_actors()
		material_response._drop()
		render_surface.texture = null
		if forest_lease.is_empty():
			viewport.queue_free()
		else:
			_release_forest()
		viewport = null
		world = null
		camera = null
		arena_root = null
	double_mode = enabled
	for index in 4:
		set_combatant(index, "", false, true)

func attack_action_for(move_name: String, actor: String = "") -> String:
	if move_categories.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/move_summary_index.json"))
		if parsed is Dictionary:
			move_categories = parsed
	var key := AttackSelection.move_key(move_name)
	var index := actor_index(actor)
	if index >= 0 and index < identities.size() and entries.has(identities[index]):
		var attachment_action := MoveAttachments.action_for(identities[index], MoveEffect.move_key(move_name), entries[identities[index]].get("action_timing", {}))
		if not attachment_action.is_empty(): return attachment_action
	if MoveRecipes.supports(move_name):
		if not MoveRecipes.contact(move_name): return "special_attack"
		if MoveRecipes.get_recipe(move_name).family == "z": return "physical_attack"
	# Projectile motion uses a release clip even for physical damage moves.
	if MoveEffect.move_key(move_name)=="dracometeor" or MoveEffect.move_key(move_name) in BatchFourMoveEffect.MOVE_KEYS: return "special_attack"
	if key in ["razorleaf", "razor-leaf"]: return "special_attack"
	if key in ["quickattack", "quick-attack"]: return "physical_attack"
	if key in ["ember", "flamethrower"] and index >= 0 and index < identities.size() and identities[index].trim_suffix("@shiny") == "charmander":
		if entries.get(identities[index], {}).get("action_timing", {}).has("special_attack_2"):
			return "special_attack_2"
	if str(move_categories.get(key, {}).get("category", "")).to_lower() != "physical":
		return "special_attack"
	var family_actions := {}
	if index >= 0 and index < identities.size() and entries.has(identities[index]):
		family_actions = entries[identities[index]].get("attack_family_actions", {})
	return AttackSelection.request_for(key, family_actions)

func set_combatant(index: int, species: String, shiny := false, force := false, skin_item_id := "") -> void:
	var normalized := species.to_lower().replace(" ", "-")
	var skin := Skins.equipped_id(normalized, skin_item_id)
	if not force and combatants[index].species == normalized and combatants[index].shiny == shiny and combatants[index].get("skin", "") == skin:
		return
	action_generation[index] += 1
	if force or species.is_empty():
		status_conditions[index] = ""
	staged_mega_species[index] = ""
	_clear_switch_preparation(index)
	_stop_transition(index)
	# A live actor can already have arena shaders on its surfaces. Replace just
	# that instance on a cosmetic change, reusing the cached base PackedScene.
	if combatants[index].get("skin", "") != skin and identities[index] == ReviewedModels.key(normalized, shiny):
		identities[index] = ""
	combatants[index] = {"species": normalized, "shiny": shiny, "skin": skin}
	actor_shown[index] = true
	actor_scale[index] = 1.0
	motion_offsets[index] = 0.0
	restoring[index] = "idle"
	lifecycle[index] = "empty" if normalized.is_empty() else "idle"
	if is_instance_valid(actors[index]) and identities[index] != _combatant_key(index):
		actors[index].visible = false
	_queue_needed_models()
	if active and identities[index] == _combatant_key(index) and players[index] != null:
		_action("reset", index)

func actor_index(ident: String) -> int:
	for index in _slot_count():
		if ident.begins_with("p" + str(index + 1)):
			return index
	return -1


func set_coop_camera_focus(controller: String, enabled: bool) -> void:
	var index := actor_index(controller)
	coop_camera_focus_enabled = double_mode and enabled and index in [0, 2]
	if coop_camera_focus_enabled:
		coop_camera_focus_index = index


func handles(ident: String) -> bool:
	var index := actor_index(ident)
	return active and index >= 0 and identities[index] == _combatant_key(index) and is_instance_valid(actors[index])


func set_coop_target_highlight(controller: String) -> void:
	var index := actor_index(controller)
	coop_target_highlight_index = index if double_mode and index >= 0 else -1
	_sync_coop_target_highlight()


func _clear_coop_target_highlight() -> void:
	for mesh: MeshInstance3D in coop_target_original_overlays:
		if is_instance_valid(mesh):
			mesh.material_overlay = coop_target_original_overlays[mesh]
	coop_target_original_overlays.clear()
	coop_target_highlight_actor = null


func _sync_coop_target_highlight() -> void:
	var desired_actor: Node3D
	if coop_target_highlight_index >= 0 and handles("p%d" % (coop_target_highlight_index + 1)):
		desired_actor = actors[coop_target_highlight_index] as Node3D
	if desired_actor == coop_target_highlight_actor:
		return
	_clear_coop_target_highlight()
	if desired_actor == null:
		return
	if coop_target_outline_material == null:
		var shader := Shader.new()
		shader.code = COOP_TARGET_OUTLINE_SHADER
		coop_target_outline_material = ShaderMaterial.new()
		coop_target_outline_material.shader = shader
	coop_target_highlight_actor = desired_actor
	var meshes: Array[Node] = desired_actor.find_children("*", "MeshInstance3D", true, false)
	if desired_actor is MeshInstance3D:
		meshes.append(desired_actor)
	for node: Node in meshes:
		var mesh := node as MeshInstance3D
		coop_target_original_overlays[mesh] = mesh.material_overlay
		var outline := coop_target_outline_material.duplicate()
		outline.next_pass = mesh.material_overlay
		mesh.material_overlay = outline

func _combatant_key(index: int) -> String:
	return ReviewedModels.key(combatants[index].species, combatants[index].shiny)

func stage_switch_model(ident: String, species: String, shiny := false) -> void:
	var index := actor_index(ident)
	if index < 0 or not handles(ident):
		return
	_clear_switch_preparation(index)
	var key := ReviewedModels.key(species, shiny)
	if not ReviewedModels.supports(key):
		return
	staged_switch_species[index] = key
	switch_preparing[index] = true
	_prepare_switch_model(index, key, switch_generation[index])

func _clear_switch_preparation(index: int) -> void:
	switch_generation[index] += 1
	staged_switch_species[index] = ""
	switch_preparing[index] = false

func _prepare_switch_model(index: int, key: String, generation: int) -> void:
	# Only the public incoming species is staged; the outgoing actor stays intact.
	# Warm packed scenes need neither a bundle recheck nor a catalog reload.
	if not packed.has(key) and not catalog_entries.has(key):
		await _ensure_downloaded_models(true)
	if not is_inside_tree() or generation != switch_generation[index]:
		return
	_queue_needed_models()
	var deadline := Time.get_ticks_msec() + 10000
	while is_inside_tree() and generation == switch_generation[index] and not packed.has(key) and catalog_entries.has(key) and not failed_models.has(key) and not preparation_failed and not preparation_cancelled and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if generation == switch_generation[index]:
		switch_preparing[index] = false

func await_switch_model(ident: String) -> void:
	var index := actor_index(ident)
	if index < 0:
		return
	var generation: int = switch_generation[index]
	while is_inside_tree() and generation == switch_generation[index] and switch_preparing[index]:
		await get_tree().process_frame

func await_switch_actor(ident: String) -> void:
	var index := actor_index(ident)
	if index < 0:
		return
	if not active or not packed.has(_combatant_key(index)) or preparation_failed or preparation_cancelled:
		await await_prepared()
		return
	# Entry warmup belongs to the loading cover. During a switch the arena is
	# already rendering; resume as soon as the hidden replacement is instantiated.
	var deadline := Time.get_ticks_msec() + 10000
	while is_inside_tree() and active and not handles(ident) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

func set_sleeping(index: int, sleeping: bool) -> void:
	if lifecycle[index] == "fainted":
		return
	var desired := "sleep" if sleeping else "idle"
	if restoring[index] == desired:
		return
	restoring[index] = desired
	if active and players[index] != null and resting[index]:
		_action("reset", index)

func cancel_actions() -> void:
	for doll: Node in substitute_models:
		if is_instance_valid(doll): doll.cancel_motion()
	_cancel_common_effects()
	for index in _slot_count():
		staged_mega_species[index] = ""
		_clear_switch_preparation(index)
		if is_instance_valid(mega_effects[index]):
			mega_effects[index].cancel()
		mega_effects[index] = null
		_stop_transition(index)
		actor_scale[index] = 1.0
		actor_shown[index] = not combatants[index].species.is_empty()
		lifecycle[index] = "idle" if actor_shown[index] else "empty"
		_action("reset", index)

func _cancel_common_effects() -> void:
	for index in 4:
		_clear_move_dodge(index)
		_clear_move_contact(index)
		move_command_holds[index] = false
	for effect: Node in common_effects.duplicate():
		if is_instance_valid(effect):
			effect.cancel()
	common_effects.clear()

func _substitute_box(index: int) -> Node:
	return boxes[index] if index >= 0 and index < boxes.size() else null

func _substitute_visible(index: int) -> bool:
	var box := _substitute_box(index)
	return box != null and box.substitute_active and not box.substitute_revealed_for_move

func _clear_substitute_models() -> void:
	for index in 4:
		if is_instance_valid(substitute_models[index]):
			substitute_models[index].queue_free()
		substitute_models[index] = null

func _sync_substitute_models() -> void:
	for index in _slot_count():
		var box := _substitute_box(index)
		var needed: bool = active and is_instance_valid(world) and handles("p%d" % (index+1)) and box != null and box.substitute_active
		if not needed:
			if is_instance_valid(substitute_models[index]): substitute_models[index].queue_free()
			substitute_models[index] = null
			continue
		if not is_instance_valid(substitute_models[index]):
			var doll : Node3D = SubstituteModel.new()
			world.add_child(doll)
			doll.build(_effect_bounds(index).height, common_effect_speed)
			substitute_models[index] = doll
		var doll: Node3D = substitute_models[index]
		doll.position = _position(index) + dodge_offsets[index] + contact_offsets[index]
		var facing_origin: Vector3 = _position(index) if not move_contacts[index].is_empty() else doll.position
		var direction := _position(index + 1 if index % 2 == 0 else index - 1) - facing_origin
		doll.rotation.y = atan2(direction.x,direction.z) + contact_yaws[index]
		doll.visible = _substitute_visible(index) and actor_shown[index] and lifecycle[index] not in ["fainted", "hidden", "empty", "send_out", "recall", "capture"]
		actors[index].visible = actor_shown[index] and not doll.visible

func set_substitute_active(ident: String, enabled: bool) -> void:
	var index := actor_index(ident)
	var box := _substitute_box(index)
	if box == null: return
	box.set_substitute_active(enabled,false)
	if not enabled and handles(ident): actors[index].visible = actor_shown[index]
	_sync_substitute_models()
	_sync_status_effects()

func reveal_substitute_pokemon(ident: String, revealed: bool) -> bool:
	var index := actor_index(ident)
	var box := _substitute_box(index)
	if box == null or not box.substitute_active or not handles(ident): return false
	box.substitute_revealed_for_move = revealed
	_sync_substitute_models()
	_sync_status_effects()
	return true

func play_substitute_hit(ident: String) -> void:
	var index := actor_index(ident)
	if index < 0: return
	_sync_substitute_models()
	var doll: Node = substitute_models[index]
	if not is_instance_valid(doll): return
	doll.hit()
	while active and is_instance_valid(doll) and doll.hit_left > 0.0:
		await get_tree().process_frame

func set_status_condition(index: int, condition: String) -> void:
	if index < 0 or index >= 4:
		return
	status_conditions[index] = preload("res://scripts/battle/animations/status_condition_overlay.gd")._normalize_condition(condition)
	set_sleeping(index, status_conditions[index] == "sleeping")
	_sync_status_effects()

func _effect_bounds(index: int) -> Dictionary:
	var actor: Node3D = actors[index]
	var result := {"position": world.to_local(actor.global_position), "height": 2.0, "radius": 1.0}
	var bounds: Dictionary = visual_bounds.get(identities[index], {}).get("idle", {})
	var box: AABB
	if not bounds.is_empty():
		box = AABB(Vector3(bounds.min[0],bounds.min[1],bounds.min[2]),Vector3(bounds.size[0],bounds.size[1],bounds.size[2]))
	else:
		# Older approved cohorts have grounding but no sampled idle bounds.
		# Derive their mesh envelope once, in model units, then apply live scale.
		var identity: String = identities[index]
		if not fallback_effect_bounds.has(identity):
			var meshes := actor.find_children("*", "MeshInstance3D", true, false)
			if actor is MeshInstance3D: meshes.append(actor)
			for mesh: MeshInstance3D in meshes:
				if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
				# Android move anchors must not read GPU vertex/skin buffers back
				# through the native pose baker. Prefer reviewed idle bounds above;
				# older models use their stored mesh AABB without touching geometry.
				var posed: Mesh = mesh.mesh
				if mesh.skin != null and not OS.has_feature("android"):
					posed = mesh.bake_mesh_from_current_skeleton_pose()
				if posed == null: posed = mesh.mesh
				var mesh_box: AABB = (actor.global_transform.affine_inverse() * mesh.global_transform) * posed.get_aabb()
				box = box.merge(mesh_box) if box.has_volume() else mesh_box
			fallback_effect_bounds[identity] = box
		box = fallback_effect_bounds[identity]
	if box.has_volume():
		var local_box: AABB = (world.global_transform.affine_inverse() * actor.global_transform) * box
		result.position = local_box.position + Vector3(local_box.size.x * 0.5,0,local_box.size.z * 0.5)
		result.height = local_box.size.y
		result.radius = maxf(local_box.size.x, local_box.size.z) * 0.55
		result["half_extents"] = local_box.size * 0.5
	return result

func _clear_status_effects() -> void:
	_clear_coop_target_highlight()
	for index in 4:
		if is_instance_valid(status_effects[index]):
			status_effects[index].cancel()
		status_effects[index] = null

func _sync_status_effects() -> void:
	for index in _slot_count():
		var ident := "p%d" % (index + 1)
		var actor: Node3D = actors[index]
		var enabled: bool = active and is_instance_valid(world) and handles(ident) and actor.visible and actor_shown[index] and lifecycle[index] not in ["fainted", "hidden", "empty", "send_out", "recall", "capture"] and get_tree().root.get_node("SettingsManager").battle_animations
		var key := "status_" + str(status_conditions[index]) if enabled and not status_conditions[index].is_empty() else ""
		var effect: Node = status_effects[index]
		if is_instance_valid(effect) and (effect.done or effect.key != key or effect.actor != actor):
			_clear_coop_target_highlight()
			effect.cancel()
			status_effects[index] = null
			effect = null
		if not key.is_empty() and not is_instance_valid(effect):
			_clear_coop_target_highlight()
			effect = StatusEffect.new()
			world.add_child(effect)
			var bounds := _effect_bounds(index)
			effect.position = bounds.position
			effect.view_camera = camera
			effect.start(key, bounds.height, bounds.radius, func(): return active and handles(ident) and actors[index] == actor and actor.visible and actor_shown[index], common_effect_speed)
			effect.attach_model(actor)
			status_effects[index] = effect
		if is_instance_valid(effect):
			effect.position = _effect_bounds(index).position
	_sync_coop_target_highlight()

func common_effect_speed() -> float:
	return playback_speed

func create_common_effect(key: String, ident: String) -> Node:
	if not active or not is_instance_valid(world) or not CommonBattleEffect.supports(key):
		return null
	var effect := CommonBattleEffect.new()
	var body_height := 2.0
	var body_radius := 1.0
	var anchor := Vector3.ZERO
	var guard: Callable
	if key == "grassy_terrain_start":
		var count := 0
		for slot in _slot_count():
			if handles("p%d" % (slot + 1)):
				anchor += _position(slot)
				count += 1
		if count == 0:
			effect.free()
			return null
		anchor /= count
		guard = func(): return active and is_instance_valid(world)
	else:
		if not handles(ident):
			effect.free()
			return null
		var index := actor_index(ident)
		var actor: Node3D = actors[index]
		var visual: Node3D = substitute_models[index] if is_instance_valid(substitute_models[index]) and substitute_models[index].visible else actor
		if not visual.visible or not actor_shown[index] or lifecycle[index] in ["hidden", "empty", "fainted"]:
			effect.free()
			return null
		var bounds := _effect_bounds(index)
		if visual != actor:
			bounds = {"position": world.to_local(visual.global_position), "height": visual.idle_scale * 1.2, "radius": visual.idle_scale * 0.6}
		anchor = bounds.position
		body_height = bounds.height
		body_radius = bounds.radius
		guard = func(): return active and handles(ident) and actors[index] == actor and is_instance_valid(visual) and visual.visible and actor_shown[index] and lifecycle[index] not in ["hidden", "empty", "fainted"]
	if key == "mega_evolution":
		guard = func(): return active and is_instance_valid(world)
	world.add_child(effect)
	effect.view_camera = camera
	effect.position = anchor
	if is_instance_valid(camera):
		var toward_camera: Vector3 = world.to_local(camera.global_position) - anchor
		effect.front = Vector3(toward_camera.x,0,toward_camera.z).normalized()
	common_effects.append(effect)
	effect.tree_exiting.connect(func(): common_effects.erase(effect), CONNECT_ONE_SHOT)
	effect.start(key, body_height, body_radius, guard, common_effect_speed)
	return effect

func hold_move_command(ident: String, held: bool) -> void:
	if not handles(ident): return
	var index := actor_index(ident)
	move_command_holds[index] = held
	if is_instance_valid(players[index]): players[index].speed_scale = 0.0 if held else playback_speed

func start_move_dodge(actor: String, target: String, move: String) -> void:
	var source := _move_visual(actor)
	var destination := _move_visual(target)
	if source == null or destination == null or actor_index(actor) == actor_index(target): return
	var source_index := actor_index(actor)
	var index := actor_index(target)
	if not is_instance_valid(players[source_index]): return
	var clock := bind_action_clock(actor)
	if not clock.is_valid(): return
	_clear_move_dodge(index)
	var duration: float = players[source_index].current_animation_length
	if duration <= 0.0: return
	var timing := move_timing(move, actor)
	var impact := clampf(float(timing.get("impact_frame", duration * 60.0 * 0.45)) / 60.0, duration * 0.05, duration * 0.95)
	var bounds := _move_bounds(target)
	var forward: Vector3 = bounds.position - _move_bounds(actor).position
	forward.y = 0
	if forward.length_squared() < 0.001: forward = Vector3.FORWARD
	var side := Vector3.UP.cross(forward.normalized())
	var distance := clampf(float(bounds.radius) * 1.4 + 0.35, 0.8, 2.4)
	move_dodges[index] = {"source": source, "target": destination, "actor": actor, "target_ident": target,
		"clock": clock, "duration": duration, "impact": impact, "displacement": side * distance,
		"hop": minf(float(bounds.height) * 0.08, 0.16)}
	var combo: Dictionary = MoveRecipes.get_recipe(move).get("close_choreography",{})
	if not combo.is_empty():
		move_dodges[index]["first_strike"] = duration*float(combo.first_strike_frame)/float(combo.source_frames)

func _set_dodge_offset(index: int, offset: Vector3) -> void:
	var change: Vector3 = offset - dodge_offsets[index]
	dodge_offsets[index] = offset
	# Apply immediately too: cancellation restores the pose even while paused.
	if is_instance_valid(actors[index]): actors[index].position += change
	if is_instance_valid(substitute_models[index]): substitute_models[index].position += change

func _clear_move_dodge(index: int) -> void:
	_set_dodge_offset(index, Vector3.ZERO)
	move_dodges[index] = {}

func _update_move_dodges() -> void:
	for index in 4:
		var dodge: Dictionary = move_dodges[index]
		if dodge.is_empty(): continue
		if not active or _move_visual(dodge.actor) != dodge.source or _move_visual(dodge.target_ident) != dodge.target:
			_clear_move_dodge(index)
			continue
		var seconds: float = dodge.clock.call()
		var duration: float = dodge.duration
		if seconds >= duration - 0.00001:
			_clear_move_dodge(index)
			continue
		# Snap aside before contact, hold until the beam/tail passes, then return.
		# Native-clock sampling makes pause and playback speed match the move.
		var first_strike := float(dodge.get("first_strike",dodge.impact))
		var out_length := minf(duration*.16,first_strike*.9) if dodge.has("first_strike") else duration*.16
		var out_start := maxf(0,first_strike-out_length) if dodge.has("first_strike") else maxf(0,first_strike-duration*.2)
		var out_phase := clampf((seconds-out_start)/maxf(out_length,.001),0,1)
		var return_start := maxf(float(dodge.impact) + (duration-float(dodge.impact))*.30, duration*.72)
		var return_phase := clampf((seconds - return_start) / maxf(duration-return_start,.001), 0, 1)
		var weight := (1.0 - pow(1.0 - out_phase, 3)) * (1.0 - smoothstep(0, 1, return_phase))
		var hop := sin(out_phase * PI) if return_phase <= 0 else sin(return_phase * PI) * 0.5
		_set_dodge_offset(index, dodge.displacement * weight + Vector3.UP * hop * float(dodge.hop))

func wait_move_dodge(target: String) -> void:
	var index := actor_index(target)
	if index < 0: return
	while is_inside_tree() and active and not move_dodges[index].is_empty():
		_update_move_dodges()
		if not move_dodges[index].is_empty(): await get_tree().process_frame

func _start_move_contact(actor: String, target: String, timing: Dictionary, effect: Node) -> void:
	var index := actor_index(actor)
	if index < 0 or index == actor_index(target): return
	_clear_move_contact(index)
	var a := _move_bounds(actor)
	var b := _move_bounds(target)
	var delta: Vector3 = b.position - a.position
	delta.y = 0
	var distance := delta.length()
	if distance < 0.01: return
	# Bound the approach by both bodies: a large model must not pass through a small one.
	var clearance := maxf(0.25, float(a.radius) + float(b.radius) + 0.08)
	var displacement := delta.normalized() * maxf(0.0, distance - clearance)
	var source := _move_visual(actor)
	var destination := _move_visual(target)
	var partner: Vector3 = _position(index + 1 if index % 2 == 0 else index - 1) - _position(index)
	var turn := wrapf(atan2(delta.x, delta.z) - atan2(partner.x, partner.z), -PI, PI)
	# A reviewed rear kick turns the actual Pokemon during its approach.
	# A Substitute keeps its own presentation and never inherits the rig turn.
	if source == actors[index]:
		turn += deg_to_rad(float(timing.get("contact_yaw_degrees", 0)))
	var motion := {"source":source, "target":destination, "actor":actor, "target_ident":target,
		"clock":bind_action_clock(actor), "duration":float(timing.frames)/60.0,
		"quick": str(timing.get("move_key", "")) == "quickattack",
		"impact":float(timing.impact_frame)/60.0, "displacement":displacement, "yaw":turn,
		"nodes":[actors[index], substitute_models[index]], "hud_transform":actors[index].global_transform}
	if source != actors[index] and source.get("body") is Node3D:
		motion.hud_sub_transform = source.body.global_transform
	var z_recipe := MoveRecipes.get_recipe(str(timing.get("move_key", "")))
	if z_recipe.has("contact_arc"):
		motion["contact_arc"] = float(z_recipe.contact_arc)
	if z_recipe.has("close_choreography"):
		motion["combo"] = z_recipe.close_choreography
	if z_recipe.has("z_choreography"):
		motion["z_style"] = z_recipe.z_choreography.style
		motion["launch"] = float(timing.launch_frame)/60.0
	move_contacts[index] = motion
	effect.finished.connect(func():
		if move_contacts[index] == motion: _clear_move_contact(index), CONNECT_ONE_SHOT)

func _set_contact_pose(index: int, offset: Vector3, yaw: float) -> void:
	var change: Vector3 = offset - contact_offsets[index]
	var turn: float = yaw - contact_yaws[index]
	contact_offsets[index] = offset
	contact_yaws[index] = yaw
	# Immediate restoration also works during pause/cancel, without waiting for a frame.
	for node in move_contacts[index].get("nodes", [actors[index], substitute_models[index]]):
		if is_instance_valid(node):
			node.position += change
			node.rotation.y += turn

func _clear_move_contact(index: int) -> void:
	_set_contact_pose(index, Vector3.ZERO, 0.0)
	move_contacts[index] = {}

func _update_move_contacts() -> void:
	for index in 4:
		var motion: Dictionary = move_contacts[index]
		if motion.is_empty(): continue
		if not active or _move_visual(motion.actor) != motion.source or _move_visual(motion.target_ident) != motion.target:
			_clear_move_contact(index)
			continue
		var seconds: float = motion.clock.call()
		var duration: float = motion.duration
		if seconds >= duration - 0.00001:
			_clear_move_contact(index)
			continue
		var approach_start := minf(duration * 0.08, float(motion.impact) * 0.15)
		if motion.get("quick",false): approach_start = float(motion.impact)*0.4
		var contact_time := float(motion.impact) * 0.96
		var z_style := str(motion.get("z_style",""))
		if not z_style.is_empty():
			approach_start = float(motion.launch)
			if z_style in ["barrage","seven_stars"]: contact_time = lerpf(approach_start,contact_time,.42)
		if motion.has("combo"):
			approach_start=0.0
			contact_time=duration*float(motion.combo.approach_end_frame)/float(motion.combo.source_frames)
		var outward := smoothstep(approach_start, contact_time, seconds)
		var return_start := minf(float(motion.impact) + duration * 0.08, duration * 0.72)
		if not z_style.is_empty():
			return_start = lerpf(float(motion.impact),duration,.15)
		var return_end := duration*.94
		if motion.has("combo"):
			return_start=duration*float(motion.combo.return_start_frame)/float(motion.combo.source_frames)
			return_end=duration*float(motion.combo.return_end_frame)/float(motion.combo.source_frames)
		var returning := smoothstep(return_start, return_end, seconds)
		var weight := outward * (1.0 - returning)
		var offset: Vector3 = motion.displacement * weight
		if motion.has("contact_arc"):
			var arc_phase := clampf((seconds-approach_start)/maxf(contact_time-approach_start,.01),0,1)
			offset.y += sin(arc_phase*PI)*float(motion.contact_arc)
		if z_style == "sky_dive":
			var leap := clampf((seconds-approach_start)/maxf(contact_time-approach_start,.01),0,1)
			offset = SkystrikePath.offset(leap,motion.displacement)*(1.0-returning)
		elif z_style in ["moonsault","body_slam","electric_dive"]:
			var leap := clampf((seconds-approach_start)/maxf(contact_time-approach_start,.01),0,1)
			offset.y += sin(leap*PI) * 1.3
		var yaw := float(motion.yaw)*weight
		if motion.has("combo"):
			var frame := seconds/duration*float(motion.combo.source_frames)
			var flurry := smoothstep(3,5,frame)*(1-smoothstep(23,26,frame))
			var forward: Vector3=motion.displacement.normalized()
			var side := forward.cross(Vector3.UP)
			var pulse := sin((frame-3)*PI/1.7)
			# Weight shifts retreat from the contact boundary, never into the target.
			offset+=side*pulse*.16*flurry-forward*(.08+.08*cos(frame*PI/1.7))*flurry
			offset.y-=absf(pulse)*.055*flurry
			yaw+=pulse*.14*flurry
			var windup := smoothstep(24,27,frame)*(1-smoothstep(27,28,frame))
			offset-=forward*.38*windup
			yaw-=.2*windup
		_set_contact_pose(index, offset, yaw)

func _fixed_target_move_anchors(actor: String, target: String, move: String, point: Vector3, radius: float, ground: Variant = null) -> Dictionary:
	var anchors := _move_anchors(actor, target, move)
	anchors.target = point
	anchors.radius = radius
	if ground is Vector3: anchors["target_ground"] = ground
	return anchors

func can_present_move(move: String) -> bool:
	return active and is_instance_valid(world) and MoveEffect.supports(move)

func _move_visual(ident: String) -> Node3D:
	if not handles(ident): return null
	var index := actor_index(ident)
	if not actor_shown[index] or lifecycle[index] in ["hidden", "empty", "fainted"]: return null
	var doll: Node3D = substitute_models[index]
	var visual: Node3D = doll if is_instance_valid(doll) and doll.visible else actors[index]
	return visual if is_instance_valid(visual) and visual.visible else null

func _move_bounds(ident: String) -> Dictionary:
	var index := actor_index(ident)
	var visual := _move_visual(ident)
	if visual != actors[index]:
		return {"position": world.to_local(visual.global_position), "height": visual.idle_scale * 1.2, "radius": visual.idle_scale * 0.6}
	return _effect_bounds(index)

func _move_field() -> Dictionary:
	# Resting spawn positions, not animated/dodging actors or camera coordinates.
	var center := Vector3.ZERO
	for slot in _slot_count(): center += _position(slot)
	center /= float(_slot_count())
	var radius := 5.8 # Matches the stadium's painted outer battle circle.
	for slot in _slot_count(): radius = maxf(radius, _position(slot).distance_to(center)+1.5)
	center.y += .055
	return {"center":center,"radius":radius}

func _move_anchors(actor: String, target: String, move: String) -> Dictionary:
	var recipe := MoveRecipes.get_recipe(move)
	var a := _move_bounds(actor)
	var b := _move_bounds(target)
	var source_height := 0.82 if MoveEffect.move_key(move) in ["ember", "watergun", "flamethrower", "bubble", "bubblebeam", "icebeam", "shadowball", "sludgebomb", "poisonsting", "flashcannon", "waterpulse", "dracometeor"] else 0.6
	if recipe.get("attachment", "") == "mouth": source_height = 0.82
	var source: Vector3 = a.position + Vector3.UP * a.height * source_height
	var end: Vector3 = b.position + Vector3.UP * b.height * 0.55
	var direction := (end-source).normalized()
	source += direction * minf(a.radius * 0.55, (end-source).length()*0.15)
	end -= direction * minf(b.radius * 0.5, (end-source).length()*0.15)
	var attachment := {}
	var index := actor_index(actor)
	# A visible Substitute owns the emitter; never emit from the hidden Pokémon.
	if _move_visual(actor) == actors[index]:
		attachment = MoveAttachments.sample(actors[index], identities[index], MoveEffect.move_key(move), world, current_actions[index])
	if MoveEffect.move_key(move) in ["moonblast","dracometeor"]:
		# Reserve space for the fully grown orb, not just its centre. Charge and
		# flight share this point, while the moon stays above the attacker.
		var moon_source := source
		var forward := Vector3(direction.x,0,direction.z).normalized()
		var orb_radius: float = (DracoMeteorEffect.CHARGE_RADIUS if MoveEffect.move_key(move)=="dracometeor" else BatchFourMoveEffect.MOONBLAST_ORB_RADIUS) * MoveEffect.PRESENTATION_SCALES[MoveEffect.move_key(move)]
		var body_extent := forward.abs().dot(a.get("half_extents",Vector3(a.radius,0,a.radius)))
		source = a.position + Vector3.UP * a.height * source_height + forward * (body_extent + orb_radius + 0.15)
		var orb_sources: Array = attachment.get("sources", [source])
		return {"source":orb_sources[0],"sources":orb_sources,"target":end,"radius":b.radius,
			"moon_source":moon_source,"target_ground":Vector3(end.x,_position(actor_index(target)).y+0.04,end.z),
			"attachment_part":attachment.get("part","bounds"),"attachment_bones":attachment.get("bones",[])}
	if not recipe.is_empty() and not bool(recipe.contact) and recipe.family!="beams":
		# Continuous beams use the near-body fallback above, without an orb gap.
		# Unprofiled body emitters reserve room for the projectile, including its
		# full visual radius; the orb must not grow through the attacker.
		var forward := Vector3(direction.x,0,direction.z).normalized()
		var extent := forward.abs().dot(a.get("half_extents",Vector3(a.radius,0,a.radius)))
		var clearance := 0.3 * float(recipe.scale) if recipe.family in ["projectiles","z"] else 0.12
		if recipe.has("z_choreography"):
			clearance = 0.9 # Room for Z charge orbs before they leave the body.
		source = a.position + Vector3.UP*a.height*source_height + forward*(extent+clearance)
	var sources: Array = attachment.get("sources", [source])
	return {"source": sources[0], "sources": sources, "target": end, "radius": b.radius,
		"field":_move_field(),
		"attachment_part": attachment.get("part", "bounds"), "attachment_bones": attachment.get("bones", []),
		"actor_center":a.position+Vector3.UP*a.height*0.55,"actor_radius":a.radius,
		"actor_ground":Vector3(a.position.x,_position(actor_index(actor)).y+0.04,a.position.z),
		"target_ground":Vector3(b.position.x,_position(actor_index(target)).y+0.04,b.position.z)}

func new_move_effect(move: String) -> Node3D:
	var recipe := MoveRecipes.get_recipe(move)
	var effect: Node3D
	if ElementalBatchEffect.Profiles.DATA.has(MoveEffect.move_key(move)):
		effect = ElementalBatchEffect.new()
	elif MoveEffect.move_key(move) in ElementalMoveEffect.MOVE_KEYS:
		effect = ElementalMoveEffect.new()
	elif MoveEffect.move_key(move) in BattlefieldMoveEffect.FIELD_KEYS:
		effect = BattlefieldMoveEffect.new()
	elif recipe.has("z_choreography"):
		effect = ZMoveEffect.new()
	elif recipe.get("renderer", "") == "extended":
		effect = ExtendedMoveEffect.new()
	elif MoveRecipes.supports(move):
		effect = StagedMoveEffect.new()
	elif MoveEffect.move_key(move)=="dracometeor":
		effect = DracoMeteorEffect.new()
	elif MoveEffect.move_key(move) in ContactMoveEffect.CONTACT_KEYS:
		effect = ContactMoveEffect.new()
	elif MoveEffect.move_key(move) == "thundershock":
		effect = ElectricMoveEffect.new()
	elif MoveEffect.move_key(move) == "thunderbolt":
		effect = ThunderboltMoveEffect.new()
	elif MoveEffect.move_key(move) == "flamethrower":
		effect = FireStreamMoveEffect.new()
	elif MoveEffect.move_key(move) in ["bubble", "bubblebeam"]:
		effect = BubbleMoveEffect.new()
	elif MoveEffect.move_key(move) in BatchFourMoveEffect.MOVE_KEYS:
		effect = BatchFourMoveEffect.new()
	elif MoveEffect.move_key(move) == "icebeam":
		effect = IceBeamMoveEffect.new()
	elif MoveEffect.move_key(move) == "razorleaf":
		effect = LeafMoveEffect.new()
	else:
		effect = SourceMoveEffect.new() if MoveEffect.move_key(move) in ["ember", "watergun"] else MoveEffect.new()
	if OS.has_feature("android"):
		effect.particle_percent = 50 if quality_preset == "low" else (75 if quality_preset == "medium" else 100)
	return effect

func create_move_effect(move: String, actor: String, target: String, options: Dictionary) -> Node:
	if not can_present_move(move): return null
	_record_android_move_phase("effect_setup")
	var recipe := MoveRecipes.get_recipe(move)
	if recipe.get("target", "") == "actor": target = actor
	elif not handles(target) and recipe.get("family", "") == "field":
		# Side/field events may have no explicit combatant target.
		for slot in _slot_count():
			var candidate := "p%d" % (slot+1)
			if slot%2!=actor_index(actor)%2 and _move_visual(candidate)!=null:
				target = candidate
				break
	var source := _move_visual(actor)
	var destination := _move_visual(target)
	if source == null or destination == null: return null
	var timing := move_timing(move, actor)
	if timing.is_empty(): return null
	var effect: Node3D = android_move_warmup.take(move)
	if effect == null:
		effect = new_move_effect(move)
	else:
		effect.visible = true
		effect.set_process(true)
	if effect.get_parent() == null: world.add_child(effect)
	effect.view_camera = camera
	common_effects.append(effect)
	effect.tree_exiting.connect(func(): common_effects.erase(effect), CONNECT_ONE_SHOT)
	var positions := _move_anchors.bind(actor, target, move)
	if str(options.get("result", "")).strip_edges().to_lower() == "miss" or MoveEffect.move_key(move) in ContactMoveEffect.CONTACT_KEYS or MoveRecipes.contact(move):
		var aim := _move_anchors(actor, target, move)
		# Aim at the original position; a dodging target must not drag the beam.
		positions = _fixed_target_move_anchors.bind(actor, target, move, aim.target, aim.radius, aim.get("target_ground"))
	if MoveEffect.move_key(move) in ContactMoveEffect.CONTACT_KEYS or MoveRecipes.contact(move):
		_start_move_contact(actor, target, timing, effect)
	_record_android_move_phase("effect_start")
	effect.start(move, timing, options, bind_action_clock(actor), positions,
		func(): return active and _move_visual(actor) == source and _move_visual(target) == destination)
	if (move_camera.supports(MoveEffect.move_key(move)) or move_atmosphere.supports(MoveEffect.move_key(move))) and not effect.done and is_instance_valid(camera):
		if move_camera.supports(MoveEffect.move_key(move)):
			move_camera.begin(effect, actor, target)
		if move_atmosphere.supports(MoveEffect.move_key(move)):
			move_atmosphere.begin(effect)
		effect.finished.connect(func():
			move_atmosphere.clear(effect)
			move_camera.clear(effect)
			if active and is_instance_valid(camera):
				_update_camera(0.0), CONNECT_ONE_SHOT)
		_update_camera(0.0)
	_record_android_move_phase("effect_ready")
	return effect

func _record_android_move_phase(phase: String) -> void:
	if not OS.has_feature("android") or not is_inside_tree(): return
	var diagnostics := get_node_or_null("/root/ClientCrashReportService")
	if diagnostics != null:
		diagnostics.record_android_3d_move_phase(phase)

func start_move_action(ident: String, move: String) -> void:
	if handles(ident):
		_record_android_move_phase("model_start")
		var index := actor_index(ident)
		var max_seconds := 0.0 if MoveEffect.supports(move) else MoveEffect.MODEL_ONLY_MAX_SECONDS
		var duration_override := MoveEffect.presentation_seconds(move)
		_action(attack_action_for(move, ident), index, max_seconds, duration_override)
		# play() schedules its reset; sample frame zero before binding a VFX clock.
		if MoveEffect.supports(move) and players[index] != null:
			players[index].seek(0.0, true)
			players[index].advance(0.0)
		_record_android_move_phase("model_ready")

func prepare_mega_form(ident: String, species: String, shiny: bool, timeout_ms := 5000) -> bool:
	var index := actor_index(ident)
	var key := ReviewedModels.key(species, shiny)
	if index < 0 or not active or not ReviewedModels.supports(key):
		return false
	# A snapshot refresh can queue this very form before the event in the
	# same frame. Keep the existing actor until the reveal takes ownership.
	if not handles(ident) and _combatant_key(index) == key and is_instance_valid(actors[index]):
		var previous: String = identities[index]
		if key in preload("res://scripts/battle/battle_ui/model_form_dependencies.gd").anticipated(previous):
			set_combatant(index, previous.trim_suffix("@shiny"), shiny)
			actors[index].visible = actor_shown[index]
	if not handles(ident):
		return false
	var generation: int = action_generation[index]
	staged_mega_species[index] = key
	if not catalog_entries.has(key):
		# Download only the public form announced by this event. Keep the old
		# actors visible while the selected, pinned release supplies its model.
		await _ensure_downloaded_models(true)
	if not is_inside_tree() or not active or generation != action_generation[index] or not catalog_entries.has(key):
		staged_mega_species[index] = ""
		return false
	_queue_needed_models()
	var deadline := Time.get_ticks_msec() + timeout_ms
	while is_inside_tree() and active and handles(ident) and generation == action_generation[index] and not packed.has(key) and not failed_models.has(key) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var ready: bool = is_inside_tree() and active and handles(ident) and generation == action_generation[index] and packed.has(key) and bool(placements.get(key, {}).get("calibrated", false))
	if not ready:
		staged_mega_species[index] = ""
	return ready

func play_mega_evolution(ident: String, reveal: Callable) -> bool:
	var index := actor_index(ident)
	if index < 0 or not handles(ident) or staged_mega_species[index].is_empty() or not packed.has(staged_mega_species[index]) or not reveal.is_valid():
		return false
	var effect := MegaEvolutionEffect.new()
	world.add_child(effect)
	var bounds := _effect_bounds(index)
	effect.position = bounds.position
	effect.scale = Vector3.ONE * clampf(maxf(bounds.height / 2.7, bounds.radius / 1.55), 0.65, 1.6)
	mega_effects[index] = effect
	var target_key: String = staged_mega_species[index]
	effect.reveal_requested.connect(func():
		if not is_instance_valid(effect) or mega_effects[index] != effect or not handles(ident):
			return
		reveal.call()
		_start_mega_appeal_after_swap(index, target_key, effect)
	)
	effect.start(playback_speed)
	await effect.finished
	if mega_effects[index] == effect:
		mega_effects[index] = null
	return effect.revealed

func _start_mega_appeal_after_swap(index: int, expected_key: String, effect: Node) -> void:
	for frame in 10:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(effect) or mega_effects[index] != effect:
			return
		if identities[index] == expected_key and players[index] != null:
			break
	if identities[index] != expected_key or players[index] == null:
		return
	var player: AnimationPlayer = players[index]
	if not player.has_animation("mega_appeal"):
		return
	effect.duration = MegaEvolutionEffect.TOTAL_SECONDS
	var clip := player.get_animation("mega_appeal")
	clip.length = 181.0 / 60.0
	clip.loop_mode = Animation.LOOP_NONE
	player.speed_scale = playback_speed
	player.play("mega_appeal")
	current_actions[index] = "mega_appeal"
	resting[index] = false

func start_action(ident: String, action: String) -> void:
	if handles(ident):
		_action(action, actor_index(ident))

func wait_action(ident: String) -> void:
	if not handles(ident):
		return
	var index := actor_index(ident)
	var generation: int = action_generation[index]
	while is_inside_tree() and handles(ident) and generation == action_generation[index]:
		if current_actions[index] in ["idle", "sleep", "faint_loop"] or not players[index].is_playing():
			return
		await get_tree().process_frame

func move_timing(move: String, ident: String) -> Dictionary:
	if not handles(ident):
		return {}
	var index := actor_index(ident)
	var timing: Dictionary = entries[identities[index]].action_timing
	var mapped := ActionMap.resolve(attack_action_for(move, ident), players[index].get_animation_list(), timing)
	if mapped.is_empty():
		return {}
	var profile := preload("res://scripts/battle/battle_3d_move_timing.gd").profile(identities[index], move, mapped.action, timing)
	if MoveEffect.supports(move) and not mapped.loop:
		# Baseline choreography for unreviewed species; preserve authored pilot markers.
		if profile.is_empty():
			profile = {"action": mapped.action, "frames": mapped.duration * 60.0, "impact_frame": mapped.duration * 60.0 * 0.45}
		profile["move_key"] = MoveEffect.move_key(move)
		if MoveRecipes.supports(move):
			var recipe := MoveRecipes.get_recipe(move)
			profile["launch_frame"] = float(profile.frames) * float(recipe.launch_fraction)
			profile["impact_frame"] = float(profile.frames) * float(recipe.impact_fraction)
		elif profile.move_key == "moonblast":
			profile["launch_frame"] = float(profile.frames) * 0.45
			profile["impact_frame"] = float(profile.frames) * 0.625
		elif profile.move_key == "dracometeor":
			profile["launch_frame"] = float(profile.frames) * (0.7/3.2)
			profile["impact_frame"] = float(profile.frames) * (2.05/3.2)
		var choreography := MoveAttachments.choreography_for(identities[index], profile.move_key, mapped.action)
		if not choreography.is_empty() and _move_visual(ident) == actors[index]:
			profile["launch_frame"] = float(profile.frames) * float(choreography.launch_fraction)
			profile["impact_frame"] = float(profile.frames) * float(choreography.impact_fraction)
			profile["contact_yaw_degrees"] = float(choreography.contact_yaw_degrees)
			if choreography.has("effect_start_fraction"):
				profile["effect_start_frame"] = float(profile.frames) * float(choreography.effect_start_fraction)
			if choreography.has("emission_end_fraction"):
				profile["emission_end_frame"] = float(profile.frames) * float(choreography.emission_end_fraction)
			for field in ["emission_scale", "water_stream_arc_height", "projectile_arc_height"]:
				if choreography.has(field): profile[field] = choreography[field]
	return profile

func action_clock(ident: String, generation: int, end_seconds: float) -> float:
	if not handles(ident):
		return end_seconds
	var index := actor_index(ident)
	if action_generation[index] != generation or current_actions[index] in ["idle", "sleep"]:
		return end_seconds
	return players[index].current_animation_position

func bind_action_clock(ident: String) -> Callable:
	if not handles(ident):
		return Callable()
	var index := actor_index(ident)
	var length: float = players[index].get_animation(current_actions[index]).length
	return action_clock.bind(ident, action_generation[index], length)

func wait_action_until(ident: String, native_frame: float) -> void:
	if not handles(ident):
		return
	var index := actor_index(ident)
	var generation: int = action_generation[index]
	while is_inside_tree() and handles(ident) and generation == action_generation[index]:
		if current_actions[index] in ["idle", "sleep", "faint_loop"] or not players[index].is_playing():
			return
		if players[index].current_animation_position >= native_frame / 60.0:
			return
		await get_tree().process_frame

func play_action(ident: String, action: String) -> void:
	start_action(ident, action)
	if not handles(ident):
		return
	var generation: int = action_generation[actor_index(ident)]
	await wait_action(ident)
	if action == "faint_start" and handles(ident) and generation == action_generation[actor_index(ident)] and current_actions[actor_index(ident)] == "faint_start":
		lifecycle[actor_index(ident)] = "fainted"
		# Keep the final pose if a legacy catalog has no faint_loop.
		# Never hide a fainted 3D actor while the player chooses a replacement.
		if players[actor_index(ident)].has_animation("faint_loop") and entries[identities[actor_index(ident)]].action_timing.has("faint_loop"):
			_action("faint_loop", actor_index(ident))

func hold_fainted_pose(ident: String) -> void:
	# With animations disabled, apply the resting faint pose without playing
	# the fall. A 0-HP snapshot must never leave a standing model on the field.
	if not handles(ident):
		return
	var index := actor_index(ident)
	if lifecycle[index] == "fainted":
		return
	_action("faint_start", index)
	if current_actions[index] != "faint_start":
		return
	players[index].seek(players[index].current_animation_length, true, true)
	lifecycle[index] = "fainted"
	if players[index].has_animation("faint_loop") and entries[identities[index]].action_timing.has("faint_loop"):
		_action("faint_loop", index)
		players[index].seek(0.0, true, true)
	players[index].pause()

func _stop_transition(index: int) -> void:
	transition_generation[index] += 1
	if is_instance_valid(ball_effects[index]):
		ball_effects[index].cancel()
		# The awaiting coroutine owns disposal; freeing it here would strand its caller.
		if not ball_restore[index].is_empty():
			actor_shown[index] = ball_restore[index].shown
			actor_scale[index] = 1.0
			lifecycle[index] = ball_restore[index].lifecycle
			if is_instance_valid(actors[index]): actors[index].visible = actor_shown[index]
	ball_effects[index] = null
	ball_restore[index] = {}
	actor_transition_offsets[index] = Vector3.ZERO

func set_actor_shown(index: int, shown: bool) -> void:
	_stop_transition(index)
	actor_shown[index] = shown
	actor_scale[index] = 1.0
	lifecycle[index] = "idle" if shown else "hidden"

func send_out(ident: String, item_id := "poke-ball", cry_species := "", with_throw := true) -> bool:
	if not handles(ident): return false
	return await _play_ball(ident, "send_out", item_id, 0, false, cry_species, with_throw)

func recall(ident: String, item_id := "poke-ball") -> bool:
	if not handles(ident): return false
	return await _play_ball(ident, "recall", item_id)

func capture(ident: String, item_id: String, shakes: int, caught: bool) -> bool:
	if not handles(ident): return false
	return await _play_ball(ident, "capture", item_id, shakes, caught)

func _play_ball(ident: String, kind: String, item_id: String, shakes := 0, caught := false, cry_species := "", with_throw := true) -> bool:
	var index := actor_index(ident)
	_stop_transition(index)
	var generation: int = transition_generation[index]
	var actor: Node3D = actors[index]
	var bounds := _effect_bounds(index)
	var ground := _position(index)
	var center: Vector3 = bounds.position + Vector3.UP * maxf(bounds.height * 0.5, 0.4)
	var opponent := _position(index + 1 if index % 2 == 0 else index - 1)
	var away := (ground - opponent).normalized()
	var start := ground + away * (3.4 if kind == "send_out" else 2.2) + Vector3.UP * 1.0
	if kind == "capture": start = opponent + Vector3.UP * 0.8
	var original_shown: bool = actor_shown[index]
	var original_lifecycle: String = lifecycle[index]
	ball_restore[index] = {"shown": original_shown, "lifecycle": original_lifecycle}
	lifecycle[index] = kind
	var effect : Node3D = BallEffect.new()
	world.add_child(effect)
	ball_effects[index] = effect
	effect.build(start, center, ground, item_id, common_effect_speed, func(amount: float, offset: Vector3):
		if generation != transition_generation[index] or actors[index] != actor: return
		actor_scale[index] = maxf(amount, 0.001)
		actor_transition_offsets[index] = offset
		actor_shown[index] = amount > 0.001
		actor.visible = actor_shown[index]
	)
	effect.cue.connect(func(key: String):
		if generation != transition_generation[index]: return
		ball_cue.emit(ident, key)
		if key == "cry":
			if not cry_species.is_empty(): get_tree().root.get_node("SfxManager").play_pokemon_cry(cry_species)
		else:
			get_tree().root.get_node("SfxManager").play(key)
	)
	var completed := false
	match kind:
		"send_out": completed = await effect.send_out(with_throw)
		"recall": completed = await effect.recall()
		"capture": completed = await effect.capture(shakes, caught)
	if is_instance_valid(effect): effect.queue_free()
	if generation != transition_generation[index] or actors[index] != actor: return false
	ball_effects[index] = null
	ball_restore[index] = {}
	actor_transition_offsets[index] = Vector3.ZERO
	actor_scale[index] = 1.0
	actor_shown[index] = (kind == "send_out" or (kind == "capture" and not caught)) if completed else original_shown
	lifecycle[index] = ("idle" if actor_shown[index] else "hidden") if completed else original_lifecycle
	actor.visible = actor_shown[index]
	return completed and active

func setup(sprite_boxes: Array = [], stage_platforms: Array = []) -> void:
	boxes = sprite_boxes
	platforms = stage_platforms
	name = "ExperimentalBattle3D"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 1 # Above the 2D platform art, below battle HUD and effects.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	render_surface = TextureRect.new()
	render_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	render_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(render_surface)
	render_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mode_label = Label.new()
	mode_label.position = Vector2(16, 55)
	mode_label.z_index = 125
	mode_label.add_theme_font_size_override("font_size", 12)
	mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_parent().add_child(mode_label)
	material_response = MaterialResponse.new()
	material_response.stage = self
	add_child(material_response)
	set_process(true)
	# Observe before rendering but after SpriteBox state changes.
	process_priority = 10

static func supported(species: String, shiny: bool, double: bool, substitute: bool) -> bool:
	return ReviewedModels.supports(ReviewedModels.key(species, shiny))

# Narrow override points for the offline candidate harness. The production
# renderer never reads candidate allowlists or motion profiles from Settings.
func _supports_combatant(species: String, shiny: bool, double: bool, substitute: bool) -> bool:
	return supported(species, shiny, double, substitute)

func _catalog_species_allowed(species: String) -> bool:
	return ReviewedModels.supports(species)

func _motion_profile(species: String) -> Dictionary:
	var entry: Dictionary = catalog_entries.get(species, {})
	var reviewed := ReviewedModels.resolve(species, str(entry.get("runtime_sha256", "")))
	if not reviewed.is_empty() and reviewed.get("motion") is Dictionary:
		return reviewed.motion
	return MOTION_PROFILES.data.get(species, {})

func _requested_arena() -> String:
	if get_tree().root.get_node("SettingsManager").battle_presentation_mode == "2.5d":
		return "classic"
	return ArenaCatalog.resolve(get_tree().root.get_node("SettingsManager").battle_3d_arena, environment_id, battle_kind)

func set_battle_context(next_environment_id: StringName, next_kind: String) -> void:
	environment_id = next_environment_id
	battle_kind = next_kind
	if viewport == null or arena_id == _requested_arena():
		return
	# A battle screen can be prewarmed before its response supplies the actual
	# encounter kind. Rebuild that empty stage before showing the battle.
	_set_active(false)
	_clear_actors()
	material_response._drop()
	render_surface.texture = null
	if forest_lease.is_empty():
		viewport.queue_free()
	else:
		_release_forest()
	viewport = null
	world = null
	camera = null
	arena_root = null
	arena_preparing = false
	entry_arena_visible = false


func _android_environment_pending() -> bool:
	var settings := get_tree().root.get_node("SettingsManager")
	return not preparation_failed and settings.is_android_3d_experimental() and settings.battle_presentation_mode == "3d" and not get_tree().root.get_node("Android3DEnvironmentService").verified

func _prepare_arena() -> bool:
	if viewport != null:
		return true
	if _android_environment_pending():
		return false
	arena_preparing = false
	if ArenaCatalog.uses_forest_assets(_requested_arena()):
		arena_problem = ArenaCatalog.prepare_forest(get_tree().root.get_node("SettingsManager").get_battle_3d_forest_manifest())
		arena_preparing = arena_problem.is_empty() and not ArenaCatalog.forest_ready()
	var pool := ForestPool.get_current()
	if pool != null and pool.arena_id == _requested_arena() and not pool.ready_for_battle and not pool.failed:
		arena_preparing = true
	if arena_preparing:
		return false
	var arena_started := Time.get_ticks_usec()
	_build_world()
	arena_build_ms += (Time.get_ticks_usec() - arena_started) / 1000.0
	return viewport != null

func _screened_arena_review() -> bool:
	# Screened candidates are a local visual-QC cohort. They have exact source
	# identity and hashes, but intentionally no production grounding/motion
	# approval yet. Let a battle containing only these candidates use the chosen
	# arena for review instead of silently replacing it with the classic stage.
	# Mixed / official model battles keep the stricter calibration requirement.
	if packed.is_empty():
		return false
	for identity in packed:
		var entry: Dictionary = validated_entries.get(identity, catalog_entries.get(identity, {}))
		if not entry.get("_screened_model", false):
			return false
	return true

func _build_world() -> void:
	var screened_review := _screened_arena_review()
	if ground_offsets.size() >= packed.size() or screened_review:
		forest_pool = ForestPool.get_current()
		if forest_pool != null and forest_pool.arena_id == _requested_arena() and forest_pool.quality_preset == quality_preset and not forest_pool.discard_requested:
			forest_lease = forest_pool.acquire(self)
		if not forest_lease.is_empty():
			arena_id = _requested_arena()
			viewport = forest_lease.main.viewport
			world = forest_lease.main.world
			camera = forest_lease.main.camera
			arena_root = forest_lease.main.arena
			camera.position = _default_camera_home()
			camera.look_at(ArenaCatalog.camera_target(arena_id))
			_sync_render_size()
			render_surface.texture = viewport.get_texture()
			return
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = get_tree().root.get_node("SettingsManager").battle_presentation_mode == "2.5d"
	BattleQuality.apply_viewport(viewport, quality_preset)
	add_child(viewport)
	_sync_render_size()
	render_surface.texture = viewport.get_texture()
	world = Node3D.new()
	viewport.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR if viewport.transparent_bg else Environment.BG_COLOR
	environment.environment.background_color = Color("23364b")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.add_child(environment)
	MaterialResponse.apply_neutral_lighting(world)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	for light in world.get_children():
		if light is DirectionalLight3D:
			light.shadow_blur = 2.0/3.0
	arena_id = _requested_arena()
	if arena_id != "classic" and ground_offsets.size() < packed.size() and not screened_review:
		arena_problem = "Arena ground calibration missing or outdated; regenerate the local catalog grounding file"
		arena_id = "classic"
	elif arena_id != "classic" and screened_review:
		arena_problem = "Screened model review — placement is not arena-calibrated"
	if ArenaCatalog.uses_forest_assets(arena_id):
		arena_problem = ArenaCatalog.prepare_forest(get_tree().root.get_node("SettingsManager").get_battle_3d_forest_manifest())
		if not arena_problem.is_empty():
			arena_id = "classic"
	camera = Camera3D.new()
	world.add_child(camera)
	camera.current = true
	arena_root = ArenaCatalog.build(arena_id, world, camera, quality_preset)
	if arena_root != null:
		world.add_child(arena_root)
	elif not viewport.transparent_bg:
		_build_classic_ground()
	camera.position = _default_camera_home()
	BattleQuality.apply_lights(world, quality_preset)
	camera.fov = ArenaCatalog.CAMERA_FOV
	camera.look_at(ArenaCatalog.camera_target(arena_id))
	camera.current = true

func _build_classic_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	_mesh(plane, Vector3(0, -0.1, 0), Color("405651"))
	for i in _slot_count():
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 2.3
		cylinder.bottom_radius = 2.4
		cylinder.height = 0.1
		_mesh(cylinder, _position(i) - Vector3(0, 0.05, 0), Color("879b8a"))

func _position(index: int) -> Vector3:
	if _is_hybrid_presentation() and is_instance_valid(camera) and is_instance_valid(viewport) and platforms.size() >= 2:
		# Hybrid terrain is screen art. Project its visible landing surface back
		# onto the model floor rather than using the full arena's fixed spawns.
		var local_point := get_global_transform().affine_inverse() * _hybrid_platform_anchor(index)
		var pixel := local_point * Vector2(viewport.size) / size.max(Vector2.ONE)
		var point: Variant = Plane(Vector3.UP, 0.0).intersects_ray(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))
		if point is Vector3:
			return point
	var point := ArenaCatalog.spawn(index % 2) + ArenaCatalog.battle_origin(arena_id)
	if double_mode:
		# Align each team's row with the home camera. World X alone projects at
		# different screen heights because that camera views the arena obliquely.
		var view := ArenaCatalog.camera_home(arena_id) - ArenaCatalog.camera_target(arena_id)
		view.y = 0.0
		view = view.normalized()
		var right := Vector3(view.z, 0.0, -view.x)
		var team_side := 1.0 if index % 2 == 0 else -1.0
		var lane_side := -1.0 if index < 2 else 1.0
		point = ArenaCatalog.battle_origin(arena_id) + view * team_side * 2.7 + right * lane_side * 2.25
	if is_instance_valid(arena_root):
		point.y = float(arena_root.get_meta("surface_height",0.0))
	return point


func _is_hybrid_presentation() -> bool:
	return is_inside_tree() and get_tree().root.get_node("SettingsManager").battle_presentation_mode == "2.5d"


func _hybrid_platform_anchor(index: int) -> Vector2:
	var image: TextureRect = platforms[index % 2].get_node("PlatformImage")
	# The shared platform images have transparent space above their ellipse;
	# its surface is at 65% of the source image height, not the control center.
	var surface := Vector2(0.5, 0.65)
	if double_mode:
		surface.x = 0.32 if index < 2 else 0.68
	var dimensions := image.size
	if image.texture != null and image.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED:
		var texture_size := image.texture.get_size()
		var ratio := dimensions / texture_size.max(Vector2.ONE)
		var drawn_size := texture_size * maxf(ratio.x, ratio.y)
		return image.get_global_transform() * ((dimensions - drawn_size) * 0.5 + drawn_size * surface)
	return image.get_global_transform() * (dimensions * surface)

func build_response_arena(response_world: Node3D, response_camera: Camera3D) -> Node3D:
	return ArenaCatalog.build(arena_id, response_world, response_camera, quality_preset, true)

func _mesh(shape: Mesh, point: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.position = point
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	node.material_override = material
	world.add_child(node)

func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var player := _find_player(child)
		if player != null:
			return player
	return null

func _load_catalog(path: String, preserve_actors := false) -> void:
	var catalog_started := Time.get_ticks_usec()
	_cancel_load()
	loaded_path = path
	pending_entries.clear()
	import_times_ms.clear()
	model_cache_hits = 0
	download_verified_files.clear()
	verified_model_cache_hits = 0
	verified_pair_handoff_hits = 0
	catalog_read_ms = 0.0
	model_validation_ms = 0.0
	catalog_entries.clear()
	catalog_calibration.clear()
	validated_entries.clear()
	failed_models.clear()
	catalog_problem = "Invalid 3D catalog; choose a compatible installed model catalog in Settings"
	reason = catalog_problem
	if not preserve_actors:
		entries.clear()
		packed.clear()
		_clear_actors()
	if path.strip_edges().is_empty():
		catalog_problem = "No 3D catalog selected — choose a local model catalog in Settings"
		reason = catalog_problem
		return
	if not FileAccess.file_exists(path):
		catalog_problem = "Selected 3D catalog not found — choose it again in Settings"
		reason = catalog_problem
		return
	var prepared_path := path + ".runtime.json" if FileAccess.file_exists(path + ".runtime.json") else path
	if not preserve_actors:
		ground_offsets.clear()
		placements.clear()
		motion_clips.clear()
		visual_bounds.clear()
	if FileAccess.file_exists(prepared_path+".grounding.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(prepared_path+".grounding.json"))
		if parsed is Dictionary and parsed.get("schema",0)==1 and parsed.get("entries") is Dictionary:
			catalog_calibration = parsed.entries
	var file := FileAccess.open(prepared_path, FileAccess.READ)
	if file == null or file.get_length() > 8 * 1024 * 1024:
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	var portable_pack := data is Dictionary
	if portable_pack:
		data = ReviewedModels.pack_entries(data, prepared_path.get_base_dir())
	data = preload("res://scripts/services/model_pair_pilot.gd").expand_entries(data)
	if not data is Array:
		return
	var seen := {}
	for raw in data:
		if not raw is Dictionary:
			continue
		var entry: Dictionary = raw.duplicate(true)
		for internal_key in ["_verified_runtime_hash", "_source_bytes", "_cache_source_bytes", "_resource_cache_key", "_reviewed_model", "_screened_model", "_pair_asset"]:
			entry.erase(internal_key) # Local catalogs cannot forge loader/cache state.
		var identity := ReviewedModels.entry_key(entry)
		if not _catalog_species_allowed(identity):
			continue
		if seen.has(identity):
			catalog_entries.erase(identity) # Ambiguous variants fail closed.
			continue
		seen[identity] = true
		entry.species = identity
		var reviewed := ReviewedModels.resolve(identity, str(entry.get("runtime_sha256", "")))
		if not reviewed.is_empty():
			entry.placement = reviewed.placement
			entry.action_timing = reviewed.action_timing
			entry.attack_family_actions = reviewed.get("attack_family_actions", {})
			if ReviewedModels.is_screened(identity, str(entry.get("runtime_sha256", ""))):
				entry["_screened_model"] = true
			else:
				entry["_reviewed_model"] = true
		elif identity not in SUPPORTED:
			continue # Only the two legacy normal controls retain compatibility.
		var model_path := str(entry.get("runtime_path", ""))
		var timing: Variant = entry.get("action_timing", {})
		var pair := preload("res://scripts/services/model_pair_pilot.gd").entry_asset(entry)
		if entry.has("pair_asset") and pair.is_empty():
			continue
		if not pair.is_empty():
			entry["_pair_asset"] = pair
		if entry.get("runtime_schema", 0) != 1 or not timing is Dictionary or not model_path.ends_with(".scn") or (pair.is_empty() and not FileAccess.file_exists(model_path)):
			continue
		var model_file := FileAccess.open(model_path if pair.is_empty() else str(entry.pack_path), FileAccess.READ)
		if model_file == null or model_file.get_length() > (134217728 if pair.is_empty() else 536870912):
			continue
		if portable_pack and model_file.get_length() != int(entry.bytes):
			continue
		var valid := true
		for action in ["idle", "physical_attack", "special_attack", "damage", "sleep", "faint_start"]:
			var spec: Variant = timing.get(action, {})
			if not spec is Dictionary or float(spec.get("frames", 0)) <= 0 or float(spec.get("speed", 0)) <= 0:
				valid = false
		if not valid:
			continue
		if not catalog_entries.has(entry.species):
			catalog_entries[entry.species] = entry.duplicate(true)
	ReviewedModels.add_alias_entries(catalog_entries)
	catalog_read_ms = (Time.get_ticks_usec() - catalog_started) / 1000.0
	if not catalog_entries.is_empty():
		catalog_problem = ""
		reason = "Preparing local 3D models…"
		_queue_needed_models()
	else:
		catalog_problem = "Catalog has no valid reviewed 3D models"
		reason = catalog_problem

func _anticipated_form_keys() -> Array[String]:
	# Prepare all public possible forms of the visible combatants, including
	# Megas, without relying on hidden enemy items or waiting for a form event.
	var result: Array[String] = []
	for index in _slot_count():
		var identity := ReviewedModels.key(combatants[index].species, combatants[index].shiny)
		for key in preload("res://scripts/battle/battle_ui/model_form_dependencies.gd").anticipated(identity):
			if key not in result:
				result.append(key)
	return result

func _needed_species() -> Array[String]:
	var needed: Array[String] = []
	if _preview_wants_3d():
		return needed if _preview_blocked() else _preview_keys()
	if _is_hybrid_presentation():
		for platform in platforms:
			if platform.hazards.visible or platform.player_screens.visible or platform.enemy_screens.visible:
				return []
	for index in _slot_count():
		var box: Node = boxes[index] if index < boxes.size() else null
		if box != null and box.double_container.visible and not double_mode:
			return []
		var double: bool = double_mode
		var substitute: bool = box != null and box.substitute_active
		var species: String = combatants[index].species
		if species.is_empty() and not substitute:
			continue
		if not _supports_combatant(species, combatants[index].shiny, double, substitute):
			return [] # Pair fallback must not import unused art.
		var key := _combatant_key(index)
		if key not in needed:
			needed.append(key)
	for key in _anticipated_form_keys():
		if key not in needed:
			needed.append(key)
	for key in staged_mega_species:
		if key != "" and key not in needed:
			needed.append(key)
	for key in staged_switch_species:
		if key != "" and key not in needed:
			needed.append(key)
	return needed

func _actors_resolved() -> bool:
	if not active:
		return true # The process loop has resolved a fallback.
	if _preview_wants_3d():
		return is_instance_valid(preview_visual) and preview_visual.slots.size() == preview_teams[0].size() + preview_teams[1].size()
	for index in _slot_count():
		if identities[index] != _combatant_key(index):
			return false
	return true

func _active_models_pending() -> bool:
	for index in _slot_count():
		var key := _combatant_key(index)
		if not key.is_empty() and not packed.has(key):
			return true
	return false

func _queue_needed_models() -> void:
	if preparation_cancelled or preparation_failed:
		return
	if is_inside_tree() and get_tree().root.get_node("SettingsManager").battle_presentation_mode not in ["2.5d", "3d"]:
		return
	var needed := _needed_species()
	pending_entries = pending_entries.filter(func(entry): return entry.species in needed)
	for species in needed:
		if packed.has(species) or failed_models.has(species) or not catalog_entries.has(species):
			continue
		if loading_entry.get("species", "") == species or pending_entries.any(func(entry): return entry.species == species):
			continue
		# A catalog is a battle-local resource snapshot, just like packed actors.
		# Revalidate on catalog reload/new battle, not on every switch back.
		if validated_entries.has(species):
			pending_entries.append(validated_entries[species].duplicate(true))
			continue
		pending_entries.append(catalog_entries[species].duplicate(true))

func _finish_validation(entry: Dictionary, check: IntegrityRead) -> bool:
	var species: String = entry.species
	if entry.has("pair_asset"):
		var pair := preload("res://scripts/services/model_pair_pilot.gd").entry_asset(entry)
		if pair.is_empty() or not preload("res://scripts/services/model_pair_pack.gd").mount_checked(str(entry.pack_path), pair, check.pair_check).is_empty():
			failed_models[species] = true
			catalog_problem = "Shared 3D model pack failed verification: " + species
			return false
	var reviewed := ReviewedModels.resolve(species, check.digest)
	if (entry.get("_reviewed_model", false) or entry.get("_screened_model", false)) and reviewed.is_empty():
		failed_models[species] = true
		catalog_problem = ("Screened" if entry.get("_screened_model", false) else "Reviewed") + " 3D model hash mismatch: " + species
		return false
	if not reviewed.is_empty():
		entry.placement = reviewed.placement
		entry.action_timing = reviewed.action_timing
	var calibration: Dictionary = reviewed.get("grounding", catalog_calibration.get(species, {})) if not reviewed.is_empty() else catalog_calibration.get(species, {})
	var placement := ModelPlacement.resolve(entry, calibration, check.digest)
	model_validation_ms += check.elapsed_ms
	if check.digest.is_empty() or check.bytes > 134217728 or placement.is_empty():
		failed_models[species] = true
		return false
	placements[species] = placement
	ground_offsets.erase(species)
	if placement.calibrated:
		ground_offsets[species] = placement
	var motion: Dictionary = reviewed.get("motion", _motion_profile(species)) if not reviewed.is_empty() else _motion_profile(species)
	motion_clips[species] = MotionPlacement.resolve(motion, placement, check.digest, entry.action_timing)
	if not reviewed.is_empty() and reviewed.get("bounds") is Dictionary:
		visual_bounds[species] = reviewed.bounds
	entry["_verified_runtime_hash"] = check.digest
	entry["_source_bytes"] = check.bytes
	entry["_cache_source_bytes"] = maxi(check.bytes, int(reviewed.get("cache_source_bytes", 0)))
	entry["_resource_cache_key"] = ModelCache.key(entry.runtime_path, check.digest, entry.action_timing) if ResourceLoader.get_dependencies(entry.runtime_path).is_empty() else ""
	if entry.has("_pair_asset"):
		var pair: Dictionary = entry._pair_asset
		entry["_cache_source_bytes"] = maxi(int(entry._cache_source_bytes), preload("res://scripts/services/model_pair_pack.gd").budget(pair, str(entry.variant)))
		entry["_resource_cache_key"] = ModelCache.key(entry.runtime_path, check.digest, entry.action_timing, str(pair.sha256) + ":" + str(pair.pair_manifest.resource_root))
	validated_entries[species] = entry.duplicate(true)
	return true

func _prune_models() -> void:
	# Active and retiring actors own their resources independently. Keep only
	# current demand in this presenter; the bounded shared LRU owns warm reuse.
	var needed := _needed_species()
	for species in packed.keys():
		if species not in needed:
			packed.erase(species)
			entries.erase(species)

func _import_next_model() -> void:
	if loading_path.is_empty():
		if loading_entry.is_empty():
			if pending_entries.is_empty():
				return
			loading_entry = pending_entries.pop_front()
		# The current entry's downloader supplies a full inspected pair receipt.
		# Avoid starting a duplicate disk read while that handoff is in flight.
		if loading_entry.has("pair_asset") and is_instance_valid(model_downloader) and integrity_read == null:
			return
		if not loading_entry.has("_verified_runtime_hash"):
			_reuse_checked_pair(loading_entry)
		if not loading_entry.has("_verified_runtime_hash"):
			_reuse_checked_resource(loading_entry)
		if not loading_entry.has("_verified_runtime_hash"):
			if integrity_read == null:
				integrity_read = IntegrityRead.new()
				integrity_read.start_model(loading_entry)
				return
			if not integrity_read.ready():
				return
			var valid := _finish_validation(loading_entry, integrity_read)
			integrity_read = null
			if not valid:
				loading_entry.clear()
				return
		var cache_key := str(loading_entry.get("_resource_cache_key", ""))
		var cached: PackedScene = ModelCache.borrow_verified(cache_key) if not cache_key.is_empty() else null
		if cached != null:
			packed[loading_entry.species] = cached
			entries[loading_entry.species] = loading_entry.duplicate(true)
			import_times_ms[loading_entry.species] = 0.0
			model_cache_hits += 1
			loading_entry.clear()
			return
		loading_path = loading_entry.runtime_path
		loading_started = Time.get_ticks_usec()
		if ResourceLoader.load_threaded_request(loading_path, "PackedScene", false, ResourceLoader.CACHE_MODE_IGNORE) != OK:
			failed_models[loading_entry.species] = true
			catalog_problem = "Could not load prepared 3D model: " + str(loading_entry.species)
			loading_path = ""
			loading_entry.clear()
		return
	var status := ResourceLoader.THREAD_LOAD_LOADED if loading_scene != null else ResourceLoader.load_threaded_get_status(loading_path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		if loading_scene == null:
			loading_scene = ResourceLoader.load_threaded_get(loading_path) as PackedScene
		var scene := loading_scene
		if scene == null:
			failed_models[loading_entry.species] = true
			catalog_problem = "Invalid prepared 3D scene: " + str(loading_entry.species)
		else:
			if integrity_read == null:
				integrity_read = IntegrityRead.new()
				integrity_read.start_model(loading_entry)
				return
			if not integrity_read.ready():
				return
			var digest := integrity_read.digest
			integrity_read = null
			if digest != str(loading_entry.get("_verified_runtime_hash", "")):
				failed_models[loading_entry.species] = true
				catalog_problem = "Prepared 3D model changed during loading; select the catalog again"
				loading_path = ""
				loading_entry.clear()
				loading_scene = null
				return
			packed[loading_entry.species] = scene
			entries[loading_entry.species] = loading_entry.duplicate(true)
			import_times_ms[loading_entry.species] = (Time.get_ticks_usec() - loading_started) / 1000.0
			var cache_key := str(loading_entry.get("_resource_cache_key", ""))
			if not cache_key.is_empty():
				ModelCache.retain(cache_key, scene, int(loading_entry._cache_source_bytes))
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		failed_models[loading_entry.species] = true
		catalog_problem = "Could not load prepared 3D model: " + str(loading_entry.species)
		ResourceLoader.load_threaded_get(loading_path)
	loading_path = ""
	loading_entry.clear()
	loading_scene = null


func _reuse_checked_pair(entry: Dictionary) -> void:
	if integrity_read != null or not entry.has("pair_asset"):
		return
	var pilot := preload("res://scripts/services/model_pair_pilot.gd")
	var pair: Dictionary = pilot.entry_asset(entry)
	if pair.is_empty(): return
	var identity := ReviewedModels.canonical_identity(str(entry.species))
	var verified: Dictionary = download_verified_files.get(identity, {})
	var digest := str(verified.get("sha256", ""))
	if not (entry.get("_reviewed_model", false) or entry.get("_screened_model", false)) or ReviewedModels.resolve(identity, digest).is_empty(): return
	if digest != str(entry.runtime_sha256) or int(verified.get("bytes", 0)) != int(entry.bytes): return
	if str(verified.get("path", "")) != str(entry.runtime_path) or str(verified.get("pack_sha256", "")) != str(pair.sha256): return
	var receipt: Dictionary = verified.get("pair_check", {})
	if not str(receipt.get("error", "invalid")).is_empty() or receipt.get("manifest") != pair.pair_manifest or receipt.get("sha256") != pair.sha256 or receipt.get("path") != ProjectSettings.globalize_path(str(entry.pack_path)):
		return
	# This is the before-load check from the current downloader operation,
	# never a catalog field or a saved-session receipt. Cold imports still run
	# the full after-load integrity read; RAM reuse requires the bound LRU key.
	var check := IntegrityRead.new()
	check.digest = digest
	check.bytes = int(verified.bytes)
	check.pair_check = receipt
	entry["_pair_asset"] = pair
	if _finish_validation(entry, check):
		verified_pair_handoff_hits += 1
		if ModelCache.fetch(str(entry.get("_resource_cache_key", ""))) != null:
			verified_model_cache_hits += 1

func _reuse_checked_resource(entry: Dictionary) -> void:
	# The downloader just checked the entire file. Only an already admitted,
	# hash-bound RAM scene can reuse that result; cold loads still recheck disk
	# before and after loading, including changes made during the load.
	if integrity_read != null or entry.has("pair_asset"):
		return # Finish any read that was already started before the handoff.
	var identity := ReviewedModels.canonical_identity(str(entry.species))
	var verified: Dictionary = download_verified_files.get(identity, {})
	var digest := str(verified.get("sha256", ""))
	var reviewed := ReviewedModels.resolve(identity, digest)
	if reviewed.is_empty() or not entry.get("_reviewed_model", false):
		return
	if digest != str(entry.get("runtime_sha256", "")) or int(verified.get("bytes", 0)) != int(entry.get("bytes", -1)):
		return
	if ProjectSettings.globalize_path(str(verified.get("path", ""))) != ProjectSettings.globalize_path(str(entry.runtime_path)):
		return
	var key := ModelCache.key(entry.runtime_path, digest, reviewed.action_timing)
	if ModelCache.fetch(key) == null:
		return
	var check := IntegrityRead.new()
	check.digest = digest
	check.bytes = int(verified.bytes)
	if _finish_validation(entry, check):
		verified_model_cache_hits += 1

func _clear_actors() -> void:
	_clear_preview_visual()
	fallback_effect_bounds.clear()
	_clear_substitute_models()
	_clear_status_effects()
	_cancel_common_effects()
	_clear_coop_target_highlight()
	for i in 4:
		staged_mega_species[i] = ""
		_clear_switch_preparation(i)
		if is_instance_valid(mega_effects[i]):
			mega_effects[i].cancel()
		mega_effects[i] = null
		action_generation[i] += 1
		if is_instance_valid(actors[i]):
			actors[i].queue_free()
		actors[i] = null
		players[i] = null
		identities[i] = ""

func _hidden_on_android() -> bool:
	return OS.has_feature("android") and not warming_render and not entry_arena_requested and not is_visible_in_tree()

func _set_active(value: bool) -> void:
	if value:
		last_fallback_reason = ""
	elif not preparation_cancelled and not _models_pending() and not is_instance_valid(model_downloader):
		var terminal := preparation_failed or reason.begins_with("Unsupported") or reason.begins_with("Prepared") or (not preview_problem.is_empty() and reason == preview_problem)
		if terminal and reason != last_fallback_reason:
			last_fallback_reason = reason
			print("BATTLE_3D_FALLBACK phase=", "team_preview" if preview_enabled else "battle", " reason=", reason)
	if active and not value:
		android_move_warmup.clear()
		_clear_substitute_models()
		_clear_status_effects()
		_cancel_common_effects()
		_clear_coop_target_highlight()
		camera_phase = 0.0
		for i in 4:
			staged_mega_species[i] = ""
			_clear_switch_preparation(i)
			if is_instance_valid(mega_effects[i]):
				mega_effects[i].cancel()
			mega_effects[i] = null
			_stop_transition(i)
			action_generation[i] += 1
			if is_instance_valid(players[i]):
				players[i].stop()
				resting[i] = true
				current_actions[i] = "idle"
	var ownership_changed := active != value
	active = value
	_sync_weather()
	_sync_field_effects()
	_sync_side_conditions()
	_sync_preview_layers()
	if is_instance_valid(preview_visual):
		if not _preview_wants_3d(): _clear_preview_visual()
		else: preview_visual.set_presentation_visible(value)
	visible = value or (entry_arena_requested and entry_arena_visible and viewport != null)
	if viewport != null:
		var draw_stage := visible and not _hidden_on_android()
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if draw_stage else SubViewport.UPDATE_DISABLED
	for i in boxes.size():
		if ownership_changed:
			boxes[i].presentation_anchor = _anchor.bind(i) if value else Callable()
			boxes[i].presentation_visual_rect = _visual_rect.bind(i) if value else Callable()
		boxes[i].set_model_sprites_hidden(value or entry_arena_requested)
	var hidden: Array = []
	if value or entry_arena_requested:
		if get_tree().root.get_node("SettingsManager").battle_presentation_mode == "3d":
			for platform in platforms:
				hidden.append(platform.get_node("PlatformImage"))
				for node_name in ["Hazards", "PlayerScreens", "EnemyScreens"]:
					hidden.append_array(platform.get_node(node_name).get_children())
		for box in boxes:
			if is_instance_valid(box.dratini_poc_shadow):
				hidden.append(box.dratini_poc_shadow)
	# Restore art whose ownership changed, including native -> hybrid mode.
	for node in saved_colors.keys():
		if node not in hidden:
			if is_instance_valid(node): node.self_modulate = saved_colors[node]
			saved_colors.erase(node)
	for node in hidden:
		if not saved_colors.has(node): saved_colors[node] = node.self_modulate
		node.self_modulate.a = 0.0

func _sync_render_size() -> void:
	if viewport == null:
		return
	# Include both the battlefield/UI scale and the window's stretch transform.
	# The texture's raster size is independent of the HUD's design coordinates.
	# CanvasItem's screen transform omits Window's content stretch here. Apply
	# the viewport's final transform explicitly so a 720p window renders 720p,
	# rather than the 1080p UI design canvas (and HiDPI output stays sharp).
	var screen := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var target := Vector2i(maxi(2, ceili(size.x * screen.x.length())), maxi(2, ceili(size.y * screen.y.length())))
	target = ModelPlatform.render_dimensions(target, OS.has_feature("android"), quality_preset)
	if OS.has_feature("android"):
		var settings := get_tree().root.get_node("SettingsManager")
		if settings.android_reduce_raster:
			target = preload("res://scripts/services/android_session_policy.gd").reduced_size(target, settings.android_raster_scale)
		if settings.android_force_low:
			target = ModelPlatform.render_dimensions(target, true, "low")
	if viewport.size != target:
		viewport.size = target
		if OS.has_feature("android") and OS.is_debug_build():
			print("ANDROID_3D_RENDER_SIZE ", target)

func _project_to_ui(point: Vector3) -> Vector2:
	var local_point := camera.unproject_position(point) * size / Vector2(viewport.size)
	return get_global_transform() * local_point

func _anchor(body: bool, index: int) -> Vector2:
	if actors[index] == null:
		return Vector2.ZERO
	var doll: Node3D = substitute_models[index]
	if body and is_instance_valid(doll) and doll.visible:
		return _project_to_ui(doll.body.global_transform * doll.visual_bounds.get_center())
	var point: Vector3 = actors[index].position + Vector3(0,1.2,0) if body else _position(index)
	return _project_to_ui(point)

func _visual_rect(index: int) -> Rect2:
	# Substitute owns the visible model while the Pokémon is hidden. Its projected
	# bounds keep the HP HUD and hover/effect anchors attached to the battlefield.
	var doll: Node3D = substitute_models[index]
	if is_instance_valid(doll) and doll.visible:
		var home: Transform3D = move_contacts[index].get("hud_sub_transform", doll.body.global_transform)
		return _project_visual_bounds(doll.visual_bounds, home)
	if actors[index] == null or not actors[index].visible:
		return Rect2()
	var home: Transform3D = move_contacts[index].get("hud_transform", actors[index].global_transform)
	var data: Dictionary = visual_bounds.get(identities[index], {}).get(current_actions[index], {})
	if not data.is_empty():
		var box := AABB(Vector3(data.min[0], data.min[1], data.min[2]), Vector3(data.size[0], data.size[1], data.size[2]))
		return _project_visual_bounds(box, home)
	if _is_hybrid_presentation():
		# Older approved models lack sampled bounds. Reuse the posed envelope
		# already cached for effects instead of placing their HUD 3 metres up.
		_effect_bounds(index)
		var box: AABB = fallback_effect_bounds.get(identities[index], AABB())
		if box.has_volume():
			return _project_visual_bounds(box, home)
	# Conservative presentation bounds; source skeletal mesh AABBs include rest pose.
	var bottom := _anchor(false, index)
	var top := _project_to_ui(actors[index].position - contact_offsets[index] + Vector3(0, 3, 0))
	var extent := absf(bottom.y - top.y)
	return Rect2(Vector2(bottom.x - extent * 0.7, top.y), Vector2(extent * 1.4, extent))

func _project_visual_bounds(box: AABB, placement: Transform3D) -> Rect2:
	var rect := Rect2()
	for corner in 8:
		var point := _project_to_ui(placement * box.get_endpoint(corner))
		rect = Rect2(point, Vector2.ZERO) if corner == 0 else rect.expand(point)
	return rect

func actor_visual_rect(ident: String) -> Rect2:
	return _visual_rect(actor_index(ident)) if handles(ident) else Rect2()

func actor_anchor(ident: String) -> Vector2:
	return _anchor(true, actor_index(ident)) if handles(ident) else Vector2.ZERO

func _action(action: String, index: int, max_seconds := 0.0, duration_override := 0.0) -> void:
	if not active or players[index] == null:
		return
	if lifecycle[index] == "fainted" and action != "faint_loop":
		return
	var forced := action == "reset"
	if forced:
		resting[index] = true
		action = restoring[index]
	if action in ["idle", "sleep"]:
		var changed: bool = forced or restoring[index] != action
		restoring[index] = action
		if not resting[index]:
			return
		if not changed and players[index].current_animation in ["idle", "sleep", "faint_start", "faint_loop"]:
			return
	var mapped := ActionMap.resolve(action, players[index].get_animation_list(), entries[identities[index]].action_timing)
	if mapped.is_empty():
		return # Keep the current pose; never fall back to a sprite effect.
	action = mapped.action
	action_generation[index] += 1
	current_actions[index] = action
	var animation: Animation = players[index].get_animation(mapped.clip)
	animation.length = mapped.duration
	animation.loop_mode = Animation.LOOP_LINEAR if mapped.loop else Animation.LOOP_NONE
	players[index].speed_scale = playback_speed
	var clip_speed: float = mapped.speed * ActionMap.presentation_speed(action, mapped.duration / mapped.speed)
	if max_seconds > 0.0: clip_speed = maxf(clip_speed, mapped.duration / max_seconds)
	if duration_override > 0.0 and not mapped.loop: clip_speed = mapped.duration / duration_override
	players[index].play(mapped.clip, -1, clip_speed)
	resting[index] = action in ["idle", "sleep", "faint_start", "faint_loop"]

func _hybrid_size_limit() -> float:
	# One shared magnification preserves relative model sizes. Fit idle envelopes
	# so giant bodies do not fill the field, and attacks never pump the camera.
	var limit := 1.0
	for index in _slot_count():
		var identity := _combatant_key(index)
		if not placements.has(identity):
			continue
		var data: Dictionary = visual_bounds.get(identity, {}).get("idle", {})
		var box := AABB()
		if not data.is_empty():
			box = AABB(Vector3(data.min[0], data.min[1], data.min[2]), Vector3(data.size[0], data.size[1], data.size[2]))
		elif fallback_effect_bounds.has(identity):
			box = fallback_effect_bounds[identity]
		if not box.has_volume():
			continue
		var direction := _position(index + 1 if index % 2 == 0 else index - 1) - _position(index)
		var yaw := atan2(direction.x, direction.z) + deg_to_rad(float(placements[identity].yaw_degrees))
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * float(placements[identity].scale))
		var rect := Rect2()
		for corner in 8:
			var point := camera.unproject_position(basis * box.get_endpoint(corner))
			rect = Rect2(point, Vector2.ZERO) if corner == 0 else rect.expand(point)
		var available := Vector2(viewport.size) * (Vector2(0.24, 0.30) if double_mode else Vector2(0.40, 0.40))
		limit = maxf(limit, maxf(rect.size.x / maxf(available.x, 1.0), rect.size.y / maxf(available.y, 1.0)))
	return limit

func _default_camera_home() -> Vector3:
	var home := ArenaCatalog.camera_home(arena_id)
	if double_mode or _is_hybrid_presentation(): return home
	# A three-quarter single view, relative to each arena's own translated target.
	# User orbit stays an offset from this home, so reset restores the same framing.
	var target := ArenaCatalog.camera_target(arena_id)
	return target + (home-target).rotated(Vector3.UP,SINGLE_CAMERA_YAW)

func _update_broadcast_camera(delta: float, motion: bool) -> void:
	var action_zoom := 0.0
	var action_pan := 0.0
	if motion:
		for index in _slot_count():
			if lifecycle[index] in ["send_out", "recall"] or current_actions[index] == "faint_start":
				action_pan = -0.035 if index % 2 == 0 else 0.035
				action_zoom = 0.03
				break
			if "attack" in current_actions[index]:
				action_zoom = 0.04
	var blend := 1.0 - exp(-delta * 6.0) if motion else 1.0
	broadcast_zoom = lerpf(broadcast_zoom, action_zoom, blend)
	broadcast_pan = lerpf(broadcast_pan, action_pan, blend)
	var axis := _position(1) - _position(0)
	axis.y = 0.0
	var yaw := user_camera_yaw - camera_yaw_default()
	var pitch := deg_to_rad(25.0) + user_camera_pitch - camera_pitch_default()
	var back := axis.normalized().cross(Vector3.UP).rotated(Vector3.UP, yaw)
	var offset := back.rotated(back.cross(Vector3.UP), clampf(pitch, 0.04, 1.4))
	var points := OverviewCamera.resting_points(self)
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var focus := bounds.get_center() + axis * broadcast_pan
	var safe := OverviewCamera.safe_rect(self)
	safe.position.x = 0.15
	safe.size.x = 0.70
	camera.fov = 43.0
	var overview := OverviewCamera.fit(camera, points, focus, offset, safe)
	var centers: Array[Vector3] = []
	for index in _slot_count():
		centers.append(_position(index) + Vector3.UP * 1.2)
	var zoom := BROADCAST_DISTANCE_FACTOR * user_camera_zoom / camera_zoom_default()
	camera.transform = OverviewCamera.zoom_overview(camera, overview, focus, zoom * (1.0 - broadcast_zoom), centers)


func _update_camera(delta: float) -> void:
	var settings := get_tree().root.get_node("SettingsManager")
	var broadcast: bool = spectator_broadcast and settings.battle_presentation_mode == "3d" and not _preview_wants_3d()
	if not broadcast and pre_broadcast_fov > 0.0:
		camera.fov = pre_broadcast_fov
		pre_broadcast_fov = 0.0
		broadcast_zoom = 0.0
		broadcast_pan = 0.0
	if broadcast:
		if pre_broadcast_fov == 0.0:
			pre_broadcast_fov = camera.fov
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		var motion: bool = settings.android_3d_move_camera if uses_android_camera() else settings.battle_3d_camera_motion
		_update_broadcast_camera(delta, motion)
		move_atmosphere.apply(self)
		return
	if settings.battle_presentation_mode == "2.5d":
		move_atmosphere.suspend()
		# A flat background cannot follow orbit/zoom or perspective depth changes.
		# Keep a shallow, centered view and equal model scale on both platforms.
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 6.5
		camera.position = Vector3(0, 5.5, 16)
		camera.look_at(Vector3(0, 1.3, 0))
		camera.size *= _hybrid_size_limit()
		return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	var all_resting := true
	var any_actor_shown := false
	var focus_reframe_safe := true
	for index in _slot_count():
		any_actor_shown = any_actor_shown or actor_shown[index]
		all_resting = all_resting and resting[index] and current_actions[index] in ["idle", "sleep"] and lifecycle[index] in ["idle", "empty", "hidden"]
		focus_reframe_safe = focus_reframe_safe and (
			lifecycle[index] in ["empty", "hidden", "fainted"]
			or (resting[index] and current_actions[index] in ["idle", "sleep"])
		)
	var idle_motion: bool = settings.android_3d_idle_camera_motion if uses_android_camera() else settings.battle_3d_camera_motion
	if not idle_motion:
		camera_phase = 0.0
		camera.position = _default_camera_home()
	else:
		# Small arc, never crosses the combat axis; both actors remain in frame.
		# Hold framing during actions: existing 2D effects capture screen anchors.
		var ready_to_drift := all_resting
		if uses_android_camera():
			# Start from the chosen opening angle; roster/loading stay still.
			ready_to_drift = (
				ready_to_drift and active and any_actor_shown and not preview_enabled
				and not entry_arena_requested and not arena_preparing and not warming_render
				and not is_instance_valid(model_downloader) and not _models_pending()
			)
		if ready_to_drift:
			camera_phase += delta * 0.22
		var origin := ArenaCatalog.battle_origin(arena_id)
		camera.position = origin + (_default_camera_home() - origin).rotated(Vector3.UP, sin(camera_phase) * 0.10)
	var target := ArenaCatalog.camera_target(arena_id)
	var offset := camera.position - target
	if _preview_wants_3d():
		target.y = _position(0).y + 1.0
		offset.y = maxf(offset.y * 1.8, 7.5)
	else:
		# Aim at the combatants instead of the stadium's upper stands. A steeper
		# overview exposes the floor and leaves the foreground Pokémon above HUD.
		target.y = _position(0).y + 1.2
		offset.y = maxf(offset.y, Vector2(offset.x, offset.z).length() * 0.38)
		offset *= 0.84
	var focus_ready: bool = (
		coop_camera_focus_enabled
		and coop_camera_focus_index >= 0
		and handles("p%d" % (coop_camera_focus_index + 1))
		and actor_shown[coop_camera_focus_index]
		and lifecycle[coop_camera_focus_index] != "fainted"
	)
	if focus_reframe_safe:
		coop_camera_focus_weight = move_toward(coop_camera_focus_weight, 1.0 if focus_ready else 0.0, delta * 1.8)
	var focus_mix := smoothstep(0.0, 1.0, coop_camera_focus_weight)
	if coop_camera_focus_index >= 0 and focus_mix > 0.0:
		# Keep the partner and both opponents visible while giving the local
		# Trainer a closer, over-the-shoulder view during their decision.
		target = target.lerp(_position(coop_camera_focus_index) + Vector3(0, 1.2, 0), focus_mix * 0.35)
	# Keep the roster's neutral view independent of the chosen battle defaults.
	var yaw := user_camera_yaw - (camera_yaw_default() if _preview_wants_3d() else 0.0)
	var pitch := user_camera_pitch - (camera_pitch_default() if _preview_wants_3d() else 0.0)
	offset = offset.rotated(Vector3.UP,yaw)
	var right := offset.cross(Vector3.UP).normalized()
	offset = offset.rotated(right,pitch)
	# Team Preview retains its full roster view at the new close-up default.
	var overview_zoom := 1.0 if _preview_wants_3d() and uses_android_camera() else user_camera_zoom / (camera_zoom_default() if _preview_wants_3d() else 1.0)
	offset *= overview_zoom * (1.1 if _preview_wants_3d() else (1.45 if double_mode else 1.0)) * (1.0 - focus_mix * 0.13)
	camera.position = target + offset
	camera.look_at(target)
	if not _preview_wants_3d():
		var points := OverviewCamera.resting_points(self)
		if entry_arena_requested and entry_camera_points.is_empty():
			entry_camera_points = OverviewCamera.resting_points(self, _entry_camera_reference())
		if not entry_camera_points.is_empty():
			# The same reserved envelopes survive response, import and summon.
			# Touch orbit/zoom and move shots still operate on this stable overview.
			points = entry_camera_points
		var fit_offset := offset / maxf(user_camera_zoom, 0.001)
		camera.transform = OverviewCamera.fit(camera, points, target, fit_offset, OverviewCamera.safe_rect(self))
		if not entry_camera_points.is_empty():
			# The early local-lead reference is narrower than fitting both real
			# combatants. Retain the approved close-up's viewing distance.
			camera.position = target + (camera.position - target) * ENTRY_OVERVIEW_DISTANCE_FACTOR
		# Fit the resting overview first, then apply wheel/touch zoom without
		# letting conservative model envelopes undo the chosen close-up.
		var centers: Array[Vector3] = []
		for index in _slot_count(): centers.append(_position(index) + Vector3.UP * 1.2)
		var zoom := user_camera_zoom * (4.0 / 3.0 if double_mode else 1.0)
		camera.transform = OverviewCamera.zoom_overview(camera, camera.transform, target, zoom, centers)
	var move_camera_enabled: bool = settings.android_3d_move_camera if uses_android_camera() else settings.battle_3d_camera_motion
	if move_camera_enabled and active:
		move_camera.apply(self)
		if is_instance_valid(armor_break_effect):
			armor_break_effect.focus_camera(camera)
	move_atmosphere.apply(self)

func _sync_story_armor() -> bool:
	var needed: bool = story_mewtwo_armor and identities[1] == "mewtwo"
	if is_instance_valid(_story_armor):
		if needed and _story_armor.get_parent() == actors[1]:
			return true
		_story_armor.free()
		_story_armor = null
	if needed:
		if is_instance_valid(_incompatible_armor_actor) and _incompatible_armor_actor == actors[1]:
			return false
		_story_armor = preload("res://scripts/battle/battle_ui/story_mewtwo_armor.gd").attach(actors[1])
		if not _story_armor:
			_incompatible_armor_actor = actors[1]
			return false
	return true

var _idle_2d := false

func _process(delta: float) -> void:
	var settings := get_tree().root.get_node("SettingsManager")
	# After handing the stage back to 2D once, avoid clearing the model
	# cache and reapplying sprite visibility on every idle 2D frame.
	if _idle_2d and settings.battle_presentation_mode == "2d" and not active and viewport == null \
			and not entry_arena_requested and not is_instance_valid(model_downloader) and not _models_pending():
		return
	_idle_2d = false
	_sync_render_size()
	if _android_environment_pending():
		_set_active(false)
		return
	if entry_arena_requested and settings.battle_presentation_mode == "3d" and not preparation_failed and not preparation_cancelled:
		# Terrain preparation is independent of catalog/model I/O. A pooled arena
		# can already be drawing while the actual Pokémon are still downloading.
		if _prepare_arena():
			entry_arena_visible = true
			_set_active(active)
			_update_camera(delta)
	if is_instance_valid(model_downloader):
		preparation_phase = model_downloader.progress_text()
		return
	if preparation_failed or preparation_cancelled:
		entry_arena_requested = false
		entry_arena_visible = false
		_set_active(false)
		if is_instance_valid(mode_label):
			mode_label.text = "2D · " + reason
			mode_label.tooltip_text = reason
		return
	mode_label.visible = not entry_arena_requested and settings.battle_presentation_mode in ["2.5d", "3d"] and ModelPlatform.supported()
	mode_label.text = (("2.5D" if settings.battle_presentation_mode == "2.5d" else "3D") + " · " + arena_id + (" · " + arena_problem if not arena_problem.is_empty() else "")) if active else ("Preparing local 3D models…" if _models_pending() else "2D · " + reason)
	mode_label.tooltip_text = reason + (" · " + arena_problem if not arena_problem.is_empty() else "")
	if settings.battle_presentation_mode not in ["2.5d", "3d"] or not ModelPlatform.supported():
		entry_arena_requested = false
		entry_arena_visible = false
		ModelCache.clear() # Explicitly leaving 3D releases retained resources.
		_set_active(false)
		_cancel_load()
		pending_entries.clear()
		catalog_entries.clear()
		catalog_calibration.clear()
		validated_entries.clear()
		failed_models.clear()
		loaded_path = "!unloaded"
		if not packed.is_empty() or viewport != null:
			_clear_actors()
			packed.clear()
			entries.clear()
			if viewport != null:
				render_surface.texture = null
				if forest_lease.is_empty():
					viewport.queue_free()
				else:
					_release_forest()
				viewport = null
				world = null
				camera = null
		_idle_2d = settings.battle_presentation_mode == "2d"
		return
	var path: String = settings.get_battle_3d_catalog_path()
	if path.is_empty():
		path = OS.get_environment("POKEAETHER_3D_STAGE_REPORT")
	# Start independent terrain I/O alongside model loading, not after it.
	if viewport == null and ArenaCatalog.uses_forest_assets(_requested_arena()):
		arena_problem = ArenaCatalog.prepare_forest(settings.get_battle_3d_forest_manifest())
		arena_preparing = arena_problem.is_empty() and not ArenaCatalog.forest_ready()
	if path != loaded_path:
		_set_active(false)
		_load_catalog(path)
		return
	_queue_preview_download()
	if _preview_wants_3d() and _preview_blocked():
		_cancel_load()
		pending_entries.clear()
		_process_team_preview()
		_prune_models()
		return
	_queue_needed_models()
	if _models_pending():
		_import_next_model()
		# Optional forms and staged replacements must not stop the already
		# prepared actors from rendering or delay a replacement's ball throw.
		if _models_pending() and (_preview_wants_3d() or _active_models_pending()):
			return
	if _preview_wants_3d():
		_process_team_preview()
		return
	if packed.is_empty() and not catalog_problem.is_empty():
		# Empty Team Preview needs an arena, not a model catalog. Actual leads
		# still take the complete download/validation path when they are selected.
		if viewport != null and (entry_arena_visible or active) and combatants.all(func(combatant): return str(combatant.species).is_empty()):
			_set_active(true)
			return
		reason = catalog_problem
		_set_active(false)
		return
	var desired := []
	if _is_hybrid_presentation():
		for platform in platforms:
			if platform.hazards.visible or platform.player_screens.visible or platform.enemy_screens.visible:
				reason = "Hybrid field hazard/screen presentation uses 2D"
				_set_active(false)
				return
	for index in _slot_count():
		var box: Node = boxes[index] if index < boxes.size() else null
		if box != null and box.double_container.visible and not double_mode:
			reason = "Double battle has no four-slot 3D presenter"
			_set_active(false)
			return
		var double: bool = double_mode
		var substitute: bool = box != null and box.substitute_active
		var species: String = combatants[index].species
		if species.is_empty() and not substitute:
			desired.append("")
			continue
		if not _supports_combatant(species, combatants[index].shiny, double, substitute):
			reason = "Unsupported active Pokémon/form or substitute: " + species
			_set_active(false)
			for sprite_box in boxes:
				sprite_box.allow_web_sprite_upgrades(true)
			return
		var key := _combatant_key(index)
		if not packed.has(key):
			reason = "Prepared 3D model unavailable: " + species
			_set_active(false)
			return
		desired.append(key)
	# Team Preview has no active combatants yet. Build and warm the empty
	# arena anyway so the loading cover can release the lead-selection UI.
	# Empty actor slots are cleared below; no placeholder Pokémon are needed.
	if viewport == null:
		if not _prepare_arena():
			reason = "Preparing arena assets…"
			return
	_set_active(true)
	_update_camera(delta)
	reason = "Experimental 3D active"
	for i in _slot_count():
		if desired[i].is_empty():
			_clear_move_dodge(i)
			_clear_move_contact(i)
			move_command_holds[i] = false
			action_generation[i] += 1
			if is_instance_valid(actors[i]):
				actors[i].queue_free()
			actors[i] = null
			players[i] = null
			identities[i] = ""
			continue
		if identities[i] != desired[i]:
			_clear_move_dodge(i)
			_clear_move_contact(i)
			move_command_holds[i] = false
			var actor_started := Time.get_ticks_usec()
			if is_instance_valid(actors[i]):
				actors[i].queue_free()
			actors[i] = packed[desired[i]].instantiate()
			motion_offsets[i] = 0.0
			world.add_child(actors[i])
			actors[i].position = _position(i)
			if ground_offsets.has(desired[i]):
				actors[i].position.y += float(ground_offsets[desired[i]].lift)
			actors[i].scale = Vector3.ONE * float(placements[desired[i]].scale)
			var opponent_index := i + 1 if i % 2 == 0 else i - 1
			var direction := _position(opponent_index) - _position(i)
			actors[i].rotation.y = atan2(direction.x, direction.z) + deg_to_rad(float(placements[desired[i]].yaw_degrees))
			players[i] = _find_player(actors[i])
			preload("res://scripts/battle/battle_ui/android_model_depth.gd").apply(actors[i])
			preload("res://scripts/battle/battle_ui/material_surface_order.gd").apply(actors[i])
			if preload("res://scripts/battle/battle_ui/android_actor_exposure.gd").supported() and preload("res://scripts/battle/arenas/arena_catalog.gd").uses_outdoor_lighting(arena_id):
				preload("res://scripts/battle/battle_ui/android_actor_exposure.gd").apply(actors[i])
			preload("res://scripts/battle/animations/reviewed_source_visibility.gd").apply(actors[i], desired[i], str(entries[desired[i]].get("_verified_runtime_hash", "")))
			preload("res://scripts/battle/animations/gliscor_flight.gd").apply(players[i], desired[i], str(entries[desired[i]].get("_verified_runtime_hash", "")))
			preload("res://scripts/battle/animations/mega_garchomp_standing.gd").apply(players[i], desired[i], str(entries[desired[i]].get("_verified_runtime_hash", "")))
			preload("res://scripts/battle/animations/charmander_breath.gd").apply(players[i], desired[i], str(entries[desired[i]].get("_verified_runtime_hash", "")))
			Skins.dress_actor(actors[i], desired[i], combatants[i].get("skin", ""))
			identities[i] = desired[i]
			resting[i] = true
			_action(restoring[i], i)
			hover_offsets[i] = ModelPlacement.hover_target(placements[desired[i]], current_actions[i], 0.0, players[i].current_animation_length)
			actor_build_ms += (Time.get_ticks_usec() - actor_started) / 1000.0
		# Keep timed battle actions running while hidden. Only pause idle loops.
		var pause_idle: bool = resting[i] and (status_conditions[i] == "frozen" or _hidden_on_android())
		players[i].speed_scale = 0.0 if move_command_holds[i] or pause_idle else playback_speed
		if resting[i] and not players[i].is_playing() and current_actions[i] not in ["faint_start", "faint_loop"]:
			_action(restoring[i], i)
		actors[i].visible = warming_render or actor_shown[i]
		actors[i].scale = Vector3.ONE * (1.0 if warming_render else actor_scale[i]) * float(placements[identities[i]].scale)
		if not resting[i] and not players[i].is_playing():
			resting[i] = true
			_action(restoring[i], i)
		var target_offset := MotionPlacement.offset(motion_clips.get(identities[i], {}), current_actions[i], players[i].current_animation_position if not players[i].current_animation.is_empty() else 0.0)
		motion_offsets[i] = MotionPlacement.advance(motion_offsets[i], target_offset, delta * playback_speed)
		var hover_target := ModelPlacement.hover_target(placements[identities[i]], current_actions[i], players[i].current_animation_position, players[i].current_animation_length)
		hover_offsets[i] = ModelPlacement.advance_hover(hover_offsets[i], hover_target, placements[identities[i]], delta * playback_speed)
		if _is_hybrid_presentation():
			# Follow responsive platform layout without changing native animation,
			# grounding, recall scale or the attack/faint motion correction.
			actors[i].position = _position(i)
			var direction: Vector3 = _position(i + 1 if i % 2 == 0 else i - 1) - actors[i].position
			actors[i].rotation.y = atan2(direction.x, direction.z) + deg_to_rad(float(placements[identities[i]].yaw_degrees)) + contact_yaws[i]
		actors[i].position = _position(i) + actor_transition_offsets[i] + dodge_offsets[i] + contact_offsets[i]
		actors[i].position.y += float(placements[identities[i]].lift) + motion_offsets[i] + hover_offsets[i]
	if (story_mewtwo_armor or is_instance_valid(_story_armor)) and not _sync_story_armor():
		reason = "Incompatible story armor rig"
		_set_active(false)
		return
	_update_move_contacts()
	_update_move_dodges()
	_sync_substitute_models()
	_sync_status_effects()
	_prune_models()

func _exit_tree() -> void:
	for index in 4:
		_stop_transition(index)
	cancel_preparation()
	_set_active(false)
	pending_entries.clear()
	packed.clear()
	entries.clear()
	_clear_actors()
	if is_instance_valid(mode_label):
		mode_label.queue_free()
	_release_forest()
