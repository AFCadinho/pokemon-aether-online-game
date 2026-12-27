extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var maps := {}
	# Exercise the unlocked doors here. saffron_dojo_check covers the occupation.
	var story := root.get_node("StoryService")
	story.apply_story({"revision": int(story.get_revision()) + 1, "quests": [
		{"questId": "free_fighting_dojo", "status": "completed", "steps": []},
		{"questId": "silph_finale", "status": "active", "steps": [{"stepId": "farewell", "status": "completed"}]},
	]})
	for id in ["kanto_saffron_city", "kanto_saffron_gym", "kanto_saffron_fighting_dojo"]:
		var scene = load(loader.scene_for_map(id)).instantiate()
		root.add_child(scene)
		maps[scene.scene_file_path] = scene
		var player = load("res://scenes/player.tscn").instantiate()
		player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
		player.name = "Probe"
		scene.get_node("Entities/Players").add_child(player)
		player.refresh_map_layers()
	var count := 0
	for scene in maps.values():
		var player = scene.get_node("Entities/Players/Probe")
		for trigger in scene.get_node("Exits").get_children():
			if not maps.has(trigger.target_scene_path):
				continue
			count += 1
			var dest = maps[trigger.target_scene_path]
			var spawn = dest.get_node("Spawns/" + trigger.target_spawn_name)
			var probe = dest.get_node("Entities/Players/Probe")
			_check(probe.can_move_to(spawn.position), trigger.transition_id + " arrival")
			for other in dest.get_node("Exits").get_children():
				_check(not probe.overlaps_exit_at(other, spawn.position), trigger.transition_id + " retrigger")
			var entry = catalog.transitions[trigger.transition_id]
			_check(entry.sourceMapId == scene.map_id and entry.destinationAreaId == dest.map_id, trigger.transition_id)
			_check(entry.destination.spawnMarker == spawn.name, trigger.transition_id + " marker")
			var width := roundi(trigger.get_node("CollisionShape2D").shape.size.x / 32.0) * 32
			for offset in range(16, width, 32):
				var tile = trigger.position + Vector2(offset - width * 0.5, 0)
				_check(player.overlaps_exit_at(trigger, tile) and player.can_move_to(tile), trigger.transition_id + " entry")
		if scene.map_id == "kanto_saffron_city":
			var doors = scene.get_node("MapDoors")
			doors.prepare_player_arrival("FromSaffronGym")
			_check(doors.doors["Door84"].arrival_open, "Gym door opens on return")
		if scene.map_id in ["kanto_saffron_gym", "kanto_saffron_fighting_dojo"]:
			_check_indoor_mask(scene)
		if scene.map_id == "kanto_saffron_gym":
			_check_gym(scene)
		if scene.map_id == "kanto_saffron_fighting_dojo":
			_check_dojo_floor(scene)
			for y in range(7, 31):
				_check(player.can_move_to(Vector2(336, y * 32 + 16)), "dojo central aisle")
			for y in [12, 18, 24]:
				for x in [3, 4, 5, 6, 15, 16, 17, 18]:
					_check(not player.can_move_to(Vector2(x * 32 + 16, y * 32 + 16)), "dojo fence")
	_check(count == 37, "expected four doors and 33 teleporters")
	for scene in maps.values():
		scene.free()
	await _check_pad_challenge(loader.scene_for_map("kanto_saffron_gym"))
	print("SAFFRON_INTERIORS ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check_indoor_mask(scene: Node) -> void:
	var mask := scene.get_node_or_null("FloorVisibilityMask") as FloorVisibilityMask
	_check(mask != null, scene.map_id + " has an indoor mask")
	if mask == null:
		return
	var visual: Dictionary = scene.get_node("Visual").get_meta("tiled_visual_map")
	var size := Vector2(visual.width * visual.tile_width, visual.height * visual.tile_height)
	_check(mask.get_active_floor_region() == Rect2(Vector2.ZERO, size), scene.map_id + " full canvas remains visible")
	_check(mask.is_visible_in_tree() and not mask.follow_player_floor, scene.map_id + " fixed mask")
	for edge in ["Top", "Bottom", "Left", "Right"]:
		var panel := mask.get_node(edge) as Polygon2D
		_check(panel.color == Color.BLACK and panel.polygon.size() == 4, scene.map_id + " black " + edge)

func _check_dojo_floor(scene: Node) -> void:
	# The hand-painted collision layer leaves the exterior void empty.
	# Count only tiles connected to the entrance inside the dojo walls.
	var tiles := scene.get_node("Tiles/Collision") as TileMapLayer
	var start := tiles.local_to_map(scene.get_node("Spawns/FromSaffronCity").position)
	var pending: Array[Vector2i] = [start]
	var floor_cells := {start: true}
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		for neighbor in tiles.get_surrounding_cells(cell):
			if floor_cells.has(neighbor) or tiles.get_cell_source_id(neighbor) != -1:
				continue
			if not Rect2i(0, 0, 22, 35).has_point(neighbor):
				_check(false, "dojo floor must be enclosed")
				return
			floor_cells[neighbor] = true
			pending.append(neighbor)
	_check(floor_cells.size() == 354, "dojo floor reachable from entrance")
	for npc in scene.get_node("Entities/NPCs").get_children():
		_check(floor_cells.has(tiles.local_to_map(npc.position)), str(npc.name) + " on dojo floor")


func _check_gym(scene: Node) -> void:
	var leader = scene.get_node("Entities/NPCs/GymLeaderSabrina")
	var id := "kanto_saffron_city_gym_sabrina"
	_check(leader.trainer_id == id and leader.npc_id == id, "Sabrina encounter")
	_check(leader.badge_id == "marsh" and leader.badge_icon_texture != null, "Marsh Badge")
	_check(leader.portrait_id == "showdown_sabrina_lgpe" and leader.mugshot != null, "Sabrina portrait")
	_check(leader.sight_range_tiles == 0 and not leader.supports_trainer_rematches(), "Manual Gym challenge")
	_check(leader.battle_environment_id == "saffron_gym", "Indoor Gym battle")
	leader._apply_npc_metadata({"id": id, "name": "Sabrina", "questMarkers": [
		{"questId": "challenge_saffron_gym", "stepId": "challenge_sabrina", "statuses": ["active"]},
	]})
	var story := root.get_node("StoryService")
	for status in ["active", "completed"]:
		story.apply_story({"revision": int(story.get_revision()) + 1, "quests": [
			{"questId": "free_fighting_dojo", "status": "completed", "steps": []},
			{"questId": "silph_finale", "status": "completed", "steps": [{"stepId": "farewell", "status": "completed"}]},
			{"questId": "challenge_saffron_gym", "status": status, "steps": [{"stepId": "challenge_sabrina", "status": status}]},
		]})
		_check(leader.quest_marker.visible == (status == "active"), "Sabrina quest marker " + status)
		_check(leader.badge_marker.visible != leader.quest_marker.visible, "One marker above Sabrina")
	var pads := {}
	for trigger in scene.get_node("Exits").get_children():
		_check(trigger.is_teleport_pad() == trigger.name.begins_with("Pad"), str(trigger.name) + " warp effect")
		if trigger.name.begins_with("Pad"):
			pads[trigger.position] = scene.get_node("Spawns/" + trigger.target_spawn_name).position
	_check_gym_trainers(scene, leader)
	var entrance = scene.get_node("Spawns/FromSaffronCity").position
	var reachable := _reachable(scene, pads, entrance)
	for pad in pads:
		_check(reachable.has(pad), "reachable pad " + str(pad))
	_check(reachable.has(scene.get_node("Spawns/FromPadLin").position), "leader room")
	_check(_reachable(scene, pads, scene.get_node("Spawns/FromPadLin").position).has(entrance), "return from leader")


func _check_gym_trainers(scene: Node, leader: Node) -> void:
	var guide = scene.get_node("Entities/NPCs/GymGuide")
	_check(guide.npc_id == "kanto_saffron_city_gym_guide", "Saffron Gym Guide dialogue")
	_check(guide.portrait_id == "showdown_trialguide" and guide.mugshot != null, "Guide portrait")
	var ids := {}
	for npc in scene.get_node("Entities/NPCs").get_children():
		if npc == leader or npc == guide:
			continue
		_check(npc.trainer_id == npc.npc_id and not ids.has(npc.trainer_id), str(npc.name) + " encounter")
		ids[npc.trainer_id] = true
		_check(npc.mugshot != null and npc.portrait_id.begins_with("showdown_"), str(npc.name) + " portrait")
		_check(npc.sight_range_tiles > 0, str(npc.name) + " challenges passing players")
		for spawn in scene.get_node("Spawns").get_children():
			_check(not npc._is_body_in_sight_range(spawn), str(npc.name) + " safe arrival at " + str(spawn.name))
	_check(ids.size() == 7, "Seven Saffron Gym trainers")
	var guards := {
		"PadANE": "ChannelerLina", "PadFSE": "PsychicNoel", "PadGNW": "ChannelerIris",
		"PadENE": "PsychicRavi", "PadBSW": "PsychicElias",
	}
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/coop_trainer_catalog.json"))
	for pad_name in guards:
		var pad = scene.get_node("Exits/" + pad_name)
		var guard = scene.get_node("Entities/NPCs/" + guards[pad_name])
		var activity: Dictionary = catalog.activities[guard.trainer_id]
		var anchor := Vector2(activity.position.x, activity.position.y)
		_check(anchor.distance_to(pad.position) <= activity.radius, pad_name + " within co-op battle range")
		_check(not guard._is_body_in_sight_range(pad), pad_name + " avoids concurrent vision challenge")


func _reachable(scene: Node, pads: Dictionary, start: Vector2) -> Dictionary:
	var player = scene.get_node("Entities/Players/Probe")
	var pending := [start]
	var visited := {}
	while not pending.is_empty():
		var pos: Vector2 = pending.pop_back()
		if not Rect2(0, 0, 41 * 32, 43 * 32).has_point(pos):
			_check(false, "gym boundary")
			continue
		if visited.has(pos) or not player.can_move_to(pos):
			continue
		visited[pos] = true
		if pads.has(pos):
			pending.append(pads[pos])
		else:
			for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				pending.append(pos + direction * 32)
	return visited

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


# Drive the actual exit and trainer scripts without a live account or battle.
class PadWorld extends Node:
	var is_in_battle := false
	var wild_battle_resume_pending := false
	var guard_id := ""
	var cancellations := 0
	var warps := 0

	func begin_authorized_teleport(_ignore_movement: bool) -> Dictionary:
		return {"success": true}

	func enter_transition(_id: String, _facing: String) -> Dictionary:
		if not guard_id.is_empty():
			return {"success": true, "allowed": false, "access": {
				"reasonCode": "TRAINER_BATTLE_REQUIRED", "requiredTrainerId": guard_id,
			}}
		return {"success": true, "allowed": true, "state": {"mapId": "kanto_saffron_gym"}}

	func cancel_authorized_teleport() -> void:
		cancellations += 1

	func play_warp_pad_departure_effect() -> void:
		warps += 1

	func apply_authorized_teleport_state(_state: Dictionary) -> Dictionary:
		return {"success": true}


func _check_pad_challenge(path: String) -> void:
	var service := root.get_node("WorldTransitionService")
	service.name = "OriginalTransitionService"
	var world := PadWorld.new()
	world.name = "WorldTransitionService"
	root.add_child(world)
	var gym = load(path).instantiate()
	var player = load("res://scenes/player.tscn").instantiate()
	player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
	gym.get_node("Entities/Players").add_child(player)
	var pad = gym.get_node("Exits/PadBSW")
	var guard = gym.get_node("Entities/NPCs/PsychicElias")
	world.guard_id = guard.trainer_id
	guard.set_script(load("res://tests/fixtures/trainer_vision_probe.gd"))
	guard.trainer_id = world.guard_id
	guard.add_to_group("trainer_npcs")
	root.get_node("GameState").current_map = gym
	world.add_child(gym)
	player.position = pad.position
	pad.is_transitioning = true
	await pad._enter_authorized_transition(player, world, pad.transition_id, "right")
	_check(world.cancellations == 1 and world.warps == 0, "Guard stops the warp before departure")
	_check(guard.challenges == 1 and guard.battle_in_progress, "Pad starts the correct battle")
	_check(not pad.is_transitioning, "Guarded pad releases its transition lock")
	guard.finish_trainer_battle(world.guard_id, true)
	root.get_node("GameState").unlock_overworld_input()
	world.guard_id = ""
	pad.is_transitioning = true
	await pad._enter_authorized_transition(player, world, pad.transition_id, "right")
	_check(world.warps == 1 and guard.challenges == 1, "Unlocked pad warps without another battle")
	root.get_node("GameState").current_map = null
	world.free()
	service.name = "WorldTransitionService"
