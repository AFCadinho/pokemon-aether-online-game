extends SceneTree

const WORLD_SCRIPT_PATH := "res://scripts/world/world.gd"
const REMOTE_PLAYER_SCRIPT_PATH := "res://scripts/world/remote_player_avatar.gd"
var failed := false

class InteractionProbe extends Node2D:
	var updates := 0

	func set_interaction_enabled(_enabled: bool) -> void:
		updates += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world_script := load(WORLD_SCRIPT_PATH) as Script
	var avatar_script := load(REMOTE_PLAYER_SCRIPT_PATH) as Script
	var world: Node = world_script.new()
	var container := Node2D.new()
	world.remote_players_container = container
	for user_id: int in [30, 10, 20]:
		var avatar: Node = avatar_script.new()
		avatar.user_id = user_id
		container.add_child(avatar)

	world.remote_player_order_dirty = true
	world._sort_remote_player_avatar_nodes()
	_check(_user_ids(container) == [10, 20, 30], "dirty avatar order is sorted by user id")
	container.move_child(container.get_child(2), 0)
	world._sort_remote_player_avatar_nodes()
	_check(
		_user_ids(container) == [30, 10, 20],
		"movement-only updates skip sorting when roster order is clean"
	)
	world.remote_player_order_dirty = true
	world._sort_remote_player_avatar_nodes()
	_check(_user_ids(container) == [10, 20, 30], "a later roster change restores ordering")
	_check(not world.remote_player_order_dirty, "successful ordering clears the dirty marker")

	container.free()
	world.free()
	_check_live_queue(world_script.new())
	print("remote_player_ordering_performance_check: %s" % ("FAIL" if failed else "PASS"))
	quit(1 if failed else 0)


func _user_ids(container: Node) -> Array[int]:
	var user_ids: Array[int] = []
	for child: Node in container.get_children():
		user_ids.append(int(child.user_id))
	return user_ids


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)

func _check_live_queue(world: Node) -> void:
	var game := root.get_node("GameState")
	var map := Node2D.new()
	map.name = "CrowdTest"
	game.current_map = map
	root.add_child(map)
	world.player = CharacterBody2D.new()
	map.add_child(world.player)
	world.set_creator_remote_players_visible(true)
	var packet := {"userId": 1, "mapId": map.name, "username": "Trainer", "displayName": "Trainer",
		"appearance": {"hairColor": "#123456"}, "position": {"x": 32, "y": 32},
		"roles": [{"id": "developer", "displayName": "Developer", "priority": 100, "display": {}}]}
	var other := packet.duplicate(true)
	other.userId = 2
	world._apply_remote_player_states([other, packet])
	packet.appearance.hairColor = "#888888"
	var queue: Node = world.remote_player_visual_queue
	queue.drain(1000000)
	var container: Node = world.remote_players_container
	var probe := InteractionProbe.new()
	container.add_child(probe)
	var first: Node = world.remote_player_avatars["1"]
	var second: Node = world.remote_player_avatars["2"]
	_check(first.presence_state.appearance.hairColor == "#123456", "queued state keeps an independent snapshot")
	var badge: StyleBox = first.role_badge_panel.get_theme_stylebox("panel")
	_check(first.role_badge_label.text == "DEV", "initial badge rendered")
	for i in 6:
		world._apply_remote_player_states([packet], false)
		queue.drain()
	_check(probe.updates == 0, "updates do not sweep unrelated players")
	_check(container.get_index() < world.player.get_index(), "local player keeps overlap priority")
	_check(first.role_badge_panel.get_theme_stylebox("panel") == badge, "unchanged badge keeps layout resources")
	packet.roles.clear()
	packet.displayName = "Changed"
	packet.appearance.hairColor = "#abcdef"
	first.apply_state(packet)
	packet.appearance.hairColor = "#000000"
	_check(first.presence_state.appearance.hairColor == "#abcdef", "direct updates keep an independent snapshot")
	packet.appearance.hairColor = "#abcdef"
	_check(not packet.appearance.has("hair_color"), "appearance aliases leave caller data unchanged")
	_check(first.nameplate_label.text == "Changed" and first.role_badge_label.text == "", "rename and role removal applied")
	_check(first.current_appearance_state.hair_color == "#abcdef", "changed hair color is applied")
	packet.movement = {"appearance": {"hair_color": "#112233"}, "appearanceHairColor": "#445566", "hairColor": "#778899"}
	first.apply_state(packet)
	_check(first.current_appearance_state.hair_color == "#445566", "movement overrides retain alias precedence")
	packet.movement.clear()
	first.apply_state(packet)
	_check(first.current_appearance_state.hair_color == "#abcdef", "removing an override restores the outfit")
	world.set_creator_remote_players_visible(false)
	_check(probe.updates == 1 and not first.interaction_hit_area.input_pickable, "hide disables every hit area")
	var third := packet.duplicate(true)
	third.userId = 3
	world._apply_remote_player_states([third], false)
	queue.drain()
	_check(not world.remote_player_avatars["3"].interaction_hit_area.input_pickable, "new arrivals honor hidden players")
	world.set_creator_remote_players_visible(true)
	_check(probe.updates == 2 and second.interaction_hit_area.input_pickable, "show restores interaction")
	var bodies := [first._get_body_sprite(), second._get_body_sprite()]
	var shared: SpriteFrames = bodies[0].sprite_frames
	var base_rate := shared.get_animation_speed(&"walk_right")
	for i in 2:
		var avatar: Node = [first, second][i]
		var step := packet.duplicate(true)
		step.userId = i + 1
		step.position.x = 64
		step.movement = {"isMoving": true, "duration": [0.22, 0.44][i],
			"startPosition": {"x": 32, "y": 32}, "targetPosition": step.position}
		avatar.apply_state(step)
	_check(bodies[1].sprite_frames == shared and shared.get_animation_speed(&"walk_right") == base_rate,
		"different walking speeds never rewrite shared animation clips")
	_check(is_equal_approx(bodies[0].speed_scale * base_rate, 7.5)
		and is_equal_approx(bodies[1].speed_scale * base_rate, 3.75), "independent playback speeds")
	first._process(0.23)
	second._process(0.23)
	_check(first.global_position.x == 64 and second.global_position.x < 64, "tile movement keeps individual durations")
	game.current_map = null
	map.free()
	world.free()
