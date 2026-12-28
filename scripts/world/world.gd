extends Node2D

enum TeleportEffect { NONE, AETHERNET, WARP_PAD }

const LeagueCeremony := preload("res://scripts/world/league_ceremony.gd")
const StartupTiming := preload("res://scripts/debug/startup_timing.gd")
const BATTLE_SCENE_PATH := "res://scenes/battle/battle.tscn"
const LOGIN_SCENE_PATH := "res://scenes/interface/login_screen.tscn"
const AETHER_CLASH_TRACE_ENVIRONMENT_VARIABLE := "POKEAETHER_AETHER_CLASH_TRACE"
const BATTLE_SCENE: PackedScene = preload(BATTLE_SCENE_PATH)
const AETHER_CONFIRMATION_DIALOG_SCENE: PackedScene = preload("res://scenes/interface/aether_confirmation_dialog.tscn")
const MOBILE_CONTROLS_SCENE: PackedScene = preload("res://scenes/interface/mobile/mobile_controls.tscn")
const REMOTE_PLAYER_AVATAR_SCRIPT: Script = preload("res://scripts/world/remote_player_avatar.gd")
const AETHERNET_TELEPORT_EFFECT_SCRIPT: Script = preload("res://scripts/world/aethernet_teleport_effect.gd")
const MAP_TRANSITION_INDICATOR_SCRIPT: Script = preload("res://scripts/ui/map_transition_indicator.gd")
const OutdoorMapMaskScript := preload("res://scripts/world/outdoor_map_mask.gd")
const MapLayerResolverScript := preload("res://scripts/world/map_layer_resolver.gd")
const BattleEnvironmentResolverScript := preload("res://scripts/battle/battle_environment_resolver.gd")
const Environments := preload("res://scripts/battle/battle_environment_catalog.gd")
const TrainerBattleMusicResolverScript := preload("res://scripts/world/npcs/trainer_battle_music_resolver.gd")
const TallGrassDepthSortingScript := preload("res://scripts/world/tall_grass_depth_sorting.gd")
const AetherClashJailDepthScript := preload("res://scripts/world/aether_clash_jail_depth.gd")
const MapDepthSortingScript := preload("res://scripts/world/map_depth_sorting.gd")
const TreeLowerDepthSortingScript := preload("res://scripts/world/tree_lower_depth_sorting.gd")
const ObjectLowerDepthSortingScript := preload("res://scripts/world/object_lower_depth_sorting.gd")
const NightLightRenderingScript := preload("res://scripts/world/night_light_rendering.gd")
const SavedMapScenePathResolver := preload("res://scripts/world/saved_map_scene_path_resolver.gd")
const WildEncounterProvider := preload("res://scripts/world/map_encounter_provider.gd")
const POSITION_AUTOSAVE_INTERVAL_SECONDS := 12.0
const POSITION_PRESENCE_UPDATE_INTERVAL_SECONDS := 0.06
const POSITION_SAVE_EPSILON := 1.0
const PLAYTIME_FLUSH_INTERVAL_SECONDS := 60.0
const TILE_SIZE := 32.0
const TREE_LAYER_ROOT_NAME := "Trees"
const TALL_GRASS_VISUAL_LAYER_NAMES: Array[String] = ["TallGrassVisual", "Grass"]
# Objects may include walkable details such as stairs. Keep that mixed layer
# below the player; tall grass uses the foreground row logic instead.
const DECORATIVE_VISUAL_LAYER_NAMES: Array[String] = []
const STRUCTURE_TOP_VISUAL_LAYER_NAMES: Array[String] = [
	"StructureTopVisual",
	"StructureTop",
	"StructuresTop",
	"Structures Top",
	"Structure Top",
	"TreeTop",
	"Tree Top",
	"ObjectTop",
	"ObjectsTop",
	"Objects Top",
	"JailTop",
	"JailBarsTop",
]
const TALL_GRASS_DEPTH_ROW_META := "pao_tall_grass_depth_row"
const TALL_GRASS_DEPTH_ROWS_BUILT_META := "pao_tall_grass_depth_rows_built"
const DECORATIVE_DEPTH_ROW_META := "pao_decorative_depth_row"
const DECORATIVE_DEPTH_ROWS_BUILT_META := "pao_decorative_depth_rows_built"
const STRUCTURE_TOP_DEPTH_GROUP_META := "pao_structure_top_depth_group"
const STRUCTURE_TOP_DEPTH_GROUPS_BUILT_META := "pao_structure_top_depth_groups_built"
const FOREST_TOP_LAYER_Z_OFFSET := 3
const TREE_LAYER_Z_MIN := -4096
const TREE_LAYER_Z_MAX := 4096
const MAP_FADE_OUT_SECONDS := 0.60
const MAP_LOADING_CONTENT_FADE_OUT_SECONDS := 0.12
const MAP_SNAPSHOT_FADE_OUT_SECONDS := 0.20
const MAP_FADE_IN_SECONDS := 0.75
const MAP_TRANSITION_COVER_ALPHA := 0.80
const WILD_ENCOUNTER_MINIMUM_COVER_SECONDS := 0.46
const WILD_BATTLE_REVEAL_SECONDS := 0.20
const EV_TRAINING_MAP_ID := "kanto_viridian_city"
const EXPECTED_TRAINER_BATTLE_REJECTION_CODES: Array[String] = [
	"pokemon_level_cap_party_ineligible",
]
const WEB_BATTLE_SPRITE_PREFETCH_ALIASES := {
	"mimikyu-disguised": "mimikyu",
	"pikachu-rock-star": "pikachu-rockstar",
}

@export var initial_spawn_name := "InitialSpawn"

var is_in_battle := false
var battle_instance: Node
var classic_wild_backdrop: ColorRect
var classic_wild_tween: Tween
var battle_screen_host: Control
var prepared_wild_battle: Control
var prepared_wild_host: Control
var replay_return_callback: Callable
var coop_controls: Control
var coop_world_ready := false
var coop_finishing := false
var coop_world_reload_pending := false
var coop_trainer_outro_input_owned := false
var coop_wild_step_pending := false

func start_battle_replay(recording: Dictionary, return_callback: Callable, timings: Dictionary = {}) -> bool:
	if is_in_battle or wild_battle_resume_pending:
		return false
	if not _mount_battle_ui(false, Environments.replay_id(recording), true, timings):
		return false
	var mounted := Time.get_ticks_usec()
	# Replays have their own close path and never enter reward/forfeit handling.
	battle_instance.battle_ended.disconnect(_on_battle_ended)
	# AI Sparring replays preserve the same trainer battle atmosphere as their
	# original match instead of leaving the current map track playing.
	MusicManager.play_trainer_battle_music()
	if not battle_instance.setup_battle_replay(recording):
		MusicManager.play_overworld_music()
		_clear_battle_ui_instance()
		return false
	var configured := Time.get_ticks_usec()
	replay_return_callback = return_callback
	battle_instance.replay_closed.connect(close_battle_replay)
	is_in_battle = true
	active_battle_kind = "replay"
	active_battle_id = ""
	_lock_overworld_for_battle()
	timings.setup = configured - mounted
	timings.lock = Time.get_ticks_usec() - configured
	return true

func close_battle_replay(restore_library := true) -> void:
	if active_battle_kind != "replay":
		return
	var callback := replay_return_callback
	replay_return_callback = Callable()
	_clear_battle_ui_instance()
	is_in_battle = false
	active_battle_kind = ""
	active_battle_id = ""
	_unlock_overworld_after_battle()
	MusicManager.play_overworld_music()
	if restore_library and callback.is_valid():
		callback.call()

@onready var player: CharacterBody2D = $Player
@onready var battle_ui_host: Control = %BattleUIHost
@onready var day_night_controller: OverworldDayNightController = %DayNightController
@onready var weather_controller: OverworldWeatherController = $WeatherController
@onready var field_move_flash_light: OverworldFieldMoveFlashLight = $Player/FieldMoveFlashLight
@onready var cave_visibility_controller: OverworldCaveVisibilityController = $CaveVisibilityController
@onready var wild_encounter_transition: WildEncounterTransition = %WildEncounterTransition

var is_loading_map := false
var position_autosave_elapsed := 0.0
var position_presence_elapsed := 0.0
var playtime_elapsed := 0.0
var unflushed_playtime_seconds := 0
var is_flushing_playtime := false
var is_saving_player_position := false
var has_pending_player_position_save := false
var activity_state_save_in_progress := false
var pending_activity_state_save: Dictionary = {}
var pending_happiness_walk_steps := 0
const AUTHORIZED_TELEPORT_INPUT_LOCK_OWNER := &"authorized_teleport"
var authorized_teleport_in_progress := false
var authorized_teleport_locked_overworld := false
var authorized_teleport_apply_failed_autosave_blocked := false
var pending_teleport_effect := TeleportEffect.NONE
var aethernet_effect_phase := ""
var aethernet_effect_sequence := 0
var active_local_aethernet_effect: Node
var account_switch_in_progress := false
var current_teleport_revision := 0
var pending_remote_authorized_teleport_state: Dictionary = {}
var active_remote_authorized_teleport_command_id := ""
var completed_remote_authorized_teleport_commands: Dictionary = {}
var remote_authorized_teleport_retry_elapsed := 0.0
var last_saved_position_signature := ""
var last_presence_position_signature := ""
var confirmed_appearance_state: Dictionary = {}
var remote_players_container: Node2D
var remote_player_avatars: Dictionary = {}
var remote_player_visual_queue := preload("res://scripts/world/remote_player_visual_queue.gd").new()
var remote_player_order_dirty := false
var creator_remote_players_visibility_override_active := false
var creator_remote_players_visible := true
var creator_nameplate_visibility_override_active := false
var creator_nameplates_visible := true
var pending_map_chat_messages: Dictionary = {}
var pending_remote_player_interaction: Dictionary = {}
var remote_player_interaction_pending := false
var last_desktop_presentation_mode := ""
var active_battle_kind := ""
var pvp_battle_transition_started_at_msec := -1
var active_battle_id := ""
var active_wild_pokemon_species := ""
var active_wild_encounter_type := ""
var active_wild_replay_shiny := false
var wild_battle_resume_pending := false
var battle_results_pending := false
var trainer_resume_request_in_progress := false
var active_weekly_boss_id := ""
var active_weekly_boss_difficulty := ""
var active_trainer_id := ""
var active_trainer_name := ""
var active_trainer_outro_dialogue_id := ""
var active_trainer_mugshot: Texture2D
var active_trainer_is_rematch := false
var land_mount_id_before_battle := ""
var map_transition_layer: CanvasLayer
var map_transition_snapshot: TextureRect
var map_transition_rect: ColorRect
var map_transition_content: Control
var web_player_process_mode_before_load := Node.PROCESS_MODE_INHERIT

func _init() -> void:
	remote_player_visual_queue.player_state_ready.connect(_apply_remote_player_visual_state)
	remote_player_visual_queue.player_removal_ready.connect(_remove_remote_player)
	remote_player_visual_queue.batch_processed.connect(_sort_remote_player_avatar_nodes)
	add_child(remote_player_visual_queue)


func _enter_tree() -> void:
	if OS.has_feature("web"):
		_discard_web_placeholder_map()
	elif OS.get_name() != "Android" or not GameState.has_prepared_world_state():
		# Keep the original child startup order outside Android's prepared load.
		var placeholder := get_node_or_null("CurrentMap/PlayersHouse") as InstancePlaceholder
		if placeholder != null:
			_load_starting_house(placeholder)


func _load_starting_house(placeholder: InstancePlaceholder, prepared: PackedScene = null) -> Node:
	var house := _instantiate_map(placeholder.get_instance_path(), prepared)
	var container := placeholder.get_parent()
	container.remove_child(placeholder)
	placeholder.free()
	container.add_child(house)
	return house


func _discard_web_placeholder_map() -> void:
	# Remove the editor's default map before child _ready callbacks can launch
	# NPC requests or saves while a different saved map's module downloads.
	var container := get_node_or_null("CurrentMap")
	if container == null:
		return
	for map in container.get_children():
		container.remove_child(map)
		map.queue_free()
	var initial_player := get_node_or_null("Player")
	if initial_player != null:
		web_player_process_mode_before_load = initial_player.process_mode
		initial_player.process_mode = Node.PROCESS_MODE_DISABLED


func _exit_tree() -> void:
	_release_coop_trainer_outro_input()
	if forest_preparation_input_owned:
		GameState.release_overworld_input_lock(&"forest_preparation")
		forest_preparation_input_owned = false
	if coop_world_reload_pending or (GameState.current_map != null and is_instance_valid(GameState.current_map) and is_ancestor_of(GameState.current_map)):
		GameState.clear_world_runtime_state(coop_world_reload_pending)


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var startup_started := Time.get_ticks_usec()
	add_to_group("world")
	last_desktop_presentation_mode = SettingsManager.battle_presentation_mode
	add_child(MOBILE_CONTROLS_SCENE.instantiate())
	_ensure_remote_players_container()
	if not SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.connect(_on_settings_changed)
	_sync_remote_players_visibility()
	_connect_world_presence_signals()
	var step_callback := Callable(self, "_on_player_overworld_steps_completed")
	if player.has_signal("overworld_steps_completed") and not player.is_connected("overworld_steps_completed", step_callback):
		player.connect("overworld_steps_completed", step_callback)
	var mount_toggle_callback := Callable(self, "_on_player_land_mount_toggled")
	if player.has_signal("land_mount_toggled") and not player.is_connected("land_mount_toggled", mount_toggle_callback):
		player.connect("land_mount_toggled", mount_toggle_callback)
	if not PlayerSave.party_changed.is_connected(_validate_active_flash_source):
		PlayerSave.party_changed.connect(_validate_active_flash_source)
	if not FieldMoveService.owned_charms_changed.is_connected(_validate_active_flash_source):
		FieldMoveService.owned_charms_changed.connect(_validate_active_flash_source)
	if OS.has_feature("web"):
		if not PlayerSave.party_changed.is_connected(_on_web_party_changed):
			PlayerSave.party_changed.connect(_on_web_party_changed)
		_ensure_map_transition_overlay()
		await _setup_web_demo_world()
		StartupTiming.record("world_restore", startup_started)
		if GameState.current_map != null and is_instance_valid(GameState.current_map) and is_ancestor_of(GameState.current_map):
			player.process_mode = web_player_process_mode_before_load
			_setup_coop_controls()
			await _refresh_fishing_progression()
		if GameState.gameplay_reset_in_progress:
			GameState.finish_gameplay_reset()
		_show_pending_coop_battle_result.call_deferred()
		return
	_ensure_map_transition_overlay()
	# Build the battle interface when a battle actually needs it. Restoring a
	# saved battle already mounts its UI; prewarming here creates it twice.
	await _setup_initial_world_state()
	StartupTiming.record("world_restore", startup_started)
	if is_in_battle:
		_discard_prepared_wild_battle_ui()
	elif OS.get_name() == "Android" and SettingsManager.battle_ui_layout == "immersive" and SettingsManager.battle_presentation_mode == "2d":
		_warm_android_battle_text()
	_setup_coop_controls()
	await _refresh_fishing_progression()
	if GameState.gameplay_reset_in_progress:
		GameState.finish_gameplay_reset()
	_show_pending_coop_battle_result.call_deferred()


func _warm_android_battle_text() -> void:
	# Prepare one glyph per rendered frame, without creating a battle scene.
	var typography := preload("res://scripts/battle/battle_ui/immersive_typography.gd")
	var step := 0
	while true:
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not can_process() or is_in_battle or wild_battle_resume_pending:
			return
		if not typography.warm_android_font_step(step):
			return
		step += 1


func _on_player_overworld_steps_completed(step_count: int) -> void:
	pending_happiness_walk_steps += maxi(step_count, 0)


func _on_player_land_mount_toggled() -> void:
	_save_current_player_position_if_changed.call_deferred(true)
	_publish_world_presence.call_deferred(true)


func _refresh_fishing_progression() -> void:
	var progression_result: Dictionary = await InventoryService.load_fishing_progression(_current_fishing_area_id())
	if not bool(progression_result.get("success", false)):
		push_warning("World: fishing progression load failed: %s" % str(
			progression_result.get("error", "Unknown error")
		))


func _current_fishing_area_id() -> String:
	if GameState.current_map != null and is_instance_valid(GameState.current_map) and GameState.current_map.has_method("get_wild_encounter_area_id"):
		return str(GameState.current_map.call("get_wild_encounter_area_id")).strip_edges()
	return ""


func _on_web_party_changed() -> void:
	_schedule_current_map_web_sprite_prefetch()


func _schedule_current_map_web_sprite_prefetch() -> void:
	_prefetch_current_map_desktop_arena.call_deferred()
	if preload("res://scripts/battle/battle_ui/model_platform.gd").supported() and SettingsManager.battle_presentation_mode in ["2.5d", "3d"]:
		_prefetch_current_map_models.call_deferred()
	elif preload("res://scripts/battle/battle_ui/model_platform.gd").supported():
		OnDemand3DBundleService.cancel_prefetch()
	if preload("res://scripts/battle/battle_ui/model_platform.gd").supported() and SettingsManager.battle_presentation_mode != "2d":
		return
	if not WebPokemonSpriteService.is_available():
		return
	var party_entries: Array = []
	var seen: Dictionary = {}
	_append_player_party_web_sprite_entries(party_entries, seen)
	WebPokemonSpriteService.prefetch(party_entries)
	var area_id := _current_fishing_area_id()
	if area_id != "":
		_prefetch_current_map_wild_sprites.call_deferred(area_id)

var android_arena_download_requested := false

func _download_android_arena_for_prefetch() -> void:
	await Android3DEnvironmentService.ensure_ready()
	android_arena_download_requested = false
	if is_inside_tree() and Android3DEnvironmentService.verified:
		_prefetch_current_map_desktop_arena()

func _prefetch_current_map_desktop_arena() -> Node:
	if SettingsManager.battle_presentation_mode != "3d" or not preload("res://scripts/battle/battle_ui/model_platform.gd").supported():
		return null
	if SettingsManager.is_android_3d_experimental() and not Android3DEnvironmentService.verified:
		if not android_arena_download_requested:
			android_arena_download_requested = true
			_download_android_arena_for_prefetch.call_deferred()
		return null
	var arenas = preload("res://scripts/battle/arenas/arena_catalog.gd")
	var requested_arena: String = arenas.resolve(SettingsManager.battle_3d_arena, _resolve_battle_environment_id("wild"), "wild")
	if requested_arena != "classic":
		# Session-bounded environment only: never cache combatants/network state.
		var dimensions := Vector2i(get_viewport().get_visible_rect().size)
		if SettingsManager.is_android_3d_experimental():
			# Visible rect uses UI design coordinates; the retained 3D passes need
			# the physical window size, just like the eventual battle presenter.
			dimensions = get_window().size
		dimensions = preload("res://scripts/battle/battle_ui/model_platform.gd").render_dimensions(dimensions, SettingsManager.is_android_3d_experimental())
		return preload("res://scripts/battle/arenas/shared/environment_pool.gd").prepare(self, SettingsManager.get_battle_3d_forest_manifest(),dimensions, requested_arena)
	return null

var forest_preparation_input_owned := false

func _await_current_map_desktop_arena() -> void:
	var pool := _prefetch_current_map_desktop_arena()
	if pool == null or pool.ready_for_battle or pool.failed:
		return
	var owns_cover := not is_loading_map and not is_in_battle
	if owns_cover:
		if not GameState.overworld_input_locked:
			GameState.acquire_overworld_input_lock(&"forest_preparation")
			forest_preparation_input_owned = true
		await _fade_map_transition(1.0,0.0)
	while is_instance_valid(pool) and not pool.ready_for_battle and not pool.failed:
		await get_tree().process_frame
	if owns_cover and not is_loading_map and not is_in_battle:
		await _fade_map_transition(0.0,MAP_FADE_IN_SECONDS)
	if forest_preparation_input_owned:
		GameState.release_overworld_input_lock(&"forest_preparation")
		forest_preparation_input_owned = false


func _prefetch_current_map_wild_sprites(area_id: String) -> void:
	if preload("res://scripts/battle/battle_ui/model_platform.gd").supported() and SettingsManager.battle_presentation_mode != "2d":
		return
	var response: Dictionary = await EncounterMetadataService.get_encounter_area_metadata(area_id)
	if area_id != _current_fishing_area_id() or not bool(response.get("success", false)):
		return
	var entries: Array = []
	var seen: Dictionary = {}
	var metadata := _dictionary_from_value(response.get("metadata", {}))
	var encounter_types := _dictionary_from_value(metadata.get("encounterTypes", {}))
	for encounter_value: Variant in encounter_types.values():
		var encounter := _dictionary_from_value(encounter_value)
		_append_web_sprite_entries_from_value(
			encounter.get("pokemon", []), ["front"], entries, seen
		)
	WebPokemonSpriteService.prefetch(entries)


func _prefetch_current_map_models() -> void:
	if SettingsManager.battle_presentation_mode not in ["2.5d", "3d"]:
		return
	var identities: Array[String] = []
	for pokemon_value: Variant in PlayerSave.party:
		if pokemon_value is Pokemon:
			var pokemon := pokemon_value as Pokemon
			var identity := preload("res://scripts/battle/battle_ui/reviewed_model_catalog.gd").key(pokemon.species, pokemon.shiny)
			if identity not in identities:
				identities.append(identity)
	var area_id := _current_fishing_area_id()
	if SettingsManager.is_android_3d_experimental():
		# On mobile, warm only the player's team and its possible battle forms.
		# Encounter opponents download when needed rather than fetching a whole map.
		OnDemand3DBundleService.prefetch_models(identities)
		return
	if area_id.is_empty():
		_append_current_map_trainer_models(identities)
		OnDemand3DBundleService.prefetch_models(identities)
		return
	var response: Dictionary = await EncounterMetadataService.get_encounter_area_metadata(area_id)
	if area_id != _current_fishing_area_id() or SettingsManager.battle_presentation_mode not in ["2.5d", "3d"]:
		return
	if bool(response.get("success", false)):
		var metadata := _dictionary_from_value(response.get("metadata", {}))
		var encounter_types := _dictionary_from_value(metadata.get("encounterTypes", {}))
		var entries: Array = []
		var seen: Dictionary = {}
		for encounter_value: Variant in encounter_types.values():
			var encounter := _dictionary_from_value(encounter_value)
			_append_web_sprite_entries_from_value(encounter.get("pokemon", []), ["front"], entries, seen)
		for entry: Dictionary in entries:
			var identity := preload("res://scripts/battle/battle_ui/reviewed_model_catalog.gd").key(str(entry.species), bool(entry.shiny))
			if identity not in identities:
				identities.append(identity)
	_append_current_map_trainer_models(identities)
	OnDemand3DBundleService.prefetch_models(identities)


func _append_current_map_trainer_models(identities: Array[String]) -> void:
	var catalog: Dictionary = preload("res://data/desktop_3d_trainer_models.json").data
	var map_id := _get_map_id(GameState.current_map)
	var maps: Dictionary = catalog.get("map_prefix_species", {})
	for prefix in maps:
		if map_id != prefix and not (prefix == "kanto_mt_moon" and map_id.begins_with(prefix + "_")):
			continue
		for value in maps[prefix]:
			var identity := str(value)
			if identity not in identities:
				identities.append(identity)


func _prefetch_web_battle_sprites(response: Dictionary, wait_for_full_roster := false) -> void:
	if preload("res://scripts/battle/battle_ui/model_platform.gd").supported() and SettingsManager.battle_presentation_mode != "2d":
		return
	if not WebPokemonSpriteService.is_available():
		return
	var entries: Array = []
	var seen: Dictionary = {}
	_append_player_party_web_sprite_entries(entries, seen)
	for key: String in ["ownTeam", "teamPreview"]:
		_append_web_sprite_entries_from_value(response.get(key, []), ["back"], entries, seen)
	for key: String in ["wildPokemon", "trainerTeam", "trainingAiTeam", "opponentTeam"]:
		_append_web_sprite_entries_from_value(response.get(key, []), ["front"], entries, seen)
	# Custom games, spectators and reconnects expose their known rosters inside
	# state/side containers. Cache both orientations because either side may be
	# mapped to the local player after the response is normalized.
	for key: String in ["state", "battleState", "sides", "publicSides", "requests"]:
		_append_web_sprite_entries_from_value(response.get(key, {}), ["front", "back"], entries, seen)
	if wait_for_full_roster:
		WebPokemonSpriteService.prefetch(entries)
		await WebPokemonSpriteService.prefetch_and_wait(entries)
		return

	# Queue the visible leads first, then warm the roster in the background.
	# A cold cache must never hold the encounter on the overworld. SpriteBox
	# adopts downloaded frames through its existing guarded upgrade path.
	var priority_entries: Array = []
	var priority_seen: Dictionary = {}
	_append_player_lead_web_sprite_entry(priority_entries, priority_seen)
	_append_first_web_sprite_entry_from_value(
		response.get("ownTeam", []), ["back"], priority_entries, priority_seen
	)
	for key: String in ["wildPokemon", "trainerTeam", "trainingAiTeam", "opponentTeam"]:
		_append_first_web_sprite_entry_from_value(
			response.get(key, []), ["front"], priority_entries, priority_seen
		)
	for key: String in ["state", "battleState", "sides", "publicSides", "requests"]:
		_append_active_web_sprite_entries_from_value(
			response.get(key, {}), ["front", "back"], priority_entries, priority_seen
		)
	# Put the visible leads at the front of the bounded download pool before
	# filling spare slots with the rest of the roster.
	WebPokemonSpriteService.prefetch(priority_entries, true)
	WebPokemonSpriteService.prefetch(entries)


func _append_player_party_web_sprite_entries(entries: Array, seen: Dictionary) -> void:
	for pokemon_value: Variant in PlayerSave.party:
		if pokemon_value is Pokemon:
			var pokemon := pokemon_value as Pokemon
			_append_web_sprite_entry(pokemon.species, "back", pokemon.shiny, entries, seen)


func _append_player_lead_web_sprite_entry(entries: Array, seen: Dictionary) -> void:
	var lead_slot := PlayerSave.get_first_usable_party_slot()
	if lead_slot <= 0 or lead_slot > PlayerSave.party.size():
		return
	var pokemon := PlayerSave.party[lead_slot - 1] as Pokemon
	if pokemon != null:
		_append_web_sprite_entry(pokemon.species, "back", pokemon.shiny, entries, seen)


func _append_first_web_sprite_entry_from_value(
	value: Variant, sides: Array[String], entries: Array, seen: Dictionary
) -> bool:
	if value is Array:
		for child_value: Variant in value as Array:
			if _append_first_web_sprite_entry_from_value(child_value, sides, entries, seen):
				return true
		return false
	if not (value is Dictionary):
		return false
	var data := value as Dictionary
	var species := str(data.get("displaySpecies", data.get("species", ""))).strip_edges()
	if species != "":
		var shiny := _is_web_sprite_flag_set(data.get("shiny", data.get("isShiny", data.get("is_shiny", false))))
		for side: String in sides:
			_append_web_sprite_entry(species, side, shiny, entries, seen)
		return true
	for child_value: Variant in data.values():
		if child_value is Array or child_value is Dictionary:
			if _append_first_web_sprite_entry_from_value(child_value, sides, entries, seen):
				return true
	return false


func _append_active_web_sprite_entries_from_value(
	value: Variant, sides: Array[String], entries: Array, seen: Dictionary
) -> void:
	if value is Array:
		for child_value: Variant in value as Array:
			_append_active_web_sprite_entries_from_value(child_value, sides, entries, seen)
		return
	if not (value is Dictionary):
		return
	var data := value as Dictionary
	if _is_web_sprite_flag_set(data.get("active", false)):
		var species := str(data.get("displaySpecies", data.get("species", ""))).strip_edges()
		var shiny := _is_web_sprite_flag_set(data.get("shiny", data.get("isShiny", data.get("is_shiny", false))))
		for side: String in sides:
			_append_web_sprite_entry(species, side, shiny, entries, seen)
	for child_value: Variant in data.values():
		if child_value is Array or child_value is Dictionary:
			_append_active_web_sprite_entries_from_value(child_value, sides, entries, seen)


func _is_web_sprite_flag_set(value: Variant) -> bool:
	if not (value is bool):
		return false
	return value


func _append_web_sprite_entries_from_value(
	value: Variant, sides: Array[String], entries: Array, seen: Dictionary
) -> void:
	if value is Array:
		for child_value: Variant in value as Array:
			_append_web_sprite_entries_from_value(child_value, sides, entries, seen)
		return
	if not (value is Dictionary):
		return
	var data := value as Dictionary
	var species := ""
	for species_key: String in ["displaySpecies", "species", "speciesId", "species_id"]:
		species = str(data.get(species_key, "")).strip_edges()
		if species != "":
			break
	if species != "":
		var shiny := _is_web_sprite_flag_set(data.get("shiny", data.get("isShiny", data.get("is_shiny", false))))
		for side: String in sides:
			_append_web_sprite_entry(species, side, shiny, entries, seen)
	for child_value: Variant in data.values():
		if child_value is Array or child_value is Dictionary:
			_append_web_sprite_entries_from_value(child_value, sides, entries, seen)


func _append_web_sprite_entry(
	species: String, side: String, shiny: bool, entries: Array, seen: Dictionary
) -> void:
	var normalized_species := species.strip_edges()
	if normalized_species == "":
		return
	var key := "%s|%s|%s" % [normalized_species.to_lower(), side, str(shiny)]
	if seen.has(key):
		return
	seen[key] = true
	entries.append({
		"species": normalized_species,
		"side": side,
		"shiny": shiny,
		"style": SettingsManager.get_active_sprite_style(),
	})
	var alias := str(WEB_BATTLE_SPRITE_PREFETCH_ALIASES.get(normalized_species.to_lower(), ""))
	if alias != "":
		_append_web_sprite_entry(alias, side, shiny, entries, seen)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if OS.has_feature("web") and (is_loading_map or not _has_active_world_map()):
		return
	_track_playtime(delta)
	await _retry_pending_remote_authorized_teleport(delta)

	if is_in_battle or is_loading_map:
		return

	position_presence_elapsed += delta
	if position_presence_elapsed >= POSITION_PRESENCE_UPDATE_INTERVAL_SECONDS:
		position_presence_elapsed = 0.0
		_publish_world_presence()

	position_autosave_elapsed += delta
	if position_autosave_elapsed >= POSITION_AUTOSAVE_INTERVAL_SECONDS:
		position_autosave_elapsed = 0.0
		if not _is_player_position_save_blocked_by_teleport():
			await _save_current_player_position_if_changed(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not GameState.gameplay_reset_in_progress:
		_save_current_player_position_if_changed(true)
		_flush_playtime_if_needed.call_deferred(true)

func save_current_player_state() -> void:
	if GameState.gameplay_reset_in_progress:
		return
	_save_current_player_position_if_changed.call_deferred(true)
	_flush_playtime_if_needed.call_deferred(true)
	_publish_world_presence.call_deferred(true)


func sync_player_position_for_world_action() -> Dictionary:
	if not AuthService.is_authenticated() or player == null:
		return {"success": false, "error": "The player position is not ready."}
	if _is_player_position_save_blocked_by_teleport():
		return {"success": false, "error": _get_player_position_save_block_reason(false)}
	var deadline_msec := Time.get_ticks_msec() + 3000
	while is_saving_player_position:
		if Time.get_ticks_msec() >= deadline_msec:
			return {"success": false, "error": "The player position is still syncing."}
		await get_tree().process_frame
	var signature := _get_current_player_position_signature(true)
	return await _save_current_player_position(signature, "", true)


func _start_battle_with_position(start: Callable) -> Dictionary:
	if not AuthService.is_authenticated() or player == null:
		return {"success": false, "error": "The player position is not ready."}
	if _is_player_position_save_blocked_by_teleport():
		return {"success": false, "error": _get_player_position_save_block_reason(false)}
	var deadline_msec := Time.get_ticks_msec() + 3000
	while is_saving_player_position:
		if Time.get_ticks_msec() >= deadline_msec:
			return {"success": false, "error": "The player position is still syncing."}
		await get_tree().process_frame
	return await _save_current_player_position(_get_current_player_position_signature(true), "", true, false, false, start)


func _create_wild_with_position(position: Dictionary, area_id: String, encounter_type: String, forced_species_id: String, static_encounter_id: String) -> Dictionary:
	return await create_triggered_wild_battle_response(area_id, encounter_type, forced_species_id, static_encounter_id, position)


func _create_trainer_with_position(position: Dictionary, trainer_id: String, is_rematch: bool) -> Dictionary:
	return await create_trainer_battle_response(trainer_id, is_rematch, position)

func prepare_for_gameplay_reset() -> Dictionary:
	if is_in_battle:
		return {"success": false, "error": "Finish the active battle before resetting gameplay."}
	if is_loading_map or authorized_teleport_in_progress:
		return {"success": false, "error": "Wait for the map transition to finish before resetting gameplay."}
	if authorized_teleport_apply_failed_autosave_blocked:
		return {"success": false, "error": "Reload after the interrupted teleport before resetting gameplay."}

	GameState.begin_gameplay_reset()
	WorldPresenceService.disconnect_presence()
	has_pending_player_position_save = false

	var deadline_msec := Time.get_ticks_msec() + 12000
	while is_saving_player_position or is_flushing_playtime:
		if Time.get_ticks_msec() >= deadline_msec:
			GameState.cancel_gameplay_reset()
			WorldPresenceService.connect_presence.call_deferred()
			return {
				"success": false,
				"error": "A save is still finishing. Wait a moment and try again.",
			}
		await get_tree().process_frame

	return {"success": true}


func prepare_for_account_switch() -> Dictionary:
	if is_in_battle:
		return {"success": false, "error": "Finish the active battle before switching accounts."}
	if is_loading_map or authorized_teleport_in_progress:
		return {"success": false, "error": "Wait for the map transition to finish before switching accounts."}
	var trade_realtime_service: Object = get_node_or_null("/root/TradeRealtimeService")
	if trade_realtime_service != null:
		var active_trade_id := str(trade_realtime_service.get("active_trade_id")).strip_edges()
		var active_trade_snapshot_value: Variant = trade_realtime_service.get("active_trade_snapshot")
		var active_trade_status := ""
		if active_trade_snapshot_value is Dictionary:
			active_trade_status = str(
				(active_trade_snapshot_value as Dictionary).get("status", "")
			).strip_edges().to_lower()
		if active_trade_id != "" and active_trade_status in ["invited", "active", "locked"]:
			return {"success": false, "error": "Finish or leave the active trade before switching accounts."}
	for overlay: Node in get_tree().get_nodes_in_group("ui_overlay"):
		if overlay != null and overlay.has_method("get_account_switch_block_reason"):
			var overlay_reason := str(overlay.call("get_account_switch_block_reason")).strip_edges()
			if overlay_reason != "":
				return {"success": false, "error": overlay_reason}
	# An arrest has already persisted the authoritative jail destination. Do not
	# submit a second position save while detained: its cage-boundary validation
	# can reject an otherwise safe return to the login screen.
	if not ThievingService.is_jailed():
		var save_result := await save_current_player_state_now()
		if not bool(save_result.get("success", false)):
			return {
				"success": false,
				"error": str(save_result.get(
					"error",
					"Could not save the current account before switching."
				)),
			}
	await _flush_playtime_if_needed(true)
	if unflushed_playtime_seconds > 0:
		return {
			"success": false,
			"error": "Could not save playtime before switching accounts.",
		}

	account_switch_in_progress = true
	WorldPresenceService.disconnect_presence()
	ChatRealtimeService.disconnect_chat()
	has_pending_player_position_save = false

	var deadline_msec := Time.get_ticks_msec() + 12000
	while is_saving_player_position or is_flushing_playtime:
		if Time.get_ticks_msec() >= deadline_msec:
			cancel_account_switch()
			return {
				"success": false,
				"error": "A save is still finishing. Wait a moment and try again.",
			}
		await get_tree().process_frame

	return {"success": true}


func cancel_account_switch() -> void:
	account_switch_in_progress = false
	WorldPresenceService.connect_presence.call_deferred()
	ChatRealtimeService.connect_chat.call_deferred()


func save_current_player_state_now() -> Dictionary:
	if _is_player_position_save_blocked_by_teleport():
		return {
			"success": false,
			"error": _get_player_position_save_block_reason(),
		}
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}
	if player == null or GameState.current_map == null:
		return {
			"success": false,
			"error": "World is not ready.",
		}

	while is_saving_player_position:
		await get_tree().process_frame

	if _is_player_position_save_blocked_by_teleport():
		return {
			"success": false,
			"error": _get_player_position_save_block_reason(),
		}

	var signature: String = _get_current_player_position_signature(false)
	var result: Dictionary = await _save_current_player_position(signature, "", false, true)
	if OS.has_feature("web"):
		return result
	if bool(result.get("success", false)):
		_publish_world_presence(true)
	_flush_playtime_if_needed.call_deferred(true)
	return result


func confirm_current_appearance_saved() -> void:
	confirmed_appearance_state = PlayerSave.to_appearance_state().duplicate(true)
	_publish_world_presence(true)


func relocate_player_within_current_map(destination: Vector2) -> Dictionary:
	if is_in_battle or is_loading_map or authorized_teleport_in_progress:
		return {"success": false, "error": "The trail is unavailable right now."}
	if player == null or GameState.current_map == null:
		return {"success": false, "error": "World is not ready."}
	var origin := player.global_position
	await _fade_map_transition(MAP_TRANSITION_COVER_ALPHA, MAP_FADE_OUT_SECONDS)
	player.call("teleport_within_current_map", destination)
	GameState.player_position = player.global_position
	GameState.has_player_position = true
	await get_tree().physics_frame
	var save_result := await save_current_player_state_now()
	if not bool(save_result.get("success", false)):
		player.call("teleport_within_current_map", origin)
		GameState.player_position = player.global_position
		await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
		return save_result
	_publish_world_presence(true)
	await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
	return {"success": true}


func begin_authorized_teleport(
	ignore_player_movement := false,
	ignore_existing_overworld_lock := false
) -> Dictionary:
	var block_reason := _get_authorized_teleport_block_reason(
		false,
		false,
		ignore_player_movement,
		ignore_existing_overworld_lock
	)
	if block_reason != "":
		return {
			"success": false,
			"error": block_reason,
		}
	authorized_teleport_in_progress = true
	has_pending_player_position_save = false
	GameState.acquire_overworld_input_lock(AUTHORIZED_TELEPORT_INPUT_LOCK_OWNER)
	authorized_teleport_locked_overworld = true
	while is_saving_player_position:
		await get_tree().process_frame
	block_reason = _get_authorized_teleport_block_reason(
		true,
		false,
		ignore_player_movement,
		ignore_existing_overworld_lock
	)
	if block_reason != "":
		cancel_authorized_teleport()
		return {
			"success": false,
			"error": block_reason,
		}
	return {"success": true}


func cancel_authorized_teleport() -> void:
	authorized_teleport_in_progress = false
	if authorized_teleport_locked_overworld:
		GameState.release_overworld_input_lock(AUTHORIZED_TELEPORT_INPUT_LOCK_OWNER)
	authorized_teleport_locked_overworld = false


func play_authorized_teleport_departure_effect() -> void:
	pending_teleport_effect = TeleportEffect.AETHERNET
	await _play_local_aethernet_effect("depart", true)


func play_warp_pad_departure_effect() -> void:
	# The Area2D can trigger before the last step reaches the pad's center.
	while is_instance_valid(player) and player.is_tile_moving():
		await get_tree().process_frame
	pending_teleport_effect = TeleportEffect.WARP_PAD
	await _play_local_aethernet_effect("depart", true)


func cancel_authorized_teleport_effect() -> void:
	pending_teleport_effect = TeleportEffect.NONE
	_clear_local_aethernet_effect(true)
	_set_aethernet_effect_presence("")
	cancel_authorized_teleport()


func play_aethernet_departure_effect() -> void:
	await play_authorized_teleport_departure_effect()


func cancel_aethernet_teleport_effect() -> void:
	cancel_authorized_teleport_effect()


func _play_local_aethernet_effect(phase: String, play_sound: bool) -> void:
	_clear_local_aethernet_effect(true)
	_set_aethernet_effect_presence(phase)
	var effect_value: Variant = AETHERNET_TELEPORT_EFFECT_SCRIPT.new()
	if not effect_value is Node2D or player == null or player.get_parent() == null:
		return
	var effect := effect_value as Node2D
	player.get_parent().add_child(effect)
	active_local_aethernet_effect = effect
	effect.call("start", player, phase, play_sound, pending_teleport_effect == TeleportEffect.WARP_PAD)
	await effect.finished
	if active_local_aethernet_effect == effect:
		active_local_aethernet_effect = null


func _clear_local_aethernet_effect(restore_player: bool) -> void:
	if active_local_aethernet_effect != null and is_instance_valid(active_local_aethernet_effect):
		if restore_player and active_local_aethernet_effect.has_method("cancel_and_restore"):
			active_local_aethernet_effect.call("cancel_and_restore")
		else:
			active_local_aethernet_effect.queue_free()
	active_local_aethernet_effect = null
	if restore_player and player != null:
		var restored_modulate := player.modulate
		restored_modulate.a = 1.0
		player.modulate = restored_modulate


func _set_aethernet_effect_presence(phase: String) -> void:
	aethernet_effect_phase = phase
	aethernet_effect_sequence += 1
	last_presence_position_signature = ""
	_publish_world_presence(true)


func _is_aether_clash_map_id(value: String) -> bool:
	return value.strip_edges().begins_with("aether_clash_duel:")


func _trace_aether_clash(event: String, fields: Dictionary = {}) -> void:
	if OS.get_environment(AETHER_CLASH_TRACE_ENVIRONMENT_VARIABLE) != "1":
		return
	var payload := fields.duplicate(true)
	payload["event"] = event
	print("[AetherClashTrace] %s" % JSON.stringify(payload))


func apply_authorized_teleport_state(state: Dictionary) -> Dictionary:
	if OS.has_feature("web"):
		return await _apply_web_demo_transition_state(state)
	var current_map_id := _get_map_id(GameState.current_map)
	var target_map_id := str(state.get("mapId", "")).strip_edges()
	var reuses_presence_roster := current_map_id != "" and current_map_id == target_map_id
	var trace_aether_clash := (
		_is_aether_clash_map_id(current_map_id)
		or _is_aether_clash_map_id(target_map_id)
	)
	if trace_aether_clash:
		_trace_aether_clash("teleport_apply_started", {
			"currentMapId": current_map_id,
			"targetMapId": target_map_id,
			"targetScenePath": str(state.get("mapScenePath", "")),
			"teleportRevision": int(state.get("teleportRevision", 0)),
			"teleportCommandId": str(state.get("teleportCommandId", "")),
		})
	authorized_teleport_in_progress = true
	if player == null:
		_mark_authorized_teleport_apply_failed()
		return {
			"success": false,
			"error": "World player is not ready.",
		}

	var target_scene_path := _resolve_saved_map_scene_path(
		str(state.get("mapScenePath", ""))
	)
	if target_scene_path == "":
		_mark_authorized_teleport_apply_failed()
		return {
			"success": false,
			"error": "Teleport response is missing a map scene path.",
		}
	if not _is_allowed_authorized_teleport_scene_path(target_scene_path):
		_mark_authorized_teleport_apply_failed()
		return {
			"success": false,
			"error": "Teleport response references a non-overworld scene.",
		}

	if not authorized_teleport_locked_overworld:
		GameState.acquire_overworld_input_lock(AUTHORIZED_TELEPORT_INPUT_LOCK_OWNER)
		authorized_teleport_locked_overworld = true
	is_loading_map = true
	_clear_remote_players()

	var current_scene_path := _get_map_scene_path(GameState.current_map)
	var target_map: Node = GameState.current_map
	var changes_map := current_scene_path != target_scene_path
	# Authorized route transitions reset transient player activities as part of
	# positioning. Keep an active land mount across an allowed map change too.
	var land_mount_id_to_restore := str(player.call("get_active_land_mount_id")) \
		if player.has_method("get_active_land_mount_id") \
		else ""
	if changes_map:
		if OS.has_feature("web"):
			var assets := await WebAssetModuleService.ensure_scene_available(target_scene_path)
			if not bool(assets.get("success", false)):
				_mark_authorized_teleport_apply_failed()
				return assets
		if not ResourceLoader.exists(target_scene_path):
			_mark_authorized_teleport_apply_failed()
			return {
				"success": false,
				"error": "Teleport map does not exist: %s" % target_scene_path,
			}
		var target_scene := await _cover_and_load_map(target_scene_path)
		if target_scene == null:
			await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
			_mark_authorized_teleport_apply_failed()
			return {
				"success": false,
				"error": "Could not load teleport map: %s" % target_scene_path,
			}
		target_map = target_scene.instantiate()
		await _end_ev_training_session_for_map_exit(
			_get_map_id(GameState.current_map),
			current_scene_path,
			target_scene_path
		)
		_clear_current_map()
		$CurrentMap.add_child(target_map)
		GameState.current_map = target_map
		_normalize_map_depth_layer_z_indices(target_map)
		_apply_day_night_for_map(target_map)
		_apply_weather_for_map(target_map)
		MusicManager.play_map_music(target_map)

	_configure_authorized_map_instance(target_map, state)
	move_player_to_map(target_map)
	if player.has_method("reset_movement_state"):
		player.call("reset_movement_state")
	var position_result := _position_player_at_authorized_teleport_state(target_map, state)
	if not bool(position_result.get("success", false)):
		if changes_map:
			await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
		_mark_authorized_teleport_apply_failed()
		return position_result
	current_teleport_revision = int(state.get("teleportRevision", current_teleport_revision))
	_apply_camera_limits_for_map(target_map)

	await get_tree().physics_frame
	position_result = _position_player_at_authorized_teleport_state(target_map, state)
	if not bool(position_result.get("success", false)):
		if changes_map:
			await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
		_mark_authorized_teleport_apply_failed()
		return position_result
	_apply_camera_limits_for_map(target_map)
	if (
		not land_mount_id_to_restore.is_empty()
		and player.has_method("restore_land_mount")
	):
		player.call("restore_land_mount", land_mount_id_to_restore)
	await _refresh_fishing_progression()
	if changes_map:
		await _await_current_map_desktop_arena()
		await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
	last_presence_position_signature = ""
	has_pending_player_position_save = false
	var ack_result: Dictionary = await _ack_authorized_teleport_state(state)
	if not bool(ack_result.get("success", false)):
		_mark_authorized_teleport_apply_failed()
		return {
			"success": false,
			"error": str(ack_result.get("error", "Could not acknowledge authorized teleport.")),
		}
	if pending_teleport_effect != TeleportEffect.NONE:
		await _play_local_aethernet_effect("arrive", false)
		pending_teleport_effect = TeleportEffect.NONE
		_set_aethernet_effect_presence("")
	last_saved_position_signature = _get_current_player_position_signature(true)
	authorized_teleport_apply_failed_autosave_blocked = false
	authorized_teleport_in_progress = false
	is_loading_map = false
	_publish_world_presence(true)
	if reuses_presence_roster:
		_restore_remote_players_from_cached_presence()
	if authorized_teleport_locked_overworld:
		GameState.release_overworld_input_lock(AUTHORIZED_TELEPORT_INPUT_LOCK_OWNER)
	authorized_teleport_locked_overworld = false
	if trace_aether_clash:
		_trace_aether_clash("teleport_apply_finished", {
			"currentMapId": _get_map_id(GameState.current_map),
			"targetMapId": target_map_id,
			"teleportRevision": current_teleport_revision,
			"teleportCommandId": str(state.get("teleportCommandId", "")),
		})
	var aether_clash_result := _dictionary_from_value(state.get("aetherClashResult", {}))
	if not aether_clash_result.is_empty():
		get_tree().call_group(
			"ui_overlay",
			"show_aether_clash_result",
			aether_clash_result.duplicate(true)
		)
	return {"success": true}


func _restore_remote_players_from_cached_presence() -> void:
	var cached_players := WorldPresenceService.get_current_map_players()
	_apply_remote_player_states(cached_players, true)
	if _is_aether_clash_map_id(_get_map_id(GameState.current_map)):
		_trace_aether_clash("same_map_presence_restored", {
			"cachedPlayerCount": cached_players.size(),
			"remoteAvatarCount": remote_player_avatars.size(),
		})


func _configure_authorized_map_instance(map: Node, state: Dictionary) -> void:
	if map == null:
		return
	if map.has_method("configure_guild_base_instance"):
		map.call("configure_guild_base_instance", str(state.get("mapId", "")))
	elif map.has_method("configure_aether_clash_instance"):
		map.call("configure_aether_clash_instance", str(state.get("mapId", "")))
	elif map.has_method("configure_elevator_instance"):
		map.call("configure_elevator_instance", str(state.get("mapId", "")))


func apply_remote_authorized_teleport_state(state: Dictionary) -> Dictionary:
	var command_id := _optional_string(state.get("teleportCommandId"))
	var current_map_id := _get_map_id(GameState.current_map)
	var target_map_id := str(state.get("mapId", "")).strip_edges()
	var trace_aether_clash := (
		_is_aether_clash_map_id(current_map_id)
		or _is_aether_clash_map_id(target_map_id)
	)
	if trace_aether_clash:
		_trace_aether_clash("remote_teleport_received", {
			"currentMapId": current_map_id,
			"targetMapId": target_map_id,
			"teleportRevision": int(state.get("teleportRevision", 0)),
			"teleportCommandId": command_id,
		})
	if command_id != "" and completed_remote_authorized_teleport_commands.has(command_id):
		if trace_aether_clash:
			_trace_aether_clash("remote_teleport_skipped", {
				"reason": "completed_duplicate",
				"targetMapId": target_map_id,
				"teleportCommandId": command_id,
			})
		return {"success": true, "applied": true, "duplicate": true}
	if (
		command_id != ""
		and (
			command_id == active_remote_authorized_teleport_command_id
			or command_id == str(
				pending_remote_authorized_teleport_state.get("teleportCommandId", "")
			).strip_edges()
		)
	):
		if trace_aether_clash:
			_trace_aether_clash("remote_teleport_skipped", {
				"reason": "active_duplicate",
				"targetMapId": target_map_id,
				"teleportCommandId": command_id,
			})
		return {"success": true, "queued": true, "duplicate": true}
	var block_reason := _get_authorized_teleport_block_reason(false, true)
	if block_reason != "":
		pending_remote_authorized_teleport_state = state.duplicate(true)
		remote_authorized_teleport_retry_elapsed = 0.0
		if trace_aether_clash:
			_trace_aether_clash("remote_teleport_queued", {
				"targetMapId": target_map_id,
				"teleportCommandId": command_id,
				"blockReason": block_reason,
			})
		return {
			"success": true,
			"queued": true,
			"blockReason": block_reason,
		}
	active_remote_authorized_teleport_command_id = command_id
	authorized_teleport_in_progress = true
	has_pending_player_position_save = false
	GameState.acquire_overworld_input_lock(AUTHORIZED_TELEPORT_INPUT_LOCK_OWNER)
	authorized_teleport_locked_overworld = true
	while is_saving_player_position:
		await get_tree().process_frame
	await play_authorized_teleport_departure_effect()
	var result: Dictionary = await apply_authorized_teleport_state(state)
	active_remote_authorized_teleport_command_id = ""
	if trace_aether_clash:
		_trace_aether_clash("remote_teleport_completed", {
			"targetMapId": target_map_id,
			"teleportCommandId": command_id,
			"success": bool(result.get("success", false)),
			"error": str(result.get("error", "")),
		})
	if bool(result.get("success", false)) and command_id != "":
		_remember_completed_remote_authorized_teleport(command_id)
	return result


func _retry_pending_remote_authorized_teleport(delta: float) -> void:
	if pending_remote_authorized_teleport_state.is_empty():
		return
	remote_authorized_teleport_retry_elapsed += delta
	if remote_authorized_teleport_retry_elapsed < 0.5:
		return
	remote_authorized_teleport_retry_elapsed = 0.0
	if _get_authorized_teleport_block_reason(false, true) != "":
		return
	var state := pending_remote_authorized_teleport_state.duplicate(true)
	pending_remote_authorized_teleport_state.clear()
	var result: Dictionary = await apply_remote_authorized_teleport_state(state)
	if not bool(result.get("success", false)):
		push_warning(
			"World: queued staff teleport failed: %s"
			% str(result.get("error", "Unknown error"))
		)


func _remember_completed_remote_authorized_teleport(command_id: String) -> void:
	completed_remote_authorized_teleport_commands[command_id] = true
	while completed_remote_authorized_teleport_commands.size() > 64:
		var oldest_key: Variant = completed_remote_authorized_teleport_commands.keys()[0]
		completed_remote_authorized_teleport_commands.erase(oldest_key)


func _is_allowed_authorized_teleport_scene_path(scene_path: String) -> bool:
	var normalized_path := scene_path.strip_edges()
	return (
		normalized_path.begins_with("res://scenes/overworld/")
		and normalized_path.ends_with(".tscn")
		and not normalized_path.contains("..")
	)


func get_authorized_teleport_block_reason(ignore_existing_overworld_lock := false) -> String:
	return _get_authorized_teleport_block_reason(
		false,
		false,
		false,
		ignore_existing_overworld_lock
	)


func _get_authorized_teleport_block_reason(
	ignore_teleport_in_progress := false,
	ignore_failed_autosave_block := false,
	ignore_player_movement := false,
	ignore_existing_overworld_lock := false
) -> String:
	if authorized_teleport_in_progress and not ignore_teleport_in_progress:
		return "Another teleport is already in progress."
	if authorized_teleport_apply_failed_autosave_blocked and not ignore_failed_autosave_block:
		return "A previous teleport was saved by the server but did not finish locally. Reload before saving or teleporting again."
	if is_loading_map:
		return "A map transition is already in progress."
	if is_in_battle:
		return "Cannot teleport during battle."
	if player == null or GameState.current_map == null:
		return "World is not ready."
	if GameState.input_locked:
		return "Cannot teleport while dialogue or a global input lock is active."
	if (
		GameState.overworld_input_locked
		and not ignore_teleport_in_progress
		and not ignore_existing_overworld_lock
	):
		return "Cannot teleport while overworld movement is locked."
	if GameState.ui_input_locked:
		return "Cannot teleport while a menu lock is active."
	if (
		not ignore_player_movement
		and player.has_method("is_tile_moving")
		and bool(player.call("is_tile_moving"))
	):
		return "Cannot teleport while moving."
	if bool(player.get("route_gate_interaction_in_progress")):
		return "Cannot teleport during a route transition."
	# Surf is a movement mode and must be allowed through water map exits and
	# teleports. Destination positioning resets it, then restores it only when
	# the arrival tile is water. Fishing remains a blocking activity.
	if bool(player.get("fishing_activity_active")):
		return "Cannot teleport during an overworld activity."
	return ""


func _mark_authorized_teleport_apply_failed() -> void:
	is_loading_map = false
	authorized_teleport_in_progress = false
	authorized_teleport_apply_failed_autosave_blocked = true
	has_pending_player_position_save = false
	if pending_teleport_effect != TeleportEffect.NONE:
		pending_teleport_effect = TeleportEffect.NONE
		_clear_local_aethernet_effect(true)
		_set_aethernet_effect_presence("")
	if authorized_teleport_locked_overworld:
		GameState.release_overworld_input_lock(AUTHORIZED_TELEPORT_INPUT_LOCK_OWNER)
	authorized_teleport_locked_overworld = false


func _is_player_position_save_blocked_by_teleport(allow_gameplay_reset := false) -> bool:
	return (
		(GameState.gameplay_reset_in_progress and not allow_gameplay_reset)
		or account_switch_in_progress
		or coop_world_reload_pending
		or ThievingService.is_arrest_transfer_pending()
		or authorized_teleport_in_progress
		or authorized_teleport_apply_failed_autosave_blocked
	)


func _get_player_position_save_block_reason(allow_gameplay_reset := false) -> String:
	if GameState.gameplay_reset_in_progress and not allow_gameplay_reset:
		return "Gameplay reset is in progress."
	if account_switch_in_progress:
		return "Account switch is in progress."
	if coop_world_reload_pending:
		return "The settled co-op battle is restoring its saved world position."
	if ThievingService.is_arrest_transfer_pending():
		return "Arrest transfer is pending."
	if authorized_teleport_apply_failed_autosave_blocked:
		return "A server-authorized teleport did not finish locally; position autosave is blocked to protect the new server position."
	return "Authorized teleport is in progress."


func _ack_authorized_teleport_state(state: Dictionary) -> Dictionary:
	var teleport_revision := int(state.get("teleportRevision", current_teleport_revision))
	var teleport_command_id := _optional_string(state.get("teleportCommandId"))
	var result: Dictionary = await PlayerGameStateService.acknowledge_player_teleport(
		teleport_revision,
		teleport_command_id
	)
	if bool(result.get("success", false)):
		var response_state: Dictionary = _dictionary_from_value(result.get("state", {}))
		current_teleport_revision = int(response_state.get("teleportRevision", teleport_revision))
		position_autosave_elapsed = 0.0
		return {"success": true}
	if str(result.get("error", "")) == "FORCED_TELEPORT_PENDING":
		return {
			"success": false,
			"error": "The server is still waiting for the forced teleport destination acknowledgement.",
		}
	return result


func _optional_string(value: Variant) -> String:
	if value == null:
		return ""
	return str(value).strip_edges()


func load_map(target_scene_path: String, target_spawn_name: String) -> void:
	if OS.has_feature("web"):
		push_error("World.load_map is disabled in the browser demo; use an authorized transition.")
		return
	if is_loading_map:
		push_warning("World.load_map ignored because a map is already loading: %s" % target_scene_path)
		return

	is_loading_map = true
	GameState.lock_overworld_input()
	_clear_remote_players()

	if target_scene_path == "":
		push_error("World.load_map failed: target_scene_path is empty.")
		is_loading_map = false
		GameState.unlock_overworld_input()
		return

	if not ResourceLoader.exists(target_scene_path):
		push_error("World.load_map failed: target scene does not exist: %s" % target_scene_path)
		is_loading_map = false
		GameState.unlock_overworld_input()
		return

	# Reparenting the player makes it leave the scene tree, which intentionally
	# clears transient activities. Remember a land mount so an allowed target
	# map can restore it after the new map metadata and spawn are active.
	var land_mount_id_to_restore := str(player.call("get_active_land_mount_id")) \
		if player.has_method("get_active_land_mount_id") \
		else ""

	var target_scene := await _cover_and_load_map(target_scene_path)
	if target_scene == null:
		push_error("World.load_map failed: could not load scene %s" % target_scene_path)
		await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
		is_loading_map = false
		GameState.unlock_overworld_input()
		return

	await _end_ev_training_session_for_map_exit(
		_get_map_id(GameState.current_map),
		_get_map_scene_path(GameState.current_map),
		target_scene_path
	)

	if player.get_parent() != null:
		player.get_parent().remove_child(player)

	for child in $CurrentMap.get_children():
		child.queue_free()

	var source_instance_id := _get_map_id(GameState.current_map)
	var source_scene_path := _get_map_scene_path(GameState.current_map)
	var new_map: Node = target_scene.instantiate()
	if source_scene_path == target_scene_path and new_map.has_method("configure_guild_base_instance"):
		new_map.call("configure_guild_base_instance", source_instance_id)
	$CurrentMap.add_child(new_map)

	GameState.current_map = new_map
	_normalize_map_depth_layer_z_indices(new_map)
	_apply_day_night_for_map(new_map)
	_apply_weather_for_map(new_map)
	MusicManager.play_map_music(new_map)

	move_player_to_map(new_map)
	_position_player_at_spawn(new_map, target_spawn_name, Vector2.ZERO)
	if (
		not land_mount_id_to_restore.is_empty()
		and player.has_method("restore_land_mount")
		and (
			not player.has_method("is_surfing_activity_active")
			or not bool(player.call("is_surfing_activity_active"))
		)
	):
		# restore_land_mount applies the destination map's mount restrictions, so
		# exterior arrivals stay mounted while interior arrivals remain on foot.
		player.call("restore_land_mount", land_mount_id_to_restore)
	_apply_camera_limits_for_map(new_map)
	_prefetch_current_map_desktop_arena()
	await _refresh_fishing_progression()
	await _await_current_map_desktop_arena()

	await get_tree().physics_frame
	await _save_current_player_position_if_changed(true, target_spawn_name)
	_publish_world_presence(true)
	await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
	is_loading_map = false
	GameState.unlock_overworld_input()


func reload_current_map_preserving_player_position() -> bool:
	"""Recreate map-owned daily interactables after a developer state reset."""
	if is_loading_map or player == null or GameState.current_map == null:
		return false
	var scene_path := _get_map_scene_path(GameState.current_map)
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return false
	var player_position := player.global_position
	var facing_value: Variant = player.get("last_direction")
	var facing := facing_value as Vector2 if facing_value is Vector2 else Vector2.DOWN
	await load_map(scene_path, "")
	if player == null or not is_instance_valid(player):
		return false
	player.teleport_within_current_map(player_position, facing)
	await _save_current_player_position_if_changed(true, "")
	return true


func is_map_transition_in_progress() -> bool:
	return is_loading_map


func _end_ev_training_session_for_map_exit(
	source_map_id: String,
	source_scene_path: String,
	target_scene_path: String
) -> void:
	if source_map_id != EV_TRAINING_MAP_ID or source_scene_path == target_scene_path:
		return
	var result: Dictionary = await EvTrainingService.end_session()
	if not bool(result.get("success", false)):
		push_warning("World: EV training session could not be ended during map exit: %s" % str(
			result.get("error", "Unknown error")
		))


func _fade_map_transition(target_alpha: float, duration: float) -> void:
	_ensure_map_transition_overlay()
	var effective_target_alpha := target_alpha
	if target_alpha > 0.0:
		# Preserve the fully rendered source map while the real scene is replaced.
		# If capture is unavailable, fall back to opaque cover so partial scene
		# initialization can never become visible.
		if not _capture_map_transition_snapshot():
			effective_target_alpha = 1.0
	map_transition_rect.visible = true
	map_transition_content.visible = true
	if target_alpha > 0.0:
		map_transition_content.modulate.a = 1.0
	if is_zero_approx(target_alpha):
		# Keep the destination covered until the loading indicator is gone. The
		# longer background reveal then softens the jump from darkness to bright
		# exterior maps without leaving the spinner floating over the new map.
		var content_tween := create_tween()
		content_tween.tween_property(
			map_transition_content,
			"modulate:a",
			0.0,
			MAP_LOADING_CONTENT_FADE_OUT_SECONDS
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await content_tween.finished
		if map_transition_snapshot.visible:
			var snapshot_tween := create_tween()
			snapshot_tween.tween_property(
				map_transition_snapshot,
				"modulate:a",
				0.0,
				MAP_SNAPSHOT_FADE_OUT_SECONDS
			).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			await snapshot_tween.finished
			map_transition_snapshot.visible = false
			map_transition_snapshot.texture = null

	var background_tween := create_tween()
	background_tween.tween_property(
		map_transition_rect,
		"color:a",
		effective_target_alpha,
		duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await background_tween.finished
	if is_zero_approx(target_alpha):
		map_transition_rect.visible = false
		map_transition_content.visible = false


func _capture_map_transition_snapshot() -> bool:
	var viewport := get_viewport()
	if viewport == null:
		return false
	var viewport_texture := viewport.get_texture()
	if viewport_texture == null:
		return false
	var image := viewport_texture.get_image()
	if image == null or image.is_empty():
		return false
	map_transition_snapshot.texture = ImageTexture.create_from_image(image)
	map_transition_snapshot.modulate.a = 1.0
	map_transition_snapshot.visible = true
	return true


func _cover_and_load_map(scene_path: String) -> PackedScene:
	# The target is already validated. Read its resources during the fade,
	# keeping instantiation and all gameplay changes behind the existing cover.
	var started := false
	if not OS.has_feature("web"):
		started = ResourceLoader.load_threaded_request(scene_path, "PackedScene") == OK
	await _fade_map_transition(MAP_TRANSITION_COVER_ALPHA, MAP_FADE_OUT_SECONDS)
	return await _load_map_scene_threaded(scene_path, started)


func _load_map_scene_threaded(scene_path: String, started := false) -> PackedScene:
	# Web exports can run without thread support. A threaded request may then
	# fail even though the scene is present, after the server already committed
	# the player's destination.
	if OS.has_feature("web"):
		return ResourceLoader.load(scene_path, "PackedScene") as PackedScene
	var request_error := OK if started else ResourceLoader.load_threaded_request(scene_path, "PackedScene")
	if request_error != OK and request_error != ERR_BUSY:
		push_error("World: could not start threaded map load for %s: %s" % [scene_path, error_string(request_error)])
		return null

	var progress: Array = []
	while true:
		var status := ResourceLoader.load_threaded_get_status(scene_path, progress)
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				return ResourceLoader.load_threaded_get(scene_path) as PackedScene
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				return null
			_:
				return null
	return null


func _ensure_map_transition_overlay() -> void:
	if map_transition_rect != null and is_instance_valid(map_transition_rect):
		return
	map_transition_layer = CanvasLayer.new()
	map_transition_layer.name = "MapTransitionLayer"
	map_transition_layer.layer = 1000
	add_child(map_transition_layer)
	map_transition_snapshot = TextureRect.new()
	map_transition_snapshot.name = "MapTransitionSnapshot"
	map_transition_snapshot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_transition_snapshot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_transition_snapshot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_transition_snapshot.stretch_mode = TextureRect.STRETCH_SCALE
	map_transition_snapshot.visible = false
	map_transition_layer.add_child(map_transition_snapshot)

	map_transition_rect = ColorRect.new()
	map_transition_rect.name = "MapTransitionFade"
	map_transition_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_transition_rect.color = Color(0.005, 0.008, 0.015, 0.0)
	map_transition_rect.visible = false
	map_transition_layer.add_child(map_transition_rect)

	map_transition_content = CenterContainer.new()
	map_transition_content.name = "MapTransitionContent"
	map_transition_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_transition_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_transition_content.modulate.a = 0.0
	map_transition_content.visible = false
	map_transition_layer.add_child(map_transition_content)

	var layout := VBoxContainer.new()
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override("separation", 8)
	map_transition_content.add_child(layout)

	var indicator := MAP_TRANSITION_INDICATOR_SCRIPT.new() as Control
	indicator.custom_minimum_size = Vector2(48.0, 48.0)
	indicator.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	layout.add_child(indicator)

	var label := Label.new()
	label.text = LocalizationManager.text("common.loading")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.78, 0.86, 1.0, 0.94))
	layout.add_child(label)


func _uses_fullscreen_battle() -> bool:
	return SettingsManager.battle_ui_layout == "immersive" or (
		SettingsManager.battle_presentation_mode in ["2.5d", "3d"]
		and not OS.has_feature("web") and not OS.has_feature("mobile")
	)


func _begin_wild_encounter_transition() -> int:
	wild_encounter_transition.begin(WildEncounterTransition.STYLE_FULLSCREEN_FADE if _uses_fullscreen_battle() else WildEncounterTransition.STYLE_CLASSIC_WILD)
	return Time.get_ticks_msec()


func _begin_trainer_battle_transition(_trainer_data: Dictionary) -> int:
	wild_encounter_transition.begin(WildEncounterTransition.STYLE_FULLSCREEN_FADE if _uses_fullscreen_battle() else WildEncounterTransition.STYLE_CLASSIC_WILD)
	return Time.get_ticks_msec()


func _trainer_battle_transition_style(trainer_data: Dictionary) -> String:
	var configured_style := str(
		trainer_data.get(
			"battleTransitionStyle",
			trainer_data.get("battle_transition_style", "")
		)
	).strip_edges().to_lower()
	if configured_style in [
		WildEncounterTransition.STYLE_TRAINER,
		WildEncounterTransition.STYLE_SPECIAL_TRAINER,
	]:
		return configured_style

	var trainer_class := str(
		trainer_data.get("trainer_class", trainer_data.get("trainerClass", ""))
	).strip_edges().to_lower().replace(" ", "_").replace("-", "_")
	if trainer_class in [
		"rival",
		"gym_leader",
		"elite_four",
		"champion",
		"boss",
	]:
		return WildEncounterTransition.STYLE_SPECIAL_TRAINER
	return WildEncounterTransition.STYLE_TRAINER


func begin_pvp_battle_transition() -> void:
	if wild_encounter_transition == null or not is_instance_valid(wild_encounter_transition):
		return
	pvp_battle_transition_started_at_msec = Time.get_ticks_msec()
	wild_encounter_transition.begin(WildEncounterTransition.STYLE_FULLSCREEN_FADE if _uses_fullscreen_battle() else WildEncounterTransition.STYLE_RANKED)


func cancel_pvp_battle_transition() -> void:
	pvp_battle_transition_started_at_msec = -1
	await _cancel_wild_encounter_transition()


func _wait_for_pvp_battle_cover() -> void:
	if pvp_battle_transition_started_at_msec < 0:
		begin_pvp_battle_transition()
	await _wait_for_wild_encounter_cover(pvp_battle_transition_started_at_msec)


func _reveal_prepared_pvp_battle() -> void:
	var entering_battle := battle_instance
	pvp_battle_transition_started_at_msec = -1
	await _reveal_prepared_wild_battle()
	if not is_in_battle or active_battle_kind != "pvp" or not is_instance_valid(entering_battle) or battle_instance != entering_battle:
		return
	var spectator_source_kind := str(battle_instance.spectator_source_battle_kind)
	if battle_instance._is_spectator_battle() and spectator_source_kind == "wild":
		MusicManager.play_wild_battle_music()
	elif battle_instance._is_spectator_battle() and spectator_source_kind == "trainer":
		MusicManager.play_trainer_battle_music()
	else:
		MusicManager.play_pvp_battle_music()


func _reveal_prepared_training_ai_battle() -> void:
	var entering_battle := battle_instance
	await _reveal_prepared_wild_battle()
	if is_in_battle and active_battle_kind == "training_ai" and is_instance_valid(entering_battle) and battle_instance == entering_battle:
		MusicManager.play_trainer_battle_music()


func _wait_for_wild_encounter_cover(started_at_msec: int) -> void:
	if wild_encounter_transition.transition_style in [WildEncounterTransition.STYLE_CLASSIC_WILD, WildEncounterTransition.STYLE_FULLSCREEN_FADE]:
		return
	var elapsed_seconds := float(Time.get_ticks_msec() - started_at_msec) / 1000.0
	var minimum_seconds := WILD_ENCOUNTER_MINIMUM_COVER_SECONDS
	var remaining_seconds := maxf(minimum_seconds - elapsed_seconds, 0.0)
	if remaining_seconds > 0.0:
		await get_tree().create_timer(remaining_seconds).timeout
	await wild_encounter_transition.wait_until_covered()


func _trace_mobile_wild_transition(stage: String, started_at_msec: int) -> void:
	if OS.has_feature("mobile") and OS.is_debug_build():
		print("Mobile wild transition %s: %d ms" % [stage, Time.get_ticks_msec() - started_at_msec])


func _prepare_battle_instance_reveal() -> void:
	if is_instance_valid(battle_screen_host):
		return # The dedicated screen owns layout and its loading cover.
	if battle_instance == null or not (battle_instance is Control):
		return
	var battle_control := battle_instance as Control
	if is_instance_valid(classic_wild_backdrop):
		return # Classic is visible immediately; no entrance animation to prepare.
	battle_control.pivot_offset = battle_control.size * 0.5
	battle_control.modulate.a = 0.0
	battle_control.scale = Vector2(0.965, 0.965)


func _reveal_prepared_wild_battle() -> void:
	if is_instance_valid(battle_screen_host):
		battle_screen_host.request_reveal()
		await wild_encounter_transition.reveal()
		# The arena may already be visible while models are loading. The host
		# releases this wait only when preparation and the fade are both complete.
		if is_instance_valid(battle_screen_host):
			await battle_screen_host.wait_until_revealed()
		return
	if battle_instance == null or not (battle_instance is Control):
		await wild_encounter_transition.reveal()
		return

	var battle_control := battle_instance as Control
	if is_instance_valid(classic_wild_backdrop):
		battle_control.modulate.a = 1.0
		battle_control.scale = Vector2.ONE
		classic_wild_backdrop.color.a = WildEncounterTransition.CLASSIC_DIM_ALPHA
		await wild_encounter_transition.reveal()
		return
	var reveal_tween := create_tween().set_parallel(true)
	reveal_tween.tween_property(
		battle_control,
		"modulate:a",
		1.0,
		WILD_BATTLE_REVEAL_SECONDS
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reveal_tween.tween_property(
		battle_control,
		"scale",
		Vector2.ONE,
		WILD_BATTLE_REVEAL_SECONDS
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await wild_encounter_transition.reveal()
	# Both tweens may finish in the same slow frame. A completed tween can
	# still be valid during that processing pass, but its signal already fired.
	while reveal_tween.is_valid() and reveal_tween.is_running():
		await get_tree().process_frame


func _cancel_wild_encounter_transition() -> void:
	if wild_encounter_transition == null or not is_instance_valid(wild_encounter_transition):
		return
	await wild_encounter_transition.reveal()

func _resume_league_ceremony(map: Node) -> void:
	if not is_instance_valid(map) or map != GameState.current_map or has_node("LeagueCeremony"):
		return
	var ceremony := LeagueCeremony.new()
	ceremony.name = "LeagueCeremony"
	add_child(ceremony)
	await ceremony.run(self, map, WorldTransitionService)
	ceremony.queue_free()


func move_player_to_map(map: Node) -> void:
	var players: Node = map.get_node_or_null("Entities/Players")
	var player_parent: Node = players if players != null else map
		
	if player.get_parent() != null:
		player.get_parent().remove_child(player)
		
	player_parent.add_child(player)
	if _get_map_id(map) in [LeagueCeremony.CHAMPION, LeagueCeremony.HALL]:
		_resume_league_ceremony.call_deferred(map)
	_ensure_remote_players_container(map)
	if OS.has_feature("mobile"):
		# Start the party and local encounter-pool downloads as soon as a map is
		# entered, rather than waiting for the first battle to request each sprite.
		_schedule_current_map_web_sprite_prefetch.call_deferred()

func _position_player_at_spawn(map: Node, spawn_name: String, fallback_position: Vector2) -> void:
	var spawn_position: Vector2 = fallback_position
	var spawn: Node = map.get_node_or_null("Spawns/" + spawn_name)
	if spawn != null:
		spawn_position = spawn.global_position
	else:
		push_warning("World: spawn '%s' not found in %s. Using fallback position." % [spawn_name, map.name])

	spawn_position = _snap_world_position_to_map_tile_center(map, spawn_position)
	player.global_position = spawn_position
	player.target_position = spawn_position
	player.move_start_position = spawn_position
	player.is_moving = false
	player.set_idle_frame()
	if map.has_method("prepare_player_arrival"):
		map.call("prepare_player_arrival", spawn_name)
	if map.has_node("MapDoors"):
		map.get_node("MapDoors").call("prepare_player_arrival", spawn_name)
	_refresh_map_visual_depth_for_player(map)
	player.refresh_map_layers()
	_sync_player_activity_state_for_current_tile()
	if player.has_method("reset_pokemon_follower_position"):
		player.call("reset_pokemon_follower_position")

func _position_player_at_authorized_teleport_state(map: Node, state: Dictionary) -> Dictionary:
	var spawn_marker_value: Variant = state.get("spawnMarker", "")
	var spawn_marker := ""
	if spawn_marker_value != null:
		spawn_marker = str(spawn_marker_value).strip_edges()
	if spawn_marker != "":
		var spawn: Node = map.get_node_or_null("Spawns/" + spawn_marker)
		if spawn == null:
			return {
				"success": false,
				"error": "Teleport spawn marker '%s' was not found in %s." % [spawn_marker, map.name],
			}

		var spawn_position := _snap_world_position_to_map_tile_center(map, (spawn as Node2D).global_position)
		player.global_position = spawn_position
		player.target_position = spawn_position
		player.move_start_position = spawn_position
		player.is_moving = false
		player.last_direction = _direction_from_name(str(state.get("facingDirection", "down")))
		player.set_idle_frame()
		if map.has_method("prepare_player_arrival"):
			map.call("prepare_player_arrival", spawn_marker)
		if map.has_node("MapDoors"):
			map.get_node("MapDoors").call("prepare_player_arrival", spawn_marker)
		_refresh_map_visual_depth_for_player(map)
		player.refresh_map_layers()
		_sync_player_activity_state_for_current_tile()
		_restore_land_mount_from_state(state)
		if player.has_method("reset_pokemon_follower_position"):
			player.call("reset_pokemon_follower_position")
		GameState.player_position = spawn_position
		GameState.player_direction = player.last_direction
		GameState.has_player_position = true
		return {"success": true}

	_position_player_at_saved_state(map, state)
	return {"success": true}

func _position_player_at_saved_state(map: Node, state: Dictionary) -> void:
	var position_data: Dictionary = _dictionary_from_value(state.get("position", {}))
	var saved_position: Vector2 = Vector2(
		float(position_data.get("x", player.global_position.x)),
		float(position_data.get("y", player.global_position.y))
	)
	saved_position = _snap_world_position_to_map_tile_center(map, saved_position)
	if map.has_method("get_safe_restored_player_position"):
		saved_position = map.call("get_safe_restored_player_position", saved_position)

	player.global_position = saved_position
	player.target_position = saved_position
	player.move_start_position = saved_position
	player.is_moving = false
	player.last_direction = _direction_from_name(str(state.get("facingDirection", "down")))
	player.set_idle_frame()
	_refresh_map_visual_depth_for_player(map)
	player.refresh_map_layers()
	_sync_player_activity_state_for_current_tile()
	_restore_land_mount_from_state(state)
	if player.has_method("reset_pokemon_follower_position"):
		player.call("reset_pokemon_follower_position")
	GameState.player_position = saved_position
	GameState.player_direction = player.last_direction
	GameState.has_player_position = true


func _restore_land_mount_from_state(state: Dictionary) -> void:
	var saved_mount_id := _optional_string(state.get("mountId", "")).to_lower()
	if (
		not saved_mount_id.is_empty()
		and player.has_method("restore_land_mount")
	):
		player.call("restore_land_mount", saved_mount_id)


func _sync_player_activity_state_for_current_tile() -> void:
	if player != null and player.has_method("sync_activity_state_for_current_tile"):
		player.call("sync_activity_state_for_current_tile")


func _refresh_map_visual_depth_for_player(map: Node) -> void:
	# Do this as part of positioning, rather than after the asynchronous login
	# recovery finishes. A saved jail position must be correctly layered before
	# any acknowledgement or activity-recovery request can delay the first frame.
	_normalize_map_depth_layer_z_indices(map)
	player.refresh_visual_depth()


func _setup_initial_world_state() -> void:
	var first_map: Node = $CurrentMap.get_child(0)
	var saved_state: Dictionary = {}
	var prepared_map_scene: PackedScene
	var recovered_blackout_loss := 0
	if GameState.has_prepared_world_state():
		var prepared_state: Dictionary = GameState.consume_prepared_world_state()
		prepared_map_scene = prepared_state.get("mapScene") as PackedScene
		recovered_blackout_loss = int(prepared_state.get("blackoutLoss", 0))
		if bool(prepared_state.get("hasSavedState", false)):
			saved_state = _dictionary_from_value(prepared_state.get("savedState", {}))
	else:
		await _load_player_party_state()
		var saved_state_response: Dictionary = await PlayerGameStateService.load_player_position()
		if bool(saved_state_response.get("trainerRewardRecovered", false)):
			# Position recovery may settle a durably earned trainer reward after
			# the normal party bootstrap. Refresh those projections before play.
			await _load_player_party_state()
			var recovered_wallet: Dictionary = await PlayerWalletService.load_wallet()
			PlayerWalletService.apply_wallet_result(recovered_wallet)
			await InventoryService.load_inventory()
			await PlayerGameStateService.refresh_story()
		if bool(saved_state_response.get("success", false)) and bool(saved_state_response.get("hasState", false)):
			saved_state = _dictionary_from_value(saved_state_response.get("state", {}))
			_apply_saved_appearance_state(saved_state)
		elif not bool(saved_state_response.get("success", false)):
			push_warning("World: player position load failed: %s" % str(saved_state_response.get("error", "Unknown error")))

	var initial_map: Node = first_map
	var saved_scene_path := _resolve_saved_map_scene_path(
		str(saved_state.get("mapScenePath", ""))
	)
	var first_path: String = first_map.get_instance_path() if first_map is InstancePlaceholder else _get_map_scene_path(first_map)
	if saved_scene_path != "" and saved_scene_path != first_path:
		var saved_map: Node = _instantiate_map(saved_scene_path, prepared_map_scene)
		if saved_map != null:
			_clear_current_map()
			var map_ready_started := Time.get_ticks_usec()
			$CurrentMap.add_child(saved_map)
			StartupTiming.record("saved_map_ready", map_ready_started)
			initial_map = saved_map
		else:
			push_warning("World: saved map '%s' could not be loaded. Falling back to initial map." % saved_scene_path)

	# A restored city never needs to load the house, portraits or story nodes.
	if initial_map is InstancePlaceholder:
		initial_map = _load_starting_house(initial_map, prepared_map_scene)
	_configure_authorized_map_instance(initial_map, saved_state)
	GameState.current_map = initial_map
	_normalize_map_tree_layer_z_indices(initial_map)
	_apply_day_night_for_map(initial_map)
	_apply_weather_for_map(initial_map)
	MusicManager.play_map_music(initial_map)
	move_player_to_map(initial_map)

	if not saved_state.is_empty():
		_apply_saved_appearance_state(saved_state)
		_position_player_at_saved_state(initial_map, saved_state)
		current_teleport_revision = int(saved_state.get("teleportRevision", current_teleport_revision))
		last_saved_position_signature = _get_current_player_position_signature(true)
		if bool(saved_state.get("teleportAcknowledgementRequired", false)):
			var ack_result: Dictionary = await _ack_authorized_teleport_state(saved_state)
			if not bool(ack_result.get("success", false)):
				_mark_authorized_teleport_apply_failed()
				push_warning(
					"World: pending teleport acknowledgement recovery failed: %s"
					% str(ack_result.get("error", "Unknown error"))
				)
	elif not GameState.has_player_position:
		_position_player_at_spawn(initial_map, initial_spawn_name, player.global_position)
		if GameState.gameplay_reset_in_progress:
			await _persist_initial_player_position_during_reset(initial_spawn_name)
		else:
			_save_current_player_position_if_changed.call_deferred(true, initial_spawn_name)

	_apply_camera_limits_for_map(initial_map)
	player.refresh_map_layers()
	if recovered_blackout_loss > 0:
		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text("ui.world.blackout.money_lost", {"amount": recovered_blackout_loss})
		)
	var recovery_started := Time.get_ticks_usec()
	await _await_current_map_desktop_arena()
	StartupTiming.record("desktop_arena", recovery_started)
	recovery_started = Time.get_ticks_usec()
	var wild_resume := await _resume_saved_wild_battle(saved_state)
	StartupTiming.record("battle_recovery", recovery_started)
	# Preserve a live or temporarily unreachable wild battle binding. Only a
	# confirmed absent/expired battle may cross into the fresh overworld boundary.
	if not bool(wild_resume.get("resumed", false)) and not bool(wild_resume.get("retryable", false)):
		recovery_started = Time.get_ticks_usec()
		await _save_player_activity_state("idle")
		StartupTiming.record("idle_recovery", recovery_started)
		WorldPresenceService.connect_presence.call_deferred()
		_publish_world_presence.call_deferred(true)


func _setup_web_demo_world() -> void:
	var saved_state: Dictionary = {}
	if GameState.has_prepared_world_state():
		# The loading screen has already hydrated the account and position. Consume
		# that state before the first await so the PlayersHouse placeholder from
		# world.tscn can never be rendered as an intermediate browser frame.
		var prepared_state: Dictionary = GameState.consume_prepared_world_state()
		if bool(prepared_state.get("hasSavedState", false)):
			saved_state = _dictionary_from_value(prepared_state.get("savedState", {}))
	else:
		# Keep direct world-scene launches usable for development and recovery.
		StoryService.reset_story()
		var bootstrap_response: Dictionary = await PlayerGameStateService.bootstrap_story()
		if not bool(bootstrap_response.get("success", false)):
			push_warning("World: shared story bootstrap failed: %s" % str(bootstrap_response.get("error", "Unknown error")))
			_return_web_demo_to_login(str(bootstrap_response.get("error", "Could not prepare your story progress. Please try again.")))
			return
		var profile_response: Dictionary = await PlayerGameStateService.load_player_profile()
		if not bool(profile_response.get("success", false)):
			push_warning("World: shared player profile load failed: %s" % str(profile_response.get("error", "Unknown error")))
			_return_web_demo_to_login(str(profile_response.get("error", "Could not load your Trainer profile. Please try again.")))
			return
		_apply_web_demo_profile(profile_response)
		var saved_state_response: Dictionary = await PlayerGameStateService.load_player_position()
		if not bool(saved_state_response.get("success", false)):
			push_warning("World: browser demo position load failed: %s" % str(saved_state_response.get("error", "Unknown error")))
			_return_web_demo_to_login(str(saved_state_response.get("error", "Could not load your browser position. Please try again.")))
			return
		saved_state = _dictionary_from_value(saved_state_response.get("state", {}))
	var saved_scene_path := _resolve_saved_map_scene_path(str(saved_state.get("mapScenePath", "")))
	if not ResourceLoader.exists(saved_scene_path):
		# Login has already mounted the saved map. Only direct world-scene
		# launches need the asynchronous recovery path here.
		var assets := await WebAssetModuleService.ensure_scene_available(saved_scene_path)
		if not bool(assets.get("success", false)):
			_return_web_demo_to_login(str(assets.get("error", "Could not download your map. Please try again.")))
			return
	if saved_scene_path.is_empty() or not ResourceLoader.exists(saved_scene_path):
		push_error("World: browser demo returned an unavailable map: %s" % saved_scene_path)
		_return_web_demo_to_login("Your saved location is unavailable in the browser version. Download the game client to continue from that location.")
		return
	var initial_map := _instantiate_map(saved_scene_path)
	if initial_map == null:
		push_error("World: browser demo could not instantiate map: %s" % saved_scene_path)
		_return_web_demo_to_login("Could not open your saved browser location. Please try again.")
		return
	_clear_current_map()
	$CurrentMap.add_child(initial_map)
	GameState.current_map = initial_map
	JavaScriptBridge.eval("window.pokeaetherPreview = window.pokeaetherPreview || {}; window.pokeaetherPreview.worldReady = true", true)
	_normalize_map_tree_layer_z_indices(initial_map)
	_apply_day_night_for_map(initial_map)
	_apply_weather_for_map(initial_map)
	MusicManager.play_map_music(initial_map)
	move_player_to_map(initial_map)
	_position_player_at_saved_state(initial_map, saved_state)
	current_teleport_revision = int(saved_state.get("teleportRevision", current_teleport_revision))
	_apply_camera_limits_for_map(initial_map)
	player.refresh_map_layers()
	last_saved_position_signature = _get_current_player_position_signature(true)
	_schedule_current_map_web_sprite_prefetch()
	var story_response: Dictionary = await PlayerGameStateService.refresh_story()
	if not bool(story_response.get("success", false)):
		push_warning("World: browser demo story load failed: %s" % str(story_response.get("error", "Unknown error")))
	if bool(saved_state.get("teleportAcknowledgementRequired", false)):
		var ack_result: Dictionary = await _ack_authorized_teleport_state(saved_state)
		if not bool(ack_result.get("success", false)):
			_mark_authorized_teleport_apply_failed()
			push_warning(
				"World: pending browser teleport acknowledgement recovery failed: %s"
				% str(ack_result.get("error", "Unknown error"))
			)
	var resumed := await _resume_saved_wild_battle(saved_state)
	if not bool(resumed.get("resumed", false)) and not bool(resumed.get("retryable", false)):
		await _save_player_activity_state("idle")
	WorldPresenceService.connect_presence.call_deferred()
	_publish_world_presence.call_deferred(true)


func _return_web_demo_to_login(message: String) -> void:
	AuthService.set_pending_login_notice(message)
	var error: Error = get_tree().change_scene_to_file(LOGIN_SCENE_PATH)
	if error != OK:
		push_error("World: failed to return to login: %s" % error_string(error))


func _apply_web_demo_profile(profile_response: Dictionary) -> void:
	var user := _dictionary_from_value(profile_response.get("user", {}))
	PlayerSave.apply_account_identity(user if not user.is_empty() else AuthService.current_user)
	var party_response := _dictionary_from_value(profile_response.get("party", {}))
	var party_value: Variant = party_response.get("party", [])
	PlayerSave.replace_party_from_state(party_value as Array if party_value is Array else [])
	var preferences := _dictionary_from_value(profile_response.get("preferences", {}))
	GameState.show_follower = bool(preferences.get("showFollower", GameState.show_follower))
	GameState.repel_enabled = bool(preferences.get("showRepel", GameState.repel_enabled))
	RepelService.apply_initial_state(preferences)
	GameState.running_shoes_enabled = bool(preferences.get("runningShoes", GameState.running_shoes_enabled))
	var wallet := _dictionary_from_value(profile_response.get("wallet", {}))
	PlayerSave.money = maxi(int(wallet.get("money", PlayerSave.money)), 0)
	PlayerSave.bank_money = maxi(int(wallet.get("bank_money", PlayerSave.bank_money)), 0)
	PlayerSave.gems = maxi(int(wallet.get("gems", PlayerSave.gems)), 0)
	PlayerSave.aetherite = maxi(int(wallet.get("aetherite", PlayerSave.aetherite)), 0)
	PlayerSave.battle_points = maxi(int(wallet.get("battle_points", PlayerSave.battle_points)), 0)
	PlayerSave.casino_tokens = maxi(int(wallet.get("casino_tokens", PlayerSave.casino_tokens)), 0)
	StoryService.apply_story(_dictionary_from_value(profile_response.get("story", {})))
	var position_response := _dictionary_from_value(profile_response.get("position", {}))
	var profile_state := _dictionary_from_value(position_response.get("state", {}))
	var appearance := _dictionary_from_value(profile_state.get("appearance", {}))
	if not appearance.is_empty():
		PlayerSave.apply_appearance_state(appearance)
		confirmed_appearance_state = appearance.duplicate(true)
		if player != null and player.has_method("refresh_appearance"):
			player.call("refresh_appearance")


func _apply_web_demo_transition_state(state: Dictionary) -> Dictionary:
	authorized_teleport_in_progress = true
	if player == null:
		cancel_authorized_teleport_effect()
		return {"success": false, "error": "World player is not ready."}
	var target_scene_path := _resolve_saved_map_scene_path(str(state.get("mapScenePath", "")))
	var assets := await WebAssetModuleService.ensure_scene_available(target_scene_path)
	if not bool(assets.get("success", false)):
		cancel_authorized_teleport_effect()
		is_loading_map = false
		return assets
	if target_scene_path.is_empty() or not ResourceLoader.exists(target_scene_path):
		cancel_authorized_teleport_effect()
		return {"success": false, "error": "Browser demo map is unavailable."}
	if not authorized_teleport_locked_overworld:
		GameState.acquire_overworld_input_lock(AUTHORIZED_TELEPORT_INPUT_LOCK_OWNER)
		authorized_teleport_locked_overworld = true
	is_loading_map = true
	var current_scene_path := _get_map_scene_path(GameState.current_map)
	var target_map: Node = GameState.current_map
	var changes_map := current_scene_path != target_scene_path
	# Reparenting during a browser transition clears transient activities. Keep
	# the selected land mount so exterior demo maps retain the riding state;
	# restore_land_mount still rejects interiors and unavailable mounts.
	var land_mount_id_to_restore := str(player.call("get_active_land_mount_id")) \
		if player.has_method("get_active_land_mount_id") \
		else ""
	if changes_map:
		var packed_scene := await _cover_and_load_map(target_scene_path)
		if packed_scene == null:
			await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
			cancel_authorized_teleport_effect()
			is_loading_map = false
			return {"success": false, "error": "Browser demo map could not be loaded."}
		target_map = packed_scene.instantiate()
		_clear_current_map()
		$CurrentMap.add_child(target_map)
		GameState.current_map = target_map
		_normalize_map_depth_layer_z_indices(target_map)
		_apply_day_night_for_map(target_map)
		_apply_weather_for_map(target_map)
		MusicManager.play_map_music(target_map)
	move_player_to_map(target_map)
	if player.has_method("reset_movement_state"):
		player.call("reset_movement_state")
	var position_result := _position_player_at_authorized_teleport_state(target_map, state)
	if not bool(position_result.get("success", false)):
		cancel_authorized_teleport_effect()
		is_loading_map = false
		return position_result
	_apply_camera_limits_for_map(target_map)
	if (
		not land_mount_id_to_restore.is_empty()
		and player.has_method("restore_land_mount")
		and (
			not player.has_method("is_surfing_activity_active")
			or not bool(player.call("is_surfing_activity_active"))
		)
	):
		player.call("restore_land_mount", land_mount_id_to_restore)
	if changes_map:
		await _fade_map_transition(0.0, MAP_FADE_IN_SECONDS)
		_schedule_current_map_web_sprite_prefetch()
	current_teleport_revision = int(state.get("teleportRevision", current_teleport_revision))
	if bool(state.get("teleportAcknowledgementRequired", false)):
		var ack_result: Dictionary = await _ack_authorized_teleport_state(state)
		if not bool(ack_result.get("success", false)):
			_mark_authorized_teleport_apply_failed()
			return {
				"success": false,
				"error": str(ack_result.get("error", "Could not acknowledge browser teleport.")),
			}
	if pending_teleport_effect != TeleportEffect.NONE:
		await _play_local_aethernet_effect("arrive", false)
		pending_teleport_effect = TeleportEffect.NONE
		_set_aethernet_effect_presence("")
	last_saved_position_signature = _get_current_player_position_signature(true)
	authorized_teleport_in_progress = false
	is_loading_map = false
	if authorized_teleport_locked_overworld:
		GameState.release_overworld_input_lock(AUTHORIZED_TELEPORT_INPUT_LOCK_OWNER)
	authorized_teleport_locked_overworld = false
	WorldPresenceService.connect_presence.call_deferred()
	_publish_world_presence.call_deferred(true)
	return {"success": true}


func _resume_saved_wild_battle(saved_state: Dictionary) -> Dictionary:
	if str(_dictionary_from_value(saved_state.get("activityContext", {})).get("kind", "")) == "coop":
		_setup_coop_controls()
		var coop_result: Dictionary = await CoopService.refresh()
		if coop_result.get("success", false) and CoopService.activity.is_empty():
			return {"resumed": false, "retryable": false}
		if CoopService.activity.is_empty():
			var context := _dictionary_from_value(saved_state.get("activityContext", {}))
			CoopService.activity = {"reservationId": context.get("reservationId", ""),
				"battleId": context.get("battleId", ""), "status": "starting", "canCancel": false}
		_on_coop_state_changed()
		return {"resumed": true, "retryable": false}
	if str(_dictionary_from_value(saved_state.get("activityContext", {})).get("kind", "")) == "trainer":
		return await _resume_saved_trainer_battle(saved_state)
	wild_battle_resume_pending = false
	var activity_context := _dictionary_from_value(saved_state.get("activityContext", {}))
	if (
		str(saved_state.get("activityState", "")).strip_edges().to_lower() != "battle"
		or str(activity_context.get("kind", "")).strip_edges().to_lower() != "wild"
		or str(activity_context.get("battleId", "")).strip_edges().is_empty()
	):
		return {"resumed": false, "retryable": false}
	is_in_battle = true
	active_battle_kind = "wild"
	active_battle_id = str(activity_context.get("battleId", ""))
	_lock_overworld_for_battle()

	var request := HTTPRequest.new()
	add_child(request)
	var response: Dictionary = {}
	for attempt in range(3):
		response = await BattleApiClient.resume_wild_battle(request)
		if bool(response.get("success", false)) or int(response.get("status", 0)) in range(400, 500):
			break
		if attempt < 2:
			await get_tree().create_timer(0.35).timeout
	request.queue_free()
	if not bool(response.get("success", false)):
		push_warning(
			"World: active wild battle resume temporarily failed: %s"
			% str(response.get("error", "Unknown error"))
		)
		_abort_battle_start(true)
		wild_battle_resume_pending = true
		return {"resumed": false, "retryable": true}
	if not bool(response.get("resumable", false)):
		_abort_battle_start(true)
		return {"resumed": false, "retryable": false}

	if not await EncounterGuardService.ensure_unlocked(response.get("encounterGuard")):
		return {"resumed": false, "retryable": false}

	var wild_pokemon_data := _dictionary_from_value(response.get("wildPokemon", {}))
	var wild_pokemon: Pokemon = PokemonFactory.create_pokemon_from_backend_payload(wild_pokemon_data)
	if wild_pokemon == null or PlayerSave.party.is_empty():
		push_warning("World: active wild battle resume returned invalid Pokemon data.")
		_abort_battle_start(true)
		wild_battle_resume_pending = true
		return {"resumed": false, "retryable": true}
	var lead_slot := PlayerSave.get_first_usable_party_slot()
	var player_pokemon: Pokemon = PlayerSave.party[maxi(lead_slot - 1, 0)] as Pokemon
	if player_pokemon == null:
		_abort_battle_start(true)
		wild_battle_resume_pending = true
		return {"resumed": false, "retryable": true}

	active_battle_id = str(response.get("battleId", activity_context.get("battleId", "")))
	active_wild_pokemon_species = wild_pokemon.species
	active_wild_encounter_type = str(response.get("encounterType", "")).strip_edges().to_lower()
	active_wild_replay_shiny = wild_pokemon.shiny
	_publish_world_presence(true)
	await _prefetch_web_battle_sprites(response)
	if not _mount_battle_ui():
		_abort_battle_start(true)
		wild_battle_resume_pending = true
		return {"resumed": false, "retryable": true}

	var battle_environment_id := _resolve_battle_environment_id(
		"wild",
		response,
		active_wild_encounter_type
	)
	MusicManager.play_wild_battle_music()
	if not await battle_instance.resume_wild_battle_from_response(
		player_pokemon,
		wild_pokemon,
		response,
		battle_environment_id
	):
		_abort_battle_start(true)
		wild_battle_resume_pending = true
		return {"resumed": false, "retryable": true}
	return {"resumed": true, "retryable": false}


func _resume_saved_trainer_battle(saved_state: Dictionary) -> Dictionary:
	if trainer_resume_request_in_progress:
		return {"resumed": false, "retryable": true}
	var context := _dictionary_from_value(saved_state.get("activityContext", {}))
	if str(saved_state.get("activityState", "")) != "battle" or str(context.get("battleId", "")).is_empty():
		return {"resumed": false, "retryable": false}
	trainer_resume_request_in_progress = true
	wild_battle_resume_pending = true
	if not is_in_battle:
		is_in_battle = true
		active_battle_kind = "trainer"
		active_battle_id = str(context["battleId"])
		_lock_overworld_for_battle()
	var request := HTTPRequest.new()
	add_child(request)
	var response: Dictionary = {}
	for attempt in range(3):
		response = await BattleApiClient.resume_trainer_battle(request)
		if bool(response.get("success", false)) or int(response.get("status", 0)) in [401, 403]:
			break
		if attempt < 2:
			await get_tree().create_timer(0.35).timeout
	request.queue_free()
	trainer_resume_request_in_progress = false
	if not bool(response.get("success", false)):
		_show_trainer_resume_retry(saved_state)
		return {"resumed": false, "retryable": true}
	if not bool(response.get("resumable", false)):
		if response.has("weeklyBossResult"):
			await _recover_weekly_boss_result(str(context["battleId"]))
		var recovery := _dictionary_from_value(response.get("recovery", {}))
		if bool(recovery.get("hasState", false)):
			await _load_player_party_state()
			var wallet: Dictionary = await PlayerWalletService.load_wallet()
			PlayerWalletService.apply_wallet_result(wallet)
			await InventoryService.load_inventory()
			await PlayerGameStateService.refresh_story()
			GameState.set_prepared_world_state({
				"hasSavedState": true, "savedState": recovery.get("state", {}),
				"blackoutLoss": int(recovery.get("blackoutLoss", 0)),
			})
		wild_battle_resume_pending = false
		_abort_battle_start(true)
		# Expiry/reward recovery can authoritatively change party and position.
		# Re-enter through normal saved-world loading and teleport acknowledgement.
		get_tree().call_deferred("reload_current_scene")
		return {"resumed": false, "retryable": false}
	var trainer_data := TrainerMetadataService._normalize_trainer_metadata(
		str(response.get("trainerId", "")), _dictionary_from_value(response.get("trainerData", {}))
	)
	if PlayerSave.party.is_empty() or str(trainer_data.get("id", "")).is_empty():
		_show_trainer_resume_retry(saved_state)
		return {"resumed": false, "retryable": true}
	active_weekly_boss_id = str(response.get("weeklyBossId", ""))
	if not active_weekly_boss_id.is_empty():
		trainer_data["_battle_sprite_frames"] = FollowerSpriteService.get_sprite_frames(str(response.get("trainerData", {}).get("speciesId", active_weekly_boss_id)), false)
	var lead_slot := maxi(PlayerSave.get_first_usable_party_slot() - 1, 0)
	var player_pokemon := PlayerSave.party[lead_slot] as Pokemon
	active_trainer_id = str(trainer_data["id"])
	active_trainer_name = str(trainer_data.get("name", "Trainer"))
	active_trainer_outro_dialogue_id = str(trainer_data.get("outroDialogueId", ""))
	active_trainer_is_rematch = bool(response.get("isRematch", false))
	active_battle_id = str(response.get("battleId", context["battleId"]))
	_publish_world_presence(true)
	await _prefetch_web_battle_sprites(response)
	if player_pokemon == null or not _mount_battle_ui():
		_show_trainer_resume_retry(saved_state)
		return {"resumed": false, "retryable": true}
	MusicManager.play_trainer_battle_music(TrainerBattleMusicResolverScript.resolve_track_id(trainer_data))
	if not await battle_instance.resume_trainer_battle_from_response(
		player_pokemon, trainer_data, response, _resolve_battle_environment_id("trainer", trainer_data)
	):
		_clear_battle_ui_instance()
		_show_trainer_resume_retry(saved_state)
		return {"resumed": false, "retryable": true}
	wild_battle_resume_pending = false
	return {"resumed": true, "retryable": false}


func _show_trainer_resume_retry(saved_state: Dictionary) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = LocalizationManager.text("battle.resume.title")
	dialog.dialog_text = LocalizationManager.text("battle.resume.retry_message")
	dialog.ok_button_text = LocalizationManager.text("battle.resume.retry")
	dialog.cancel_button_text = LocalizationManager.text("battle.resume.login")
	dialog.exclusive = true
	add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		_resume_saved_trainer_battle.call_deferred(saved_state)
	)
	dialog.canceled.connect(func():
		dialog.queue_free()
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, "ui_overlay", "_force_session_logout", "")
	)
	dialog.popup_centered(Vector2i(460, 180))


func _resolve_saved_map_scene_path(scene_path: String) -> String:
	return SavedMapScenePathResolver.resolve(scene_path)


func _apply_day_night_for_map(map_node: Node) -> void:
	if day_night_controller != null:
		day_night_controller.apply_map(map_node)
	if cave_visibility_controller != null and cave_visibility_controller.apply_map(map_node):
		get_tree().call_group.call_deferred(
			"ui_overlay", "add_system_message",
			LocalizationManager.text("ui.field_move.dark_cave_hint")
		)


func _apply_weather_for_map(map_node: Node) -> void:
	if weather_controller != null:
		weather_controller.clear_debug_weather()
		weather_controller.set_server_weather(OverworldWeatherController.WEATHER_CLEAR)
		weather_controller.apply_map(map_node)


func _on_world_presence_weather_changed(weather_state: Dictionary) -> void:
	if weather_controller == null or GameState.current_map == null:
		return
	var map_id := str(weather_state.get("mapId", "")).strip_edges()
	if map_id == "" or map_id != _get_map_id(GameState.current_map):
		return
	weather_controller.set_server_weather(str(weather_state.get("weather", OverworldWeatherController.WEATHER_CLEAR)))


func use_direct_field_move(move_id: String, source: Dictionary) -> Dictionary:
	if is_in_battle:
		return {
			"success": false,
			"error": LocalizationManager.text("ui.field_move.error.in_battle"),
		}
	if is_loading_map:
		return {
			"success": false,
			"error": LocalizationManager.text("ui.field_move.error.map_loading"),
		}
	var normalized_move_id := move_id.strip_edges().to_lower().replace("_", "-").replace(" ", "-")
	if normalized_move_id != "flash":
		return {
			"success": false,
			"error": LocalizationManager.text("ui.field_move.error.not_implemented"),
		}
	if field_move_flash_light == null:
		return {
			"success": false,
			"error": LocalizationManager.text("ui.field_move.error.flash_not_ready"),
		}
	var result: Dictionary = field_move_flash_light.activate()
	if not bool(result.get("success", false)):
		return result
	if bool(result.get("deactivated", false)):
		result["message"] = LocalizationManager.text("ui.field_move.flash_off")
		return result
	var charm_name := str(source.get("itemName", "")).strip_edges()
	if charm_name != "":
		result["message"] = LocalizationManager.text(
			"ui.field_move.item_lit_area",
			{"item": charm_name}
		)
		return result
	var pokemon: Pokemon = source.get("pokemon") as Pokemon
	var pokemon_name := (
		_localized_world_species_name(pokemon.species, pokemon.species)
		if pokemon != null
		else LocalizationManager.text("pokemon.yours")
	)
	result["message"] = LocalizationManager.text(
		"ui.field_move.pokemon_used",
		{
			"pokemon": pokemon_name,
			"move": _localized_world_move_name("flash", "Flash"),
		}
	)
	return result


func _validate_active_flash_source() -> void:
	if field_move_flash_light == null or not field_move_flash_light.active:
		return
	var availability: Dictionary = FieldMoveService.can_use_field_move("flash")
	if bool(availability.get("success", false)):
		return
	field_move_flash_light.deactivate()
	get_tree().call_group(
		"ui_overlay",
		"add_system_message",
		LocalizationManager.text("ui.field_move.flash_source_lost")
	)


func _instantiate_map(scene_path: String, prepared_scene: PackedScene = null) -> Node:
	var started := Time.get_ticks_usec()
	var target_scene := prepared_scene
	if target_scene == null or target_scene.resource_path != scene_path:
		target_scene = load(scene_path) as PackedScene
	if target_scene == null:
		return null
	var map := target_scene.instantiate()
	StartupTiming.record("saved_map_instantiate", started)
	return map


func _clear_current_map() -> void:
	for child in $CurrentMap.get_children():
		$CurrentMap.remove_child(child)
		child.queue_free()


func _apply_camera_limits_for_map(map: Node) -> void:
	var bounds := _get_map_visual_bounds(map)
	if bool(bounds.get("valid", false)):
		OutdoorMapMaskScript.apply(map, bounds["rect"])
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return

	if not bool(bounds.get("valid", false)):
		return

	var rect: Rect2 = bounds["rect"]
	camera.limit_left = floori(rect.position.x)
	camera.limit_top = floori(rect.position.y)
	camera.limit_right = ceili(rect.position.x + rect.size.x)
	camera.limit_bottom = ceili(rect.position.y + rect.size.y)
	camera.reset_smoothing()
	camera.force_update_scroll()


func _get_map_visual_bounds(map: Node) -> Dictionary:
	var visual_bounds := _get_generated_visual_bounds(map)
	if bool(visual_bounds.get("valid", false)):
		return visual_bounds

	return _get_tilemap_layer_bounds(map)


func _get_generated_visual_bounds(map: Node) -> Dictionary:
	var visuals := map.get_node_or_null("Visuals") as Node2D
	if visuals == null or not visuals.has_meta("tiled_visual_map"):
		return {"valid": false}

	var metadata: Dictionary = visuals.get_meta("tiled_visual_map")
	var width := int(metadata.get("width", 0))
	var height := int(metadata.get("height", 0))
	var tile_width := int(metadata.get("tile_width", 0))
	var tile_height := int(metadata.get("tile_height", 0))
	if width <= 0 or height <= 0 or tile_width <= 0 or tile_height <= 0:
		return {"valid": false}

	var top_left := visuals.global_position
	return {
		"valid": true,
		"rect": Rect2(top_left, Vector2(width * tile_width, height * tile_height)),
	}


func _get_tilemap_layer_bounds(map: Node) -> Dictionary:
	var rect := Rect2()
	var has_rect := false
	var layers := _collect_tilemap_layers(map)
	for layer: TileMapLayer in layers:
		if not layer.visible:
			continue

		var used_rect := layer.get_used_rect()
		if used_rect.size == Vector2i.ZERO:
			continue

		var top_left := layer.to_global(layer.map_to_local(used_rect.position) - Vector2(TILE_SIZE, TILE_SIZE) * 0.5)
		var bottom_right_cell := used_rect.position + used_rect.size
		var bottom_right := layer.to_global(layer.map_to_local(bottom_right_cell) - Vector2(TILE_SIZE, TILE_SIZE) * 0.5)
		var layer_rect := Rect2(top_left, bottom_right - top_left).abs()
		if has_rect:
			rect = rect.merge(layer_rect)
		else:
			rect = layer_rect
			has_rect = true

	return {
		"valid": has_rect,
		"rect": rect,
	}


func _collect_tilemap_layers(root: Node) -> Array[TileMapLayer]:
	var layers: Array[TileMapLayer] = []
	_collect_tilemap_layers_recursive(root, layers)
	return layers


func _collect_tilemap_layers_recursive(node: Node, layers: Array[TileMapLayer]) -> void:
	if node is TileMapLayer:
		layers.append(node as TileMapLayer)

	for child: Node in node.get_children():
		_collect_tilemap_layers_recursive(child, layers)

func _normalize_map_tree_layer_z_indices(map: Node) -> void:
	var trees_root: Node = map.get_node_or_null(TREE_LAYER_ROOT_NAME)
	if trees_root == null:
		return

	_normalize_tree_layer_z_indices_recursive(trees_root)

func _normalize_map_depth_layer_z_indices(map: Node) -> void:
	if map == null:
		return

	AetherClashJailDepthScript.split_jail_bars_for_depth_sorting(map)
	_normalize_map_tree_layer_z_indices(map)
	_build_tall_grass_visual_depth_rows(map)
	_build_decorative_visual_depth_rows(map)
	_build_structure_top_visual_depth_groups(map)
	# Include the row/crown layers created above in the lighting batches.
	NightLightRenderingScript.configure_map(map)


func _normalize_tree_layer_z_indices_recursive(node: Node) -> void:
	if node is TileMapLayer:
		var tile_map_layer: TileMapLayer = node as TileMapLayer
		var used_rect: Rect2i = tile_map_layer.get_used_rect()
		if used_rect.size != Vector2i.ZERO:
			var layer_bottom_y: float = tile_map_layer.global_position.y + float(used_rect.position.y + used_rect.size.y) * TILE_SIZE
			tile_map_layer.z_as_relative = false
			tile_map_layer.z_index = clampi(floori(layer_bottom_y), TREE_LAYER_Z_MIN, TREE_LAYER_Z_MAX)

	for child: Node in node.get_children():
		_normalize_tree_layer_z_indices_recursive(child)

func _build_tall_grass_visual_depth_rows(map: Node) -> void:
	var grass_layers: Array[TileMapLayer] = []
	_collect_tall_grass_visual_layers_recursive(map, grass_layers)

	for grass_layer: TileMapLayer in grass_layers:
		if bool(grass_layer.get_meta(TALL_GRASS_DEPTH_ROWS_BUILT_META, false)):
			continue
		var row_group := TallGrassDepthSortingScript.build_depth_rows(
			grass_layer,
			grass_layer.get_used_cells(),
			TREE_LAYER_Z_MIN,
			TREE_LAYER_Z_MAX,
			false,
			"%sDepthRows" % grass_layer.name
		)
		if row_group == null:
			continue
		grass_layer.visible = false
		grass_layer.set_meta(TALL_GRASS_DEPTH_ROWS_BUILT_META, true)

	if not grass_layers.is_empty():
		return
	var legacy_match := TallGrassDepthSortingScript.find_legacy_grass_visual_source(map)
	if legacy_match.is_empty():
		return
	var legacy_visual_layer := legacy_match.get("visual_layer") as TileMapLayer
	if legacy_visual_layer == null:
		return
	var legacy_cells: Array[Vector2i] = []
	for cell: Vector2i in legacy_match.get("cells", []):
		legacy_cells.append(cell)
	TallGrassDepthSortingScript.build_depth_rows(
		legacy_visual_layer,
		legacy_cells,
		TREE_LAYER_Z_MIN,
		TREE_LAYER_Z_MAX,
		true,
		"%sTallGrassDepthRows" % legacy_visual_layer.name
	)

func _collect_tall_grass_visual_layers_recursive(node: Node, grass_layers: Array[TileMapLayer]) -> void:
	var tile_map_layer := node as TileMapLayer
	if tile_map_layer != null:
		var tiled_name := str(tile_map_layer.get_meta("tiled_name", tile_map_layer.name))
		if TALL_GRASS_VISUAL_LAYER_NAMES.has(tiled_name) and not bool(tile_map_layer.get_meta(TALL_GRASS_DEPTH_ROW_META, false)):
			grass_layers.append(tile_map_layer)

	for child: Node in node.get_children():
		_collect_tall_grass_visual_layers_recursive(child, grass_layers)

func _build_decorative_visual_depth_rows(map: Node) -> void:
	var decorative_layers: Array[TileMapLayer] = []
	_collect_decorative_visual_layers_recursive(map, decorative_layers)

	for decorative_layer: TileMapLayer in decorative_layers:
		if bool(decorative_layer.get_meta(DECORATIVE_DEPTH_ROWS_BUILT_META, false)):
			continue

		var used_cells: Array[Vector2i] = decorative_layer.get_used_cells()
		if used_cells.is_empty():
			continue

		var parent := decorative_layer.get_parent()
		if parent == null:
			continue

		var rows := {}
		for cell: Vector2i in used_cells:
			var row := cell.y
			if not rows.has(row):
				rows[row] = []
			rows[row].append(cell)

		var row_group := Node2D.new()
		row_group.name = "%sDepthRows" % decorative_layer.name
		row_group.set_meta(DECORATIVE_DEPTH_ROW_META, true)
		parent.add_child(row_group)

		for row in rows.keys():
			var row_layer := TileMapLayer.new()
			row_layer.name = "%sRow%d" % [decorative_layer.name, int(row)]
			row_layer.tile_set = decorative_layer.tile_set
			row_layer.visible = decorative_layer.visible
			row_layer.modulate = decorative_layer.modulate
			row_layer.position = decorative_layer.position
			row_layer.z_as_relative = false
			row_layer.z_index = _get_decorative_row_z_index(decorative_layer, int(row))
			row_layer.set_meta(DECORATIVE_DEPTH_ROW_META, true)
			row_group.add_child(row_layer)

			for cell: Vector2i in rows[row]:
				var source_id := decorative_layer.get_cell_source_id(cell)
				if source_id == -1:
					continue
				row_layer.set_cell(
					cell,
					source_id,
					decorative_layer.get_cell_atlas_coords(cell),
					decorative_layer.get_cell_alternative_tile(cell)
				)

		decorative_layer.visible = false
		decorative_layer.set_meta(DECORATIVE_DEPTH_ROWS_BUILT_META, true)


func _collect_decorative_visual_layers_recursive(node: Node, decorative_layers: Array[TileMapLayer]) -> void:
	var tile_map_layer := node as TileMapLayer
	if tile_map_layer != null:
		var tiled_name := str(tile_map_layer.get_meta("tiled_name", tile_map_layer.name))
		if DECORATIVE_VISUAL_LAYER_NAMES.has(tiled_name) and not bool(tile_map_layer.get_meta(DECORATIVE_DEPTH_ROW_META, false)):
			decorative_layers.append(tile_map_layer)

	for child: Node in node.get_children():
		_collect_decorative_visual_layers_recursive(child, decorative_layers)


func _get_decorative_row_z_index(decorative_layer: TileMapLayer, row: int) -> int:
	var row_center_global := decorative_layer.to_global(decorative_layer.map_to_local(Vector2i(0, row))).y
	# The player's feet use the tile center for their z index. Keep decoration
	# on the same tile just behind the player, while preserving depth by row.
	return clampi(floori(row_center_global) - 1, TREE_LAYER_Z_MIN, TREE_LAYER_Z_MAX)

func _build_structure_top_visual_depth_groups(map: Node) -> void:
	var structure_layers: Array[TileMapLayer] = []
	_collect_structure_top_visual_layers_recursive(map, structure_layers)
	# Grass rows are already built and remain fixed throughout this pass.
	# Keep the lookup local so map reloads/rebuilds cannot retain stale layers.
	var grass_rows := TallGrassDepthSortingScript.collect_depth_rows(map)
	var grass_depths := MapDepthSortingScript.index_grass_depths(grass_rows)

	for structure_layer: TileMapLayer in structure_layers:
		if bool(structure_layer.get_meta(STRUCTURE_TOP_DEPTH_GROUPS_BUILT_META, false)):
			continue

		var used_cells: Array[Vector2i] = structure_layer.get_used_cells()
		if used_cells.is_empty():
			continue

		var parent := structure_layer.get_parent()
		if parent == null:
			continue

		# Reuse atlas readbacks across crown, tree and object checks. Release
		# the CPU copies before processing the next structure layer.
		var lookup := {}
		var groups := _build_structure_depth_groups(map, structure_layer, used_cells, lookup)
		var group_root := Node2D.new()
		group_root.name = "%sDepthGroups" % structure_layer.name
		group_root.set_meta(STRUCTURE_TOP_DEPTH_GROUP_META, true)
		parent.add_child(group_root)

		var group_z_offset := _get_structure_top_group_z_offset(structure_layer)
		var layers_by_depth := {}
		var batch_equal_depths: bool = map.get("individual_tree_depth_sorting") == true
		for group_index in range(groups.size()):
			var group: Array[Vector2i] = groups[group_index]
			var group_z_index := _get_tile_group_bottom_z_index(
				structure_layer,
				group,
				group_z_offset
			)
			group_z_index = maxi(
				group_z_index,
				AetherClashJailDepthScript.get_objects_top_overlay_z_floor(
					structure_layer,
					group
				)
			)
			group_z_index = maxi(
				group_z_index,
				MapDepthSortingScript.get_structure_top_group_z_floor(
					map,
					structure_layer,
					group,
					TREE_LAYER_Z_MIN,
					TREE_LAYER_Z_MAX
				)
			)
			group_z_index = maxi(
				group_z_index,
				MapDepthSortingScript.get_tall_grass_overlap_z_floor(
					grass_rows,
					structure_layer,
					group,
					TREE_LAYER_Z_MIN,
					TREE_LAYER_Z_MAX,
					grass_depths
				)
			)
			# Compute depth per tree first, then share native layers at equal depth.
			# Dense forests do not need a separate draw layer for every tree.
			var group_layer: TileMapLayer = layers_by_depth.get(group_z_index) if batch_equal_depths else null
			if group_layer == null:
				group_layer = TileMapLayer.new()
				group_layer.name = "%sGroup%d" % [structure_layer.name, group_index]
				group_layer.tile_set = structure_layer.tile_set
				group_layer.visible = structure_layer.visible
				group_layer.modulate = structure_layer.modulate
				group_layer.position = structure_layer.position
				group_layer.z_as_relative = false
				group_layer.z_index = group_z_index
				group_layer.set_meta(STRUCTURE_TOP_DEPTH_GROUP_META, true)
				group_root.add_child(group_layer)
				if batch_equal_depths:
					layers_by_depth[group_z_index] = group_layer

			for cell: Vector2i in group:
				var source_id := structure_layer.get_cell_source_id(cell)
				if source_id == -1:
					continue
				group_layer.set_cell(
					cell,
					source_id,
					structure_layer.get_cell_atlas_coords(cell),
					structure_layer.get_cell_alternative_tile(cell)
				)

		structure_layer.visible = false
		structure_layer.set_meta(STRUCTURE_TOP_DEPTH_GROUPS_BUILT_META, true)
		TreeLowerDepthSortingScript.build_depth_layers(structure_layer, group_root, lookup)
		ObjectLowerDepthSortingScript.build_depth_layers(structure_layer, group_root, lookup)

	preload("res://scripts/world/tree_scenery_occlusion.gd").preserve_scenery(map)

func _collect_structure_top_visual_layers_recursive(node: Node, structure_layers: Array[TileMapLayer]) -> void:
	var tile_map_layer := node as TileMapLayer
	if tile_map_layer != null:
		var tiled_name := str(tile_map_layer.get_meta("tiled_name", tile_map_layer.name))
		var explicit_depth := str(tile_map_layer.get_meta("pao_depth_sort", "")) in ["groups", "rows"]
		if (explicit_depth or STRUCTURE_TOP_VISUAL_LAYER_NAMES.has(tiled_name)) and not bool(tile_map_layer.get_meta(STRUCTURE_TOP_DEPTH_GROUP_META, false)):
			structure_layers.append(tile_map_layer)

	for child: Node in node.get_children():
		_collect_structure_top_visual_layers_recursive(child, structure_layers)


func _get_structure_top_group_z_offset(layer: TileMapLayer) -> int:
	if str(layer.get_meta("pao_depth_sort", "")) in ["groups", "rows"]:
		return 0
	var tiled_name := str(layer.get_meta("tiled_name", layer.name))
	var jail_depth_offset := AetherClashJailDepthScript.get_depth_boundary_offset(tiled_name)
	if jail_depth_offset != 0:
		return jail_depth_offset
	# Viridian Forest's TreeTop and StructureTop layers sit above its grass layer
	# in Tiled. Preserve that priority when their depth boundary is shared.
	return FOREST_TOP_LAYER_Z_OFFSET if tiled_name in ["StructureTop", "TreeTop"] else 0

func _build_structure_depth_groups(map: Node, layer: TileMapLayer, cells: Array[Vector2i], lookup: Dictionary = {}) -> Array[Array]:
	var depth_sort := str(layer.get_meta("pao_depth_sort", ""))
	if depth_sort == "rows":
		# Long side rails must not pull a rear wall to the front wall's depth.
		var rows := {}
		for cell: Vector2i in cells:
			if not rows.has(cell.y):
				var row: Array[Vector2i] = []
				rows[cell.y] = row
			rows[cell.y].append(cell)
		var groups: Array[Array] = []
		for row: Array in rows.values():
			groups.append(row)
		return groups
	if depth_sort == "groups":
		return _build_connected_tile_groups(cells)
	if map.get("individual_tree_depth_sorting") != true:
		return _build_connected_tile_groups(cells)
	var groups := TreeLowerDepthSortingScript.find_complete_tree_crowns(layer, lookup)
	var claimed := {}
	for group in groups:
		for cell in group:
			claimed[cell] = true
	var remainder: Array[Vector2i] = []
	for cell in cells:
		if not claimed.has(cell):
			remainder.append(cell)
	# Clipped trees, unknown art and every non-tree structure keep the existing
	# connected-group behavior, including roof and grass-overlap rules.
	groups.append_array(_build_connected_tile_groups(remainder))
	return groups


func _build_connected_tile_groups(cells: Array[Vector2i]) -> Array[Array]:
	var remaining := {}
	for cell: Vector2i in cells:
		remaining[cell] = true

	var groups: Array[Array] = []
	var directions: Array[Vector2i] = [
		Vector2i.LEFT,
		Vector2i.RIGHT,
		Vector2i.UP,
		Vector2i.DOWN,
	]

	for first_cell: Vector2i in cells:
		if not remaining.has(first_cell):
			continue
		var group: Array[Vector2i] = []
		var stack: Array[Vector2i] = [first_cell]
		remaining.erase(first_cell)

		while not stack.is_empty():
			var cell: Vector2i = stack.pop_back()
			group.append(cell)

			for direction: Vector2i in directions:
				var neighbor := cell + direction
				if remaining.has(neighbor):
					remaining.erase(neighbor)
					stack.append(neighbor)

		groups.append(group)

	return groups

func _get_tile_group_bottom_z_index(layer: TileMapLayer, group: Array[Vector2i], z_offset: int) -> int:
	var tile_size := Vector2(TILE_SIZE, TILE_SIZE)
	if layer.tile_set != null:
		tile_size = Vector2(layer.tile_set.tile_size)
	# Artwork can extend below its ground contact (e.g. the jail's corner rails).
	# Author this correction in local pixels, so translated/scaled maps keep it.
	var depth_offset_y := float(layer.get_meta("pao_depth_offset_y", 0.0))

	var bottom_y := -INF
	for cell: Vector2i in group:
		var cell_bottom_y := layer.to_global(layer.map_to_local(cell) + Vector2(0.0, tile_size.y * 0.5 + depth_offset_y)).y
		bottom_y = maxf(bottom_y, cell_bottom_y)

	if is_inf(bottom_y):
		return 0

	return clampi(floori(bottom_y) + z_offset, TREE_LAYER_Z_MIN, TREE_LAYER_Z_MAX)


func _ensure_remote_players_container(map: Node = null) -> void:
	var target_parent := _get_remote_players_parent(map)
	if remote_players_container != null and is_instance_valid(remote_players_container):
		if remote_players_container.get_parent() != target_parent:
			remote_players_container.reparent(target_parent, true)
		_order_remote_players_container()
		_sync_remote_players_visibility()
		return

	remote_players_container = Node2D.new()
	remote_players_container.name = "RemotePlayers"
	target_parent.add_child(remote_players_container)
	_order_remote_players_container()
	_sync_remote_players_visibility()


func _get_remote_players_parent(map: Node = null) -> Node:
	var active_map := map
	if active_map == null and GameState.current_map != null and is_instance_valid(GameState.current_map):
		active_map = GameState.current_map
	if active_map == null or not is_instance_valid(active_map):
		return self

	var players := active_map.get_node_or_null("Entities/Players")
	return players if players != null else active_map


func _on_settings_changed() -> void:
	_sync_remote_players_visibility()
	_sync_local_player_nameplate_visibility()
	if SettingsManager.is_android_3d_experimental() and SettingsManager.battle_presentation_mode == "2d":
		var pool := preload("res://scripts/battle/arenas/shared/environment_pool.gd").get_current()
		if pool != null and pool.get_parent() == self:
			pool.discard_when_unused()
	if not _uses_fullscreen_battle():
		_discard_prepared_wild_battle_ui()
	else:
		_prewarm_wild_battle_ui.call_deferred()
	if not OS.has_feature("web"):
		_prefetch_current_map_desktop_arena.call_deferred()
	if preload("res://scripts/battle/battle_ui/model_platform.gd").supported() and last_desktop_presentation_mode != SettingsManager.battle_presentation_mode:
		last_desktop_presentation_mode = SettingsManager.battle_presentation_mode
		preload("res://scripts/battle/battle_ui/experimental_battle_3d.gd").sync_move_art(last_desktop_presentation_mode)
		_schedule_current_map_web_sprite_prefetch()
	if OS.has_feature("web"):
		_schedule_current_map_web_sprite_prefetch()


func _sync_local_player_nameplate_visibility() -> void:
	if player != null and is_instance_valid(player) and player.has_method("set_display_name"):
		player.call("set_display_name", PlayerSave.player_name, SettingsManager.display_own_name)


func _sync_remote_players_visibility() -> void:
	if remote_players_container == null or not is_instance_valid(remote_players_container):
		return
	var players_visible := not SettingsManager.hide_other_players
	if creator_remote_players_visibility_override_active:
		players_visible = creator_remote_players_visible
	remote_players_container.visible = players_visible
	for avatar: Node in remote_players_container.get_children():
		if avatar.has_method("set_interaction_enabled"):
			avatar.call("set_interaction_enabled", players_visible)


func set_creator_remote_players_visible(visible: bool) -> void:
	creator_remote_players_visibility_override_active = true
	creator_remote_players_visible = visible
	_sync_remote_players_visibility()


func clear_creator_remote_players_visibility_override() -> void:
	creator_remote_players_visibility_override_active = false
	_sync_remote_players_visibility()


func set_creator_nameplates_visible(visible: bool) -> void:
	creator_nameplate_visibility_override_active = true
	creator_nameplates_visible = visible
	_sync_creator_nameplate_visibility()


func clear_creator_nameplates_visibility_override() -> void:
	creator_nameplate_visibility_override_active = false
	_sync_creator_nameplate_visibility()


func _sync_creator_nameplate_visibility() -> void:
	var method_name := (
		"set_creator_nameplate_visible"
		if creator_nameplate_visibility_override_active
		else "clear_creator_nameplate_visibility_override"
	)
	if player != null and is_instance_valid(player) and player.has_method(method_name):
		if creator_nameplate_visibility_override_active:
			player.call(method_name, creator_nameplates_visible)
		else:
			player.call(method_name)
	if remote_players_container == null or not is_instance_valid(remote_players_container):
		return
	for avatar: Node in remote_players_container.get_children():
		if not avatar.has_method(method_name):
			continue
		if creator_nameplate_visibility_override_active:
			avatar.call(method_name, creator_nameplates_visible)
		else:
			avatar.call(method_name)


func _order_remote_players_container() -> void:
	if remote_players_container == null or not is_instance_valid(remote_players_container):
		return
	if player == null or not is_instance_valid(player):
		return
	var remote_parent := remote_players_container.get_parent()
	if remote_parent == null or player.get_parent() != remote_parent:
		return

	# Equal z_index falls back to scene tree order. Keep remote players before
	# the local player so your own character wins exact overlap ties.
	if remote_players_container.get_index() > player.get_index():
		remote_parent.move_child(remote_players_container, player.get_index())


func _connect_world_presence_signals() -> void:
	if not WorldPresenceService.roster_changed.is_connected(_on_world_presence_roster_changed):
		WorldPresenceService.roster_changed.connect(_on_world_presence_roster_changed)
	if not WorldPresenceService.roster_player_changed.is_connected(_on_world_presence_roster_player_changed):
		WorldPresenceService.roster_player_changed.connect(_on_world_presence_roster_player_changed)
	if not WorldPresenceService.roster_player_removed.is_connected(_on_world_presence_roster_player_removed):
		WorldPresenceService.roster_player_removed.connect(_on_world_presence_roster_player_removed)
	if not WorldPresenceService.weather_changed.is_connected(_on_world_presence_weather_changed):
		WorldPresenceService.weather_changed.connect(_on_world_presence_weather_changed)


func _publish_world_presence(force := false) -> void:
	if (
		GameState.gameplay_reset_in_progress
		or not AuthService.is_authenticated()
		or player == null
		or GameState.current_map == null
	):
		return

	var signature := _get_current_player_position_signature()
	if not force and signature == last_presence_position_signature:
		return

	last_presence_position_signature = signature
	var presence_state := _build_current_player_position_state("")
	if OS.has_feature("web"):
		_enrich_web_world_presence_state(presence_state)
	WorldPresenceService.update_position(presence_state)


func _enrich_web_world_presence_state(state: Dictionary) -> void:
	state["gender"] = PlayerSave.gender
	state["appearance"] = _get_current_appearance_presence_state()
	state["roles"] = _get_current_role_presence_state()
	state["selectedRoleBadge"] = GameState.selected_role_badge
	state["activityState"] = "battle" if is_in_battle and active_battle_kind != "replay" else "idle"
	state["battleSpectate"] = _get_current_battle_spectate_presence()
	state["follower"] = _get_current_follower_presence_state()
	if player.has_method("get_network_movement_state"):
		state["movement"] = player.call("get_network_movement_state")


func _track_playtime(delta: float) -> void:
	if GameState.gameplay_reset_in_progress or not AuthService.is_authenticated() or is_loading_map:
		return

	playtime_elapsed += delta
	if playtime_elapsed < 1.0:
		return

	var elapsed_seconds: int = floori(playtime_elapsed)
	playtime_elapsed -= float(elapsed_seconds)
	unflushed_playtime_seconds += elapsed_seconds
	PlayerSave.playtime_seconds += elapsed_seconds
	if float(unflushed_playtime_seconds) >= PLAYTIME_FLUSH_INTERVAL_SECONDS:
		_flush_playtime_if_needed.call_deferred(false)


func _flush_playtime_if_needed(force: bool = false) -> void:
	if GameState.gameplay_reset_in_progress or is_flushing_playtime or not AuthService.is_authenticated():
		return
	if unflushed_playtime_seconds <= 0:
		return
	if not force and float(unflushed_playtime_seconds) < PLAYTIME_FLUSH_INTERVAL_SECONDS:
		return

	is_flushing_playtime = true
	var delta_seconds: int = mini(unflushed_playtime_seconds, 120)
	var result: Dictionary = await PlayerStatsService.add_playtime(delta_seconds)
	if bool(result.get("success", false)):
		unflushed_playtime_seconds = maxi(unflushed_playtime_seconds - delta_seconds, 0)
		PlayerStatsService.apply_stats_result(result)
	else:
		push_warning("World: playtime save failed: %s" % str(result.get("error", "Unknown error")))
	is_flushing_playtime = false
	if unflushed_playtime_seconds >= int(PLAYTIME_FLUSH_INTERVAL_SECONDS):
		_flush_playtime_if_needed.call_deferred(false)


func _apply_remote_player_states(player_states: Array, prune_missing := true) -> void:
	if prune_missing:
		remote_player_visual_queue.replace_snapshot(player_states, remote_player_avatars.keys())
	else:
		for state: Variant in player_states:
			if state is Dictionary:
				remote_player_visual_queue.queue_update(state)


func _apply_remote_player_visual_state(player_state: Dictionary) -> void:
	_apply_remote_player_visual_states([player_state], false)


func _apply_remote_player_visual_states(player_states: Array, prune_missing := true) -> void:
	# A queued batch arrives here once per player. Existing avatars already
	# receive visibility changes via settings/creator hooks. Avoid an O(n)
	# interaction sweep (and a sibling reorder) for every movement packet.
	if not is_instance_valid(remote_players_container) or remote_players_container.get_parent() != _get_remote_players_parent():
		_ensure_remote_players_container()

	var seen_user_ids := {}
	var current_map_id := _get_map_id(GameState.current_map)
	for player_state_value in player_states:
		if typeof(player_state_value) != TYPE_DICTIONARY:
			continue

		var player_state: Dictionary = player_state_value
		var user_id := int(player_state.get("userId", 0))
		if user_id <= 0:
			continue

		var user_key := str(user_id)
		if str(player_state.get("mapId", "")) != current_map_id:
			if not prune_missing:
				var stale_avatar: Node2D = remote_player_avatars.get(user_key, null)
				remote_player_avatars.erase(user_key)
				if stale_avatar != null and is_instance_valid(stale_avatar):
					stale_avatar.queue_free()
			continue

		seen_user_ids[user_key] = true
		var avatar: Node2D = remote_player_avatars.get(user_key, null)
		if avatar == null or not is_instance_valid(avatar):
			var new_avatar: Variant = REMOTE_PLAYER_AVATAR_SCRIPT.new()
			if not new_avatar is Node2D:
				push_warning("World: remote player avatar script did not create a Node2D.")
				continue
			avatar = new_avatar as Node2D
			remote_player_avatars[user_key] = avatar
			remote_players_container.add_child(avatar)
			remote_player_order_dirty = true
			if creator_nameplate_visibility_override_active and avatar.has_method("set_creator_nameplate_visible"):
				avatar.call("set_creator_nameplate_visible", creator_nameplates_visible)
			if avatar.has_method("set_interaction_enabled"):
				avatar.call(
					"set_interaction_enabled",
					creator_remote_players_visible
					if creator_remote_players_visibility_override_active
					else not SettingsManager.hide_other_players
				)
			var interaction_callable := Callable(self, "_on_remote_player_interaction_requested")
			if avatar.has_signal("interaction_requested") and not avatar.is_connected("interaction_requested", interaction_callable):
				avatar.connect("interaction_requested", interaction_callable)
			var spectate_callable := Callable(self, "_on_nearby_pve_spectate_requested")
			if avatar.has_signal("battle_spectate_requested") and not avatar.is_connected("battle_spectate_requested", spectate_callable):
				avatar.connect("battle_spectate_requested", spectate_callable)

		avatar.call("apply_queued_state", player_state)
		if pending_map_chat_messages.has(user_key) and avatar.has_method("show_map_chat_message"):
			avatar.call("show_map_chat_message", str(pending_map_chat_messages.get(user_key, "")))
			pending_map_chat_messages.erase(user_key)

	if not prune_missing:
		return

	for user_key in remote_player_avatars.keys():
		if seen_user_ids.has(user_key):
			continue

		var avatar: Node2D = remote_player_avatars.get(user_key, null)
		remote_player_avatars.erase(user_key)
		if avatar != null and is_instance_valid(avatar):
			avatar.queue_free()


func _sort_remote_player_avatar_nodes() -> void:
	if not remote_player_order_dirty:
		return
	if remote_players_container == null or not is_instance_valid(remote_players_container):
		return
	remote_player_order_dirty = false

	var avatars: Array[Node] = []
	for child: Node in remote_players_container.get_children():
		if child.get_script() == REMOTE_PLAYER_AVATAR_SCRIPT:
			avatars.append(child)
	avatars.sort_custom(_compare_remote_player_avatar_nodes)
	for index in avatars.size():
		remote_players_container.move_child(avatars[index], index)


func _compare_remote_player_avatar_nodes(a: Node, b: Node) -> bool:
	return _get_remote_player_avatar_user_id(a) < _get_remote_player_avatar_user_id(b)


func _get_remote_player_avatar_user_id(avatar: Node) -> int:
	if avatar == null:
		return 0

	var user_id_value: Variant = avatar.get("user_id")
	if user_id_value == null:
		return 0

	return int(user_id_value)


func show_map_chat_message(user_id: int, text: String, force_local: bool = false) -> void:
	var cleaned_text := text.strip_edges()
	if cleaned_text == "":
		return
	if force_local:
		if player != null and player.has_method("show_map_chat_message"):
			player.call("show_map_chat_message", cleaned_text)
		return
	if user_id <= 0:
		return
	if str(user_id) == str(PlayerSave.player_id).strip_edges():
		if player != null and player.has_method("show_map_chat_message"):
			player.call("show_map_chat_message", cleaned_text)
		return
	var avatar: Node2D = remote_player_avatars.get(str(user_id), null)
	if avatar != null and is_instance_valid(avatar) and avatar.has_method("show_map_chat_message"):
		avatar.call("show_map_chat_message", cleaned_text)
		return
	pending_map_chat_messages[str(user_id)] = cleaned_text


func _clear_remote_players() -> void:
	remote_player_visual_queue.clear()
	get_tree().call_group("player_interaction_coordinator", "close_for_map_transition")
	pending_map_chat_messages.clear()
	pending_remote_player_interaction.clear()
	remote_player_interaction_pending = false
	for avatar in remote_player_avatars.values():
		if avatar != null and is_instance_valid(avatar):
			avatar.queue_free()
	remote_player_avatars.clear()
	remote_player_order_dirty = false
	# Keep the reusable container alive while its old map is removed. It will be
	# attached to the next map's Entities/Players branch by move_player_to_map().
	if remote_players_container != null \
		and is_instance_valid(remote_players_container) \
		and remote_players_container.get_parent() != self:
		remote_players_container.reparent(self, true)


func _remove_remote_player(user_id: int) -> void:
	var user_key := str(user_id)
	pending_map_chat_messages.erase(user_key)
	var avatar: Node2D = remote_player_avatars.get(user_key, null)
	remote_player_avatars.erase(user_key)
	if avatar != null and is_instance_valid(avatar):
		avatar.queue_free()


func _on_world_presence_roster_changed(_players: Array, _roster_revision: int) -> void:
	_apply_remote_player_states(_players, true)


func _on_world_presence_roster_player_changed(player_state: Dictionary, _roster_revision: int) -> void:
	_apply_remote_player_states([player_state], false)


func _on_world_presence_roster_player_removed(user_id: int, _roster_revision: int) -> void:
	remote_player_visual_queue.queue_removal(user_id)

func _on_remote_player_interaction_requested(player_state: Dictionary, world_position: Vector2) -> void:
	var candidate := {
		"player": player_state.duplicate(true),
		"worldPosition": world_position,
	}
	if pending_remote_player_interaction.is_empty() or _is_remote_interaction_candidate_above(candidate, pending_remote_player_interaction):
		pending_remote_player_interaction = candidate
	if not remote_player_interaction_pending:
		remote_player_interaction_pending = true
		_resolve_remote_player_interaction.call_deferred()


func _on_nearby_pve_spectate_requested(target_user_id: int) -> void:
	_trace_nearby_pve_spectate("world_request", {
		"targetUserId": target_user_id,
		"isInBattle": is_in_battle,
		"overlayCount": get_tree().get_nodes_in_group("ui_overlay").size(),
	})
	if is_in_battle or target_user_id <= 0:
		_trace_nearby_pve_spectate("world_request_rejected")
		return
	get_tree().call_group("ui_overlay", "start_nearby_pve_spectate", target_user_id)

func _resolve_remote_player_interaction() -> void:
	remote_player_interaction_pending = false
	if pending_remote_player_interaction.is_empty():
		return
	var candidate := pending_remote_player_interaction.duplicate(true)
	pending_remote_player_interaction.clear()
	var player_state: Dictionary = _dictionary_from_value(candidate.get("player", {}))
	var world_position: Vector2 = candidate.get("worldPosition", Vector2.ZERO)
	var screen_position := get_viewport().get_canvas_transform() * world_position
	get_tree().call_group("player_interaction_coordinator", "open_context_for_player", player_state, screen_position)

func _is_remote_interaction_candidate_above(first: Dictionary, second: Dictionary) -> bool:
	var first_position: Vector2 = first.get("worldPosition", Vector2.ZERO)
	var second_position: Vector2 = second.get("worldPosition", Vector2.ZERO)
	if not is_equal_approx(first_position.y, second_position.y):
		return first_position.y > second_position.y
	return int(_dictionary_from_value(first.get("player", {})).get("userId", 0)) > int(_dictionary_from_value(second.get("player", {})).get("userId", 0))


func _has_active_world_map() -> bool:
	return GameState.current_map != null and is_instance_valid(GameState.current_map) and is_ancestor_of(GameState.current_map)


func _save_current_player_position_if_changed(force := false, spawn_marker := "") -> void:
	if active_battle_kind == "coop":
		return  # Co-op reservation/settlement owns both stored activity states.
	if not AuthService.is_authenticated() or player == null:
		return
	if not _has_active_world_map():
		return
	if _is_player_position_save_blocked_by_teleport():
		return
	if is_saving_player_position:
		has_pending_player_position_save = true
		return

	var signature: String = _get_current_player_position_signature(true)
	if not force and signature == last_saved_position_signature:
		return

	await _save_current_player_position(signature, spawn_marker, true)


func _save_current_player_position(
	signature: String,
	spawn_marker: String,
	use_confirmed_appearance: bool = false,
	mark_current_appearance_confirmed: bool = false,
	allow_gameplay_reset: bool = false,
	battle_start: Callable = Callable()
) -> Dictionary:
	if _is_player_position_save_blocked_by_teleport(allow_gameplay_reset):
		return {
			"success": false,
			"error": _get_player_position_save_block_reason(allow_gameplay_reset),
		}
	is_saving_player_position = true
	if _is_player_position_save_blocked_by_teleport(allow_gameplay_reset):
		is_saving_player_position = false
		return {
			"success": false,
			"error": _get_player_position_save_block_reason(allow_gameplay_reset),
		}
	var state: Dictionary = _build_current_player_position_state(spawn_marker, use_confirmed_appearance)
	if GameState.current_map != null and GameState.current_map.has_method("get_safe_saved_position_for_actor"):
		var current_position: Dictionary = state.get("position", {})
		var position_for_save := Vector2(
			float(current_position.get("x", player.global_position.x)),
			float(current_position.get("y", player.global_position.y))
		)
		var safe_position: Vector2 = GameState.current_map.call(
			"get_safe_saved_position_for_actor", position_for_save, player
		)
		state["position"] = {"x": safe_position.x, "y": safe_position.y}
	var happiness_walk_steps_sent: int = int(state.get("walkSteps", 0))
	if _is_player_position_save_blocked_by_teleport(allow_gameplay_reset):
		is_saving_player_position = false
		return {
			"success": false,
			"error": _get_player_position_save_block_reason(allow_gameplay_reset),
		}
	var session: String = str(AuthService.session_token)
	var battle_result: Dictionary = {}
	var result: Dictionary
	if battle_start.is_valid():
		battle_result = await battle_start.call(state)
		var position_value: Variant = battle_result.get("positionResponse", {})
		result = position_value if position_value is Dictionary and not position_value.is_empty() else battle_result
	else:
		result = await PlayerGameStateService.save_player_position(state)
	if session != str(AuthService.session_token):
		is_saving_player_position = false
		has_pending_player_position_save = false
		return {"success": false, "error": "The account session changed."}
	if bool(result.get("success", false)):
		pending_happiness_walk_steps = maxi(pending_happiness_walk_steps - happiness_walk_steps_sent, 0)
		var response_state: Dictionary = _dictionary_from_value(result.get("state", {}))
		_reconcile_patreon_royal_appearance_after_save(
			_dictionary_from_value(state.get("appearance", {})),
			_dictionary_from_value(response_state.get("appearance", {}))
		)
		current_teleport_revision = int(response_state.get("teleportRevision", current_teleport_revision))
		last_saved_position_signature = signature
		if mark_current_appearance_confirmed:
			confirmed_appearance_state = PlayerSave.to_appearance_state().duplicate(true)
		elif confirmed_appearance_state.is_empty():
			var appearance_value: Variant = state.get("appearance", {})
			if appearance_value is Dictionary:
				confirmed_appearance_state = (appearance_value as Dictionary).duplicate(true)
		if bool(result.get("happinessUpdated", false)):
			var updated_party: Array = result.get("party", []) as Array
			if not updated_party.is_empty():
				PlayerSave.replace_party_from_state(updated_party)
	else:
		if str(result.get("error", "")) == "FORCED_TELEPORT_PENDING":
			_mark_authorized_teleport_apply_failed()
		var attempted_map_id := str(state.get("mapId", "")).strip_edges()
		var current_map_id := _get_map_id(GameState.current_map)
		var pending_target_map_id := str(
			pending_remote_authorized_teleport_state.get("mapId", "")
		).strip_edges()
		var error_code := BackendErrorLocalizationService.error_code(result)
		if (
			_is_aether_clash_map_id(attempted_map_id)
			or _is_aether_clash_map_id(current_map_id)
			or _is_aether_clash_map_id(pending_target_map_id)
			or error_code == "forced_teleport_pending"
			or str(result.get("error", "")) == "FORCED_TELEPORT_PENDING"
		):
			_trace_aether_clash("position_save_failed", {
				"attemptedMapId": attempted_map_id,
				"currentMapId": current_map_id,
				"httpStatus": int(result.get("status", 0)),
				"errorCode": error_code,
				"error": str(result.get("diagnosticError", result.get("error", ""))),
				"teleportRevision": current_teleport_revision,
				"authorizedTeleportInProgress": authorized_teleport_in_progress,
				"activeTeleportCommandId": active_remote_authorized_teleport_command_id,
				"pendingTargetMapId": pending_target_map_id,
			})
		# These are expected server-side fences, not failed autosaves worth
		# warning about: co-op owns position updates during its reservation, and
		# detention only permits saved positions inside the jail cage.
		var expected_position_rejection := error_code in [
			"coop_activity_locked",
			"party_capacity_busy",
			"jail_detention_active",
		]
		if not ThievingService.is_arrest_transfer_pending() and active_battle_kind != "coop" and not coop_finishing and not expected_position_rejection:
			push_warning("World: player position save failed (HTTP %s, %s): %s" % [
				str(result.get("status", 0)), BackendErrorLocalizationService.error_code(result),
				str(result.get("error", "Unknown error"))])
	is_saving_player_position = false
	if has_pending_player_position_save:
		has_pending_player_position_save = false
		_save_current_player_position_if_changed.call_deferred(true)
	return battle_result if battle_start.is_valid() else result


func _persist_initial_player_position_during_reset(spawn_marker: String) -> Dictionary:
	var signature: String = _get_current_player_position_signature(true)
	return await _save_current_player_position(
		signature,
		spawn_marker,
		true,
		false,
		true
	)


func _build_current_player_position_state(spawn_marker: String, use_confirmed_appearance: bool = false) -> Dictionary:
	var current_map: Node = GameState.current_map
	var position: Vector2 = _get_current_player_persistent_position()
	var appearance_state: Dictionary = _get_confirmed_appearance_state() if use_confirmed_appearance else _get_current_appearance_presence_state()
	var active_land_mount_id := str(player.call("get_active_land_mount_id")) \
		if player.has_method("get_active_land_mount_id") \
		else ""
	var state: Dictionary = {
		"mapId": _get_map_id(current_map),
		"mapScenePath": _get_map_scene_path(current_map),
		"position": {
			"x": position.x,
			"y": position.y,
		},
		"gender": PlayerSave.gender,
		"facingDirection": _direction_to_name(player.last_direction),
		"spawnMarker": spawn_marker,
		"mountId": active_land_mount_id,
		"appearance": appearance_state,
		"roles": _get_current_role_presence_state(),
		"selectedRoleBadge": GameState.selected_role_badge,
		"activityState": "battle" if is_in_battle and active_battle_kind != "replay" else "idle",
		"activityContext": _get_current_activity_context(),
		"battleSpectate": _get_current_battle_spectate_presence(),
		"teleportRevision": current_teleport_revision,
		"walkSteps": mini(pending_happiness_walk_steps, 512),
	}
	if not aethernet_effect_phase.is_empty():
		state["aethernetEffect"] = {
			"phase": aethernet_effect_phase,
			"sequence": aethernet_effect_sequence,
		}
	if player.has_method("get_network_movement_state"):
		state["movement"] = player.call("get_network_movement_state")
	state["follower"] = _get_current_follower_presence_state()
	return state


func _get_current_activity_context() -> Dictionary:
	if not is_in_battle or active_battle_kind == "replay":
		return {}
	if active_battle_kind == "coop":
		var context := {"kind": "coop", "reservationId": CoopService.activity.get("reservationId", "")}
		if CoopService.activity.get("status") == "active":
			context["battleId"] = active_battle_id
		return context
	var context := {"kind": active_battle_kind, "battleId": active_battle_id}
	if not active_weekly_boss_id.is_empty():
		context["weeklyBossId"] = active_weekly_boss_id
	return context


func _get_current_battle_spectate_presence() -> Dictionary:
	if not is_in_battle or active_battle_kind not in ["wild", "trainer"] or active_battle_id.strip_edges().is_empty():
		return {}
	return {"kind": active_battle_kind, "battleId": active_battle_id}


func _save_player_activity_state_deferred(activity_state: String, activity_context: Dictionary = {}) -> void:
	pending_activity_state_save = {
		"state": activity_state,
		"context": activity_context.duplicate(true),
	}
	if not activity_state_save_in_progress:
		_save_player_activity_state.call_deferred(activity_state, activity_context)


func _save_player_activity_state(activity_state: String, activity_context: Dictionary = {}) -> void:
	# The co-op settlement owns activity state until its acknowledgement and
	# cleanup complete. A normal-world save in this small hand-off window is
	# correctly rejected by the server, so do not retry or warn for it.
	if active_battle_kind == "coop" or coop_finishing:
		return
	pending_activity_state_save = {
		"state": activity_state,
		"context": activity_context.duplicate(true),
	}
	if activity_state_save_in_progress:
		return

	activity_state_save_in_progress = true
	while not pending_activity_state_save.is_empty():
		var request := pending_activity_state_save
		pending_activity_state_save = {}
		var result: Dictionary = await PlayerGameStateService.save_player_activity_state(
			str(request.get("state", "idle")),
			_dictionary_from_value(request.get("context", {})),
		)
		if bool(result.get("success", false)) or not pending_activity_state_save.is_empty():
			continue
		await get_tree().create_timer(0.5).timeout
		result = await PlayerGameStateService.save_player_activity_state(
			str(request.get("state", "idle")),
			_dictionary_from_value(request.get("context", {})),
		)
		if not bool(result.get("success", false)):
			push_warning("World: activity state save failed after retry: %s" % str(result.get("error", "Unknown error")))
	activity_state_save_in_progress = false


func _get_current_appearance_presence_state() -> Dictionary:
	return PlayerSave.to_appearance_state()

func _reconcile_patreon_royal_appearance_after_save(submitted: Dictionary, saved: Dictionary) -> void:
	if saved.is_empty():
		return
	var local_appearance: Dictionary = PlayerSave.to_appearance_state()
	var cleared := false
	for slot: String in ["top", "bottom", "shoes", "headgear", "cape"]:
		var royal_id := str({
			"top": "AetherRoyal_Shirt",
			"bottom": "AetherRoyal_Trousers",
			"shoes": "AetherRoyal_Shoes",
			"headgear": "AetherRoyal_Crown",
			"cape": "AetherRoyal_Cape",
		}.get(slot, ""))
		if str(submitted.get(slot, "")) != royal_id or str(saved.get(slot, "")) == royal_id:
			continue
		if str(local_appearance.get(slot, "")) == royal_id:
			local_appearance[slot] = "__none__"
			if slot == "bottom":
				local_appearance["legs"] = "__none__"
			elif slot == "shoes":
				local_appearance["feet"] = "__none__"
			cleared = true
	confirmed_appearance_state = saved.duplicate(true)
	if cleared:
		PlayerSave.apply_appearance_state(local_appearance)
		if player != null and player.has_method("refresh_appearance"):
			player.call("refresh_appearance")
		_publish_world_presence(true)

func _get_confirmed_appearance_state() -> Dictionary:
	if confirmed_appearance_state.is_empty():
		return _get_current_appearance_presence_state()
	return confirmed_appearance_state.duplicate(true)

func _apply_saved_appearance_state(state: Dictionary) -> void:
	var appearance: Dictionary = _dictionary_from_value(state.get("appearance", {}))
	PlayerSave.apply_appearance_state(appearance)
	confirmed_appearance_state = PlayerSave.to_appearance_state().duplicate(true)

	var body_id: String = str(appearance.get("body", "")).strip_edges()
	if body_id == "":
		return

	if player != null and player.has_method("refresh_appearance"):
		player.call("refresh_appearance")
	elif player != null and player.has_method("set_body_appearance"):
		player.call("set_body_appearance", body_id)


func _get_current_role_presence_state() -> Array:
	var roles_value: Variant = AuthService.current_user.get("roles", [])
	if not roles_value is Array:
		return []

	var roles: Array = roles_value as Array
	var presence_roles: Array = []
	for role_value: Variant in roles:
		if not role_value is Dictionary:
			continue

		var role: Dictionary = role_value as Dictionary
		var display_value: Variant = role.get("display", {})
		presence_roles.append({
			"id": str(role.get("id", "")),
			"category": str(role.get("category", "")),
			"displayName": str(
				role.get("displayName", role.get("label", role.get("name", "")))
			),
			"shortLabel": str(role.get("shortLabel", role.get("badge", ""))),
			"color": str(role.get("color", "")),
			"priority": int(role.get("priority", 0)),
			"display": display_value.duplicate(true) if display_value is Dictionary else {},
		})

	return presence_roles


func _get_current_follower_presence_state() -> Dictionary:
	if (
		not GameState.show_follower
		or PlayerSave.party.is_empty()
		or (
			player != null
			and player.has_method("is_land_mount_activity_active")
			and bool(player.call("is_land_mount_activity_active"))
		)
		or (
			player != null
			and player.has_method("is_surfing_activity_active")
			and bool(player.call("is_surfing_activity_active"))
		)
	):
		return {"visible": false}

	var lead_pokemon: Pokemon = PlayerSave.party[0]
	if lead_pokemon == null or lead_pokemon.species == "":
		return {"visible": false}

	var state := {
		"visible": true,
		"species": lead_pokemon.species,
		"shiny": lead_pokemon.shiny,
	}
	if not lead_pokemon.skin_item_id.is_empty():
		state["skinItemId"] = lead_pokemon.skin_item_id
	return state


func _get_current_player_position_signature(use_confirmed_appearance: bool = false) -> String:
	var current_map: Node = GameState.current_map
	var position: Vector2 = _get_current_player_persistent_position()
	var follower_state := _get_current_follower_presence_state()
	var appearance_state := _get_confirmed_appearance_state() if use_confirmed_appearance else _get_current_appearance_presence_state()
	var activity_style := str(player.call("get_activity_style")) \
		if player.has_method("get_activity_style") \
		else CharacterAppearanceService.BODY_MOVEMENT_DEFAULT
	var active_mount_id := str(player.call("get_active_mount_id")) \
		if player.has_method("get_active_mount_id") \
		else ""
	return "%s|%s|%0.1f|%0.1f|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		_get_map_id(current_map),
		_get_map_scene_path(current_map),
		roundf(position.x / POSITION_SAVE_EPSILON) * POSITION_SAVE_EPSILON,
		roundf(position.y / POSITION_SAVE_EPSILON) * POSITION_SAVE_EPSILON,
		PlayerSave.gender,
		_direction_to_name(player.last_direction),
		activity_style,
		active_mount_id,
		GameState.selected_role_badge,
		str(follower_state.get("visible", false)),
		str(follower_state.get("species", "")),
		str(follower_state.get("shiny", false)),
		str(follower_state.get("skinItemId", "")),
		str(appearance_state.get("body", "")),
		str(appearance_state.get("hair", "")),
		str(appearance_state.get("hair_style_index", "")),
		str(appearance_state.get("headgear", "")),
		str(appearance_state.get("cape", "")),
		str(appearance_state.get("facegear", "")),
		str(appearance_state.get("top", "")),
		str(appearance_state.get("bottom", "")),
		str(appearance_state.get("shoes", "")),
		str(appearance_state.get("hair_color", "")),
		str(appearance_state.get("skin_tone", "")),
		str(appearance_state.get("eye_color", "")),
		active_battle_kind,
		active_battle_id,
	]


func _get_map_id(map: Node) -> String:
	if map == null:
		return ""
	if map.has_method("get_map_id"):
		return str(map.call("get_map_id"))
	var scene_path: String = _get_map_scene_path(map)
	if scene_path != "":
		return scene_path
	return str(map.name)


func _get_map_scene_path(map: Node) -> String:
	if map == null:
		return ""
	return str(map.scene_file_path)


func _direction_to_name(direction: Vector2) -> String:
	if abs(direction.x) > abs(direction.y):
		return "right" if direction.x > 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"


func _direction_from_name(direction_name: String) -> Vector2:
	match direction_name.to_lower():
		"right":
			return Vector2.RIGHT
		"left":
			return Vector2.LEFT
		"up":
			return Vector2.UP
		_:
			return Vector2.DOWN


func _dictionary_from_value(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	var dictionary: Dictionary = value
	return dictionary


func _snap_world_position(position: Vector2) -> Vector2:
	return Vector2(roundf(position.x), roundf(position.y))


func _get_current_player_persistent_position() -> Vector2:
	if player == null:
		return Vector2.ZERO

	var position: Vector2 = player.global_position
	if player.has_method("get_persistent_world_position"):
		var position_value: Variant = player.call("get_persistent_world_position")
		if position_value is Vector2:
			position = position_value as Vector2

	return _snap_world_position_to_map_tile_center(GameState.current_map, position)


func _snap_world_position_to_map_tile_center(map: Node, position: Vector2) -> Vector2:
	var tilemap := _get_position_reference_tilemap(map)
	if tilemap == null:
		return _snap_world_position(position)

	var tile_position: Vector2i = tilemap.local_to_map(tilemap.to_local(position))
	return _snap_world_position(tilemap.to_global(tilemap.map_to_local(tile_position)))


func _get_position_reference_tilemap(map: Node) -> TileMapLayer:
	return MapLayerResolverScript.find_tilemap_layer(
		map,
		[
			"Collision",
			"TallGrass",
			"LedgeDown",
			"LedgeUp",
			"LedgeLeft",
			"LedgeRight",
			"StairUpLeft",
			"StairUpRight",
		],
		true
	)


func _load_player_party_state() -> bool:
	var party_response: Dictionary = await PlayerPartyStateService.load_party()
	if not bool(party_response.get("success", false)):
		push_warning("World: player party load failed: %s" % str(party_response.get("error", "Unknown error")))
		return false
	if not bool(party_response.get("hasParty", false)):
		PlayerSave.replace_party_from_state([])
		return true

	var party_value: Variant = party_response.get("party", [])
	if not (party_value is Array):
		return false

	PlayerSave.replace_party_from_state(party_value as Array)
	return true

func create_dev_wild_battle_response(wild_pokemon: Pokemon) -> Dictionary:
	var battle_request := HTTPRequest.new()
	add_child(battle_request)
	var player_payload: Dictionary = BattleApiPayloads.from_player_save(PlayerSave)
	
	var response: Dictionary = await BattleApiClient.create_dev_wild_battle(
		battle_request,
		player_payload,
		wild_pokemon.to_battle_dict(),
		_get_current_wild_battle_origin()
	)
	
	battle_request.queue_free()
	return response

func create_triggered_wild_battle_response(
	area_id: String,
	encounter_type: String = "grass",
	forced_species_id: String = "",
	static_encounter_id: String = "",
	position: Dictionary = {}
) -> Dictionary:
	var battle_request := HTTPRequest.new()
	add_child(battle_request)
	var player_payload: Dictionary = BattleApiPayloads.from_player_save(PlayerSave)
	var debug_time_of_day := ""
	if WorldTimeService.is_debug_time_active():
		debug_time_of_day = WorldTimeService.get_encounter_time_of_day()

	var response: Dictionary = await BattleApiClient.create_triggered_wild_battle(
		battle_request,
		player_payload,
		area_id,
		encounter_type,
		_get_current_wild_battle_origin(),
		debug_time_of_day,
		forced_species_id,
		static_encounter_id,
		position
	)

	battle_request.queue_free()
	return response

func _get_current_wild_battle_origin() -> Dictionary:
	var current_map: Node = GameState.current_map as Node
	if current_map == null:
		return {}

	var metadata: Dictionary = {}
	if current_map.has_method("get_location_metadata"):
		var metadata_value: Variant = current_map.call("get_location_metadata")
		if metadata_value is Dictionary:
			metadata = (metadata_value as Dictionary).duplicate(true)

	var map_id := ""
	var location_name := ""
	var region_name := ""
	if current_map.has_method("get_map_id"):
		map_id = str(current_map.call("get_map_id")).strip_edges()
	if current_map.has_method("get_map_display_name"):
		location_name = str(current_map.call("get_map_display_name")).strip_edges()
	if current_map.has_method("get_map_region_name"):
		region_name = str(current_map.call("get_map_region_name")).strip_edges()

	var origin: Dictionary = {}
	_set_origin_text_value(origin, "locationId", str(metadata.get("locationId", map_id)).strip_edges())
	_set_origin_text_value(origin, "locationName", str(metadata.get("locationName", location_name)).strip_edges())
	_set_origin_text_value(origin, "regionId", str(metadata.get("regionId", region_name.to_lower().replace(" ", "_"))).strip_edges())
	_set_origin_text_value(origin, "regionName", str(metadata.get("regionName", region_name)).strip_edges())
	_set_origin_text_value(origin, "mapId", str(metadata.get("mapId", map_id)).strip_edges())
	return origin

func _set_origin_text_value(origin: Dictionary, key: String, value: String) -> void:
	var cleaned := value.strip_edges()
	if cleaned != "":
		origin[key] = cleaned

func create_trainer_battle_response(trainer_id: String, is_rematch := false, position: Dictionary = {}) -> Dictionary:
	var battle_request := HTTPRequest.new()
	add_child(battle_request)
	var player_payload: Dictionary = BattleApiPayloads.from_player_save(PlayerSave)

	var response: Dictionary
	if not active_weekly_boss_id.is_empty():
		response = await BattleApiClient.create_weekly_boss_battle(battle_request, player_payload, active_weekly_boss_id, active_weekly_boss_difficulty)
	else:
		response = await BattleApiClient.create_trainer_battle(battle_request, player_payload, trainer_id, is_rematch, position)

	battle_request.queue_free()
	return response


func _mount_battle_ui(force_immersive := false, environment_id: StringName = &"", replay := false, timings: Dictionary = {}) -> bool:
	var ticket := Environments.request_profile(environment_id)
	var started := Time.get_ticks_usec()
	var created := _instantiate_battle_ui()
	if created and replay:
		# The first layout runs during attach. A replay must never build a
		# temporary local trainer portrait before reading its recorded teams.
		battle_instance.replay_mode = true
	var instantiated := Time.get_ticks_usec()
	var mounted := created and _attach_battle_ui(force_immersive)
	var attached := Time.get_ticks_usec()
	Environments.collect_profile(ticket)
	timings.instantiate = instantiated - started
	timings.attach = attached - instantiated
	timings.collect = Time.get_ticks_usec() - attached
	return mounted


func _begin_pending_wild_entry(encounter_type: String, started_at_msec: int) -> bool:
	var environment := _resolve_battle_environment_id("wild", {}, encounter_type)
	if not _mount_pending_entry(started_at_msec, environment):
		return false
	battle_instance.prepare_pending_entry(environment)
	if is_instance_valid(battle_screen_host):
		battle_screen_host.reveal_pending_entry()
	elif is_instance_valid(classic_wild_backdrop):
		classic_wild_backdrop.color.a = WildEncounterTransition.CLASSIC_DIM_ALPHA
	wild_encounter_transition.reveal()
	return true


func _mount_pending_entry(started_at_msec: int, environment: StringName) -> bool:
	var ticket := Environments.request_profile(environment)
	var mounted := _mount_prepared_wild_battle_ui(started_at_msec)
	Environments.collect_profile(ticket)
	return mounted


func _begin_pending_trainer_entry(trainer_data: Dictionary, started_at_msec: int) -> bool:
	var environment := _resolve_battle_environment_id("trainer", trainer_data)
	if not _mount_pending_entry(started_at_msec, environment):
		return false
	battle_instance.prepare_pending_entry(
		environment,
		battle_instance.BattleType.TRAINER,
		trainer_data
	)
	if is_instance_valid(battle_screen_host):
		battle_screen_host.reveal_pending_entry()
	elif is_instance_valid(classic_wild_backdrop):
		classic_wild_backdrop.color.a = WildEncounterTransition.CLASSIC_DIM_ALPHA
	wild_encounter_transition.reveal()
	return true


func _mount_prepared_wild_battle_ui(started_at_msec: int, force_immersive := false) -> bool:
	if (
		is_instance_valid(prepared_wild_battle)
		and is_instance_valid(prepared_wild_host)
		and prepared_wild_host.get_meta("prewarm_layout", "") == SettingsManager.battle_ui_layout
		and prepared_wild_host.get_meta("prewarm_mode", "") == SettingsManager.battle_presentation_mode
		and prepared_wild_host.get_meta("prewarm_android_quality", "ultra") == SettingsManager.get_battle_quality_preset()
		and (_uses_fullscreen_battle() or force_immersive)
		and prepared_wild_battle.has_meta("immersive_battle_ui") == (force_immersive or SettingsManager.battle_ui_layout == "immersive")
	):
		battle_instance = prepared_wild_battle
		battle_screen_host = prepared_wild_host
		prepared_wild_battle = null
		prepared_wild_host = null
		var entry_style := wild_encounter_transition.transition_style if is_instance_valid(wild_encounter_transition) and wild_encounter_transition.visible else WildEncounterTransition.STYLE_WILD
		battle_screen_host.mount(battle_instance, get_node_or_null("UIOverlay"), entry_style, force_immersive, wild_encounter_transition.overworld_snapshot)
		battle_ui_host.visible = true
		if battle_instance.has_signal("battle_ended"):
			battle_instance.battle_ended.connect(_on_battle_ended)
		_trace_mobile_wild_transition("ui_reused", started_at_msec)
		return true
	_discard_prepared_wild_battle_ui()
	if not _instantiate_battle_ui():
		return false
	_trace_mobile_wild_transition("ui_instantiated", started_at_msec)
	if not is_instance_valid(battle_instance) or not is_in_battle:
		return false
	return _attach_battle_ui(force_immersive)


func _prewarm_wild_battle_ui(force_immersive := false) -> void:
	if not _uses_fullscreen_battle() and not force_immersive:
		return
	if is_in_battle or wild_battle_resume_pending:
		return
	var immersive := force_immersive or SettingsManager.battle_ui_layout == "immersive"
	if is_instance_valid(prepared_wild_battle) and is_instance_valid(prepared_wild_host):
		if (
			prepared_wild_host.get_meta("prewarm_layout", "") == SettingsManager.battle_ui_layout
			and prepared_wild_host.get_meta("prewarm_mode", "") == SettingsManager.battle_presentation_mode
			and prepared_wild_host.get_meta("prewarm_android_quality", "ultra") == SettingsManager.get_battle_quality_preset()
			and prepared_wild_battle.has_meta("immersive_battle_ui") == immersive
		):
			return
		_discard_prepared_wild_battle_ui()
	if not is_inside_tree() or battle_ui_host == null or BATTLE_SCENE == null:
		return
	var started_at_msec := Time.get_ticks_msec()
	var prepared := BATTLE_SCENE.instantiate() as Control
	if prepared == null or not prepared.has_method("prepare_wild_battle_from_response"):
		if prepared != null:
			prepared.free()
		return
	var host := preload("res://scenes/battle/battle_screen_host.tscn").instantiate() as Control
	if host == null:
		prepared.free()
		return
	host.visible = false
	battle_ui_host.add_child(host)
	host.prewarm_battle(prepared, immersive)
	StartupTiming.record("battle_ui_prewarm", started_at_msec * 1000)
	host.set_meta("prewarm_layout", SettingsManager.battle_ui_layout)
	host.set_meta("prewarm_mode", SettingsManager.battle_presentation_mode)
	host.set_meta("prewarm_android_quality", SettingsManager.get_battle_quality_preset())
	prepared_wild_battle = prepared
	prepared_wild_host = host
	if OS.is_debug_build():
		print("Wild battle UI prewarmed in %d ms" % (Time.get_ticks_msec() - started_at_msec))


func _discard_prepared_wild_battle_ui() -> void:
	if is_instance_valid(prepared_wild_host):
		prepared_wild_host.queue_free()
	elif is_instance_valid(prepared_wild_battle):
		prepared_wild_battle.queue_free()
	prepared_wild_battle = null
	prepared_wild_host = null


func _instantiate_battle_ui() -> bool:
	WebMemoryProbe.mark("battle_ui_mount_begin")
	if BATTLE_SCENE == null or battle_ui_host == null:
		return false

	_clear_battle_ui_instance()
	battle_instance = BATTLE_SCENE.instantiate()
	if battle_instance == null or not battle_instance.has_method("setup_pvp_battle_from_response"):
		if battle_instance != null:
			battle_instance.free()
			battle_instance = null
		var refreshed_scene := ResourceLoader.load(
			BATTLE_SCENE_PATH,
			"PackedScene",
			ResourceLoader.CACHE_MODE_REPLACE
		) as PackedScene
		if refreshed_scene != null:
			battle_instance = refreshed_scene.instantiate()

	if battle_instance == null or not battle_instance.has_method("setup_pvp_battle_from_response"):
		var instantiated_class := "<null>"
		var instantiated_script := "<none>"
		if battle_instance != null:
			instantiated_class = battle_instance.get_class()
			var script: Script = battle_instance.get_script() as Script
			if script != null:
				instantiated_script = script.resource_path
			battle_instance.free()
		battle_instance = null
		push_error(
			"World._mount_battle_ui loaded an invalid battle root "
			+ "class=%s script=%s expected=%s" % [
				instantiated_class,
				instantiated_script,
				BATTLE_SCENE_PATH,
			]
		)
		return false
	return true


func _attach_battle_ui(force_immersive := false) -> bool:
	var use_immersive_screen := (
		(SettingsManager.battle_ui_layout == "immersive" or force_immersive)
	)
	var use_desktop_3d_screen := (
		SettingsManager.battle_presentation_mode in ["2.5d", "3d"]
		and not OS.has_feature("web")
		and not OS.has_feature("mobile")
	)
	if use_immersive_screen or use_desktop_3d_screen:
		battle_screen_host = preload("res://scenes/battle/battle_screen_host.tscn").instantiate()
		battle_ui_host.add_child(battle_screen_host)
		var entry_style := wild_encounter_transition.transition_style if is_instance_valid(wild_encounter_transition) and wild_encounter_transition.visible else WildEncounterTransition.STYLE_WILD
		battle_screen_host.mount(battle_instance, get_node_or_null("UIOverlay"), entry_style, use_immersive_screen, wild_encounter_transition.overworld_snapshot if is_instance_valid(wild_encounter_transition) else null)
	else:
		if is_instance_valid(wild_encounter_transition) and wild_encounter_transition.transition_style == WildEncounterTransition.STYLE_CLASSIC_WILD:
			classic_wild_backdrop = ColorRect.new()
			classic_wild_backdrop.name = "ClassicWildBackdrop"
			classic_wild_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			classic_wild_backdrop.color = Color(0.006, 0.012, 0.035, 0.0)
			classic_wild_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
			battle_ui_host.add_child(classic_wild_backdrop)
		battle_ui_host.add_child(battle_instance)
	battle_ui_host.visible = true

	if battle_instance.has_signal("battle_ended"):
		battle_instance.battle_ended.connect(_on_battle_ended)

	return true


func _clear_battle_ui_instance() -> void:
	if classic_wild_tween != null and classic_wild_tween.is_valid():
		classic_wild_tween.kill()
	classic_wild_tween = null
	if is_instance_valid(classic_wild_backdrop):
		classic_wild_backdrop.get_parent().remove_child(classic_wild_backdrop)
		classic_wild_backdrop.queue_free()
	classic_wild_backdrop = null
	if is_instance_valid(battle_screen_host):
		battle_screen_host.release()
		battle_screen_host.get_parent().remove_child(battle_screen_host)
		battle_screen_host.queue_free()
	battle_screen_host = null
	if battle_instance != null and is_instance_valid(battle_instance):
		if battle_instance.get_parent() != null:
			battle_instance.get_parent().remove_child(battle_instance)
		battle_instance.queue_free()
	battle_instance = null
	if battle_ui_host != null:
		battle_ui_host.visible = false

func start_dev_wild_battle(wild_pokemon: Pokemon) -> void:
	WebMemoryProbe.mark("battle_start_requested")
	if is_in_battle or wild_battle_resume_pending:
		return
	if coop_wild_step_pending:
		return
	coop_wild_step_pending = true
	var wild_data := wild_pokemon.to_battle_dict()
	var spawn := {"kind": "set", "pokemon": {
		"species": str(wild_data.get("species", "")), "level": int(wild_data.get("level", 1)),
		"nature": str(wild_data.get("nature", "Hardy")), "ivs": wild_data.get("ivs", {}),
		"shiny": bool(wild_data.get("shiny", false)), "moves": wild_data.get("moves", []),
		"ability": str(wild_data.get("ability", "")), "item": str(wild_data.get("item", "")),
		"evs": wild_data.get("evs", {}), "gender": str(wild_data.get("gender", "N")),
		"happiness": int(wild_data.get("happiness", 50)),
	}}
	var coop_spawn: Dictionary = await CoopService.try_dev_wild_spawn(spawn)
	coop_wild_step_pending = false
	if coop_spawn.get("handled", false):
		if not coop_spawn.get("success", false):
			CoopService.request_failed.emit("dev_wild:" + str(coop_spawn.get("code", "coop_start_pending")))
		return
		
	is_in_battle = true
	active_battle_kind = "wild"
	active_battle_id = ""
	active_wild_pokemon_species = wild_pokemon.species if wild_pokemon != null else "wild Pokemon"
	active_wild_encounter_type = ""
	active_wild_replay_shiny = wild_pokemon != null and wild_pokemon.shiny
	_lock_overworld_for_battle()
	
	var position_result := await sync_player_position_for_world_action()
	if not bool(position_result.get("success", false)):
		_abort_battle_start()
		await GameErrorDialogService.show_response(position_result)
		return
	var response: Dictionary = await create_dev_wild_battle_response(wild_pokemon)
	if not response.get("success", false):
		push_warning("World.start_dev_wild_battle failed: %s" % str(response.get("error", "Unknown error")))
		_abort_battle_start()
		await GameErrorDialogService.show_report_to_staff_message()
		return
	if not await EncounterGuardService.ensure_unlocked(response.get("encounterGuard")):
		return
	await _prefetch_web_battle_sprites(response)
	active_battle_id = str(response.get("battleId", ""))
	_save_player_activity_state_deferred("battle", _get_current_activity_context())
	_publish_world_presence(true)

	if not _mount_battle_ui():
		push_error("World.start_dev_wild_battle failed: could not load battle scene.")
		_abort_battle_start()
		await GameErrorDialogService.show_report_to_staff_message()
		return

	MusicManager.play_wild_battle_music()
	
	await battle_instance.setup_wild_battle_from_response(
		PlayerSave.party[0],
		wild_pokemon,
		response,
		_resolve_battle_environment_id("wild", response)
	)

func open_pokemon_prize_box(item_id: String) -> void:
	if GameState.current_map == null or player == null:
		return
	await start_triggered_wild_battle_for_area(
		_get_map_id(GameState.current_map), "static", "", true, "prize-box:" + item_id
	)


func start_triggered_wild_battle_for_area(
	area_id: String,
	encounter_type: String = "grass",
	forced_species_id: String = "",
	retry_after_expired_battle := true,
	static_encounter_id: String = ""
) -> void:
	WebMemoryProbe.mark("battle_start_requested")
	if is_in_battle or wild_battle_resume_pending:
		return
	if coop_wild_step_pending:
		return
	if static_encounter_id.is_empty():
		coop_wild_step_pending = true
		if not forced_species_id.is_empty():
			var dev_spawn: Dictionary = await CoopService.try_dev_wild_spawn({
				"kind": "map", "speciesId": forced_species_id, "encounterType": encounter_type,
			})
			if dev_spawn.get("handled", false):
				coop_wild_step_pending = false
				if not dev_spawn.get("success", false):
					CoopService.request_failed.emit("dev_wild:" + str(dev_spawn.get("code", "coop_start_pending")))
				return
		var coop_step: Dictionary = await CoopService.try_wild_step(encounter_type)
		coop_wild_step_pending = false
		if coop_step.get("handled", false):
			if not coop_step.get("success", false):
				CoopService.request_failed.emit(str(coop_step.get("code", "Co-op wild encounter unavailable.")))
			return
		if coop_step.get("status", "") == "solo" and forced_species_id.is_empty():
			var solo_encounter := WildEncounterProvider.resolve_wild_encounter(GameState.current_map, player.global_position, encounter_type)
			if not bool(solo_encounter.get("available", false)):
				return
			if bool(solo_encounter.get("use_map_trigger", false)):
				if not bool(GameState.current_map.call("should_trigger_wild_encounter", encounter_type)):
					return
			elif randf() > clampf(float(solo_encounter.get("chance", 0.0)), 0.0, 1.0):
				return
	if is_in_battle or wild_battle_resume_pending:
		return

	is_in_battle = true
	active_battle_kind = "wild"
	active_battle_id = ""
	active_wild_pokemon_species = "wild Pokemon"
	active_wild_encounter_type = ""
	_lock_overworld_for_battle()
	var transition_started_at_msec := _begin_wild_encounter_transition()
	# Open the real battle arena before the authoritative start request.
	# Unknown combatants/actions remain hidden until the response is prepared.
	if not _begin_pending_wild_entry(encounter_type, transition_started_at_msec):
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		await GameErrorDialogService.show_report_to_staff_message()
		return

	# The server persists the encounter tile before creating a resumable battle,
	# within one client request. Position reconciliation stays in the save path.
	var response: Dictionary = await _start_battle_with_position(
		_create_wild_with_position.bind(area_id, encounter_type, forced_species_id, static_encounter_id)
	)
	if (
		not response.get("success", false)
		and WildEncounterErrorRules.error_code(response) == "pokemon_party_changed_refresh_required"
		and await _load_player_party_state()
	):
		response = await create_triggered_wild_battle_response(area_id, encounter_type, forced_species_id, static_encounter_id)
	if not response.get("success", false):
		if WildEncounterErrorRules.error_code(response) == "active_trainer_battle_exists":
			await _cancel_wild_encounter_transition()
			_abort_battle_start(true)
			await _recover_conflicting_pve_battle()
			return
		# A previous browser tab can close after the authority has accepted the
		# encounter. The account remains bound to that exact battle until it is
		# settled, so reopen it here instead of showing a generic error and
		# leaving the player unable to trigger another encounter.
		if WildEncounterErrorRules.error_code(response) == "active_wild_battle_exists":
			var existing_battle_id := _get_wild_battle_conflict_id(response)
			if existing_battle_id != "":
				await _cancel_wild_encounter_transition()
				_abort_battle_start()
				var resumed := await _resume_saved_wild_battle({
					"activityState": "battle",
					"activityContext": {
						"kind": "wild",
						"battleId": existing_battle_id,
					},
				})
				if bool(resumed.get("resumed", false)) or bool(resumed.get("retryable", false)):
					return
				# The resume endpoint has authoritatively cleared an expired
				# account binding. Start one fresh encounter immediately so a
				# player does not have to walk out of and back into the same grass
				# tile after a stale browser tab or server restart.
				if retry_after_expired_battle:
					await start_triggered_wild_battle_for_area(
						area_id,
						encounter_type,
						forced_species_id,
						false,
						static_encounter_id
					)
					return
		if WildEncounterErrorRules.message_lines(response).is_empty():
			push_warning("World.start_triggered_wild_battle_for_area failed: %s" % str(response.get("error", "Unknown error")))
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		await _show_wild_encounter_start_error(response)
		return
	if bool(_dictionary_from_value(response.get("encounterGuard", {})).get("locked", false)):
		await _cancel_wild_encounter_transition()
	if not await EncounterGuardService.ensure_unlocked(response.get("encounterGuard")):
		return
	active_battle_id = str(response.get("battleId", ""))
	_trace_mobile_wild_transition("battle_created", transition_started_at_msec)
	active_wild_encounter_type = str(response.get("encounterType", encounter_type)).strip_edges().to_lower()
	_save_player_activity_state_deferred("battle", _get_current_activity_context())
	_publish_world_presence(true)

	var wild_pokemon_data: Dictionary = response.get("wildPokemon", {})
	var wild_pokemon: Pokemon = PokemonFactory.create_pokemon_from_backend_payload(wild_pokemon_data)
	if wild_pokemon == null:
		push_warning("World.start_triggered_wild_battle_for_area failed: backend wild Pokemon payload could not be loaded for display.")
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		await GameErrorDialogService.show_report_to_staff_message()
		return
	active_wild_pokemon_species = wild_pokemon.species
	active_wild_replay_shiny = wild_pokemon.shiny
	await _prefetch_web_battle_sprites(response)
	_trace_mobile_wild_transition("sprites_queued", transition_started_at_msec)

	await _wait_for_wild_encounter_cover(transition_started_at_msec)

	var battle_mounted := is_instance_valid(battle_instance)
	if not battle_mounted:
		battle_mounted = _mount_prepared_wild_battle_ui(transition_started_at_msec)
	if not battle_mounted:
		push_error("World.start_triggered_wild_battle_for_area failed: could not load battle scene.")
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		await GameErrorDialogService.show_report_to_staff_message()
		return
	_trace_mobile_wild_transition("ui_mounted", transition_started_at_msec)

	_prepare_battle_instance_reveal()
	var battle_environment_id := _resolve_battle_environment_id("wild", response, encounter_type)
	if not battle_instance.prepare_wild_battle_from_response(
		PlayerSave.party[0],
		wild_pokemon,
		response,
		battle_environment_id
	):
		push_error("World.start_triggered_wild_battle_for_area failed: battle response could not be prepared.")
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		await GameErrorDialogService.show_report_to_staff_message()
		return
	_trace_mobile_wild_transition("battle_prepared", transition_started_at_msec)

	MusicManager.play_wild_battle_music()
	_trace_mobile_wild_transition("music_selected", transition_started_at_msec)
	# Covered layouts warm their first frame before revealing. Classic shows
	# immediately, and headless checks have no rendered frame to wait for.
	if DisplayServer.get_name() != "headless" and not is_instance_valid(classic_wild_backdrop):
		await RenderingServer.frame_post_draw
		_trace_mobile_wild_transition("battle_frame_drawn", transition_started_at_msec)
	await _reveal_prepared_wild_battle()
	_trace_mobile_wild_transition("battle_visible", transition_started_at_msec)

	await battle_instance.play_wild_battle_intro(response)


func _get_wild_battle_conflict_id(response: Dictionary) -> String:
	var detail := _dictionary_from_value(response.get("detail", {}))
	if detail.is_empty():
		detail = _dictionary_from_value(
			_dictionary_from_value(response.get("body", {})).get("detail", {})
		)
	return str(detail.get("battleId", "")).strip_edges()


func _recover_conflicting_pve_battle() -> Dictionary:
	# Conflict details may contain only a code, not a battle ID. Read the
	# canonical binding instead of inventing an ID or clearing server activity.
	wild_battle_resume_pending = true
	var position: Dictionary = await PlayerGameStateService.load_player_position()
	if not bool(position.get("success", false)):
		wild_battle_resume_pending = false
		await GameErrorDialogService.show_report_to_staff_message()
		return position
	await _load_player_party_state()
	var resumed := await _resume_saved_wild_battle(_dictionary_from_value(position.get("state", {})))
	return {"success": true, "resumed": bool(resumed.get("resumed", false)), "retryable": bool(resumed.get("retryable", false))}


func _show_wild_encounter_start_error(response: Dictionary) -> void:
	var error_code := WildEncounterErrorRules.error_code(response)
	var message_lines := WildEncounterErrorRules.message_lines(response)
	match error_code:
		"fishing_rod_not_owned":
			await GameErrorDialogService.show_message(message_lines)
			await _refresh_fishing_progression()
		_:
			if not message_lines.is_empty():
				await GameErrorDialogService.show_message(message_lines)
			else:
				await GameErrorDialogService.show_response(response)

func start_trainer_battle(trainer_data: Dictionary) -> Dictionary:
	WebMemoryProbe.mark("battle_start_requested")
	if is_in_battle or wild_battle_resume_pending:
		return {
			"success": false,
			"code": "battle_already_active",
		}

	var trainer_id := str(trainer_data.get("id", ""))
	if trainer_id == "":
		push_warning("World.start_trainer_battle failed: trainer has no id.")
		return {
			"success": false,
			"code": "trainer_battle_configuration_invalid",
		}

	var weekly_boss_id := str(trainer_data.get("weeklyBossId", ""))
	if weekly_boss_id.is_empty():
		var coop_result: Dictionary = await CoopService.try_start(trainer_id)
		if coop_result.get("handled", false):
			return coop_result

	var player_lead_slot := PlayerSave.get_first_usable_party_slot()
	if player_lead_slot <= 0:
		await _blackout_before_trainer_battle(trainer_id)
		return {
			"success": false,
			"code": "no_usable_pokemon",
		}
	var player_lead_pokemon: Pokemon = PlayerSave.party[player_lead_slot - 1] as Pokemon

	var battle_trainer_data := trainer_data.duplicate(true)
	battle_trainer_data["battleTransitionStyle"] = _trainer_battle_transition_style(trainer_data)
	is_in_battle = true
	active_battle_kind = "trainer"
	active_battle_id = ""
	active_wild_pokemon_species = ""
	active_wild_encounter_type = ""
	active_wild_replay_shiny = false
	active_weekly_boss_id = weekly_boss_id
	active_weekly_boss_difficulty = str(trainer_data.get("difficulty", ""))
	active_trainer_id = trainer_id
	active_trainer_name = str(trainer_data.get("name", "Trainer"))
	active_trainer_outro_dialogue_id = str(trainer_data.get("outroDialogueId", "")).strip_edges()
	active_trainer_mugshot = trainer_data.get("_battle_mugshot") as Texture2D
	active_trainer_is_rematch = bool(trainer_data.get("_is_rematch", false))
	_lock_overworld_for_battle()
	var transition_started_at_msec := _begin_trainer_battle_transition(battle_trainer_data)
	if not _begin_pending_trainer_entry(battle_trainer_data, transition_started_at_msec):
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		return {"success": false, "code": "battle_ui_unavailable"}

	var response: Dictionary
	if not active_weekly_boss_id.is_empty():
		var position_result := await sync_player_position_for_world_action()
		if not bool(position_result.get("success", false)):
			await _cancel_wild_encounter_transition()
			_abort_battle_start()
			return position_result
		response = await create_trainer_battle_response(trainer_id, active_trainer_is_rematch)
	else:
		response = await _start_battle_with_position(
			_create_trainer_with_position.bind(trainer_id, active_trainer_is_rematch)
		)
	if (
		not response.get("success", false)
		and BackendErrorLocalizationService.error_code(response) == "pokemon_party_changed_refresh_required"
		and await _load_player_party_state()
	):
		response = await create_trainer_battle_response(
			trainer_id,
			active_trainer_is_rematch
		)
	if not response.get("success", false):
		if BackendErrorLocalizationService.error_code(response) in ["active_trainer_battle_exists", "active_wild_battle_exists"]:
			await _cancel_wild_encounter_transition()
			_abort_battle_start(true)
			return await _recover_conflicting_pve_battle()
		if not _is_expected_trainer_battle_rejection(response):
			push_warning("World.start_trainer_battle failed: %s" % str(response.get("error", "Unknown error")))
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		return response
	player_lead_slot = PlayerSave.get_first_usable_party_slot()
	if player_lead_slot <= 0:
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		return {
			"success": false,
			"code": "no_usable_pokemon",
		}
	player_lead_pokemon = PlayerSave.party[player_lead_slot - 1] as Pokemon
	active_battle_id = str(response.get("battleId", ""))
	_save_player_activity_state_deferred("battle", _get_current_activity_context())
	_publish_world_presence(true)
	await _prefetch_web_battle_sprites(response)

	await _wait_for_wild_encounter_cover(transition_started_at_msec)

	if not is_instance_valid(battle_instance) and not _mount_battle_ui():
		push_error("World.start_trainer_battle failed: could not load battle scene.")
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		return {
			"success": false,
			"code": "battle_ui_unavailable",
		}

	_prepare_battle_instance_reveal()
	var battle_music_track_id := str(
		battle_trainer_data.get("_battle_music_track_id", "")
	).strip_edges()
	if battle_music_track_id == "":
		battle_music_track_id = TrainerBattleMusicResolverScript.resolve_track_id(battle_trainer_data)
	MusicManager.play_trainer_battle_music(battle_music_track_id)
	var battle_environment_id := _resolve_battle_environment_id("trainer", battle_trainer_data)

	await battle_instance.setup_trainer_battle_from_response(
		player_lead_pokemon,
		battle_trainer_data,
		response,
		Callable(self, "_reveal_prepared_wild_battle"),
		battle_environment_id
	)
	if wild_encounter_transition.visible:
		await _reveal_prepared_wild_battle()

	return {"success": true, "battleId": active_battle_id}


func _is_expected_trainer_battle_rejection(response: Dictionary) -> bool:
	return (
		BackendErrorLocalizationService.error_code(response)
		in EXPECTED_TRAINER_BATTLE_REJECTION_CODES
	)


func _training_ai_battle_sprite_id(response: Dictionary) -> String:
	var mode := str(response.get("trainingAiMode", ""))
	var scholar := mode in ["ai4", "shadow"] if not mode.is_empty() else int(response.get("aiLevel", 5)) == 4
	return "showdown_scientist_gen7" if scholar else "showdown_veteran_gen7"


func _training_ai_battle_display_name(response: Dictionary) -> String:
	var mode := str(response.get("trainingAiMode", "")).strip_edges().to_lower()
	var public_name := {
		"ai4": "Scholar",
		"shadow": "Scholar",
		"intermediate": "Grandmaster Intermediate",
		"active": "Grandmaster Hard",
		"elite": "Grandmaster Elite",
		"nightmare": "Grandmaster Nightmare",
	}.get(mode, "") as String
	var supplied_name := str(response.get("trainerName", "")).strip_edges()
	if supplied_name in ["AI Level 4", "AI Level 4 AI5 Shadow"]:
		return "Scholar"
	if supplied_name == "AI Level 5":
		return public_name if public_name != "" else "Grandmaster Hard"
	if supplied_name != "":
		return supplied_name
	if public_name != "":
		return public_name
	return "Scholar" if int(response.get("aiLevel", 5)) == 4 else "Grandmaster Hard"


func start_training_ai_battle_from_response(response: Dictionary) -> bool:
	WebMemoryProbe.mark("battle_response_received")
	if is_in_battle or wild_battle_resume_pending or not bool(response.get("success", false)):
		return false
	var own_team_value: Variant = response.get("ownTeam", [])
	if not (own_team_value is Array) or (own_team_value as Array).is_empty():
		push_warning("World.start_training_ai_battle_from_response requires an imported player team.")
		return false
	var first_pokemon_value: Variant = (own_team_value as Array)[0]
	if not (first_pokemon_value is Dictionary):
		return false
	var player_lead_pokemon := PokemonFactory.create_pokemon_from_backend_payload(
		first_pokemon_value as Dictionary
	)
	if player_lead_pokemon == null:
		return false

	var ai_team_value: Variant = response.get("trainingAiTeam", {})
	var ai_team: Dictionary = ai_team_value as Dictionary if ai_team_value is Dictionary else {}
	var trainer_name := _training_ai_battle_display_name(response)
	var trainer_data := {
		"id": "training-ai-level5",
		"name": trainer_name,
		"teamDisplayName": str(ai_team.get("displayName", "")),
		"battleTransitionStyle": "trainer",
		"_battle_sprite_id": _training_ai_battle_sprite_id(response),
		"_battle_sprite_offset": Vector2(0.0, -16.0),
	}
	is_in_battle = true
	active_battle_kind = "training_ai"
	active_battle_id = str(response.get("battleId", ""))
	active_wild_pokemon_species = ""
	active_wild_encounter_type = ""
	active_weekly_boss_id = ""
	active_weekly_boss_difficulty = ""
	active_trainer_id = ""
	active_trainer_name = trainer_name
	active_trainer_outro_dialogue_id = ""
	active_trainer_mugshot = null
	active_trainer_is_rematch = false
	_lock_overworld_for_battle()
	var transition_started_at_msec := _begin_trainer_battle_transition(trainer_data)
	_save_player_activity_state_deferred("battle", _get_current_activity_context())
	await _prefetch_web_battle_sprites(response)
	await _wait_for_wild_encounter_cover(transition_started_at_msec)

	var battle_environment_id := _resolve_battle_environment_id("pvp", response)
	if not _mount_battle_ui(false, battle_environment_id):
		push_error("World.start_training_ai_battle_from_response could not load the battle scene.")
		await _cancel_wild_encounter_transition()
		_abort_battle_start()
		return false

	_prepare_battle_instance_reveal()
	await battle_instance.setup_trainer_battle_from_response(
		player_lead_pokemon,
		trainer_data,
		response,
		Callable(self, "_reveal_prepared_training_ai_battle"),
		battle_environment_id,
		true
	)
	if wild_encounter_transition.visible:
		await _reveal_prepared_training_ai_battle()
	return true

func start_pvp_battle_from_response(response: Dictionary) -> bool:
	var trace_nearby := str(response.get("viewerRole", "")) == "spectator" and str(response.get("sourceBattleKind", "")) in ["wild", "trainer"]
	if trace_nearby:
		_trace_nearby_pve_spectate("world_start_entered", {"isInBattle": is_in_battle, "wildResumePending": wild_battle_resume_pending})
	if is_in_battle or wild_battle_resume_pending:
		if not await _interrupt_current_battle_for_pvp_match():
			await cancel_pvp_battle_transition()
			return false
	if not bool(response.get("success", false)):
		push_warning("World.start_pvp_battle_from_response failed: %s" % str(response.get("error", "Unknown error")))
		await cancel_pvp_battle_transition()
		return false

	if trace_nearby:
		_trace_nearby_pve_spectate("world_prefetch_started")
	await _prefetch_web_battle_sprites(response)
	if trace_nearby:
		_trace_nearby_pve_spectate("world_cover_wait_started")
	await _wait_for_pvp_battle_cover()
	if trace_nearby:
		_trace_nearby_pve_spectate("world_cover_ready")
	is_in_battle = true
	active_battle_kind = "pvp"
	active_battle_id = str(response.get("battleId", ""))
	active_wild_pokemon_species = ""
	active_wild_encounter_type = ""
	active_weekly_boss_id = ""
	active_weekly_boss_difficulty = ""
	active_trainer_id = ""
	active_trainer_name = ""
	active_trainer_outro_dialogue_id = ""
	active_trainer_mugshot = null
	active_trainer_is_rematch = false
	_save_player_activity_state_deferred("battle", _get_current_activity_context())
	_lock_overworld_for_battle()

	if trace_nearby:
		_trace_nearby_pve_spectate("world_mount_started")
	var spectator_source_kind := str(response.get("sourceBattleKind", "")).strip_edges().to_lower()
	var environment_battle_kind := spectator_source_kind if spectator_source_kind in ["wild", "trainer"] else "pvp"
	var battle_environment_id := _resolve_battle_environment_id(environment_battle_kind, response)
	if not _mount_battle_ui(false, battle_environment_id):
		push_error("World.start_pvp_battle_from_response failed: could not load battle scene.")
		await cancel_pvp_battle_transition()
		_abort_battle_start()
		return false

	_prepare_battle_instance_reveal()
	if trace_nearby:
		_trace_nearby_pve_spectate("world_setup_started")
	await battle_instance.setup_pvp_battle_from_response(
		PlayerSave.party[0] if not PlayerSave.party.is_empty() else null,
		response,
		Callable(self, "_reveal_prepared_pvp_battle"),
		battle_environment_id
	)
	if trace_nearby:
		_trace_nearby_pve_spectate("world_setup_finished")
	if pvp_battle_transition_started_at_msec >= 0:
		await _reveal_prepared_pvp_battle()
	if trace_nearby:
		_trace_nearby_pve_spectate("world_start_finished")
	return true

func _interrupt_current_battle_for_pvp_match() -> bool:
	if not is_in_battle:
		return true
	if active_battle_kind == "replay":
		await battle_instance.stop_battle_replay()
		close_battle_replay(false)
		return true
	if active_battle_kind == "pvp":
		return false
	await _forfeit_current_non_pvp_battle_for_pvp_match()
	end_wild_battle()
	return true

func _forfeit_current_non_pvp_battle_for_pvp_match() -> void:
	var battle_id := active_battle_id.strip_edges()
	if battle_id == "":
		return
	var battle_kind := active_battle_kind.strip_edges()
	if battle_kind == "" or battle_kind == "pvp":
		return

	var forfeit_request := HTTPRequest.new()
	add_child(forfeit_request)
	var response: Dictionary = await BattleApiClient.send_choice(
		forfeit_request,
		battle_id,
		"p1",
		"forfeit",
		1
	)
	forfeit_request.queue_free()

	if not bool(response.get("success", false)):
		push_warning(
			"World: could not register %s battle %s as a PvP queue forfeit: %s" % [
				battle_kind,
				battle_id,
				str(response.get("error", "Unknown error")),
			]
		)
	
func end_wild_battle(keep_overworld_locked := false) -> void:
	WebMemoryProbe.mark("battle_teardown_begin")
	if battle_instance != null and battle_instance.has_signal("battle_ended"):
		var ended_callback := Callable(self, "_on_battle_ended")
		if battle_instance.is_connected("battle_ended", ended_callback):
			battle_instance.disconnect("battle_ended", ended_callback)
	_clear_battle_ui_instance()
	is_in_battle = false
	active_battle_kind = ""
	active_battle_id = ""
	active_wild_pokemon_species = ""
	active_wild_encounter_type = ""
	active_wild_replay_shiny = false
	active_weekly_boss_id = ""
	active_weekly_boss_difficulty = ""
	active_trainer_id = ""
	active_trainer_name = ""
	active_trainer_outro_dialogue_id = ""
	active_trainer_mugshot = null
	active_trainer_is_rematch = false
	_save_player_activity_state_deferred("idle")
	_publish_world_presence(true)
	if keep_overworld_locked:
		# A blackout moves the player to a recovery location, so it should not
		# restore the mount from the map where the lost battle started.
		land_mount_id_before_battle = ""
		if player.has_method("reset_movement_state"):
			player.reset_movement_state()
		_sync_player_activity_state_for_current_tile()
		player.set_process(true)
		player.set_physics_process(true)
	else:
		_unlock_overworld_after_battle()
	MusicManager.play_overworld_music()
	_prewarm_wild_battle_ui.call_deferred()
	
func _fade_classic_wild_battle_out() -> bool:
	if not is_instance_valid(classic_wild_backdrop) or not is_instance_valid(battle_instance):
		return true
	var ending_battle: Node = battle_instance
	if classic_wild_tween != null and classic_wild_tween.is_valid():
		classic_wild_tween.kill()
	var fade := create_tween().set_parallel(true)
	classic_wild_tween = fade
	fade.tween_property(battle_instance, "modulate:a", 0.0, WILD_BATTLE_REVEAL_SECONDS)
	fade.tween_property(classic_wild_backdrop, "color:a", 0.0, WILD_BATTLE_REVEAL_SECONDS)
	# Teardown/disconnect can cancel the animation without emitting finished.
	while fade.is_valid() and fade.is_running():
		await get_tree().process_frame
	return is_instance_valid(ending_battle) and battle_instance == ending_battle


func _on_battle_ended(result: Dictionary) -> void:
	# Completion is committed by the server before a static terminal response.
	get_tree().call_group("static_encounters", "refresh_status")
	var should_claim_wild_reward := _should_claim_wild_battle_reward(result)
	var is_weekly_boss := not active_weekly_boss_id.is_empty()
	var should_claim_trainer_reward := not is_weekly_boss and _should_claim_trainer_battle_reward(result)
	var should_respawn_after_loss := _should_respawn_after_battle_loss(result, active_battle_kind)
	var reward_battle_id := active_battle_id
	var reward_species := active_wild_pokemon_species
	var should_offer_shiny_replay_favorite := (
		active_battle_kind == "wild"
		and active_wild_replay_shiny
		and not reward_battle_id.is_empty()
	)
	var reward_trainer_id := active_trainer_id
	var is_future_self_battle := reward_trainer_id == "kanto_rock_tunnel_future_self"
	var scripted_end := is_future_self_battle or reward_trainer_id == "kanto_silph_co_11f_armored_mewtwo"
	var reward_trainer_name := active_trainer_name
	var trainer_outro_dialogue_id := active_trainer_outro_dialogue_id
	var trainer_mugshot := active_trainer_mugshot
	var trainer_is_rematch := active_trainer_is_rematch
	if scripted_end:
		# This story fight records its one-time completion on either outcome.
		should_claim_trainer_reward = true
		should_respawn_after_loss = false
	var keep_locked_for_outro := (
		should_claim_trainer_reward
		and not trainer_is_rematch
		and not trainer_outro_dialogue_id.is_empty()
	)
	if not should_respawn_after_loss and not await _fade_classic_wild_battle_out():
		return
	if should_respawn_after_loss:
		_begin_blackout_respawn_transition()
	battle_results_pending = true
	end_wild_battle(should_respawn_after_loss)
	if not should_respawn_after_loss:
		_finish_trainer_battle_npc(
			reward_trainer_id,
			should_claim_trainer_reward and not scripted_end
		)
	if keep_locked_for_outro:
		_lock_overworld_for_battle()
	_notify_caught_pokemon_if_needed(result)
	if is_weekly_boss:
		await _recover_weekly_boss_result(reward_battle_id)
	if should_respawn_after_loss:
		await _respawn_after_battle_loss()
		_finish_blackout_respawn_transition()
		_finish_trainer_battle_npc(reward_trainer_id, false)
		battle_results_pending = false
		return
	if scripted_end:
		var party_heal_result: Dictionary = await PartyHealService.heal_current_party_and_save({}, false)
		if bool(party_heal_result.get("success", false)) and bool(party_heal_result.get("changed", false)):
			SfxManager.play("pokemon_recovery")
	if should_claim_wild_reward and reward_battle_id != "":
		await _award_wild_battle_money(reward_battle_id, reward_species)
	if should_claim_trainer_reward and reward_battle_id != "":
		var trainer_reward_result := await _award_trainer_battle_rewards(
			reward_battle_id,
			reward_trainer_id,
			reward_trainer_name
		)
		var reward_claimed := bool(trainer_reward_result.get("success", false))
		if reward_claimed and keep_locked_for_outro:
			await _show_trainer_outro_dialogue(trainer_outro_dialogue_id, trainer_mugshot)
		var item_reward_awarded := false
		if reward_claimed:
			item_reward_awarded = _notify_story_reward_items(
				trainer_reward_result.get("storyEffects", [])
			)
		if reward_claimed and item_reward_awarded:
			SfxManager.play("item_received")
		if reward_claimed and is_future_self_battle:
			for npc: Node in get_tree().get_nodes_in_group("trainer_npcs"):
				if npc.has_method("finish_story_battle_presentation"):
					await npc.call("finish_story_battle_presentation", reward_trainer_id)
	if keep_locked_for_outro:
		_unlock_overworld_after_battle()
	if should_offer_shiny_replay_favorite:
		_show_shiny_replay_favorite_dialog(reward_battle_id, reward_species)
	battle_results_pending = false
	if should_claim_trainer_reward and reward_trainer_id.begins_with(LeagueCeremony.CHAMPION + "_gary_"):
		_resume_league_ceremony.call_deferred(GameState.current_map)


func _show_shiny_replay_favorite_dialog(battle_id: String, species: String) -> void:
	var dialog := AETHER_CONFIRMATION_DIALOG_SCENE.instantiate() as AetherConfirmationDialog
	if dialog == null:
		return
	var ui_overlay := get_tree().get_first_node_in_group("ui_overlay") as CanvasLayer
	if ui_overlay == null:
		return
	ui_overlay.add_child(dialog)
	dialog.configure(
		LocalizationManager.text("ui.replays.shiny_dialog.title"),
		LocalizationManager.text("ui.replays.shiny_dialog.message", {"species": species}),
		LocalizationManager.text("ui.replays.shiny_dialog.confirm"),
		LocalizationManager.text("ui.replays.shiny_dialog.cancel")
	)
	dialog.confirmed.connect(func(): _save_shiny_replay_as_favorite.call_deferred(battle_id))
	dialog.confirmed.connect(dialog.queue_free, CONNECT_ONE_SHOT)
	dialog.canceled.connect(dialog.queue_free, CONNECT_ONE_SHOT)
	dialog.popup_centered(Vector2i(420, 220), true)


func _save_shiny_replay_as_favorite(battle_id: String) -> void:
	var request := HTTPRequest.new()
	request.timeout = 20.0
	add_child(request)
	var base: String = await GatewayApiConfig.get_base_url()
	var error := request.request(
		base + "/game/replays/" + battle_id.uri_encode(),
		GatewayApiConfig.get_json_headers(),
		HTTPClient.METHOD_PATCH,
		JSON.stringify({"favorite": true})
	)
	var response: Dictionary = await BattleApiClient._read_json_response(request) if error == OK else {"success": false}
	request.queue_free()
	if bool(response.get("success", false)):
		get_tree().call_group("ui_overlay", "add_system_message", LocalizationManager.text("ui.replays.shiny_dialog.saved"))
	else:
		get_tree().call_group("ui_overlay", "add_system_message", LocalizationManager.text("ui.replays.shiny_dialog.save_failed"))


func _should_respawn_after_battle_loss(result: Dictionary, battle_kind: String) -> bool:
	if battle_kind not in ["wild", "trainer"]:
		return false

	var reason := str(result.get("reason", "")).strip_edges().to_lower()
	if reason in ["caught", "flee"]:
		return false
	if reason in ["forfeit", "loss", "blackout"]:
		return true
	if reason == "win" and _is_player_battle_winner(str(result.get("winner", ""))):
		return false

	var winner := str(result.get("winner", "")).strip_edges().to_lower()
	if winner.is_empty():
		return false
	return winner not in ["p1", "player 1", "player1"] and bool(result.get("localPartyDefeated", _is_current_party_defeated()))


func _begin_blackout_respawn_transition() -> void:
	authorized_teleport_in_progress = true
	authorized_teleport_locked_overworld = true
	has_pending_player_position_save = false
	if not GameState.overworld_input_locked:
		GameState.lock_overworld_input()


func _blackout_before_trainer_battle(trainer_id: String) -> void:
	_begin_blackout_respawn_transition()
	await _respawn_after_battle_loss()
	_finish_blackout_respawn_transition()
	_finish_trainer_battle_npc(trainer_id, false)


func _finish_blackout_respawn_transition() -> void:
	if player != null:
		if player.has_method("reset_movement_state"):
			player.reset_movement_state()
		player.set_process(true)
		player.set_physics_process(true)
	# Story-driven trainer battles can hand control to the battle while their
	# legacy global input lock is still unwinding. A quick forfeit may finish
	# before that handoff completes. Clear the legacy lock at the blackout
	# boundary; unlock_input preserves any explicitly owned scoped locks.
	GameState.unlock_input()


func _finish_trainer_battle_npc(trainer_id: String, player_won: bool) -> void:
	if trainer_id.is_empty():
		return
	get_tree().call_group(
		"trainer_npcs",
		"finish_trainer_battle",
		trainer_id,
		player_won
	)


func _respawn_after_battle_loss() -> void:
	while is_saving_player_position:
		await get_tree().process_frame

	var result: Dictionary = await PlayerGameStateService.respawn_player()
	if not bool(result.get("success", false)):
		push_warning("World: respawn after battle loss failed: %s" % str(result.get("error", "Unknown error")))
		await _fallback_respawn_after_battle_loss()
		return

	_apply_respawn_party_response(_dictionary_from_value(result.get("party", {})))
	var wallet_result: Dictionary = await PlayerWalletService.load_wallet()
	if bool(wallet_result.get("success", false)):
		PlayerWalletService.apply_wallet_result(wallet_result)
		get_tree().call_group("ui_overlay", "refresh_money_display")
	else:
		push_warning("World: wallet refresh after blackout failed.")
	SfxManager.play("pokemon_recovery")
	var position_state := _dictionary_from_value(result.get("position", {}))
	if position_state.is_empty():
		push_warning("World: respawn response did not include a position.")
		await _fallback_respawn_after_battle_loss()
		return

	position_state = _normalize_respawn_position_state(position_state)
	var apply_result: Dictionary = await apply_authorized_teleport_state(position_state)
	if not bool(apply_result.get("success", false)):
		push_warning("World: respawn position apply failed: %s" % str(apply_result.get("error", "Unknown error")))
		return
	var blackout_loss := int(result.get("blackoutLoss", 0))
	var blackout_message := LocalizationManager.text("ui.world.blackout.respawned")
	if blackout_loss > 0:
		blackout_message = LocalizationManager.text("ui.world.blackout.money_lost", {"amount": blackout_loss})
	get_tree().call_group("ui_overlay", "add_system_message", blackout_message)


func _fallback_respawn_after_battle_loss() -> void:
	var default_respawn_state := _get_default_healer_respawn_state()
	var party_heal_service := get_node_or_null("/root/PartyHealService")
	if party_heal_service != null and party_heal_service.has_method("heal_current_party_and_save"):
		var heal_result: Dictionary = await party_heal_service.call("heal_current_party_and_save")
		if bool(heal_result.get("success", false)) and bool(heal_result.get("changed", false)):
			SfxManager.play("pokemon_recovery")

	var apply_result: Dictionary = await apply_authorized_teleport_state(default_respawn_state)
	if not bool(apply_result.get("success", false)):
		push_warning("World: fallback respawn position apply failed: %s" % str(apply_result.get("error", "Unknown error")))
		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text("ui.world.blackout.default_failed")
		)
		return

	get_tree().call_group(
		"ui_overlay",
		"add_system_message",
		LocalizationManager.text("ui.world.blackout.nurse_joy")
	)


func _get_default_healer_respawn_state() -> Dictionary:
	return {
		"mapId": "kanto_players_house",
		"mapScenePath": "res://scenes/overworld/kanto/towns/pallet_town/players_house.tscn",
		"position": {
			"x": 336.0,
			"y": 912.0,
		},
		"facingDirection": "up",
		"spawnMarker": "MomHeal",
		"markerId": "kanto_players_house_mom",
	}


func _normalize_respawn_position_state(position_state: Dictionary) -> Dictionary:
	var normalized_state := position_state.duplicate(true)
	var map_id := str(normalized_state.get("mapId", "")).strip_edges()
	var marker_id := str(normalized_state.get("markerId", "")).strip_edges()
	var spawn_marker := str(normalized_state.get("spawnMarker", "")).strip_edges()
	var is_legacy_pallet_healer := (
		map_id == "kanto_pallet_town"
		and (
			spawn_marker == "HealNPC"
			or marker_id in ["kanto_pallet_town_nurse", "pallet_town_heal_npc"]
			or (spawn_marker == "" and marker_id in ["", "pallet_town_initial_spawn"])
		)
	)
	if not is_legacy_pallet_healer:
		return normalized_state

	return _get_default_healer_respawn_state()


func _apply_respawn_party_response(party_response: Dictionary) -> void:
	var player_save := get_node_or_null("/root/PlayerSave")
	if player_save == null or not player_save.has_method("replace_party_from_state"):
		return
	var party_value: Variant = party_response.get("party", [])
	if party_value is Array:
		player_save.call("replace_party_from_state", party_value as Array)


func _is_current_party_defeated() -> bool:
	var party_value: Variant = PlayerSave.get("party")
	if not (party_value is Array):
		return false

	var party: Array = party_value as Array
	var has_pokemon := false
	for pokemon_value: Variant in party:
		var pokemon := pokemon_value as Pokemon
		if pokemon == null:
			continue
		has_pokemon = true
		if pokemon.current_hp > 0:
			return false
	return has_pokemon

func _notify_caught_pokemon_if_needed(result: Dictionary) -> void:
	if str(result.get("reason", "")) != "caught":
		return

	var pokemon_payload := _extract_caught_pokemon_chat_payload(result.get("pokemon", {}))
	if pokemon_payload.is_empty():
		return

	var species_id := str(pokemon_payload.get("species", "")).strip_edges()
	var species := _localized_world_species_name(species_id, species_id)
	if species == "":
		species = LocalizationManager.text("pokemon.generic")

	var message := LocalizationManager.text("ui.world.capture.caught", {"pokemon": species})
	if result.has("addedToParty") and bool(result.get("addedToParty", false)):
		message = LocalizationManager.text(
			"ui.world.capture.caught_party",
			{"pokemon": species}
		)
	else:
		var storage_location := PokemonStorageService.normalize_storage_location(result.get("storageLocation", {}))
		if str(storage_location.get("type", "")) == "box":
			message = LocalizationManager.text(
				"ui.world.capture.caught_storage",
				{
					"pokemon": species,
					"location": PokemonStorageService.storage_location_label(storage_location),
				}
			)

	get_tree().call_group("ui_overlay", "add_system_pokemon_message", message, [pokemon_payload])
	get_tree().call_group(
		"ui_overlay",
		"add_caught_pokemon_reward_notification",
		pokemon_payload,
		str(result.get("itemId", "poke-ball"))
	)

func _extract_caught_pokemon_chat_payload(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}

	var wrapper: Dictionary = value as Dictionary
	var payload: Dictionary = wrapper.duplicate(true)
	var nested_value: Variant = wrapper.get("pokemon", {})
	if nested_value is Dictionary:
		payload = (nested_value as Dictionary).duplicate(true)
		var owned_id := str(wrapper.get("id", "")).strip_edges()
		if owned_id != "" and not payload.has("ownedPokemonId"):
			payload["ownedPokemonId"] = owned_id

	var species := str(payload.get("species", "")).strip_edges()
	if species == "":
		return {}
	return payload

func _should_claim_wild_battle_reward(result: Dictionary) -> bool:
	if active_battle_kind != "wild":
		return false
	var reason := str(result.get("reason", "")).strip_edges().to_lower()
	if reason == "caught":
		return true
	if reason != "win":
		return false
	if not _is_player_battle_winner(str(result.get("winner", ""))):
		return false

	return true

func _should_claim_trainer_battle_reward(result: Dictionary) -> bool:
	if active_battle_kind != "trainer":
		return false
	if str(result.get("reason", "")) != "win":
		return false
	if not _is_player_battle_winner(str(result.get("winner", ""))):
		return false

	return true

func _award_wild_battle_money(battle_id: String, pokemon_species: String) -> void:
	var previous_money: int = max(int(PlayerSave.money), 0)
	var wallet_result: Dictionary = await PlayerWalletService.award_wild_battle_money(battle_id)
	if bool(wallet_result.get("success", false)):
		PlayerWalletService.apply_wallet_result(wallet_result)
		InventoryService.apply_inventory_state(wallet_result.get("inventory", {}))
		var reward: Dictionary = wallet_result.get("reward", {}) as Dictionary
		_notify_wild_battle_money_awarded(pokemon_species, max(int(PlayerSave.money), 0) - previous_money)
		_notify_reward_experience_gains(reward)
		_notify_reward_level_ups(reward)
		_notify_fishing_treasure_award(reward.get("items", []))
		_notify_wild_item_drop_awards(reward.get("items", []))
		_notify_wild_currency_drop_awards(reward.get("currencies", []))
		await _notify_fishing_experience_award(reward.get("fishingProgression", {}))
		var tutorial := _dictionary_from_value(reward.get("evTrainingTutorial", {}))
		if not tutorial.is_empty():
			var story_result: Dictionary = await PlayerGameStateService.refresh_story()
			if not bool(story_result.get("success", false)):
				push_warning("World: EV tutorial story refresh failed.")
			if str(tutorial.get("stepId", "")) == "allocate_training_evs":
				get_tree().call_group(
					"ui_overlay",
					"add_system_message",
					"You collected four %s EVs. Open the EV tab and allocate them to %s." % [str(tutorial.get("stat", "")).to_upper(), str(tutorial.get("pokemonName", "your Pokemon"))]
				)
				get_tree().call_group(
					"ui_overlay",
					"open_ev_training_allocation",
					int(tutorial.get("pokemonId", 0)),
					str(tutorial.get("stat", ""))
				)
	else:
		push_warning("World: wild battle money reward failed: %s" % str(wallet_result.get("error", "Unknown error")))

func _award_trainer_battle_rewards(
	battle_id: String,
	trainer_id: String,
	trainer_name: String
) -> Dictionary:
	var previous_money: int = max(int(PlayerSave.money), 0)
	var reward_result: Dictionary = await PlayerWalletService.award_trainer_battle_rewards(battle_id)
	if bool(reward_result.get("success", false)):
		PlayerWalletService.apply_wallet_result(reward_result)
		InventoryService.apply_inventory_state(reward_result.get("inventory", {}))
		var reward: Dictionary = reward_result.get("reward", {}) as Dictionary
		var money_awarded: int = max(int(reward.get("money", max(int(PlayerSave.money), 0) - previous_money)), 0)
		_notify_trainer_battle_rewards_awarded(trainer_name, money_awarded)
		for item: Dictionary in reward.get("items", []):
			if item.get("source") == "daily_dojo":
				var item_id := str(item.itemId)
				get_tree().call_group("ui_overlay", "add_system_message",
					LocalizationManager.text("dojo.daily.prize", {"item": ItemLocalization.display_name(item_id)}))
				get_tree().call_group("ui_overlay", "add_item_reward_notification", item_id, 1)
				SfxManager.play("item_found")
		_notify_reward_experience_gains(reward)
		_notify_reward_level_ups(reward)
		_notify_gym_badge_award(reward_result.get("gymBadgeAward", {}))
		var trainer_progress := _dictionary_from_value(reward_result.get("trainerProgress", {}))
		if not trainer_id.is_empty() and not trainer_progress.is_empty():
			get_tree().call_group(
				"trainer_npcs",
				"apply_battle_victory_progress",
				trainer_id,
				trainer_progress
			)
		else:
			_finish_trainer_battle_npc(trainer_id, false)
		var gym_badge_award := _dictionary_from_value(reward_result.get("gymBadgeAward", {}))
		if bool(gym_badge_award.get("awarded", false)):
			await _refresh_fishing_progression()
		var story_result: Dictionary = await PlayerGameStateService.refresh_story()
		if not bool(story_result.get("success", false)):
			push_warning("World: trainer reward story refresh failed: %s" % str(story_result.get("error", "Unknown error")))
		return {
			"success": true,
			"storyEffects": reward_result.get("storyEffects", []),
		}
	else:
		_finish_trainer_battle_npc(trainer_id, false)
		push_warning("World: trainer battle reward failed: %s" % str(reward_result.get("error", "Unknown error")))
	return {"success": false}


func _show_trainer_outro_dialogue(dialogue_id: String, mugshot: Texture2D) -> void:
	var response: Dictionary = await DialogueMetadataService.get_dialogue(dialogue_id)
	if not bool(response.get("success", false)):
		push_warning("World: trainer outro dialogue failed: %s" % str(response.get("error", "Unknown error")))
		return
	var metadata := _dictionary_from_value(response.get("metadata", {}))
	var lines: Array[String] = []
	for value: Variant in metadata.get("lines", []):
		var line := str(value).strip_edges()
		if not line.is_empty():
			lines.append(line)
	var dialogue_box := get_tree().current_scene.get_node_or_null("DialogueBox/Box") if get_tree().current_scene != null else null
	if dialogue_box == null or lines.is_empty():
		return
	dialogue_box.start_dialogue(lines, str(metadata.get("speakerName", "")), mugshot, mugshot != null)
	await dialogue_box.dialogue_finished


func _notify_gym_badge_award(value: Variant) -> void:
	if not (value is Dictionary):
		return
	var award: Dictionary = value as Dictionary
	if bool(award.get("awarded", false)):
		var badge_name := _localized_gym_badge_name(
			str(award.get("id", award.get("badgeId", ""))),
			str(award.get("name", "")).strip_edges()
		)
		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text(
				"ui.world.reward.badge_earned",
				{"badge": badge_name}
			)
		)
		return
	if bool(award.get("eligible", true)):
		return
	var missing_names: Array[String] = []
	var missing_value: Variant = award.get("missingBadgeIds", [])
	if missing_value is Array:
		for missing_id: Variant in missing_value:
			missing_names.append(_localized_gym_badge_name(str(missing_id)))
	var requirement_text := ", ".join(missing_names)
	if requirement_text == "":
		requirement_text = LocalizationManager.text("ui.world.reward.preceding_badge")
	get_tree().call_group(
		"ui_overlay",
		"add_system_message",
		LocalizationManager.text(
			"ui.world.reward.badge_required",
			{"badge": requirement_text}
		)
	)


func _notify_fishing_experience_award(value: Variant) -> void:
	if not (value is Dictionary):
		return
	var progression_award: Dictionary = value as Dictionary
	var experience_awarded := maxi(int(progression_award.get("experienceAwarded", 0)), 0)
	if experience_awarded <= 0:
		return
	await _refresh_fishing_progression()
	get_tree().call_group(
		"ui_overlay",
		"add_system_message",
		LocalizationManager.text(
			"ui.world.reward.fishing_exp",
			{"experience": experience_awarded}
		)
	)
	if bool(progression_award.get("leveledUp", false)):
		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text(
				"ui.world.reward.fishing_level",
				{"level": int(progression_award.get("level", GameState.fishing_level))}
			)
		)


func _notify_fishing_treasure_award(value: Variant) -> void:
	if value is not Array:
		return
	for item_value: Variant in value as Array:
		if item_value is not Dictionary:
			continue
		var item := item_value as Dictionary
		if str(item.get("source", "")).strip_edges().to_lower() != "fishing_treasure":
			continue
		var item_id := str(item.get("itemId", item.get("id", ""))).strip_edges().to_lower()
		if item_id.is_empty():
			continue
		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text("ui.world.reward.fishing_treasure", {
				"item": ItemLocalization.display_name(item_id),
			})
		)
		get_tree().call_group(
			"ui_overlay",
			"add_item_reward_notification",
			item_id,
			maxi(int(item.get("quantity", 1)), 1)
		)
		SfxManager.play("item_found")
		return

func _notify_wild_item_drop_awards(value: Variant) -> void:
	if value is not Array:
		return
	for item_value: Variant in value as Array:
		if item_value is not Dictionary:
			continue
		var item := item_value as Dictionary
		if str(item.get("source", "")).strip_edges().to_lower() != "wild_pokemon_drop":
			continue
		var item_id := str(item.get("itemId", item.get("id", ""))).strip_edges().to_lower()
		if item_id.is_empty():
			continue
		var quantity := maxi(int(item.get("quantity", 1)), 1)
		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text("ui.world.reward.wild_item_drop", {
				"item": ItemLocalization.display_name(item_id),
			})
		)
		get_tree().call_group("ui_overlay", "add_item_reward_notification", item_id, quantity)
		SfxManager.play("item_found")

func _notify_wild_currency_drop_awards(value: Variant) -> void:
	if value is not Array:
		return
	for currency_value: Variant in value as Array:
		if currency_value is not Dictionary:
			continue
		var currency := currency_value as Dictionary
		if str(currency.get("source", "")).strip_edges().to_lower() != "wild_pokemon_drop":
			continue
		var currency_id := str(currency.get("currency", "")).strip_edges().to_lower()
		var amount := maxi(int(currency.get("amount", 0)), 0)
		if currency_id != "aetherite" or amount <= 0:
			continue
		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text("ui.world.reward.wild_aetherite_drop", {"amount": amount})
		)
		get_tree().call_group("ui_overlay", "add_currency_reward_notification", currency_id, amount)
		SfxManager.play("item_found")

func _notify_wild_battle_money_awarded(pokemon_species: String, money_awarded: int) -> void:
	if money_awarded <= 0:
		return

	var species_text := pokemon_species.strip_edges()
	if species_text == "":
		species_text = LocalizationManager.text("pokemon.wild")
	else:
		species_text = _localized_world_species_name(species_text, species_text)

	var message := LocalizationManager.text("ui.world.reward.wild_money", {
		"pokemon": species_text,
		"money": _format_money_amount(money_awarded),
	})
	get_tree().call_group("ui_overlay", "refresh_money_display")
	get_tree().call_group("ui_overlay", "add_system_message", message)
	get_tree().call_group("ui_overlay", "add_money_reward_notification", money_awarded)

func _notify_trainer_battle_rewards_awarded(trainer_name: String, money_awarded: int) -> void:
	if money_awarded <= 0:
		return

	var trainer_text := trainer_name.strip_edges()
	if trainer_text == "":
		trainer_text = LocalizationManager.text("trainer.generic_with_article")

	var message := LocalizationManager.text("ui.world.reward.trainer_money", {
		"trainer": trainer_text,
		"money": _format_money_amount(money_awarded),
	})
	get_tree().call_group("ui_overlay", "refresh_money_display")
	get_tree().call_group("ui_overlay", "add_system_message", message)
	get_tree().call_group("ui_overlay", "add_money_reward_notification", money_awarded)


func _notify_story_reward_items(value: Variant) -> bool:
	var item_reward_awarded := false
	for message: String in _story_reward_item_messages(value):
		get_tree().call_group("ui_overlay", "add_system_message", message)
	for grant: Dictionary in _story_reward_item_grants(value):
		get_tree().call_group(
			"ui_overlay",
			"add_item_reward_notification",
			str(grant.get("itemId", "")),
			int(grant.get("quantity", 0))
		)
		item_reward_awarded = true
	var aetherite_awarded := _story_reward_aetherite_amount(value)
	if aetherite_awarded > 0:
		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text(
				"ui.world.reward.quest_aetherite",
				{"amount": aetherite_awarded}
			)
		)
		get_tree().call_group(
			"ui_overlay",
			"add_currency_reward_notification",
			"aetherite",
			aetherite_awarded
		)
	return item_reward_awarded


func _story_reward_aetherite_amount(value: Variant) -> int:
	var amount := 0
	if value is not Array:
		return amount
	for effect_value: Variant in value as Array:
		if effect_value is not Dictionary:
			continue
		var effect := effect_value as Dictionary
		if bool(effect.get("alreadyGranted", false)):
			continue
		var grants_value: Variant = effect.get("grants", [])
		if grants_value is not Array:
			continue
		for grant_value: Variant in grants_value as Array:
			if grant_value is not Dictionary:
				continue
			var grant := grant_value as Dictionary
			if str(grant.get("currency", "")).strip_edges().to_lower() == "aetherite":
				amount += maxi(int(grant.get("amount", 0)), 0)
	return amount


func _story_reward_item_grants(value: Variant) -> Array[Dictionary]:
	var grants: Array[Dictionary] = []
	if value is not Array:
		return grants
	for effect_value: Variant in value as Array:
		if effect_value is not Dictionary:
			continue
		var effect := effect_value as Dictionary
		if bool(effect.get("alreadyGranted", false)):
			continue
		var grants_value: Variant = effect.get("grants", [])
		if grants_value is not Array:
			continue
		for grant_value: Variant in grants_value as Array:
			if grant_value is not Dictionary:
				continue
			var grant := grant_value as Dictionary
			var item_id := str(grant.get("itemId", "")).strip_edges().to_lower()
			var quantity := maxi(int(grant.get("quantity", 0)), 0)
			if item_id == "" or quantity <= 0:
				continue
			grants.append({"itemId": item_id, "quantity": quantity})
	return grants

func _story_reward_item_messages(value: Variant) -> Array[String]:
	var messages: Array[String] = []
	if value is not Array:
		return messages
	for effect_value: Variant in value as Array:
		if effect_value is not Dictionary:
			continue
		var effect := effect_value as Dictionary
		if bool(effect.get("alreadyGranted", false)):
			continue
		var grants_value: Variant = effect.get("grants", [])
		if grants_value is not Array:
			continue
		for grant_value: Variant in grants_value as Array:
			if grant_value is not Dictionary:
				continue
			var grant := grant_value as Dictionary
			var item_id := str(grant.get("itemId", "")).strip_edges().to_lower()
			var quantity := maxi(int(grant.get("quantity", 0)), 0)
			if item_id.is_empty() or quantity <= 0:
				continue
			messages.append(
				LocalizationManager.text("ui.world.reward.story_item", {
					"item": ItemLocalization.display_name(item_id),
					"quantity": quantity,
				})
			)
	return messages

func notify_progression_reward(reward: Dictionary) -> void:
	_notify_reward_level_ups(reward)

func _notify_reward_experience_gains(reward_value: Variant) -> void:
	if not (reward_value is Dictionary):
		return
	var experience_value: Variant = (reward_value as Dictionary).get("experience", [])
	if not (experience_value is Array):
		return
	for entry_value: Variant in experience_value as Array:
		if not (entry_value is Dictionary):
			continue
		var entry: Dictionary = entry_value as Dictionary
		var amount: int = max(int(entry.get("experience", 0)), 0)
		if amount <= 0:
			continue
		var progression := _dictionary_from_value(entry.get("progression", {}))
		var pokemon_name := str(progression.get("species", "")).strip_edges()
		if pokemon_name == "":
			pokemon_name = _reward_pokemon_name(int(entry.get("pokemonId", 0)))
		if pokemon_name == "":
			pokemon_name = LocalizationManager.text("pokemon.yours")
		else:
			pokemon_name = _localized_world_species_name(pokemon_name, pokemon_name)
		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text(
				"ui.world.reward.exp",
				{"pokemon": pokemon_name, "experience": amount}
			)
		)

func _reward_pokemon_name(pokemon_id: int) -> String:
	if pokemon_id <= 0:
		return ""
	for pokemon: Pokemon in PlayerSave.party:
		if pokemon != null and pokemon.owned_pokemon_id == pokemon_id:
			return pokemon.species
	return ""


func _resolve_battle_environment_id(
	battle_kind: String,
	battle_metadata: Dictionary = {},
	encounter_type: String = ""
) -> StringName:
	var player_on_water := false
	var player_on_tall_grass := false
	if battle_kind.strip_edges().to_lower() == "wild" and player != null:
		if player.has_method("is_standing_on_water"):
			player_on_water = bool(player.call("is_standing_on_water"))
		if player.has_method("is_standing_on_tall_grass"):
			player_on_tall_grass = bool(player.call("is_standing_on_tall_grass"))
	return BattleEnvironmentResolverScript.resolve({
		"battle_kind": battle_kind,
		"map_id": _get_map_id(GameState.current_map),
		"explicit_environment_id": _get_battle_environment_override(battle_metadata),
		"encounter_type": encounter_type,
		"player_on_water": player_on_water,
		"player_on_tall_grass": player_on_tall_grass,
		"map_environment_id": _get_current_map_battle_environment_id(),
	})


func _get_battle_environment_override(metadata: Dictionary) -> String:
	for key: String in [
		"battleEnvironmentId",
		"battle_environment_id",
		"environmentId",
		"environment_id",
	]:
		var value := str(metadata.get(key, "")).strip_edges()
		if not value.is_empty():
			return value
	return ""


func _get_current_map_battle_environment_id() -> String:
	var current_map := GameState.current_map as Node
	if current_map == null or not is_instance_valid(current_map):
		return ""
	if current_map.has_method("get_battle_environment_id"):
		var method_value := str(current_map.call("get_battle_environment_id")).strip_edges()
		if not method_value.is_empty():
			return method_value
	if current_map.has_method("get_location_metadata"):
		var metadata_value: Variant = current_map.call("get_location_metadata")
		if metadata_value is Dictionary:
			var metadata_environment := _get_battle_environment_override(metadata_value as Dictionary)
			if not metadata_environment.is_empty():
				return metadata_environment
	if current_map.has_meta("battle_environment_id"):
		return str(current_map.get_meta("battle_environment_id", "")).strip_edges()
	for property: Dictionary in current_map.get_property_list():
		if str(property.get("name", "")) == "battle_environment_id":
			return str(current_map.get("battle_environment_id")).strip_edges()
	return ""

func _format_effort_stat_label(stat_key: String) -> String:
	match stat_key.strip_edges().to_lower():
		"hp":
			return LocalizationManager.text("pokemon.stat.hp")
		"atk":
			return LocalizationManager.text("pokemon.stat.attack")
		"def":
			return LocalizationManager.text("pokemon.stat.defense")
		"spa":
			return LocalizationManager.text("pokemon.stat.special_attack")
		"spd":
			return LocalizationManager.text("pokemon.stat.special_defense")
		"spe":
			return LocalizationManager.text("pokemon.stat.speed")
		_:
			return stat_key.to_upper()

func _notify_reward_level_ups(reward_value: Variant) -> void:
	if not (reward_value is Dictionary):
		return

	var reward: Dictionary = reward_value as Dictionary
	var level_ups_value: Variant = reward.get("levelUps", [])
	if not (level_ups_value is Array):
		return

	var has_level_up := false
	for level_up_value: Variant in level_ups_value:
		if not (level_up_value is Dictionary):
			continue

		var level_up: Dictionary = level_up_value as Dictionary
		var species := str(level_up.get("species", "")).strip_edges()
		if species == "":
			species = LocalizationManager.text("pokemon.generic")
		else:
			species = _localized_world_species_name(species, species)

		var previous_level := int(level_up.get("previousLevel", 0))
		var level := int(level_up.get("level", 0))
		if level <= 0:
			continue
		has_level_up = true

		var message := LocalizationManager.text(
			"ui.world.reward.level_up",
			{"pokemon": species, "level": level}
		)
		if previous_level > 0 and level - previous_level > 1:
			message = LocalizationManager.text("ui.world.reward.level_jump", {
				"pokemon": species,
				"previous": previous_level,
				"level": level,
			})
		get_tree().call_group("ui_overlay", "add_system_message", message)
		get_tree().call_group("ui_overlay", "add_pokemon_level_reward_notification", level_up)
		_notify_reward_level_up_moves(species, level_up)

	if has_level_up:
		SfxManager.play("pokemon_level_up")
	get_tree().call_group("ui_overlay", "queue_reward_move_learn_candidates", reward)

func _notify_reward_level_up_moves(species: String, level_up: Dictionary) -> void:
	var learned_moves_value: Variant = level_up.get("learnedMoves", [])
	_notify_reward_move_messages(
		species,
		learned_moves_value,
		"ui.world.reward.move_learned"
	)
	if learned_moves_value is Array:
		for learned_move_value: Variant in learned_moves_value as Array:
			if learned_move_value is Dictionary:
				get_tree().call_group(
					"ui_overlay",
					"add_pokemon_move_reward_notification",
					level_up,
					learned_move_value
				)
	_notify_reward_move_messages(
		species,
		level_up.get("moveLearnCandidates", []),
		"ui.world.reward.move_available"
	)

func _notify_reward_move_messages(species: String, moves_value: Variant, message_key: String) -> void:
	if not (moves_value is Array):
		return

	for move_value: Variant in moves_value:
		var move_name := _reward_move_name(move_value)
		if move_name == "":
			continue

		get_tree().call_group(
			"ui_overlay",
			"add_system_message",
			LocalizationManager.text(
				message_key,
				{"pokemon": species, "move": move_name}
			)
		)

func _reward_move_name(move_value: Variant) -> String:
	if not (move_value is Dictionary):
		return ""

	var move_event: Dictionary = move_value as Dictionary
	var move_id := str(move_event.get("moveId", move_event.get("move_id", ""))).strip_edges()
	var move_name := str(move_event.get("name", "")).strip_edges()
	if move_name != "":
		return _localized_world_move_name(move_id, move_name)

	var move_payload_value: Variant = move_event.get("move", {})
	if move_payload_value is Dictionary:
		var move_payload: Dictionary = move_payload_value as Dictionary
		move_id = str(move_payload.get("id", move_payload.get("move", move_id))).strip_edges()
		move_name = str(move_payload.get("name", move_id)).strip_edges()
		if move_name != "":
			return _localized_world_move_name(move_id, move_name)

	return _localized_world_move_name(move_id, move_id)

func _localized_world_species_name(species_id: String, fallback_name: String = "") -> String:
	var fallback := fallback_name if fallback_name.strip_edges() != "" else species_id
	return ContentLocalization.display_name("species", species_id, fallback)

func _localized_world_move_name(move_id: String, fallback_name: String = "") -> String:
	var fallback := fallback_name if fallback_name.strip_edges() != "" else move_id
	return ContentLocalization.display_name("moves", move_id, fallback)

func _localized_gym_badge_name(badge_id: String, fallback_name: String = "") -> String:
	var normalized_id := badge_id.strip_edges().to_lower().replace("-", "_").replace(" ", "_")
	normalized_id = normalized_id.trim_suffix("_badge")
	var key := "ui.gym_badge.%s" % normalized_id
	if normalized_id != "" and LocalizationManager.has_key(key):
		return LocalizationManager.text(key)
	if fallback_name.strip_edges() != "":
		return fallback_name.strip_edges()
	return LocalizationManager.text("ui.gym_badge.generic")

func _format_money_amount(value: int) -> String:
	var value_text := str(max(value, 0))
	var formatted := ""
	var counter := 0
	for index in range(value_text.length() - 1, -1, -1):
		if counter > 0 and counter % 3 == 0:
			formatted = "," + formatted
		formatted = value_text.substr(index, 1) + formatted
		counter += 1
	return formatted

func _is_player_battle_winner(winner: String) -> bool:
	var normalized_winner := winner.strip_edges().to_lower()
	if normalized_winner == "":
		return false
	if normalized_winner in ["p1", "player 1", "player1"]:
		return true

	var player_names: Array[String] = [
		PlayerSave.player_name,
		AuthService.get_display_name(),
		str(AuthService.current_user.get("username", "")),
	]
	for player_name: String in player_names:
		if player_name.strip_edges() != "" and normalized_winner == player_name.strip_edges().to_lower():
			return true

	return false

func _lock_overworld_for_battle() -> void:
	GameState.lock_overworld_input()
	if land_mount_id_before_battle.is_empty() and player.has_method("get_active_land_mount_id"):
		land_mount_id_before_battle = str(player.call("get_active_land_mount_id"))
	if player.has_method("reset_movement_state"):
		player.reset_movement_state()
	_sync_player_activity_state_for_current_tile()
	player.set_process(false)
	player.set_physics_process(false)

func _unlock_overworld_after_battle() -> void:
	if player.has_method("reset_movement_state"):
		player.reset_movement_state()
	_sync_player_activity_state_for_current_tile()
	var mount_id_to_restore := land_mount_id_before_battle
	land_mount_id_before_battle = ""
	if (
		not mount_id_to_restore.is_empty()
		and player.has_method("restore_land_mount")
		and (
			not player.has_method("is_surfing_activity_active")
			or not bool(player.call("is_surfing_activity_active"))
		)
	):
		player.call("restore_land_mount", mount_id_to_restore)
	player.set_process(true)
	player.set_physics_process(true)
	GameState.unlock_overworld_input()

func _abort_battle_start(preserve_activity := false) -> void:
	_clear_battle_ui_instance()
	is_in_battle = false
	active_battle_kind = ""
	active_battle_id = ""
	active_wild_pokemon_species = ""
	active_wild_encounter_type = ""
	active_weekly_boss_id = ""
	active_weekly_boss_difficulty = ""
	active_trainer_id = ""
	active_trainer_name = ""
	active_trainer_outro_dialogue_id = ""
	active_trainer_mugshot = null
	active_trainer_is_rematch = false
	if not preserve_activity:
		_save_player_activity_state_deferred("idle")
	_publish_world_presence(true)
	_unlock_overworld_after_battle()
	MusicManager.play_overworld_music()


func recover_failed_trainer_battle_start() -> void:
	# An NPC obtains its vision lock before a trainer request begins. Keep this
	# recovery idempotent because a normal rejected request already passes
	# through _abort_battle_start; the second call repairs a browser-side lock
	# left behind by an interrupted transition or error dialogue.
	if active_battle_kind == "coop":
		return
	if is_in_battle:
		_abort_battle_start()
		return
	_unlock_overworld_after_battle()


func _setup_coop_controls() -> void:
	if coop_world_ready:
		return
	coop_world_ready = true
	CoopService.state_changed.connect(_on_coop_state_changed)
	_on_coop_state_changed()


func _on_coop_state_changed() -> void:
	if not coop_world_ready or coop_finishing:
		return
	if (OS.has_feature("web") or OS.has_feature("mobile")) and not CoopService.view.is_empty():
		_prefetch_coop_web_battle_sprites(CoopService.view)
	if CoopService.activity.is_empty():
		if active_battle_kind == "coop":
			finish_coop_activity.call_deferred()
		else:
			_queue_pending_coop_progression()
			if not CoopService.party.is_empty():
				_prewarm_wild_battle_ui.call_deferred(true)
		return
	# A cancelled start has no battle view to dismiss. Leaving it mounted made
	# both clients remain behind the synchronisation overlay indefinitely after
	# the server had already released the shared reservation.
	if CoopService.activity.get("status") == "cancelled":
		finish_coop_activity.call_deferred()
		return
	# A completed turn can settle between the two clients' polls. The client
	# that did not submit the last choice receives `finished` before its terminal
	# projection, so closing here would skip its finishing move animation. An
	# active Co-opBattlePanel owns the final-event cursor and returns only after
	# that projection has played. Still clean up immediately if no panel exists.
	if CoopService.activity.get("status") == "finished":
		if active_battle_kind != "coop" or battle_instance == null or not is_instance_valid(battle_instance):
			finish_coop_activity.call_deferred()
		return
	if is_in_battle and active_battle_kind != "coop":
		return
	if active_battle_kind != "coop":
		# Use the same prepared screen and early arena fade as single battles.
		# Rebuilding the full battle UI here froze the overworld before fading.
		wild_encounter_transition.begin(WildEncounterTransition.STYLE_FULLSCREEN_FADE)
		var started_at_msec := Time.get_ticks_msec()
		is_in_battle = true
		active_battle_kind = "coop"
		_lock_overworld_for_battle()
		if not _mount_prepared_wild_battle_ui(started_at_msec, true):
			_abort_battle_start(true)
			wild_encounter_transition.reveal()
			CoopService.request_failed.emit("Could not open the shared battle. Retrying…")
			return
		if not battle_instance.setup_coop_battle():
			_abort_battle_start(true)
			wild_encounter_transition.reveal()
			CoopService.request_failed.emit("Could not prepare the shared battle. Retrying…")
			return
		var model_stage: Node = battle_instance.animation_router.model_presenter
		if is_instance_valid(model_stage):
			var coop_kind := "wild" if str(CoopService.activity.get("activityId", "")).begins_with("wild_") else "trainer"
			model_stage.set_battle_context(_resolve_battle_environment_id(coop_kind, CoopService.activity), coop_kind)
		if is_instance_valid(battle_screen_host):
			battle_screen_host.reveal_pending_entry()
		wild_encounter_transition.reveal()
	active_battle_id = str(CoopService.activity.get("battleId", ""))
	if CoopService.activity.get("status") in ["starting", "active"]:
		_play_coop_battle_music(str(CoopService.activity.get("activityId", "")))
	_publish_world_presence(true)


# The quest owns settlement and the input lock between both turns. Mount the
# standard doubles surface without creating a multiplayer session or solo save.
func start_silph_battle(presenter: Control) -> bool:
	if is_in_battle or battle_results_pending:
		return false
	wild_encounter_transition.begin(WildEncounterTransition.STYLE_FULLSCREEN_FADE)
	is_in_battle = true
	active_battle_kind = "silph_bond"
	_lock_overworld_for_battle()
	if not _mount_prepared_wild_battle_ui(Time.get_ticks_msec(), true) or not battle_instance.setup_coop_battle(presenter):
		_abort_battle_start(true)
		wild_encounter_transition.reveal()
		return false
	_play_coop_battle_music("silph_bond")
	return true


func reveal_silph_battle() -> void:
	if is_instance_valid(battle_screen_host):
		battle_screen_host.reveal_pending_entry()
	wild_encounter_transition.reveal()


func finish_silph_battle() -> void:
	if active_battle_kind == "silph_bond":
		_abort_battle_start(true)
		GameState.lock_overworld_input()


func _prefetch_coop_web_battle_sprites(view: Dictionary) -> void:
	if not WebPokemonSpriteService.is_available():
		return
	var entries: Array = []
	var seen: Dictionary = {}
	for key: String in ["ownTeam", "partnerTeam"]:
		_append_web_sprite_entries_from_value(view.get(key, []), ["back"], entries, seen)
	for position_value: Variant in view.get("positions", []):
		if not position_value is Dictionary:
			continue
		var position := position_value as Dictionary
		var species := str(position.get("details", "")).split(",")[0].strip_edges()
		var side := "back" if str(position.get("controller", "")) in ["p1", "p3"] else "front"
		_append_web_sprite_entry(species, side, str(position.get("details", "")).to_lower().contains("shiny"), entries, seen)
	WebPokemonSpriteService.prefetch(entries)


func _play_coop_battle_music(activity_id: String) -> void:
	if activity_id.is_empty():
		return
	if activity_id.begins_with("wild_"):
		MusicManager.play_wild_battle_music()
	else:
		MusicManager.play_trainer_battle_music()


func finish_coop_activity() -> void:
	var already_acknowledged := CoopService.activity.is_empty() and active_battle_kind == "coop"
	if coop_finishing or (not already_acknowledged and CoopService.activity.get("status") not in ["finished", "cancelled"]):
		return
	coop_finishing = true
	var finished_activity: Dictionary = CoopService.activity.duplicate(true)
	var key := str(CoopService.activity.get("reservationId", ""))
	var profile: Dictionary = await PlayerGameStateService.load_player_profile()
	if not profile.get("success", false):
		coop_finishing = false
		CoopService.request_failed.emit("Could not reload your Trainer. Please try again.")
		return
	# A lost acknowledgement response may leave only the local overlay. Release
	# it only after the account profile confirms that no battle remains active.
	if already_acknowledged and profile.get("position", {}).get("state", {}).get("activityState", "battle") == "battle":
		coop_finishing = false
		return
	# The authoritative profile already includes inventory. Avoid a second HTTP
	# request; keep the dedicated endpoint as a compatibility fallback.
	if not InventoryService.apply_inventory_state(profile.get("inventory", {})):
		var inventory: Dictionary = await InventoryService.load_inventory()
		if not inventory.get("success", false):
			coop_finishing = false
			return
	PlayerSave.replace_party_from_state(profile.get("party", {}).get("party", []))
	PlayerWalletService.apply_wallet_result({"success": true, "wallet": profile.get("wallet", {}), "badges": profile.get("badges", {})})
	StoryService.apply_story(profile.get("story", {}))
	var saved_position: Dictionary = profile.get("position", {}).get("state", {})
	if not already_acknowledged:
		var response: Dictionary = await CoopService.party_action("acknowledge", {"reservationId": key})
		if not response.get("success", false) and not CoopService.activity.is_empty():
			coop_finishing = false
			return
	_complete_coop_world_return(finished_activity, saved_position)


func _complete_coop_world_return(finished_activity: Dictionary, saved_position: Dictionary) -> void:
	# Only called after the authoritative profile and acknowledgement succeeded.
	var activity_id := str(finished_activity.get("activityId", ""))
	var can_resume_in_place := (activity_id.begins_with("wild_") or activity_id == "gary_route22") and _can_resume_coop_wild_battle_in_place(
		saved_position, _get_map_id(GameState.current_map), _get_current_player_persistent_position())
	if finished_activity.get("status") == "finished":
		GameState.set_pending_coop_battle_result(finished_activity)
	if can_resume_in_place:
		# StoryService already refreshed Gary's visibility and quest markers.
		# Keep the same world and player instead of rebuilding the house placeholder.
		if not _coop_trainer_outro_id(finished_activity).is_empty():
			_acquire_coop_trainer_outro_input()
		_abort_battle_start(true)
		_clear_finished_coop_legacy_input()
		coop_finishing = false
		_show_pending_coop_battle_result.call_deferred()
		return
	GameState.set_prepared_world_state({"hasSavedState": true, "savedState": saved_position.duplicate(true)})
	coop_world_reload_pending = true
	# Account settlement already applied any respawn. Re-enter at that saved
	# position; do not invoke the solo reward/blackout path a second time.
	_abort_battle_start(true)
	# Do not let the old player move or autosave during a respawn handoff.
	_lock_overworld_for_battle()
	_reload_coop_world.call_deferred()


func _reload_coop_world() -> void:
	var error := get_tree().reload_current_scene()
	if error != OK:
		CoopService.request_failed.emit("Could not restore your saved location. Please reconnect.")


func _clear_finished_coop_legacy_input() -> void:
	var scene := get_tree().current_scene if is_inside_tree() else null
	var dialogue := scene.get_node_or_null("DialogueBox/Box") if scene != null else null
	if dialogue == null or not bool(dialogue.get("is_open")):
		# The completed battle owns the old global handoff, but not live scoped locks.
		GameState.unlock_input()


func _acquire_coop_trainer_outro_input() -> void:
	coop_trainer_outro_input_owned = true
	GameState.acquire_overworld_input_lock(&"coop_trainer_outro")


func _queue_pending_coop_progression() -> void:
	if is_in_battle or coop_finishing or coop_world_reload_pending or coop_trainer_outro_input_owned:
		return
	if not GameState.pending_coop_battle_result.is_empty() or GameState.is_overworld_input_locked():
		return
	get_tree().call_group("ui_overlay", "queue_coop_progression_rewards", CoopService.pending_progression_rewards)


func _release_coop_trainer_outro_input() -> void:
	if coop_trainer_outro_input_owned:
		GameState.release_overworld_input_lock(&"coop_trainer_outro")
		coop_trainer_outro_input_owned = false
	_queue_pending_coop_progression.call_deferred()


func _coop_battle_result_message(activity: Dictionary) -> String:
	if bool(activity.get("escaped", false)):
		return "You and your partner escaped from the wild battle."
	if bool(activity.get("forfeited", false)):
		return "You and your partner forfeited the battle."
	match str(activity.get("outcome", "")):
		"win": return "You and your partner won the battle."
		"loss": return "You and your partner lost the battle."
		"draw": return "Your shared battle ended in a draw."
	return ""


func _show_pending_coop_battle_result() -> void:
	if GameState.pending_coop_battle_result.is_empty():
		_release_coop_trainer_outro_input()
		return
	for _attempt in 120:
		if not get_tree().get_nodes_in_group("ui_overlay").is_empty():
			break
		await get_tree().process_frame
	if get_tree().get_nodes_in_group("ui_overlay").is_empty():
		_release_coop_trainer_outro_input()
		return
	var activity: Dictionary = GameState.take_pending_coop_battle_result()
	var message := _coop_battle_result_message(activity)
	if not message.is_empty():
		get_tree().call_group("ui_overlay", "add_system_message", message)
	var trainer_id := _coop_trainer_outro_id(activity)
	if trainer_id.is_empty():
		_release_coop_trainer_outro_input()
		return
	_acquire_coop_trainer_outro_input()
	var metadata_response: Dictionary = await TrainerMetadataService.get_trainer_metadata(trainer_id)
	if bool(metadata_response.get("success", false)):
		var metadata: Dictionary = metadata_response.get("metadata", {})
		var dialogue_id := str(metadata.get("outroDialogueId", "")).strip_edges()
		if not dialogue_id.is_empty():
			await _show_trainer_outro_dialogue(dialogue_id, _coop_trainer_outro_mugshot(trainer_id, metadata))
	else:
		push_warning("World: co-op Trainer outro metadata failed for %s" % trainer_id)
	# The key that closes Gary's dialogue must not reopen him on the same frame.
	await get_tree().process_frame
	_clear_finished_coop_legacy_input()
	_release_coop_trainer_outro_input()


func _coop_trainer_outro_id(activity: Dictionary) -> String:
	if activity.get("outcome") != "win" and not bool(activity.get("storyResolved", false)):
		return ""
	return CoopService.trainer_for_activity(str(activity.get("activityId", "")))


func _coop_trainer_outro_mugshot(trainer_id: String, metadata: Dictionary) -> Texture2D:
	# The placed NPC already resolves explicit and class-assigned portraits for
	# single battles. Use that same mugshot for both co-op players after reload.
	var placed_npc_id := CoopService.trainer_entity(trainer_id)
	if placed_npc_id.is_empty():
		placed_npc_id = trainer_id
	var map_node := GameState.current_map as Node
	if map_node != null:
		for node: Node in map_node.find_children("*", "", true, false):
			if node is BaseNPC and (node as BaseNPC).npc_id == placed_npc_id:
				var npc := node as BaseNPC
				if npc.mugshot != null:
					return npc.mugshot
				var assigned_id := TrainerPortraitCatalog.resolve_portrait_id(
					npc.portrait_id, npc.npc_id, npc.npc_definition_id
				)
				var assigned_texture := TrainerPortraitCatalog.get_texture(assigned_id)
				if assigned_texture != null:
					return assigned_texture
	var trainer_class := str(
		metadata.get("trainer_class", metadata.get("trainerClass", ""))
	).strip_edges().to_lower().replace(" ", "_").replace("-", "_")
	var class_id := "trainer_class_%s" % trainer_class if not trainer_class.is_empty() else ""
	var portrait_id := TrainerPortraitCatalog.resolve_portrait_id("", placed_npc_id, class_id)
	return TrainerPortraitCatalog.get_texture(portrait_id)


func _can_resume_coop_wild_battle_in_place(saved_state: Dictionary, current_map_id: String, current_position: Vector2) -> bool:
	if current_map_id.is_empty() or str(saved_state.get("mapId", "")) != current_map_id:
		return false
	if str(saved_state.get("activityState", "")) != "idle":
		return false
	if saved_state.get("pendingTeleportRevision") != null:
		return false
	var position: Variant = saved_state.get("position", {})
	if not position is Dictionary or not position.has("x") or not position.has("y"):
		return false
	if typeof(position["x"]) not in [TYPE_INT, TYPE_FLOAT] or typeof(position["y"]) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	return current_position.distance_to(Vector2(float(position["x"]), float(position["y"]))) <= 2.0


func _recover_weekly_boss_result(battle_id: String) -> void:
	var request := HTTPRequest.new()
	add_child(request)
	var response: Dictionary = await BattleApiClient.get_weekly_boss_result(request, battle_id)
	request.queue_free()
	if not bool(response.get("success", false)) or bool(response.get("pending", false)):
		get_tree().call_group("ui_overlay", "add_system_message", LocalizationManager.text("weekly_boss.reward_pending"))
		return
	var receipt: Dictionary = response.get("result", {})
	if str(receipt.get("outcome", "")) != "won":
		return
	var wallet: Dictionary = await PlayerWalletService.load_wallet()
	PlayerWalletService.apply_wallet_result(wallet)
	await InventoryService.load_inventory()
	get_tree().call_group("ui_overlay", "add_system_message", LocalizationManager.text("weekly_boss.reward_received"))
	for reward: Dictionary in receipt.get("rewards", []):
		if str(reward.get("type", "")) == "item":
			get_tree().call_group("ui_overlay", "add_item_reward_notification", str(reward.get("itemId", "")), int(reward.get("quantity", 0)))
		elif str(reward.get("type", "")) == "currency":
			get_tree().call_group("ui_overlay", "add_currency_reward_notification", str(reward.get("currency", "")), int(reward.get("amount", 0)))
	SfxManager.play("item_received")
	if bool(receipt.get("firstHardVictory", false)):
		EncounterMetadataService.clear_cache()
		var boss_id := str(receipt.get("bossId", ""))
		var unlock_key := "weekly_boss.%s_unlocked" % boss_id
		if LocalizationManager.has_key(unlock_key):
			get_tree().call_group("ui_overlay", "add_system_message", LocalizationManager.text(unlock_key))


func _trace_nearby_pve_spectate(event: String, fields: Dictionary = {}) -> void:
	var payload := fields.duplicate()
	payload["event"] = event
	payload["ticksMs"] = Time.get_ticks_msec()
	print("[NearbyPveSpectate] %s" % JSON.stringify(payload))
