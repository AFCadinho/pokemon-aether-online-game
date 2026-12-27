extends Area2D

@export_file("*.tscn") var target_scene_path := ""
@export var target_spawn_name := ""
@export var transition_id := ""
@export var land_transition_id := ""
@export var water_transition_id := ""
@export var required_trainer_id := ""
@export_enum("up", "down", "left", "right") var transition_facing_direction := ""
@export var player_node_name := "Player"
@export var requires_land_mount := false
@export var movement_blocked := false
@export var automatic_transition := true

const FACING_DIRECTIONS: Array[String] = ["up", "down", "left", "right"]
const DOOR_POSITION_INPUT_LOCK := &"guild_base_door_position"

var is_transitioning := false
var authorized_departure_effect: Callable


func is_teleport_pad() -> bool:
	return transition_id.begins_with("kanto_saffron_gym__pad_") or (
		transition_id.begins_with("kanto_silph_co_") and transition_id.contains("__pad_")
	)


func handles_transition(candidate_transition_id: String) -> bool:
	var normalized_transition_id := candidate_transition_id.strip_edges()
	return not normalized_transition_id.is_empty() and normalized_transition_id in [
		_resolve_transition_id(),
		land_transition_id.strip_edges(),
		water_transition_id.strip_edges(),
	]


func can_trigger_automatically() -> bool:
	return automatic_transition


func contains_world_position(world_position: Vector2) -> bool:
	for child: Node in get_children():
		if not child is CollisionShape2D:
			continue
		var collision_shape := child as CollisionShape2D
		if collision_shape.disabled or collision_shape.shape == null:
			continue
		var local_position := collision_shape.to_local(world_position)
		if _shape_contains_local_position(collision_shape.shape, local_position):
			return true
	return false


func _on_body_entered(body: Node2D) -> void:
	if not automatic_transition:
		return
	if is_transitioning:
		return
	if body.name != player_node_name:
		return
	if _is_route_gate_interaction_active(body):
		return
	var travel_reason := get_travel_block_reason(body)
	if not travel_reason.is_empty():
		await _present_travel_block(body, travel_reason)
		return
	if await _handle_required_trainer(body):
		return

	if target_scene_path.strip_edges() == "":
		push_error("MapExit failed: target_scene_path is empty on %s." % get_path())
		return
	if target_spawn_name.strip_edges() == "":
		push_error("MapExit failed: target_spawn_name is empty on %s." % get_path())
		return

	var normalized_transition_id := _resolve_transition_id_for_player(body)
	if normalized_transition_id.is_empty():
		push_warning("MapExit is using legacy loading because its source map has no map_id: %s." % get_path())

	var game_state := get_node_or_null("/root/GameState")
	var world: Node = game_state.call("get_world") if game_state != null and game_state.has_method("get_world") else null
	if world == null or not world.has_method("load_map"):
		push_error("MapExit failed: could not resolve World.")
		return
	if world.has_method("is_map_transition_in_progress") and bool(world.call("is_map_transition_in_progress")):
		return
	if _is_battle_active(world):
		return

	is_transitioning = true
	if normalized_transition_id.is_empty():
		world.call_deferred("load_map", target_scene_path, target_spawn_name)
		return
	var arrival_facing_direction := _resolve_arrival_facing_direction(body)
	if arrival_facing_direction.is_empty():
		is_transitioning = false
		push_error("MapExit failed: could not resolve the player's facing direction.")
		return
	_enter_authorized_transition.call_deferred(
		body,
		world,
		normalized_transition_id,
		arrival_facing_direction
	)


func _find_trainer(id: String) -> Node:
	for candidate: Node in get_tree().get_nodes_in_group("trainer_npcs"):
		if str(candidate.get("trainer_id")).strip_edges() == id:
			return candidate
	return null


func _handle_required_trainer(body: Node2D) -> bool:
	var required_id := required_trainer_id.strip_edges()
	if required_id.is_empty():
		return false
	is_transitioning = true
	var trainer := _find_trainer(required_id)
	if trainer == null:
		is_transitioning = false
		push_warning("MapExit requires trainer %s, but that trainer is not present." % required_id)
		return true
	if not bool(trainer.get("trainer_progress_loaded")):
		while bool(trainer.get("trainer_progress_request_active")):
			await get_tree().process_frame
		if not bool(trainer.get("trainer_progress_loaded")) and trainer.has_method("_load_trainer_progress"):
			await trainer.call("_load_trainer_progress")
	var state := str(trainer.get("trainer_progress_state")).strip_edges().to_lower()
	if state in ["defeated", "completed"]:
		is_transitioning = false
		return false
	if trainer.has_method("start_mandatory_battle"):
		await trainer.call("start_mandatory_battle", body)
	else:
		push_warning("MapExit required trainer %s cannot start its mandatory battle." % required_id)
	is_transitioning = false
	return true


func _enter_authorized_transition(
	player: Node2D,
	world: Node,
	normalized_transition_id: String,
	arrival_facing_direction: String
) -> void:
	if _is_route_gate_interaction_active(player):
		is_transitioning = false
		return
	if _is_battle_active(world):
		is_transitioning = false
		return

	if (
		not world.has_method("begin_authorized_teleport")
		or not world.has_method("apply_authorized_teleport_state")
		or not world.has_method("cancel_authorized_teleport")
	):
		is_transitioning = false
		push_error("MapExit failed: World does not support authorized transitions.")
		return

	# Riding gates and Guild Base doors validate saved player state. Flush it
	# before beginning the teleport, which deliberately blocks position autosave.
	if requires_land_mount or normalized_transition_id.begins_with("guild_base_") or target_scene_path.contains("/guild_base/"):
		var game_state := get_node("/root/GameState")
		game_state.call("acquire_overworld_input_lock", DOOR_POSITION_INPUT_LOCK)
		var position_result: Dictionary = await world.call("sync_player_position_for_world_action")
		game_state.call("release_overworld_input_lock", DOOR_POSITION_INPUT_LOCK)
		# Membership removal rejects private autosave. The server still permits
		# leaving that instance and sends former members outside the garden.
		var leaving_revoked_base := normalized_transition_id == "guild_base_main_hall__to_town" \
			and BackendErrorLocalizationService.error_code(position_result) == "guild_base_access_denied"
		if not bool(position_result.get("success", false)) and not leaving_revoked_base:
			is_transitioning = false
			await _show_transition_error(position_result)
			return

	var travel_reason := get_travel_block_reason(player)
	if not travel_reason.is_empty():
		is_transitioning = false
		await _present_travel_block(player, travel_reason)
		return
	var begin_result: Dictionary = await world.call("begin_authorized_teleport", true)
	if not bool(begin_result.get("success", false)):
		is_transitioning = false
		push_warning("MapExit transition could not start: %s" % str(begin_result.get("error", "")))
		return

	var transition_service := get_node_or_null("/root/WorldTransitionService")
	var response: Dictionary = await transition_service.call("enter_transition", normalized_transition_id, arrival_facing_direction) if transition_service != null else {}
	if not bool(response.get("success", false)):
		world.call("cancel_authorized_teleport")
		is_transitioning = false
		await _show_transition_error(response)
		return

	if not bool(response.get("allowed", false)):
		world.call("cancel_authorized_teleport")
		var access: Dictionary = response.get("access", {})
		if is_teleport_pad() and access.get("reasonCode") == "TRAINER_BATTLE_REQUIRED":
			# Keep the pad busy through the last movement frame. The player's
			# tile check and Area2D can both fire for the same step.
			var guard := _find_trainer(str(access.get("requiredTrainerId", "")))
			if guard != null and guard.has_method("challenge_at_pad"):
				await guard.call("challenge_at_pad", player)
				is_transitioning = false
				return
		is_transitioning = false
		await _present_denied_transition(normalized_transition_id, access, player)
		return

	var state: Dictionary = response.get("state", {})
	if state.is_empty():
		world.call("cancel_authorized_teleport")
		is_transitioning = false
		await _show_transition_error()
		return

	# Only animate an approved crossing, while the world still owns the input lock.
	if authorized_departure_effect.is_valid():
		await authorized_departure_effect.call(player, world)
	elif is_teleport_pad():
		await world.call("play_warp_pad_departure_effect")
	var apply_result: Dictionary = await world.call("apply_authorized_teleport_state", state)
	# Room transitions can reuse the current map, so this exit stays alive.
	# Release its guard after arrival so the same door can be used again.
	if is_instance_valid(self):
		is_transitioning = false
	if not bool(apply_result.get("success", false)):
		await _show_transition_error()


func _is_route_gate_interaction_active(player: Node2D) -> bool:
	return bool(player.get("route_gate_interaction_in_progress"))


func _is_battle_active(world: Node) -> bool:
	return bool(world.get("is_in_battle")) or bool(world.get("wild_battle_resume_pending"))


func _present_denied_transition(
	normalized_transition_id: String,
	access_value: Variant,
	player: Node2D
) -> void:
	var access: Dictionary = access_value if access_value is Dictionary else {}
	for candidate: Node in get_tree().get_nodes_in_group("world_transition_denial_presenters"):
		if (
			candidate.has_method("handles_world_transition")
			and bool(candidate.call("handles_world_transition", normalized_transition_id))
			and candidate.has_method("present_world_transition_denied")
		):
			await candidate.call("present_world_transition_denied", access, player)
			return

	var dialogue_id := str(access.get("dialogueId", "")).strip_edges()
	var lines: Array[String] = []
	if not dialogue_id.is_empty():
		var dialogue_service := get_node_or_null("/root/DialogueMetadataService")
		lines = await dialogue_service.call("get_lines", dialogue_id) if dialogue_service != null else []
	if lines.is_empty() and OS.has_feature("web"):
		var web_message := str(access.get("message", "")).strip_edges()
		if not web_message.is_empty():
			lines = [web_message]
	if lines.is_empty():
		lines = ["This area is not available right now."]
	var game_state := get_node_or_null("/root/GameState")
	var error_dialog_service := get_node_or_null("/root/GameErrorDialogService")
	if game_state != null:
		game_state.call("lock_overworld_input")
	if error_dialog_service != null:
		await error_dialog_service.call("show_message", lines)
	if game_state != null:
		game_state.call("unlock_overworld_input")


func _show_transition_error(response: Dictionary = {}) -> void:
	var game_state := get_node_or_null("/root/GameState")
	var error_dialog_service := get_node_or_null("/root/GameErrorDialogService")
	if game_state != null:
		game_state.call("lock_overworld_input")
	if response.is_empty():
		if error_dialog_service != null:
			await error_dialog_service.call("show_report_to_staff_message")
	else:
		if error_dialog_service != null:
			await error_dialog_service.call("show_response",
			response,
			"backend.error.world_transition"
			)
	if game_state != null:
		game_state.call("unlock_overworld_input")


func _resolve_transition_id() -> String:
	var configured_transition_id := transition_id.strip_edges()
	if not configured_transition_id.is_empty():
		return configured_transition_id
	if not is_inside_tree():
		return ""
	var game_state := get_node_or_null("/root/GameState")
	var current_map: Node = game_state.get("current_map") as Node if game_state != null else null
	if current_map == null or not current_map.has_method("get_map_id"):
		return ""
	var source_map_id := str(current_map.call("get_map_id")).strip_edges()
	if source_map_id.is_empty():
		return ""
	return "%s__%s" % [source_map_id, str(name).to_snake_case()]


func _resolve_transition_id_for_player(body: Node2D) -> String:
	var is_surfing := body.has_method("is_surfing_activity_active") \
		and bool(body.call("is_surfing_activity_active"))
	var surface_transition_id := water_transition_id if is_surfing else land_transition_id
	var normalized_surface_transition_id := surface_transition_id.strip_edges()
	return normalized_surface_transition_id if not normalized_surface_transition_id.is_empty() else _resolve_transition_id()


func _resolve_arrival_facing_direction(player: Node2D) -> String:
	var configured_direction := transition_facing_direction.strip_edges().to_lower()
	if not configured_direction.is_empty():
		return configured_direction if configured_direction in FACING_DIRECTIONS else ""
	var direction_value: Variant = player.get("last_direction")
	if typeof(direction_value) != TYPE_VECTOR2:
		return ""
	var direction := direction_value as Vector2
	if direction == Vector2.ZERO:
		return ""
	if abs(direction.x) > abs(direction.y):
		return "right" if direction.x > 0.0 else "left"
	return "down" if direction.y > 0.0 else "up"


func _shape_contains_local_position(shape: Shape2D, local_position: Vector2) -> bool:
	if shape is RectangleShape2D:
		var rectangle := shape as RectangleShape2D
		return Rect2(-rectangle.size * 0.5, rectangle.size).has_point(local_position)
	if shape is CircleShape2D:
		var radius := (shape as CircleShape2D).radius
		return local_position.length_squared() <= radius * radius
	return false


func get_travel_block_reason(player: Node) -> String:
	if movement_blocked:
		return "ui.cycling_road.north_blocked"
	if requires_land_mount and (not player.has_method("is_land_mount_activity_active") or not bool(player.call("is_land_mount_activity_active"))):
		return "ui.cycling_road.mount_required"
	return ""


func _present_travel_block(player: Node2D, reason: String) -> void:
	# A bound gate attendant explains the local riding requirement. Other
	# exits retain their existing system-message feedback.
	if reason == "ui.cycling_road.mount_required":
		var normalized_id := _resolve_transition_id_for_player(player)
		for candidate: Node in get_tree().get_nodes_in_group("world_transition_denial_presenters"):
			if candidate.has_method("handles_world_transition") and bool(candidate.call("handles_world_transition", normalized_id)):
				is_transitioning = true
				await _present_denied_transition(normalized_id, {
					"allowed": false,
					"reasonCode": "LAND_MOUNT_REQUIRED",
					"dialogueId": "cycling_road_mount_required",
				}, player)
				is_transitioning = false
				return
	var localization := get_node("/root/LocalizationManager")
	get_tree().call_group("ui_overlay", "add_system_message", localization.call("text", reason))
