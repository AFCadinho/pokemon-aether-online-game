extends Node2D

class_name PokemonFollower

const Skins = preload("res://scripts/services/pokemon_skin_catalog.gd")
const TILE_SIZE := 32.0
const FOLLOW_DISTANCE_TILES := 2
const MAX_HISTORY_SIZE := 16
const TELEPORT_DISTANCE := TILE_SIZE * (FOLLOW_DISTANCE_TILES + 2)
const SORT_Z_MIN := -4096
const SORT_Z_MAX := 4096
const DEFAULT_PLAYER_VISUAL_SORT_DEPTH := 8
const PLAYER_OVERLAP_SORT_Y_EPSILON := 8.0
const SPRITE_TEXTURE_FILTER := CanvasItem.TEXTURE_FILTER_NEAREST
const FOLLOWER_SPRITE_VISUAL_OFFSET := Vector2(0.0, -16.0)
const BASE_FOLLOWER_FRAME_HEIGHT := 64.0
const SHINY_SPARKLE_COLOR := Color(1.0, 0.82, 0.22, 0.88)
const SHINY_SPARKLE_PADDING := Vector2(4.0, 4.0)
const SHINY_SPARKLE_MIN_RADIUS := Vector2(8.0, 8.0)

var player: Node2D
var sprite: AnimatedSprite2D
var position_history: Array[Vector2] = []
var _bridge_trail: Array[bool] = []
var last_animation_direction := Vector2.DOWN
var current_species := ""
var current_shiny := false
var current_skin := ""
var shiny_sparkle_time := 0.0
var _profile_settings: Node
var _sparkle_elapsed := 0.0
var _remote_leader_idle := false

func _ready() -> void:
	if OS.has_feature("android"):
		_profile_settings = get_node_or_null("/root/SettingsManager")
	top_level = true
	z_as_relative = false
	_ensure_sprite()
	if current_species != "" and sprite.sprite_frames != null:
		visible = true
		_play_idle_animation()
		return

	visible = false

func _ensure_sprite() -> void:
	if sprite != null and is_instance_valid(sprite):
		return

	sprite = AnimatedSprite2D.new()
	sprite.name = "FollowerSprite"
	sprite.centered = true
	sprite.texture_filter = SPRITE_TEXTURE_FILTER
	add_child(sprite)

func setup(target_player: Node2D) -> void:
	player = target_player
	_reset_position_history()

func is_under_bridge() -> bool:
	return not _bridge_trail.is_empty() and _bridge_trail.front()


func _record_trail_position(point: Vector2) -> void:
	position_history.append(point)
	# Height belongs to the sampled step. The trainer may already have emerged
	# while the follower is still crossing under the center of the deck.
	_bridge_trail.append(player.has_method("is_under_bridge") and player.is_under_bridge())
	if _bridge_trail.size() > FOLLOW_DISTANCE_TILES + 1:
		_bridge_trail.pop_front()


func is_surfing_activity_active() -> bool:
	return player != null and is_instance_valid(player) and player.has_method("is_surfing_activity_active") \
		and bool(player.call("is_surfing_activity_active"))

func get_traversal_leader() -> Node2D:
	return player if is_instance_valid(player) else null

func set_pokemon(pokemon: Pokemon) -> void:
	if pokemon == null or pokemon.species == "":
		current_species = ""
		current_shiny = false
		current_skin = ""
		visible = false
		queue_redraw()
		return

	var skin := Skins.equipped_id(pokemon.species, pokemon.skin_item_id)
	if current_species == pokemon.species and current_shiny == pokemon.shiny and current_skin == skin and visible:
		return

	current_species = pokemon.species
	current_shiny = pokemon.shiny

	current_skin = skin
	var sprite_frames := Skins.follower_frames(pokemon, skin)
	if sprite_frames == null:
		visible = false
		queue_redraw()
		return

	_ensure_sprite()
	sprite.sprite_frames = sprite_frames
	visible = true
	_play_idle_animation()
	queue_redraw()

func reset_follow_position() -> void:
	_reset_position_history()

# A remote follower can still be catching up when its leader stops.
# Keep the independent sprite clock and shiny sparkle updates alive.
func set_remote_leader_idle(idle: bool) -> void:
	_remote_leader_idle = idle
	if not idle:
		set_process(true)

func set_remote_suspended(suspended: bool) -> void:
	# A top-level follower would otherwise remain at its last world position.
	sprite.visible = not suspended
	process_mode = Node.PROCESS_MODE_DISABLED if suspended else Node.PROCESS_MODE_INHERIT
	if not suspended and visible:
		reset_follow_position()
	queue_redraw()

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or not visible:
		return

	_update_position_history()
	_follow_target(delta)
	_update_sort_z()
	if current_shiny:
		shiny_sparkle_time += delta
		if _profile_settings != null and _profile_settings.android_visual_profile == "performance":
			_sparkle_elapsed += delta
			if _sparkle_elapsed < 1.0 / 12.0:
				return
			_sparkle_elapsed = 0.0
		queue_redraw()

func _draw() -> void:
	if not visible or not current_shiny or sprite == null or not sprite.visible:
		return

	var center := _get_shiny_sparkle_center()
	var radii := _get_shiny_sparkle_radii()
	for index in range(4):
		var angle := shiny_sparkle_time * 2.2 + float(index) * TAU / 4.0
		var sparkle_position := center + Vector2(cos(angle), sin(angle)) * radii
		var pulse := 0.45 + 0.45 * absf(sin(shiny_sparkle_time * 4.0 + float(index)))
		var sparkle_size := 2.0 + pulse * 1.7
		var sparkle_color := Color(
			SHINY_SPARKLE_COLOR.r,
			SHINY_SPARKLE_COLOR.g,
			SHINY_SPARKLE_COLOR.b,
			SHINY_SPARKLE_COLOR.a * pulse
		)
		draw_line(sparkle_position + Vector2(-sparkle_size, 0.0), sparkle_position + Vector2(sparkle_size, 0.0), sparkle_color, 1.25)
		draw_line(sparkle_position + Vector2(0.0, -sparkle_size), sparkle_position + Vector2(0.0, sparkle_size), sparkle_color, 1.25)
		draw_circle(sparkle_position, sparkle_size * 0.28, sparkle_color)

func _reset_position_history() -> void:
	position_history.clear()
	_bridge_trail.clear()
	if player == null or not is_instance_valid(player):
		return

	var direction: Vector2 = _get_player_direction()
	last_animation_direction = direction
	var player_position: Vector2 = _get_player_follow_position()
	var follower_position: Vector2 = player_position - (direction * TILE_SIZE * FOLLOW_DISTANCE_TILES)
	for tile_index: int in range(FOLLOW_DISTANCE_TILES + 1):
		var tiles_behind := FOLLOW_DISTANCE_TILES - tile_index
		_record_trail_position(player_position - direction * TILE_SIZE * tiles_behind)
	global_position = follower_position
	_update_sort_z()

func _update_position_history() -> void:
	var player_position: Vector2 = _get_player_follow_position()
	var trail_position: Vector2 = _get_player_trail_position()
	if position_history.is_empty():
		_record_trail_position(trail_position)
		global_position = player_position
		return

	var last_position: Vector2 = position_history[position_history.size() - 1]
	if global_position.distance_to(player_position) >= TELEPORT_DISTANCE:
		_reset_position_history()
		return

	if last_position.distance_to(trail_position) < TILE_SIZE * 0.9:
		return

	_record_trail_position(trail_position)
	while position_history.size() > MAX_HISTORY_SIZE:
		position_history.remove_at(0)

func _follow_target(delta: float) -> void:
	if position_history.is_empty():
		return

	var target_index: int = maxi(position_history.size() - 1 - FOLLOW_DISTANCE_TILES, 0)
	var target_position: Vector2 = position_history[target_index]
	var distance: float = global_position.distance_to(target_position)
	if distance <= 1.0:
		if distance > 0.0:
			global_position = target_position
		if _should_keep_walk_animation():
			_play_walk_animation(last_animation_direction)
		else:
			_play_idle_animation()
		if _remote_leader_idle and not current_shiny:
			set_process(false)
		return

	var speed: float = TILE_SIZE / _get_follow_move_duration()
	var previous_position: Vector2 = global_position
	global_position = global_position.move_toward(target_position, speed * delta)
	var movement_delta: Vector2 = global_position - previous_position
	_play_walk_animation(movement_delta)

func _get_follow_move_duration() -> float:
	if player != null and is_instance_valid(player) and player.has_method("get_current_move_duration"):
		return maxf(float(player.call("get_current_move_duration")), 0.001)
	return 0.22

func _should_keep_walk_animation() -> bool:
	if position_history.size() > FOLLOW_DISTANCE_TILES + 1:
		return true
	if player == null or not is_instance_valid(player):
		return false
	if player.has_method("is_tile_moving"):
		return bool(player.call("is_tile_moving"))

	var remote_moving_value: Variant = player.get("is_replaying_tile_move")
	if remote_moving_value is bool:
		return bool(remote_moving_value)

	return false

func _play_walk_animation(movement_delta: Vector2) -> void:
	var direction: Vector2 = _direction_from_delta(movement_delta)
	if direction == Vector2.ZERO:
		_play_idle_animation()
		return

	var animation_name: String = _get_walk_animation_name(direction)
	if direction == last_animation_direction and sprite.animation == animation_name and sprite.is_playing():
		return
	last_animation_direction = direction
	_update_sprite_visual_offset(direction)
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(animation_name):
		return

	if sprite.animation != animation_name or not sprite.is_playing():
		sprite.play(animation_name)

func _play_idle_animation() -> void:
	if sprite == null or sprite.sprite_frames == null:
		return

	_update_sprite_visual_offset(last_animation_direction)
	var animation_name: String = _get_idle_animation_name(last_animation_direction)
	if not sprite.sprite_frames.has_animation(animation_name):
		return

	if sprite.animation != animation_name or sprite.is_playing() or sprite.frame != 0:
		sprite.play(animation_name)
		sprite.stop()

func _update_sprite_visual_offset(direction: Vector2) -> void:
	if sprite == null:
		return

	var offset := _get_sprite_visual_offset(direction)
	if sprite.position != offset:
		sprite.position = offset

func _get_shiny_sparkle_bounds() -> Rect2:
	if sprite == null or sprite.sprite_frames == null:
		return Rect2(_get_sprite_visual_offset(last_animation_direction) - Vector2(12, 12), Vector2(24, 24))
	var animation_name := _get_idle_animation_name(last_animation_direction)
	var bounds := FollowerSpriteService.get_visual_bounds(sprite.sprite_frames, animation_name)
	var frame_size := _get_current_frame_size()
	if not bounds.has_area():
		bounds = Rect2(Vector2.ZERO, frame_size)
	var origin := sprite.offset - frame_size * 0.5 if sprite.centered else sprite.offset
	var transformed := Rect2(sprite.transform * (bounds.position + origin), Vector2.ZERO)
	for point: Vector2 in [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]:
		transformed = transformed.expand(sprite.transform * (point + origin))
	return transformed


func _get_shiny_sparkle_center() -> Vector2:
	return _get_shiny_sparkle_bounds().get_center()


func _get_shiny_sparkle_radii() -> Vector2:
	var half_size := _get_shiny_sparkle_bounds().size * 0.5
	return (half_size + SHINY_SPARKLE_PADDING).max(SHINY_SPARKLE_MIN_RADIUS)

func _get_sprite_visual_offset(_direction: Vector2) -> Vector2:
	var large_sprite_offset := Vector2(0.0, -maxf(_get_current_frame_size().y - BASE_FOLLOWER_FRAME_HEIGHT, 0.0) * 0.5)
	return FOLLOWER_SPRITE_VISUAL_OFFSET + large_sprite_offset

func _get_current_frame_size() -> Vector2:
	if sprite == null or sprite.sprite_frames == null:
		return Vector2(BASE_FOLLOWER_FRAME_HEIGHT, BASE_FOLLOWER_FRAME_HEIGHT)

	var animation_name := _get_idle_animation_name(last_animation_direction)
	if not sprite.sprite_frames.has_animation(animation_name):
		return Vector2(BASE_FOLLOWER_FRAME_HEIGHT, BASE_FOLLOWER_FRAME_HEIGHT)
	if sprite.sprite_frames.get_frame_count(animation_name) <= 0:
		return Vector2(BASE_FOLLOWER_FRAME_HEIGHT, BASE_FOLLOWER_FRAME_HEIGHT)

	var frame_texture := sprite.sprite_frames.get_frame_texture(animation_name, 0)
	if frame_texture == null:
		return Vector2(BASE_FOLLOWER_FRAME_HEIGHT, BASE_FOLLOWER_FRAME_HEIGHT)

	return frame_texture.get_size()

func _direction_from_delta(delta: Vector2) -> Vector2:
	if abs(delta.x) > abs(delta.y):
		return Vector2.RIGHT if delta.x > 0.0 else Vector2.LEFT
	if abs(delta.y) > 0.0:
		return Vector2.DOWN if delta.y > 0.0 else Vector2.UP
	return Vector2.ZERO

func _get_player_direction() -> Vector2:
	if player == null or not is_instance_valid(player):
		return Vector2.DOWN
	var direction_value: Variant = player.get("last_direction")
	if direction_value is Vector2:
		return direction_value as Vector2
	return Vector2.DOWN

func _get_player_follow_position() -> Vector2:
	if player == null or not is_instance_valid(player):
		return global_position
	if player.has_method("get_feet_position"):
		var feet_position: Variant = player.call("get_feet_position")
		if feet_position is Vector2:
			return feet_position as Vector2
	return player.global_position

func _get_player_trail_position() -> Vector2:
	if player == null or not is_instance_valid(player):
		return global_position
	if player.has_method("get_target_feet_position"):
		var target_feet_position: Variant = player.call("get_target_feet_position")
		if target_feet_position is Vector2:
			return target_feet_position as Vector2
	return _get_player_follow_position()

func _update_sort_z() -> void:
	var follower_sort_y := global_position.y
	var sort_z := floori(follower_sort_y)
	var sprite_sort_z := 0
	if player != null and is_instance_valid(player) and player.has_method("get_feet_position"):
		var player_feet_position: Variant = player.call("get_feet_position")
		if player_feet_position is Vector2:
			var player_sort_y: float = (player_feet_position as Vector2).y
			var player_sort_z := player.z_index
			if follower_sort_y > player_sort_y + PLAYER_OVERLAP_SORT_Y_EPSILON:
				sort_z = maxi(sort_z, player_sort_z + 1)
				sprite_sort_z = _get_player_visual_sort_depth() + 1
			else:
				sort_z = mini(sort_z, player_sort_z - 1)
	var game_state := get_tree().root.get_node_or_null("GameState") if is_inside_tree() else null
	var current_map: Node = game_state.current_map if game_state != null else null
	if current_map != null and current_map.has_method("get_actor_sort_z_floor_for_actor"):
		sort_z = maxi(sort_z, int(current_map.call("get_actor_sort_z_floor_for_actor", global_position, self)))
	elif current_map != null and current_map.has_method("get_actor_sort_z_floor"):
		sort_z = maxi(sort_z, int(current_map.call("get_actor_sort_z_floor", global_position)))
	z_index = clampi(sort_z, SORT_Z_MIN, SORT_Z_MAX)
	if sprite != null:
		sprite.z_index = sprite_sort_z

func _get_player_visual_sort_depth() -> int:
	if player == null or not is_instance_valid(player):
		return DEFAULT_PLAYER_VISUAL_SORT_DEPTH

	var look_node := player.get_node_or_null("Look")
	if look_node == null:
		return DEFAULT_PLAYER_VISUAL_SORT_DEPTH

	return maxi(_get_max_relative_z_index(look_node), DEFAULT_PLAYER_VISUAL_SORT_DEPTH)

func _get_max_relative_z_index(node: Node) -> int:
	var max_z := 0
	if node is CanvasItem:
		var canvas_item := node as CanvasItem
		if canvas_item.z_as_relative:
			max_z = maxi(max_z, canvas_item.z_index)

	for child in node.get_children():
		max_z = maxi(max_z, _get_max_relative_z_index(child))

	return max_z

func _get_idle_animation_name(direction: Vector2) -> String:
	if direction == Vector2.UP:
		return "idle_up"
	if direction == Vector2.LEFT:
		return "idle_left"
	if direction == Vector2.RIGHT:
		return "idle_right"
	return "idle_down"

func _get_walk_animation_name(direction: Vector2) -> String:
	if direction == Vector2.UP:
		return "walk_up"
	if direction == Vector2.LEFT:
		return "walk_left"
	if direction == Vector2.RIGHT:
		return "walk_right"
	return "walk_down"
