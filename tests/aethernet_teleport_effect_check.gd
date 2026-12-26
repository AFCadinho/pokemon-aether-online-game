extends SceneTree

const AethernetTeleportEffectScript := preload(
	"res://scripts/world/aethernet_teleport_effect.gd"
)

var failed := false


func _init() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var texture := load(
		"res://assets/battles/animations/teleport/PRAS- Teleport.png"
	) as Texture2D
	var sound := load(
		"res://assets/battles/animations/teleport/PRSFX- Teleport.wav"
	) as AudioStream
	_check(texture != null and texture.get_size() == Vector2(384, 192), "effect reuses the Teleport move sheet")
	_check(sound != null, "local Aethernet travel reuses the Teleport move sound")

	var target := Node2D.new()
	root.add_child(target)
	var departure := AethernetTeleportEffectScript.new()
	root.add_child(departure)
	departure.start(target, "depart", false)
	await departure.finished
	_check(target.modulate.a <= 0.01, "departure dissolves the trainer")

	var arrival := AethernetTeleportEffectScript.new()
	root.add_child(arrival)
	arrival.start(target, "arrive", false)
	await arrival.finished
	_check(target.modulate.a >= 0.99, "arrival rematerializes the trainer")

	var keeper_source := FileAccess.get_file_as_string(
		"res://scripts/world/npcs/transit_keeper_npc.gd"
	)
	var world_source := FileAccess.get_file_as_string("res://scripts/world/world.gd")
	var ui_source := preload("res://tests/fixtures/overlay_source.gd").read()
	var presence_source := FileAccess.get_file_as_string(
		"res://scripts/services/world_presence_service.gd"
	)
	var remote_source := FileAccess.get_file_as_string(
		"res://scripts/world/remote_player_avatar.gd"
	)
	_check(
		keeper_source.contains('await world.call("play_aethernet_departure_effect")'),
		"Aethernet travel waits for its departure animation"
	)
	_check(
		world_source.contains('await _play_local_aethernet_effect("arrive", false)'),
		"authorized travel plays the arrival animation"
	)
	var web_transition_source := _function_source(
		world_source,
		"_apply_web_demo_transition_state"
	)
	_check(
		web_transition_source.contains('await _play_local_aethernet_effect("arrive", false)')
		and web_transition_source.find('await _play_local_aethernet_effect("arrive", false)')
			< web_transition_source.find("authorized_teleport_in_progress = false"),
		"browser travel rematerializes the local trainer before unlocking movement"
	)
	_check(
		web_transition_source.count("cancel_authorized_teleport_effect()") >= 4,
		"browser travel failures restore a trainer hidden by the departure effect"
	)
	_check(
		world_source.contains(
			"func play_authorized_teleport_departure_effect() -> void:"
		)
		and world_source.contains(
			"await play_authorized_teleport_departure_effect()\n"
				+ "\tvar result: Dictionary = await apply_authorized_teleport_state(state)"
		),
		"forced staff teleports animate the receiving trainer"
	)
	_check(
		ui_source.count(
			"await _play_authorized_teleport_departure_effect(world)"
		) >= 3,
		"staff self, staff-to-player, and guild lobby travel share the departure effect"
	)
	_check(
		ui_source.contains("func _cancel_authorized_teleport_effect(world: Node) -> void:")
		and ui_source.contains('world.call("cancel_authorized_teleport_effect")'),
		"failed shared teleports restore the local trainer"
	)
	_check(
		presence_source.contains('"aethernetEffect"'),
		"Aethernet effect phase is sent through world presence"
	)
	_check(
		remote_source.contains('effect.call("start", self, phase, false)'),
		"remote trainers play the effect without sound"
	)

	_check_warp_pad()
	target.queue_free()
	quit(1 if failed else 0)


func _check_warp_pad() -> void:
	var game := root.get_node("GameState")
	var map: Node2D = load("res://scenes/overworld/kanto/towns/saffron_city/saffron_gym.tscn").instantiate()
	root.add_child(map)
	game.current_map = map
	var player: Node2D = load("res://scenes/player.tscn").instantiate()
	player.set_script(load("res://tests/fixtures/spin_tile_player.gd"))
	map.get_node("Entities/Players").add_child(player)
	var pad_position: Vector2 = map.get_node("Exits/PadSNW").position
	player.position = pad_position
	for phase in ["depart", "arrive"]:
		var facing := Vector2.LEFT if phase == "depart" else Vector2.DOWN
		player.last_direction = facing
		player.set_idle_frame()
		var initial_pose: StringName = player.master_appearance_sprite.animation
		var poses := [initial_pose]
		var effect := AethernetTeleportEffectScript.new()
		map.add_child(effect)
		effect.start(player, phase, false, true)
		for frame in 60:
			effect._process(1.0 / 60.0)
			player.set_idle_frame() # Input stays locked throughout travel.
			var pose: StringName = player.master_appearance_sprite.animation
			if pose != poses.back():
				poses.append(pose)
			if phase == "depart" and frame == 25:
				_check(player.modulate.a > 0.99, "the trainer spins before dissolving")
			if effect.is_queued_for_deletion():
				break
		_check(effect.is_queued_for_deletion(), phase + " finishes within one second")
		_check(poses.size() == (9 if phase == "depart" else 5) and poses.back() == initial_pose,
			phase + " completes full rotations on the layered player")
		_check(player.position == pad_position and player.last_direction == facing,
			phase + " preserves the authoritative position and facing")
		_check(is_equal_approx(player.modulate.a, 0.0 if phase == "depart" else 1.0),
			phase + " ends with the expected visibility")

	var interrupted := AethernetTeleportEffectScript.new()
	map.add_child(interrupted)
	interrupted.start(player, "arrive", false, true)
	interrupted._process(0.18)
	interrupted.cancel_and_restore()
	_check(player.modulate.a == 1.0 and player.master_appearance_sprite.animation == &"idle_down",
		"cancelling mid-spin restores visibility and facing")
	game.current_map = null
	map.queue_free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: %s" % label)
		return
	failed = true
	push_error("FAIL: %s" % label)


func _function_source(source: String, function_name: String) -> String:
	var start := source.find("func %s(" % function_name)
	if start < 0:
		return ""
	var end := source.find("\nfunc ", start + 1)
	return source.substr(start, end - start if end >= 0 else -1)
