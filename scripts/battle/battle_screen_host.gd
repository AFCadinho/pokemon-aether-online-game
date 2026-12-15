extends Control
## Presentation-only scene boundary. World retains authority/input locks/networking.
## Never pauses the SceneTree or saves/restores a stale map/player transform.

var battle: Control
var overlay: CanvasLayer
var overlay_was_visible := false
var saved_input: Array[Dictionary] = []
var released := false
var generation := 0
var reveal_tween: Tween
var chat_bridge: Node
var loading_label: Label
var loading_progress: ProgressBar
var loading_backdrop: ColorRect
var loading_entry_requested := false
var mounted_at_msec := 0
var mount_steps_us := {}
var entry_setup_wait_ms := 0
const FADE_SECONDS := 0.18
const MIN_FADE_FRAMES := 12
const READY_3D_FADE_SECONDS := 0.12
const READY_3D_FADE_FRAMES := 6
var outgoing_snapshot: TextureRect
@onready var content: Control = $Content
@onready var backdrop: ColorRect = $Content/Backdrop
var preparation_ready := false
var early_arena_requested := false
var entry_arena_ready := false
var entry_arena_frames := 0
var entry_viewport_id := 0
var reveal_requested := false
var loading_message_after_ms := 0
var fade_progress := 0.0:
	set(value):
		fade_progress = clampf(value, 0.0, 1.0)
		_apply_entry_fade()
var battle_unhandled_input_before_settings := true
var battle_settings_menu: PanelContainer
@onready var settings_overlay: ColorRect = $SettingsOverlay
@onready var settings_center: CenterContainer = $SettingsOverlay/CenterContainer

func _ready() -> void:
	if not OS.has_feature("mobile"):
		_ensure_battle_settings_menu()
	outgoing_snapshot = TextureRect.new()
	outgoing_snapshot.name = "OutgoingOverworld"
	outgoing_snapshot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outgoing_snapshot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	outgoing_snapshot.stretch_mode = TextureRect.STRETCH_SCALE
	outgoing_snapshot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(outgoing_snapshot)
	move_child(outgoing_snapshot, 0)
	loading_backdrop = ColorRect.new()
	loading_backdrop.name = "LoadingBackdrop"
	loading_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading_backdrop.color = Color(0.006, 0.014, 0.035, 1.0)
	loading_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(loading_backdrop)
	move_child(loading_backdrop, 1)
	loading_backdrop.hide()
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	stack.position = Vector2(-260,-55)
	stack.size = Vector2(520,110)
	$Cover.add_child(stack)
	loading_label = Label.new()
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loading_label.custom_minimum_size = Vector2(520,60)
	loading_label.add_theme_font_size_override("font_size", 28)
	stack.add_child(loading_label)
	loading_progress = ProgressBar.new()
	loading_progress.custom_minimum_size = Vector2(520, 8)
	loading_progress.show_percentage = false
	loading_progress.indeterminate = true
	stack.add_child(loading_progress)
	stack.hide()
func _prepare_2d_fallback() -> void:
	if not is_instance_valid(battle):
		return
	var presenter = battle.animation_router.model_presenter
	if not is_instance_valid(presenter):
		return
	var entries: Array = []
	for index in presenter.combatants.size():
		var combatant: Dictionary = presenter.combatants[index]
		var species := str(combatant.get("species", ""))
		if species.is_empty():
			continue
		entries.append({"species": species, "side": "back" if index % 2 == 0 else "front",
			"shiny": bool(combatant.get("shiny", false)), "style": get_node("/root/SettingsManager").get_active_sprite_style()})
	if entries.is_empty():
		return
	# Fallback downloads are presentation work, not an entry readiness gate.
	get_node("/root/WebPokemonSpriteService").prefetch(entries, true)
	if is_instance_valid(battle):
		battle.player_sprite_box.allow_web_sprite_upgrades(true)
		battle.enemy_sprite_box.allow_web_sprite_upgrades(true)


func _ensure_battle_settings_menu() -> void:
	if battle_settings_menu != null:
		return
	var settings_scene := load("res://scenes/interface/settings/settings_menu.tscn") as PackedScene
	if settings_scene != null:
		battle_settings_menu = settings_scene.instantiate() as PanelContainer
		battle_settings_menu.name = "BattleSettingsMenu"
		battle_settings_menu.hide()
		settings_center.add_child(battle_settings_menu)
	if battle_settings_menu != null and battle_settings_menu.has_signal("closed"):
		battle_settings_menu.closed.connect(_on_battle_settings_closed)

func _input(event: InputEvent) -> void:
	if released or not is_instance_valid(battle) or $Cover.visible:
		return
	if battle_settings_menu != null and battle_settings_menu.visible:
		# The menu owns Escape while open, including cancelling key binding
		# capture and closing its confirmation dialogs before the menu itself.
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return
	if battle.has_method("_close_visible_battle_drawer") and battle.call("_close_visible_battle_drawer"):
		get_viewport().set_input_as_handled()
		return
	_open_battle_settings()
	get_viewport().set_input_as_handled()

func _open_battle_settings() -> void:
	_ensure_battle_settings_menu()
	if battle_settings_menu == null:
		return
	settings_overlay.show()
	if battle_settings_menu.has_method("open"):
		battle_settings_menu.call("open", "game")
	else:
		battle_settings_menu.show()
	if is_instance_valid(battle):
		battle_unhandled_input_before_settings = battle.is_processing_unhandled_input()
		battle.set_process_unhandled_input(false)

func _on_battle_settings_closed() -> void:
	settings_overlay.hide()
	if is_instance_valid(battle):
		battle.set_process_unhandled_input(battle_unhandled_input_before_settings)

func _process(_delta: float) -> void:
	if released or not is_instance_valid(battle) or not $Cover.visible:
		return
	var presenter = battle.animation_router.model_presenter
	if early_arena_requested and not entry_arena_ready and is_instance_valid(presenter):
		# Poll readiness instead of keeping an arena coroutine alive after an
		# aborted encounter. Two drawn frames precede the existing screen fade.
		if presenter.entry_arena_visible and is_instance_valid(presenter.viewport) and not presenter.arena_preparing:
			var viewport_id: int = presenter.viewport.get_instance_id()
			if viewport_id != entry_viewport_id:
				entry_viewport_id = viewport_id
				entry_arena_frames = 0
			entry_arena_frames += 1
			if entry_arena_frames >= 2:
				entry_arena_ready = true
				if reveal_requested:
					_reveal_cover()
	var progress: Dictionary = presenter.battle_download_progress() if is_instance_valid(presenter) and not presenter.preparation_failed else {}
	var show_download := not preparation_ready and not progress.is_empty() and loading_message_after_ms > 0 and Time.get_ticks_msec() >= loading_message_after_ms
	var show_preparation := loading_entry_requested and not preparation_ready and reveal_tween == null
	loading_label.get_parent().visible = show_download or show_preparation
	loading_progress.visible = loading_entry_requested
	loading_progress.indeterminate = not show_download or int(progress.get("total_bytes", 0)) <= 0
	loading_label.text = ""
	if show_download:
		loading_label.text = LocalizationManager.text("ui.battle.downloading_pokemon")
		var total := int(progress.get("total_bytes", 0))
		if total > 0:
			var percent := clampi(int(100.0 * int(progress.get("received_bytes", 0)) / total), 0, 99)
			loading_label.text += " %d%%" % percent
			loading_progress.value = percent
	elif show_preparation:
		loading_label.text = LocalizationManager.text("ui.battle.preparing_battle")

func prewarm_battle(instance: Control, immersive := true) -> void:
	# Build battle controls while the world is open on any platform. Keep the whole
	# tree dormant until mount() takes ownership of the active encounter.
	process_mode = Node.PROCESS_MODE_DISABLED
	hide()
	battle = instance
	battle.set_meta("dedicated_battle_screen", true)
	if immersive:
		preload("res://scripts/battle/battle_ui/immersive_layout.gd").apply(battle)
	content.add_child(battle)

func mount(instance: Control, overworld_overlay: CanvasLayer = null, transition_style := WildEncounterTransition.STYLE_WILD, force_immersive := false, snapshot: Texture2D = null) -> void:
	var started := Time.get_ticks_usec()
	mounted_at_msec = Time.get_ticks_msec()
	var already_prepared := battle == instance and instance.get_parent() == content
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	$Cover.color.a = 0.0
	loading_label.get_parent().hide()
	loading_message_after_ms = Time.get_ticks_msec() + 500
	var settings := get_node("/root/SettingsManager")
	loading_entry_requested = transition_style == WildEncounterTransition.STYLE_FULLSCREEN_FADE and settings.battle_presentation_mode in ["2.5d", "3d"] and preload("res://scripts/battle/battle_ui/model_platform.gd").supported()
	# Keep supplied transition art. For Performance 2D the locked world can
	# remain under the fade without a GPU readback and a second fullscreen texture.
	var fade_over_world: bool = is_instance_valid(overworld_overlay) \
		and settings.active_android_profile == "performance" and settings.battle_presentation_mode == "2d"
	outgoing_snapshot.texture = snapshot
	if snapshot == null and not loading_entry_requested and not fade_over_world:
		outgoing_snapshot.texture = WildEncounterTransition.capture_viewport(get_viewport())
	loading_backdrop.visible = loading_entry_requested and snapshot == null
	if loading_entry_requested and snapshot == null:
		# Replace the lobby snapshot immediately, including local model validation
		# and render warmup, then fade directly from this screen to the ready arena.
		loading_message_after_ms = Time.get_ticks_msec()
		loading_label.text = LocalizationManager.text("ui.battle.preparing_battle")
		loading_label.get_parent().show()
	# Entry callbacks release the fade only after authoritative scene setup.
	# Replay/resume paths without an encounter transition retain auto reveal.
	reveal_requested = transition_style != WildEncounterTransition.STYLE_FULLSCREEN_FADE
	fade_progress = 0.0
	battle = instance
	overlay = overworld_overlay
	if is_instance_valid(overlay):
		overlay_was_visible = overlay.visible
		overlay.hide()
		_suspend_ui_input(overlay)
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	battle.set_meta("dedicated_battle_screen", true)
	battle.set_meta("battle_screen_preparing", true)
	var prepared := Time.get_ticks_usec()
	if not already_prepared and (force_immersive or get_node("/root/SettingsManager").battle_ui_layout == "immersive"):
		preload("res://scripts/battle/battle_ui/immersive_layout.gd").apply(battle)
	var composed := Time.get_ticks_usec()
	if not already_prepared:
		content.add_child(battle)
	var attached := Time.get_ticks_usec()
	resized.connect(_fit_battle)
	battle.battle_stage.minimum_size_changed.connect(_fit_battle)
	_fit_battle()
	var fitted := Time.get_ticks_usec()
	if battle.has_meta("immersive_battle_ui") and is_instance_valid(overlay) and overlay.has_node("Control/ChatPanel") and overlay.has_node("Control/ChatTabsPanel"):
		chat_bridge = preload("res://scripts/battle/battle_ui/battle_chat_bridge.gd").new()
		add_child(chat_bridge)
		chat_bridge.setup(overlay,self)
	# Non-overlapping parts of the existing world attach timer, in microseconds.
	mount_steps_us = {
		"prepare": prepared - started, "compose": composed - prepared,
		"enterTree": attached - composed, "fit": fitted - attached,
		"chat": Time.get_ticks_usec() - fitted,
	}
	_reveal_when_prepared.call_deferred(generation)

func _suspend_ui_input(node: Node) -> void:
	# Most HUD descendants only display information. Avoid allocating thousands
	# of dictionaries and weak references on every fullscreen handoff.
	var input := node.is_processing_input()
	var unhandled := node.is_processing_unhandled_input()
	var key := node.is_processing_unhandled_key_input()
	var shortcut := node.is_processing_shortcut_input()
	if input or unhandled or key or shortcut:
		saved_input.append({"node": weakref(node), "input": input, "unhandled": unhandled,
			"key": key, "shortcut": shortcut})
		if input:
			node.set_process_input(false)
		if unhandled:
			node.set_process_unhandled_input(false)
		if key:
			node.set_process_unhandled_key_input(false)
		if shortcut:
			node.set_process_shortcut_input(false)
	if node.get_child_count() == 0:
		return
	for child in node.get_children():
		_suspend_ui_input(child)

func _fit_battle() -> void:
	if not is_instance_valid(battle):
		return
	# Preserve the HUD's design coordinates; expand its logical canvas for wide
	# displays, instead of stretching Pokémon or cropping controls on small ones.
	var design := Vector2(1500, 780)
	var window_fit := get_node_or_null("/root/WindowFit")
	if window_fit != null and window_fit.call("is_mobile_browser_ui") and battle.has_meta("immersive_battle_ui") and not battle.coop_mode:
		design.x = 960
		battle.battle_stage.custom_minimum_size.x = 960
		battle.get_node("%BattleStageViewport").design_size.x = 960
	battle.custom_minimum_size.x = design.x
	var factor := minf(size.x / design.x, size.y / design.y)
	if factor <= 0.0:
		return
	battle.position = Vector2.ZERO
	battle.size = size / factor
	battle.scale = Vector2.ONE * factor
	battle.update_entry_layout()
	_apply_entry_fade()

func _reveal_when_prepared(token: int) -> void:
	if released or not is_instance_valid(battle):
		return
	var presenter := battle.get_node_or_null("%BattleStage/ExperimentalBattle3D")
	var settings := get_node("/root/SettingsManager")
	if presenter != null and settings.battle_presentation_mode in ["2.5d", "3d"] and not settings.has_manual_battle_3d_catalog_selection() and not OS.has_environment("POKEAETHER_3D_STAGE_REPORT") and preload("res://scripts/battle/battle_ui/model_platform.gd").supported():
		# A fresh install has no models yet. Keep the first encounter covered
		# until combatants or the public Team Preview roster are known.
		var model_deadline := Time.get_ticks_msec() + 30000
		while not released and token == generation and is_instance_valid(battle) and is_instance_valid(presenter):
			if bool(battle.get("team_preview_lead_selection_active")):
				break
			# Pending entries can last longer than the model timeout while the
			# authoritative response waits. Their controls and leads are not final.
			if not battle.has_meta("battle_entry_pending") and (not str(presenter.combatants[0].species).is_empty() or not str(presenter.combatants[1].species).is_empty()):
				break
			if not battle.has_meta("battle_entry_pending") and Time.get_ticks_msec() >= model_deadline:
				break
			await get_tree().process_frame
	if released or token != generation or not is_inside_tree():
		return
	entry_setup_wait_ms = Time.get_ticks_msec() - mounted_at_msec
	if presenter != null:
		# Once the arena is visible, hidden send-out actors must stay hidden.
		var entry_moves: Array = []
		if settings.battle_presentation_mode == "3d" and presenter.entry_effect_enabled() and battle.battle_state != null:
			entry_moves = battle.battle_state.get_available_moves(battle._get_local_state_player_id())
		await presenter.await_prepared(not early_arena_requested, 10000, entry_moves)
	if released or token != generation or not is_inside_tree():
		return
	if presenter != null and presenter.active and not presenter.preparation_cancelled:
		var available: Array = []
		if battle.battle_state != null:
			available = battle.battle_state.get_available_moves(battle._get_local_state_player_id())
		# Hidden samples may also prepare an early visible arena without showing
		# an attack, moving its camera or revealing send-out actors.
		await presenter.prepare_move_effects(available)
	if released or token != generation or not is_inside_tree(): return
	if presenter != null and (presenter.preparation_failed or not presenter.active) and settings.battle_presentation_mode in ["2.5d", "3d"]:
		_prepare_2d_fallback()
		if released or token != generation or not is_inside_tree():
			return
	if presenter != null:
		presenter.finish_entry_arena()
	preparation_ready = true
	if reveal_requested:
		_reveal_cover()
	_finish_entry_if_ready()


func waits_for_final_camera() -> bool:
	return OS.has_feature("android") and not early_arena_requested and get_node("/root/SettingsManager").battle_presentation_mode == "3d" and preload("res://scripts/battle/battle_ui/model_platform.gd").supported()

func reveal_pending_entry() -> void:
	# The already prepared empty arena provides feedback for early world entries.
	loading_entry_requested = false
	var settings := get_node("/root/SettingsManager")
	if settings.battle_presentation_mode == "3d" and preload("res://scripts/battle/battle_ui/model_platform.gd").supported():
		var presenter := battle.get_node_or_null("%BattleStage/ExperimentalBattle3D")
		if presenter != null:
			reveal_requested = true
			presenter.begin_entry_arena()
			# Reserve one stable overview before its first visible frame.
			# Fade the actual field while response/model preparation continues.
			early_arena_requested = true
			loading_message_after_ms = Time.get_ticks_msec() + 500
			return
	if settings.battle_presentation_mode in ["2.5d", "3d"] and preload("res://scripts/battle/battle_ui/model_platform.gd").supported():
		# Keep the outgoing world visible until both models and the arena are
		# prepared. Early arena reveal would flash 2D sprites before the download.
		# Cached encounters should fade straight in without flashing a loading
		# message. Only actual downloads show progress; local preparation is quiet.
		loading_message_after_ms = Time.get_ticks_msec() + 500
		request_reveal()
		return
	# Sprite-only platforms can open their arena while the response is pending.
	reveal_requested = true
	_reveal_cover()

func request_reveal() -> void:
	reveal_requested = true
	if preparation_ready or entry_arena_ready:
		_reveal_cover()

func _apply_entry_fade() -> void:
	if not is_node_ready():
		return
	content.position = Vector2.ZERO
	content.modulate.a = fade_progress
	if loading_backdrop != null:
		loading_backdrop.modulate.a = 1.0 - fade_progress
	if outgoing_snapshot != null:
		outgoing_snapshot.position = Vector2.ZERO
		outgoing_snapshot.modulate.a = 1.0

static func _minimum_fade_frames(android: bool, mode: String, fps_limit: int) -> int:
	# Keep the same ~200 ms minimum at 30 and 60 FPS. Use the configured
	# limit, never the duration of a slow scene upload, to choose the steps.
	if android and mode == "2d" and fps_limit == 30:
		return MIN_FADE_FRAMES / 2
	return MIN_FADE_FRAMES


func _reveal_cover() -> void:
	if released or reveal_tween != null:
		return
	if waits_for_final_camera() and not preparation_ready:
		return
	loading_label.get_parent().hide()
	var fade_seconds := FADE_SECONDS
	var mode: String = get_node("/root/SettingsManager").battle_presentation_mode
	var fade_frames := _minimum_fade_frames(OS.has_feature("android"), mode, Engine.max_fps)
	var presenter = battle.animation_router.model_presenter if is_instance_valid(battle) else null
	var ready_3d: bool = is_instance_valid(presenter) and mode == "3d" and ((early_arena_requested and entry_arena_ready) or (preparation_ready and presenter.active and presenter.preparation_metrics.get("cached_assets", false)))
	if ready_3d:
		fade_seconds = READY_3D_FADE_SECONDS
		fade_frames = READY_3D_FADE_FRAMES
	var fade_started := Time.get_ticks_msec()
	var ready_ms := fade_started - mounted_at_msec
	reveal_tween = create_tween()
	reveal_tween.tween_property(self, "fade_progress", 1.0, fade_seconds).set_trans(Tween.TRANS_LINEAR)
	# A slow mount/upload frame must not consume the whole entrance tween.
	# Advance only after presenting a frame, with the selected minimum blend steps.
	reveal_tween.pause()
	while not released and reveal_tween.is_valid() and fade_progress < 1.0:
		await get_tree().process_frame
		if released or not reveal_tween.is_valid():
			return
		var step := minf(get_process_delta_time(), fade_seconds / float(fade_frames))
		reveal_tween.custom_step(maxf(step, 0.0001))
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
	if not released:
		fade_progress = 1.0
		content.modulate.a = 1.0
		backdrop.color.a = 1.0
		outgoing_snapshot.texture = null
		if OS.has_feature("android_3d_performance_probe"):
			print("ANDROID_BATTLE_ENTRY ", JSON.stringify({"ready_ms": ready_ms,
				"setup_wait_ms": entry_setup_wait_ms,
				"fade_ms": Time.get_ticks_msec() - fade_started, "total_ms": Time.get_ticks_msec() - mounted_at_msec,
				"cached_assets": is_instance_valid(presenter) and presenter.preparation_metrics.get("cached_assets", false),
				"early_arena": early_arena_requested, "preparation_ready": preparation_ready, "fade_frames": fade_frames}))
		_finish_entry_if_ready()


func _finish_entry_if_ready() -> void:
	# The transparent cover keeps actions/shortcuts blocked after the early
	# fade. Only complete preparation releases the intro and first-turn input.
	if released or not preparation_ready or fade_progress < 1.0:
		return
	if $Cover.visible and OS.has_feature("android_3d_performance_probe"):
		print("ANDROID_BATTLE_READY ", JSON.stringify({"total_ms": Time.get_ticks_msec() - mounted_at_msec,
			"setup_wait_ms": entry_setup_wait_ms, "early_arena": early_arena_requested}))
	$Cover.hide()
	loading_label.get_parent().hide()
	if is_instance_valid(battle):
		battle.remove_meta("battle_screen_preparing")

func wait_until_revealed() -> void:
	var token := generation
	while not released and token == generation and is_inside_tree() and $Cover.visible:
		await get_tree().process_frame

func release() -> void:
	if released:
		return
	released = true
	if is_instance_valid(chat_bridge):
		chat_bridge.release()
	settings_overlay.hide()
	generation += 1
	if is_instance_valid(battle):
		var presenter := battle.get_node_or_null("%BattleStage/ExperimentalBattle3D")
		if presenter != null:
			presenter.cancel_preparation()
	if reveal_tween != null:
		reveal_tween.kill()
	if outgoing_snapshot != null:
		outgoing_snapshot.texture = null
	# Restore UI immediately, exactly once, before any new screen can acquire it.
	# World alone restores player input, including blackout/teleport exceptions.
	for state in saved_input:
		var node: Node = state.node.get_ref()
		if is_instance_valid(node):
			node.set_process_input(state.input)
			node.set_process_unhandled_input(state.unhandled)
			node.set_process_unhandled_key_input(state.key)
			node.set_process_shortcut_input(state.shortcut)
	saved_input.clear()
	if is_instance_valid(overlay):
		overlay.visible = overlay_was_visible
	overlay = null
	battle = null

func _exit_tree() -> void:
	release()
