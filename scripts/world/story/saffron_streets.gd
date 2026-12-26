extends Node2D
## Street encounters use the local story phase. They never start a trainer battle.
enum Phase { OCCUPIED, RESISTANCE, FREE }

const TRAINERS := [
	preload("res://assets/npcs/Ultimate Gen 4 Overworlds Pack/All Official Overworlds/NPC_184_Rocket_Grunt_M.png"),
	preload("res://assets/npcs/Ultimate Gen 4 Overworlds Pack/All Official Overworlds/NPC_185_Rocket_Grunt_F.png"),
	preload("res://assets/npcs/Ultimate Gen 4 Overworlds Pack/All Official Overworlds/NPC_007_Black_Belt.png"),
	preload("res://assets/npcs/Ultimate Gen 4 Overworlds Pack/All Official Overworlds/NPC_008_Black_Belt.png"),
]
# Rocket's post, direction of the opposing side, and both partners.
const POSTS := [
	[Vector2i(11, 50), -1, "Raticate", "Mankey"], # West gate
	[Vector2i(30, 24), 1, "Koffing", "Machop"], # Central intersection
	[Vector2i(49, 16), 1, "Drowzee", "Hitmonlee"], # Dojo approach
	[Vector2i(64, 33), -1, "Grimer", "Primeape"], # East boulevard
	[Vector2i(43, 50), 1, "Arbok", "Hitmonchan"], # Silph plaza
	[Vector2i(53, 60), -1, "Ekans", "Machoke"], # South gate
]
const LOOKOUTS := [
	Vector2i(25, 8), Vector2i(23, 15), Vector2i(19, 38),
	Vector2i(37, 43), Vector2i(42, 32), Vector2i(55, 45),
]

var phase := -1
var occupied := {}
var uniforms: Array[SpriteFrames] = []


func _ready() -> void:
	for sheet: Texture2D in TRAINERS:
		uniforms.append(FollowerSpriteService._build_sprite_frames(sheet, "Trainer"))
	StoryService.story_changed.connect(_refresh)
	_refresh(StoryService.get_revision())


func _refresh(_revision: int) -> void:
	var next := Phase.OCCUPIED
	if StoryService.is_requirement_met("silph_finale", "farewell"):
		next = Phase.FREE
	elif StoryService.is_requirement_met("free_fighting_dojo", "speak_to_master") \
			or StoryService.is_requirement_met("free_fighting_dojo"):
		next = Phase.RESISTANCE
	if next == phase:
		return
	phase = next
	occupied.clear()
	for child in get_children():
		child.free()
	if phase == Phase.FREE:
		return
	if phase == Phase.OCCUPIED:
		for i in LOOKOUTS.size():
			var guard := _actor(LOOKOUTS[i], uniforms[i % 2], "down")
			var scan := guard.create_tween().set_loops()
			scan.tween_interval(2.2 + 0.4 * i)
			scan.tween_callback(guard.play.bind("idle_left" if i % 2 else "idle_right"))
			scan.tween_interval(1.7)
			scan.tween_callback(guard.play.bind("idle_down"))
	for i in POSTS.size():
		var post: Array = POSTS[i]
		var tile: Vector2i = post[0]
		var step := Vector2i(int(post[1]), 0)
		var facing := "right" if step.x > 0 else "left"
		var opposite := "left" if step.x > 0 else "right"
		var grunt := _actor(tile, uniforms[(i / 2) % 2], facing)
		var enemy := _actor(tile + step, FollowerSpriteService.get_sprite_frames(post[2], false), facing)
		if phase == Phase.RESISTANCE:
			var ally := _actor(tile + step * 2, FollowerSpriteService.get_sprite_frames(post[3], false), opposite)
			var fighter := _actor(tile + step * 3, uniforms[2 + i % 2], opposite)
			if enemy and ally:
				_duel(grunt, enemy, fighter, ally, i)


func _actor(tile: Vector2i, frames: SpriteFrames, direction: String) -> AnimatedSprite2D:
	if not frames:
		return null
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = frames
	var feet := Vector2(tile * 32) + Vector2(16, 16)
	actor.position = feet - Vector2(0, 16)
	actor.z_index = int(feet.y)
	add_child(actor)
	actor.play("idle_" + direction)
	occupied[tile] = true
	return actor


func blocks_world_position(point: Vector2) -> bool:
	return is_visible_in_tree() and occupied.has(Vector2i((to_local(point) / 32.0).floor()))


func _duel(grunt: AnimatedSprite2D, enemy: AnimatedSprite2D, fighter: AnimatedSprite2D,
		ally: AnimatedSprite2D, index: int) -> void:
	# Spread the two pairs within their own four tiles to leave room for the hit.
	var axis := enemy.position.direction_to(ally.position)
	grunt.position -= axis * 11
	enemy.position -= axis * 6
	ally.position += axis * 6
	fighter.position += axis * 11
	var spark := Impact.new()
	spark.position = (enemy.position + ally.position) * 0.5
	spark.z_index = enemy.z_index + 1
	add_child(spark)
	# Bind the loop to an actor so a story change stops it with the scene.
	var loop := enemy.create_tween().set_loops()
	loop.tween_interval(0.35 + index * 0.24)
	_attack(loop, fighter, ally, enemy, spark)
	loop.tween_interval(1.1 + (index % 3) * 0.3)
	_attack(loop, grunt, enemy, ally, spark)
	loop.tween_interval(1.45)


func _attack(loop: Tween, trainer: AnimatedSprite2D, attacker: AnimatedSprite2D,
		target: AnimatedSprite2D, spark: Impact) -> void:
	var forward := attacker.position.direction_to(target.position)
	var idle := attacker.animation
	var walk := "walk_right" if forward.x > 0 else "walk_left"
	loop.tween_callback(trainer.play.bind(walk))
	loop.tween_property(trainer, "position", trainer.position + forward * 4, 0.18)
	loop.parallel().tween_property(attacker, "position", attacker.position - forward * 5, 0.18)
	loop.tween_callback(attacker.play.bind(walk))
	loop.tween_property(attacker, "position", attacker.position + forward * 15 + Vector2.UP * 6, 0.13)
	loop.tween_callback(spark.flash)
	loop.tween_property(target, "position", target.position + forward * 7, 0.09)
	loop.parallel().tween_property(trainer, "position", trainer.position, 0.12)
	loop.tween_callback(trainer.play.bind(idle))
	loop.tween_property(attacker, "position", attacker.position, 0.23).set_trans(Tween.TRANS_QUAD)
	loop.parallel().tween_property(target, "position", target.position, 0.19)
	loop.tween_callback(attacker.play.bind(idle))


class Impact extends Node2D:
	func _init() -> void:
		hide()

	func flash() -> void:
		show()
		modulate.a = 1.0
		var fade := create_tween()
		fade.tween_property(self, "modulate:a", 0.0, 0.22)
		fade.tween_callback(hide)

	func _draw() -> void:
		for ray in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(ray * 3, ray * 14, Color("ff9933"), 4)
			draw_line(Vector2.ZERO, ray * 10, Color("fff7a4"), 2)
			var diagonal: Vector2 = ray + ray.orthogonal()
			draw_line(diagonal * 5, diagonal * 10, Color("ffdb67"), 2)
		draw_rect(Rect2(-3, -3, 6, 6), Color.WHITE)
