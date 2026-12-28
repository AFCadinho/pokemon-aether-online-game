extends SceneTree

const Ceremony := preload("res://scripts/world/league_ceremony.gd")
const MAP_DIR := "res://scenes/overworld/kanto/towns/indigo_plateau/"

class Dialogue:
	extends Node
	signal dialogue_finished
	var pages: Array = []

	func start_dialogue(lines: Array, speaker: String, portrait: Texture2D, _visible: bool) -> void:
		assert(portrait != null and not speaker.is_empty())
		pages.append_array(lines)
		dialogue_finished.emit.call_deferred()


class Travel:
	extends Node
	var game: Node
	var player: Node2D
	var arrivals := []
	var departures := []
	var is_loading_map := false
	var is_in_battle := false
	var battle_results_pending := false
	var authorized_teleport_in_progress := false

	func get_league_ceremony() -> Dictionary:
		assert(game.is_overworld_input_locked())
		var entry := {"id": "winner", "wonAt": "2026-12-28T15:00:00Z", "team": [
			{"species": "Pikachu", "level": 55, "nickname": "Sparky", "shiny": true},
			{"species": "Lapras", "level": 62, "nickname": "", "shiny": false},
		]}
		return {"success": true, "body": {"mapId": Ceremony.CHAMPION, "entry": entry}}

	func begin_authorized_teleport(_movement: bool, _locked: bool) -> Dictionary:
		departures.append(player.position)
		return {"success": true}

	func enter_transition(id: String, facing: String) -> Dictionary:
		assert(id == Ceremony.CHAMPION + "__to_hall_of_fame" and facing == "up")
		return {"success": true, "state": {"mapId": Ceremony.HALL}}

	func finish_league_ceremony(id: String) -> Dictionary:
		assert(id == "winner")
		return {"success": true, "body": {"state": {"mapId": "kanto_players_house"}}}

	func apply_authorized_teleport_state(state: Dictionary) -> Dictionary:
		arrivals.append(state.mapId)
		if state.mapId == Ceremony.HALL:
			var hall := (load(MAP_DIR + "hall_of_fame.tscn") as PackedScene).instantiate()
			add_child(hall)
			player.reparent(hall.get_node("Entities/Players"))
			game.current_map.queue_free()
			game.current_map = hall
			player.position = hall.get_node("Spawns/FromChampion").position
			player.reset_movement_state()
			await get_tree().process_frame
		return {"success": true}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := Travel.new()
	root.add_child(host)
	current_scene = host
	host.game = root.get_node("GameState")
	var box := Node.new()
	box.name = "DialogueBox"
	host.add_child(box)
	var dialogue := Dialogue.new()
	dialogue.name = "Box"
	box.add_child(dialogue)
	var map := (load(MAP_DIR + "champion.tscn") as PackedScene).instantiate()
	host.game.current_map = map
	host.add_child(map)
	var gary = map.get_node("Entities/NPCs/Gary")
	gary.trainer_progress_request_active = true
	gary.trainer_progress_loaded = true
	gary._apply_trainer_progress({"state": "completed", "firstDefeated": true}, "completed")
	assert(gary._won_in_current_map_visit)
	gary._apply_story_visibility()
	host.player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	map.get_node("Entities/Players").add_child(host.player)
	host.player.position = gary.position + Vector2.DOWN * 32
	host.player.reset_movement_state()
	var scene := Ceremony.new()
	host.add_child(scene)
	await process_frame
	Engine.time_scale = 6.0
	await scene.run(host, map, host)
	Engine.time_scale = 1.0
	var ok: bool = not host.game.is_overworld_input_locked() and host.arrivals == [Ceremony.HALL, "kanto_players_house"] and dialogue.pages.size() == 4 \
		and host.departures == [Vector2(464, 208), Vector2(368, 368)]
	print("League ceremony ", "PASS" if ok else "FAIL", " ", host.arrivals, " ", host.departures)
	host.game.current_map = null
	host.queue_free()
	await process_frame
	quit(0 if ok else 1)
