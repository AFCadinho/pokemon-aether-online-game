extends "res://tests/viridian_sliding_door_check.gd"

func _init() -> void:
	gym_door = true
	super()


class GiovanniProbe:
	extends "res://scripts/world/npcs/viridian_gym_giovanni.gd"

	var unlocked := false
	var dialogue_finished := false
	var confirmations := 0

	func _load_access() -> Dictionary:
		return {"success": true, "access": {"allowed": unlocked}}

	func show_dialogue(_lines: Array[String] = [], _speaker := "") -> bool:
		return dialogue_finished

	func _confirm_conversation() -> Dictionary:
		confirmations += 1
		unlocked = true
		return _load_access()


func _run() -> void:
	var game := root.get_node("GameState")
	var previous_map: Node = game.current_map
	var scene := load("res://scenes/overworld/kanto/towns/viridian_city/viridian_gym.tscn") as PackedScene
	for returning in [false, true]:
		var gym := scene.instantiate()
		var boss := gym.get_node("Entities/NPCs/Giovanni")
		var stairs := gym.get_node("OpenPassage") as Node2D
		var door := gym.get_node("Exits/ToB1F")
		_check(not stairs.visible and not door.visible and not door.can_trigger_automatically(), "Passage starts hidden until access is known")
		boss.set_script(GiovanniProbe)
		boss.unlocked = returning
		game.current_map = gym
		root.add_child(gym)
		await process_frame
		if not returning:
			_check(boss.visible and not stairs.visible and not door.can_trigger_automatically(), "Giovanni waits in front of the closed wall")
			await boss.interact_with_player(null)
			_check(boss.confirmations == 0 and not stairs.visible, "Interrupted dialogue does not unlock B1F")
			boss.dialogue_finished = true
			game.lock_overworld_input()
			await boss.interact_with_player(null)
			game.unlock_overworld_input()
			_check(boss.confirmations == 1, "The completed conversation is saved once")
		_check(not boss.visible and not boss.blocks_world_position(boss.global_position), "Giovanni leaves the path clear")
		_check(stairs.visible and door.visible and door.can_trigger_automatically(), "Stairs and exit open together after dialogue and on return")
		game.current_map = previous_map
		gym.free()
	await super()
