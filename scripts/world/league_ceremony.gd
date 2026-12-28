extends CanvasLayer

const CHAMPION := "kanto_indigo_plateau_champion"
const HALL := "kanto_indigo_plateau_hall_of_fame"
const OAK_SHEET := preload("res://assets/npcs/Ultimate Gen 4 Overworlds Pack/All Official Overworlds/NPC_136_Prof_Oak.png")
const OAK_PORTRAIT := preload("res://assets/sprites/mugshots/prof_oak.png")
const Presentation := preload("res://scripts/ui/hall_of_fame.gd")
const DIRECTIONS := {Vector2i.UP: "up", Vector2i.LEFT: "left", Vector2i.RIGHT: "right", Vector2i.DOWN: "down"}

var world: Node
var player: Node2D
var oak: Sprite2D
var walking := false
var service: Node
var game: Node


func run(host: Node, map: Node, transitions: Node) -> void:
	world = host
	game = get_node("/root/GameState")
	service = transitions
	player = world.player
	layer = 115
	# On a reconnect the saved map is attached before the teleport ACK.
	while is_instance_valid(map) and game.current_map == map:
		if world.is_in_battle:
			return
		if not world.is_loading_map and not world.battle_results_pending and not world.authorized_teleport_in_progress \
				and not game.is_overworld_input_locked() and not game.ui_input_locked and not player.is_tile_moving():
			break
		await get_tree().process_frame
	if not is_instance_valid(map) or game.current_map != map:
		return
	game.lock_overworld_input()
	var result: Dictionary = await service.get_league_ceremony()
	var body: Dictionary = result.get("body", {})
	if is_instance_valid(map) and game.current_map == map and body.get("mapId") == map.map_id:
		await _play(body.entry)
	elif not result.get("success", false):
		await get_node("/root/GameErrorDialogService").show_response(result)
	if is_instance_valid(oak):
		oak.queue_free()
	game.unlock_overworld_input()


func _play(entry: Dictionary) -> void:
	if game.current_map.map_id == CHAMPION:
		await _meet_oak()
		if not await _travel(""):
			return
	if game.current_map.map_id != HALL:
		return
	_spawn_oak(Vector2i(10, 16))
	await _escort(Vector2i(10, 11), Vector2i(11, 11))
	_face(Vector2i.RIGHT)
	player.face_world_position(oak.global_position)
	await _speak(["register"])
	_face(Vector2i.UP)
	player.face_world_position(player.global_position + Vector2.UP * 32)
	var screen := Presentation.new()
	add_child(screen)
	await screen.present(entry)
	# The normal authorized transfer supplies the fade into the bedroom.
	if await _travel(str(entry.id)):
		await screen.reveal()


func _travel(entry_id: String) -> bool:
	var start: Dictionary = await world.begin_authorized_teleport(false, true)
	if not start.get("success", false):
		hide()
		await get_node("/root/GameErrorDialogService").show_response(start)
		return false
	var result: Dictionary
	if entry_id.is_empty():
		result = await service.enter_transition(CHAMPION + "__to_hall_of_fame", "up")
	else:
		result = await service.finish_league_ceremony(entry_id)
	var state: Dictionary = result.get("body", result).get("state", {})
	if not result.get("success", false) or state.is_empty():
		world.cancel_authorized_teleport()
		hide()
		await get_node("/root/GameErrorDialogService").show_response(result)
		return false
	var applied: Dictionary = await world.apply_authorized_teleport_state(state)
	if not applied.get("success", false):
		hide()
		await get_node("/root/GameErrorDialogService").show_response(applied)
		return false
	return true


func _meet_oak() -> void:
	var side := 14 if _player_tile().x < 13 else 12
	_spawn_oak(Vector2i(13, 23))
	player.face_world_position(oak.global_position)
	await _oak_walk([Vector2i(13, 19), Vector2i(side, 19), Vector2i(side, 12)])
	player.face_world_position(oak.global_position)
	_face(Vector2i.RIGHT if side == 12 else Vector2i.LEFT)
	await _speak(["welcome"])
	_face(Vector2i.UP)
	var gary := game.current_map.get_node_or_null("Entities/NPCs/Gary") as Node2D
	if gary != null:
		gary.face_world_position(oak.global_position)
	await _speak(["gary", "follow"])
	await _escort(Vector2i(side, 6), Vector2i(26 - side, 6))
	await _oak_walk([Vector2i(13, 6), Vector2i(13, 5)])


func _speak(keys: Array) -> void:
	var dialogue := get_tree().current_scene.get_node("DialogueBox/Box")
	var locale := get_node("/root/LocalizationManager")
	var lines: Array[String] = []
	for key in keys:
		lines.append(locale.text("league.ceremony." + key))
	dialogue.start_dialogue(lines, locale.text("league.ceremony.oak"), OAK_PORTRAIT, true)
	await dialogue.dialogue_finished


func _spawn_oak(tile: Vector2i) -> void:
	oak = Sprite2D.new()
	oak.texture = OAK_SHEET
	oak.hframes = 4
	oak.vframes = 4
	oak.offset = Vector2(0, -16)
	oak.position = _center(tile)
	oak.z_as_relative = false
	oak.z_index = 800
	game.current_map.get_node("Entities").add_child(oak)
	_face(Vector2i.UP)


func _face(direction: Vector2i, frame := 0) -> void:
	var row := [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP].find(direction)
	oak.frame_coords = Vector2i(frame, maxi(0, row))


func _oak_walk(points: Array) -> void:
	walking = true
	var step := 0
	for tile: Vector2i in points:
		var target := _center(tile)
		while oak.position != target:
			var direction := Vector2i((target - oak.position).sign())
			step += 1
			_face(direction, [0, 1, 0, 3][step % 4])
			var tween := oak.create_tween()
			tween.tween_property(oak, "position", oak.position + Vector2(direction) * 32, 0.19)
			await tween.finished
			_face(direction)
	walking = false


func _escort(destination: Vector2i, player_target: Vector2i) -> void:
	var path := _route(_player_tile(), player_target, destination.x)
	_oak_walk([destination])
	if not path.is_empty():
		await player.story_move_path(path)
	while walking:
		await get_tree().process_frame


func _center(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 32.0 + Vector2(16, 16)


func _player_tile() -> Vector2i:
	return Vector2i((game.current_map.to_local(player.global_position) / 32.0).floor())


# Gary can be challenged from any side. Keep his tile and Oak's lane clear.
func _route(start: Vector2i, goal: Vector2i, oak_lane: int) -> Array[String]:
	var queue := [start]
	var previous := {start: start}
	var result: Array[String] = []
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		if tile == goal:
			while tile != start:
				result.push_front(DIRECTIONS[tile - previous[tile]])
				tile = previous[tile]
			return result
		for delta: Vector2i in DIRECTIONS:
			var next := tile + delta
			if previous.has(next) or next.x == oak_lane or next.x < 6 or next.x > 20 or next.y < 6 or next.y > 23:
				continue
			if game.current_map.map_id == CHAMPION and next == Vector2i(13, 11):
				continue
			if player.can_move_to(game.current_map.to_global(_center(next))):
				previous[next] = tile
				queue.append(next)
	return result
