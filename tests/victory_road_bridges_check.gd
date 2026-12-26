extends SceneTree

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	var previous_map = game_state.current_map
	for floor_number in [1, 2, 3]:
		var path := "res://scenes/overworld/kanto/caves/victory_road/%df.tscn" % floor_number
		var floor_map = load(path).instantiate()
		root.add_child(floor_map)
		game_state.current_map = floor_map
		var deck = floor_map.get_node("Visual/BridgeDeck")
		var stairs = floor_map.get_node("Visual/stairs")
		_check(deck.z_index > stairs.z_index and not deck.z_as_relative, path + " deck depth")
		for bridge: Rect2i in floor_map.bridges:
			var vertical := bridge.size.y > bridge.size.x
			var across := Vector2i.RIGHT if vertical else Vector2i.DOWN
			var along := Vector2i.DOWN if vertical else Vector2i.RIGHT
			for opening: Rect2i in floor_map.underpasses:
				if not bridge.encloses(opening):
					continue
				var crossing := opening.get_center()
				_check(deck.get_cell_source_id(crossing) != -1, "bridge art at crossing")
				_check(floor_map.bridge_step_level(_center(crossing), _center(crossing + across), false) < 0,
					"deck rail blocks sideways movement")
				_check(floor_map.bridge_step_level(_center(crossing), _center(crossing + along), false) == 0,
					"deck continues over crossing")
				_check(floor_map.bridge_step_level(_center(crossing), _center(crossing + along), true) == 1,
					"turning below the bridge preserves height")
				_check(floor_map.bridge_step_level(_center(crossing - 2 * across), _center(crossing - across), false) == 1,
					"side entry selects lower path")
				_check(floor_map.bridge_step_level(_center(crossing + across), _center(crossing + 2 * across), true) == 0,
					"leaving tunnel clears height")
				var remote = load("res://scripts/world/remote_player_avatar.gd").new()
				var follower := PokemonFollower.new()
				remote.last_direction = Vector2(across)
				for below in [false, true]:
					remote.presence_state = {"movement": {"underBridge": below}}
					remote.global_position = _center(crossing)
					follower.setup(remote)
					for actor in [remote, follower]:
						var z: int = floor_map.get_actor_sort_z_floor_for_actor(_center(crossing), actor)
						_check((z < deck.z_index) == below, "separate actor height at the same coordinates")
				remote.presence_state = {"movement": {}}
				for i in range(1, 3):
					remote.global_position = _center(crossing + across * i)
					follower._update_position_history()
					follower.global_position = _center(crossing + across * (i - 2))
				_check(follower.is_under_bridge(), "follower retains height two steps behind")
				follower.free()
				remote.free()
		game_state.current_map = previous_map
		floor_map.free()
	print("Victory Road bridge checks finished")
	quit(1 if failed else 0)


func _center(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 32 + Vector2(16, 16)


func _check(condition: bool, label: String) -> void:
	if not condition:
		failed = true
		printerr("FAIL ", label)
