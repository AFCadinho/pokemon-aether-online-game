extends SceneTree

const WORLD_INTERACTABLE_SCRIPT := preload("res://scripts/world/interactables/world_interactable.gd")

class TestPlayer extends CharacterBody2D:
	var last_direction := Vector2.RIGHT

	func get_feet_position() -> Vector2:
		return global_position

var failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var test_root := Node2D.new()
	root.add_child(test_root)

	var item := WORLD_INTERACTABLE_SCRIPT.new()
	item.name = "OverworldItem"
	item.position = Vector2(80, 80)
	test_root.add_child(item)

	var player := TestPlayer.new()
	player.name = "Player"
	player.position = Vector2(48, 80)
	var player_shape := CollisionShape2D.new()
	var player_rectangle := RectangleShape2D.new()
	player_rectangle.size = Vector2(32, 32)
	player_shape.shape = player_rectangle
	player.add_child(player_shape)
	test_root.add_child(player)

	await physics_frame
	await physics_frame

	_check(item.player_nearby, "an adjacent player enters the overworld item interaction area")
	_check(item.nearby_player == player, "the overworld item tracks the adjacent local player")
	_check(item._is_player_facing_interactable(player), "the adjacent player can face the overworld item")

	item.free()
	var pickup_scene := load("res://scenes/world/interactables/overworld_item.tscn") as PackedScene
	var hidden_pickup = pickup_scene.instantiate()
	hidden_pickup.position = Vector2(80, 80)
	hidden_pickup.set("pickup_id", "test_hidden_pickup")
	hidden_pickup.set("item_id", "leaf-stone")
	hidden_pickup.set("hidden_pickup", true)
	test_root.add_child(hidden_pickup)
	await physics_frame
	await physics_frame

	_check(not hidden_pickup.get_node("Sprite2D").visible, "a hidden pickup has no visible sprite")
	_check(
		not hidden_pickup.blocks_world_position(hidden_pickup.position),
		"a hidden pickup does not block movement"
	)
	_check(
		hidden_pickup.player_nearby and hidden_pickup._is_player_facing_interactable(player),
		"an adjacent player can face and interact with a hidden pickup"
	)
	hidden_pickup.set_claimed(true)
	_check(
		not hidden_pickup.interaction_area.monitoring,
		"a claimed hidden pickup stops listening for interactions"
	)
	hidden_pickup.set_claimed(false)
	_check(
		hidden_pickup.interaction_area.monitoring and not hidden_pickup.blocks_world_position(hidden_pickup.position),
		"restoring an unclaimed hidden pickup enables interaction without blocking movement"
	)

	test_root.queue_free()
	quit(1 if failed else 0)


func _check(value: bool, label: String) -> void:
	if value:
		print("PASS %s" % label)
		return
	failed = true
	push_error(label)
