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


func _check_gym_guard() -> void:
	var city := (load(CITY) as PackedScene).instantiate()
	var guard := city.get_node("Entities/NPCs/GymGuard")
	var door := city.get_node("ViridianCity/GymDoubleSlidingDoor")
	var threshold: Vector2 = city.get_node("Exits/ToGym").position
	_check(guard.position + guard.get_parent().position == threshold, "Guard stands at the gym threshold")
	_check(door.get_node(door.access_lock_path) == guard, "The guard controls both door panels")
	# Keep the real guard and doorway isolated from unrelated city services.
	for child in city.get_children():
		if child.name not in ["Entities", "ViridianCity"]:
			child.free()
	for child in city.get_node("Entities").get_children():
		if child.name not in ["NPCs", "Players"]:
			child.free()
	for child in guard.get_parent().get_children():
		if child != guard:
			child.free()
	city.set_script(null)
	guard.set_script(load("res://tests/fixtures/viridian_guard_probe.gd"))
	guard.guarded_transition_id = "kanto_viridian_city__to_gym"
	guard.guard_role = "transition_guard"
	root.add_child(city)
	await process_frame
	var player := Actor.new()
	player.position = threshold + Vector2.DOWN * 32
	city.get_node("Entities/Players").add_child(player)
	_check(MapCharacterBlocking.get_closed_route_gate_npc(city, threshold) == guard, "Walking into the door triggers the guard")
	await guard.on_route_gate_blocked(player)
	_check(guard.denials == 1 and not door._access_allows_opening(), "Unproven challengers stay outside")
	guard.access = {"allowed": false, "reasonCode": "VIRIDIAN_GUARD_REQUIRED"}
	await guard.interact_with_player(player)
	_check(guard.admissions == 0 and guard.blocks_world_position(threshold), "Incomplete conversation keeps the door blocked")
	guard.completed = true
	await guard.on_route_gate_blocked(player)
	_check(guard.admissions == 1 and guard.visible and not guard.blocks_world_position(threshold), "Guard steps aside after admission")
	_check(door._access_allows_opening() and door._has_nearby_player(), "The door opens for the admitted player")
	var side: Vector2 = guard.position
	guard.position = guard.doorway
	guard._refresh_transition_access(true)
	_check(guard.position == side and guard.is_unlocked, "Saved admission restores the guard beside the door")
	city.free()


func _run() -> void:
	await _check_gym_guard()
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
	var basement := (load("res://scenes/overworld/kanto/towns/viridian_city/viridian_gym_b1f.tscn") as PackedScene).instantiate()
	game.current_map = basement
	root.add_child(basement)
	var leader = basement.get_node("Entities/NPCs/GymLeaderGiovanni")
	_check(leader.trainer_id == "kanto_viridian_gym_giovanni" and leader.npc_id == leader.trainer_id, "Separate Gym battle")
	_check(leader.badge_id == "earth" and leader.badge_icon_texture != null, "Earth Badge")
	_check(leader.required_badge_ids == ["volcano"] and not leader.supports_trainer_rematches(), "Final Gym challenge")
	_check(leader.portrait_id == "showdown_giovanni_lgpe" and leader.mugshot != null, "Giovanni portrait")
	game.current_map = previous_map
	basement.free()
	await super()
