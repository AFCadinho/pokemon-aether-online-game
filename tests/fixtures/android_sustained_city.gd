extends Node2D
## Physical QA only. Use production tile layers and remote movement without a server.
const Crowd := preload("res://tests/fixtures/validation_crowd.gd")
const COUNT := 25
var city: Node
var world: Node
var camera := Camera2D.new()
var next_step := 0
var steps := 0

func setup(map_name: String) -> void:
	world = load("res://scripts/world/world.gd").new()
	city = load("res://scenes/overworld/kanto/towns/%s/%s.tscn" % [map_name, map_name]).instantiate()
	city.encounter_area_id = ""
	for child in city.get_children():
		if child.name not in ["CeruleanCityVisual", "PewterCity", "MountainDepthZones", "Tiles"]:
			child.free()
	var entities := Node2D.new()
	entities.name = "Entities"
	city.add_child(entities)
	var players := Node2D.new()
	players.name = "Players"
	entities.add_child(players)
	world.player = CharacterBody2D.new()
	players.add_child(world.player)
	get_node("/root/GameState").current_map = city
	add_child(city)
	camera.zoom = Vector2(1.5, 1.5)
	camera.position = Vector2(640, 480)
	add_child(camera)
	camera.make_current()
	world._apply_remote_player_states(Crowd.states(city.map_id, COUNT, 0))

func tick(elapsed: int) -> void:
	camera.position.x = 640.0 + 80.0 * sin(elapsed / 1500000.0)
	var queue: Node = world.remote_player_visual_queue
	if elapsed >= next_step and queue.pending.is_empty():
		world._apply_remote_player_states(Crowd.states(city.map_id, COUNT, 1 if steps % 2 == 0 else -1), false)
		steps += 1
		next_step = elapsed + 500000
	queue.drain()

func _exit_tree() -> void:
	if get_node("/root/GameState").current_map == city:
		get_node("/root/GameState").current_map = null
	world.free()
