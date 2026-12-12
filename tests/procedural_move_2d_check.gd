extends Node
## Run headless for coverage and routing. A graphical run also samples the
## transparent viewport for every move, including a reverse-direction pass.
const Effect = preload("res://scripts/battle/animations/procedural_move_2d.gd")
const Summary = preload("res://data/move_summary_index.json")
const Catalog = preload("res://data/battle_move_animations.json")
const Router = preload("res://scripts/battle/battle_animation_router.gd")
const CoopRouter = preload("res://scripts/battle/coop_animation_router.gd")
const TILE := Vector2i(256, 192)
var finished := false
var completed_batches := 0
var routing_complete := false

class Anchor extends Node:
	var center: Vector2
	var dodges: Array = []
	func get_single_animation_anchor_in_node(_parent: CanvasItem) -> Vector2:
		return center
	func play_dodge_tween(_direction: float, returning: bool) -> void:
		dodges.append(returning)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := get_tree().root.get_node("SettingsManager")
	var previous: bool = settings.battle_animations
	settings.battle_animations = true
	var router := Router.new()
	var profiles := {}
	for row: Dictionary in Summary.data.values():
		assert(router.has_move_animation(row.name) and router.has_move_animation(row.id), row.name)
		var key := router._normalize_move_name(row.name)
		var config := router._get_move_animation_config(key)
		if Catalog.data.moves.has(key):
			assert(config == Catalog.data.moves[key], key)
			continue
		assert(config.template == "procedural_2d" and config.key == key, key)
		assert(not config.plan.cues.is_empty(), key)
		for path: String in config.sound_paths.values():
			assert(FileAccess.file_exists(path), path)
		profiles[key] = config
	assert(profiles.size() == 708)
	assert(not router.has_move_animation("unrecognized future move"))
	var viewport := SubViewport.new()
	viewport.size = TILE * 8
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().root.add_child(viewport)
	var keys := profiles.keys()
	for offset in range(0, keys.size(), 64):
		var batch := keys.slice(offset, offset + 64)
		for reverse in [false, true]:
			await _sample(viewport, profiles, batch, reverse)
	assert(completed_batches == 2 * ceili(keys.size() / 64.0))
	viewport.free()
	await _routing(router, settings)
	assert(routing_complete)
	settings.battle_animations = previous
	print("PROCEDURAL_2D_OK names=901 profiles=708 preserved=193 directions=2 renderer=", DisplayServer.get_name())
	get_tree().quit()


func _sample(viewport: SubViewport, profiles: Dictionary, keys: Array, reverse: bool) -> void:
	var canvas := Rect2(0, 0, 512, 384)
	var a := Vector2(108, 255)
	var b := Vector2(398, 110)
	var nodes: Array[Node2D] = []
	for i in keys.size():
		var node := Effect.new()
		var config: Dictionary = profiles[keys[i]]
		node.configure(config, b if reverse else a, a if reverse else b, canvas, {"result": "miss" if reverse else "hit"})
		assert(node.hit == (config.recipe.damaging and not reverse), node.key)
		assert(node.duration > 0.0 and config.recipe.launch_fraction < config.recipe.impact_fraction)
		if node.recipe.target == "actor": assert(node.aim == node.origin)
		# Separate clipping per move prevents adjacent particles masking a blank tile.
		var tile := Control.new()
		tile.size = TILE
		tile.position = Vector2i(i % 8, i / 8) * TILE
		tile.clip_contents = true
		viewport.add_child(tile)
		node.scale = Vector2.ONE * 0.5
		tile.add_child(node)
		node.set_process(false)
		nodes.append(node)
	var previous := {}
	for fraction in [0.35, 0.82]:
		for node in nodes:
			node.elapsed = node.duration * lerpf(node.recipe.launch_fraction, node.recipe.impact_fraction, fraction)
			node.queue_redraw()
		await get_tree().process_frame
		if DisplayServer.get_name() == "headless": continue
		await RenderingServer.frame_post_draw
		var frame := viewport.get_texture().get_image()
		for i in nodes.size():
			var region := frame.get_region(Rect2i(Vector2i(i % 8, i / 8) * TILE, TILE))
			var key: String = nodes[i].key
			assert(region.get_used_rect().has_area(), "Empty frame: " + key)
			var fingerprint := hash(region.get_data())
			assert(previous.get(key) != fingerprint, "Static frames: " + key)
			previous[key] = fingerprint
	# Exercise reveal and fade geometry too, including miss suppression.
	for fraction in [0.01, 0.35, 0.72, 0.98]:
		for node in nodes:
			node.elapsed = node.duration * lerpf(node.recipe.impact_fraction, 1.0, fraction)
			node.queue_redraw()
		await get_tree().process_frame
	for child in viewport.get_children(): child.free()
	completed_batches += 1


func _play(router: BattleAnimationRouter, move: String, options := {}) -> void:
	finished = false
	await router.play_move_animation(move, "p1a: User", "p2a: Target", options)
	finished = true


func _routing(router: BattleAnimationRouter, settings: Node) -> void:
	var parent := Control.new()
	parent.size = Vector2(1024, 768)
	get_tree().root.add_child(parent)
	var actor := Anchor.new()
	var target := Anchor.new()
	parent.add_child(actor)
	parent.add_child(target)
	actor.center = Vector2(178, 552)
	target.center = Vector2(790, 180)
	router.setup(actor, target, parent)
	router.playback_speed = 5
	router.prewarm_move_animations(["Surf", "Bubble Beam"])
	_play(router, "Surf", {"result": "miss"})
	while router.active_animation_nodes.is_empty() and not finished: await get_tree().process_frame
	var wave = router.active_animation_nodes[0]
	assert(wave is Effect and not wave.hit)
	assert(wave.origin == actor.center / 2 and wave.aim.y < target.center.y / 2)
	while not finished: await get_tree().process_frame
	await get_tree().process_frame
	assert(target.dodges == [false, true] and parent.get_child_count() == 2, str(target.dodges, parent.get_child_count()))
	_play(router, "Bubble Beam", {"show_impact": false})
	while router.active_animation_nodes.is_empty() and not finished: await get_tree().process_frame
	var bubbles = router.active_animation_nodes[0]
	assert(not bubbles.hit and bubbles.get_child_count() == 1 and not bubbles.get_child(0).streams.is_empty())
	router.cancel_render()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(finished and router.active_animation_nodes.is_empty() and parent.get_child_count() == 2)
	settings.battle_animations = false
	_play(router, "Surf")
	assert(finished and parent.get_child_count() == 2)
	settings.battle_animations = true
	router.release_threaded_resource_requests()
	var plan := preload("res://scripts/battle/coop_battle_effects.gd").move_targets(
		{"seq": 1, "actor": "p1", "targets": ["p2", "p4"]},
		[{"seq": 2, "kind": "-damage", "actor": "p2"}, {"seq": 3, "kind": "move"},
		{"seq": 4, "kind": "-damage", "actor": "p4"}])
	assert(plan.hits == ["p2"])
	var coop := CoopRouter.new()
	coop.setup(actor, target, parent)
	coop.audible = false
	_play(coop, "Hydro Pump")
	assert(coop.active_animation_nodes[0].get_child_count() == 0)
	coop.dispose()
	await get_tree().process_frame
	assert(finished)
	parent.free()
	routing_complete = true
