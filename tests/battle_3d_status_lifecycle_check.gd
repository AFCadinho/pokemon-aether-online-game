extends Node
const Stage = preload("res://scripts/battle/battle_ui/experimental_battle_3d.gd")
const Overlay = preload("res://scripts/battle/animations/status_condition_overlay.gd")
const Box = preload("res://scenes/battle/sprite_box.tscn")
const Common = preload("res://scripts/battle/battle_ui/common_battle_effect_3d.gd")
const Registry = preload("res://scripts/battle/battle_ui/reviewed_model_catalog.gd")
var stage: Node
var router: BattleAnimationRouter
var done := false
var reveals := 0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	SettingsManager.battle_animations = true
	stage = Stage.new()
	add_child(stage)
	stage.set_process(false)
	stage.double_mode = true
	stage.active = true
	stage.viewport = SubViewport.new()
	stage.viewport.size = Vector2i(640,480)
	stage.size = Vector2(640,480)
	stage.add_child(stage.viewport)
	stage.world = Node3D.new()
	stage.viewport.add_child(stage.world)
	stage.camera = Camera3D.new()
	stage.world.add_child(stage.camera)
	stage.camera.position = Vector3(4,4,8)
	stage.camera.look_at(Vector3.ZERO)
	for index in 4:
		var box := Box.instantiate()
		add_child(box)
		box.set_model_sprites_hidden(true)
		stage.boxes.append(box)
		var actor := MeshInstance3D.new()
		actor.mesh = SphereMesh.new()
		actor.material_override = StandardMaterial3D.new()
		actor.material_overlay = StandardMaterial3D.new()
		stage.world.add_child(actor)
		stage.actors[index] = actor
		stage.identities[index] = "pikachu"
		stage.combatants[index] = {"species":"pikachu","shiny":false}
		stage.lifecycle[index] = "idle"
		stage.visual_bounds.pikachu = {"idle":{"min":[-0.5,0,-0.5],"size":[1,2,1]}}
	router = BattleAnimationRouter.new()
	router.model_presenter = stage
	router.animation_parent = stage
	await _status()
	_sleep_camera()
	await _substitute()
	await _mega()
	await _coop_mega()
	_audio()
	router.cancel_render()
	router.release_threaded_resource_requests()
	router = null
	stage.queue_free()
	for child in get_children(): child.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("BATTLE_3D_STATUS_LIFECYCLE_OK status=6 slots=4 substitute=true mega=true item_audio=true")
	get_tree().quit()

func _status() -> void:
	for index in 4:
		var box: Node = stage.boxes[index]
		var overlay := Overlay.new()
		box.get_single_sprite_slot().add_child(overlay)
		var original: Material = stage.actors[index].material_overlay
		for condition in ["psn","tox","brn","par","frz","slp"]:
			overlay.set_condition(condition)
			overlay._update_sprite_tint()
			assert(box.single_sprite.self_modulate.a == 0.0, "Status must never reveal the hidden 2D sprite")
			stage.set_status_condition(index,condition)
			var effect: Node = stage.status_effects[index]
			assert(is_instance_valid(effect) and effect.actor == stage.actors[index])
			if condition in ["psn","tox","brn","par","frz"]:
				assert(effect.particles.is_empty(), "Persistent status tint must not repeat distracting particles")
				var pulse: Node = stage.create_common_effect(effect.key,"p%d" % (index+1))
				assert(not pulse.particles.is_empty(), "One-shot event feedback still has short particles")
				pulse.cancel()
			else:
				assert(not effect.particles.is_empty(), "Sleep retains its persistent Z glyphs")
			effect._process(8.0)
			assert(not effect.done and stage.actors[index].material_overlay != original)
			var elapsed: float = effect.cycle
			stage.playback_speed = 0
			effect._process(1.0)
			assert(effect.cycle == elapsed)
			stage.playback_speed = 1
			stage.set_coop_target_highlight("p%d" % (index+1))
			stage.set_status_condition(index,"")
			stage.set_coop_target_highlight("")
			assert(stage.actors[index].material_overlay == original, "Cure restores both status and target overlay ownership")
			await get_tree().process_frame
		overlay.set_condition("psn")
		box.set_model_sprites_hidden(false)
		overlay._update_sprite_tint()
		assert(box.single_sprite.self_modulate.a == 1.0 and box.single_sprite.self_modulate != Color.WHITE)
		box.set_model_sprites_hidden(true)
		overlay._update_sprite_tint()
		assert(box.single_sprite.self_modulate.a == 0.0)
		overlay.queue_free()
	stage.set_status_condition(0,"brn")
	stage.actor_shown[0] = false
	stage._sync_status_effects()
	assert(stage.status_effects[0] == null)
	stage.actor_shown[0] = true
	stage._sync_status_effects()
	assert(is_instance_valid(stage.status_effects[0]))
	stage._set_active(false)
	assert(stage.status_effects.all(func(effect): return effect == null))
	stage._set_active(true)
	stage.set_status_condition(0,"")

func _substitute() -> void:
	for index in 4:
		var ident := "p%d" % (index+1)
		await router.set_substitute_active(ident,true)
		var doll: Node = stage.substitute_models[index]
		assert(stage.active and is_instance_valid(doll) and doll.visible and not stage.actors[index].visible)
		assert(not stage.boxes[index].substitute_sprite.visible and stage.boxes[index].single_sprite.self_modulate.a == 0.0)
		var camera_pose: Transform3D = stage.camera.transform
		for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
			stage.camera.position = doll.position + Vector3(sin(angle)*8,4,cos(angle)*8)
			stage.camera.look_at(doll.position + Vector3.UP * 0.5)
			var bounds: Rect2 = stage.actor_visual_rect(ident)
			assert(bounds.has_area(), "Hidden Pokémon must retain visible Substitute bounds for the HP HUD")
			assert(bounds.has_point(stage.actor_anchor(ident)), "The effect/hover anchor must follow the doll through camera rotation")
			var via_box: Rect2 = stage.boxes[index].get_single_sprite_hover_rect()
			assert(via_box.is_equal_approx(bounds), "SpriteBox must expose the same native doll rectangle")
		stage.camera.transform = camera_pose
		var heal: Node = stage.create_common_effect("health_up",ident)
		assert(is_instance_valid(heal), "Common effects can target a visible Substitute")
		heal.cancel()
		assert(await router.reveal_pokemon_from_substitute_for_move(ident))
		assert(stage.actors[index].visible and not doll.visible)
		assert(stage.actor_visual_rect(ident).has_area(), "Revealing the Pokémon restores its native HUD bounds")
		await router.restore_substitute_after_move(ident)
		assert(doll.visible and not stage.actors[index].visible)
		assert(stage.actor_visual_rect(ident).has_area(), "Restoring Substitute must not fall back to a screen corner")
		await router.play_substitute_damage_tween(ident)
		assert(doll.hit_left == 0.0)
		router.clear_substitute_for_ident(ident)
		assert(stage.active and stage.actors[index].visible and stage.substitute_models[index] == null)
	await router.set_substitute_active("p1",true)
	stage._set_active(false)
	assert(stage.substitute_models.all(func(doll): return doll == null))
	stage._set_active(true)
	router.clear_substitute_for_ident("p1")

func _play_mega(reveal: Callable) -> void:
	await router.play_effect_animation("mega_evolution","p1",reveal)
	done = true

func _mega() -> void:
	for shiny in [false,true]:
		var species := "Garchomp-Mega-Z" if shiny else "Charizard-Mega-Y"
		var base := "garchomp" if shiny else "charizard"
		var key := Registry.key(species,shiny)
		assert(Registry.supports(key))
		stage.catalog_entries[key] = {"species":key}
		stage.packed[key] = PackedScene.new()
		stage.placements[key] = {"calibrated":true}
		stage.identities[0] = Registry.key(base,shiny)
		stage.set_combatant(0,base,shiny)
		stage.actors[0].visible = true
		if not shiny:
			# A same-frame snapshot already queued the Y form before the event.
			stage.set_combatant(0,species,shiny)
			assert(not stage.actors[0].visible)
		assert(await stage.prepare_mega_form("p1",species,shiny))
		assert(stage.handles("p1") and stage.actors[0].visible and stage.staged_mega_species[0] == key)
		done = false
		_play_mega(func():
			reveals += 1
			var effect: Node = stage.mega_effects[0]
			assert(effect.revealed and effect.flash.visible)
			stage.set_combatant(0,species,shiny)
			stage.identities[0] = key
			stage.actors[0].visible = true
		)
		var effect: Node = stage.mega_effects[0]
		effect.set_process(false)
		effect._process(1.34)
		assert(not effect.revealed and stage.actors[0].visible and stage.combatants[0].species == base)
		effect._process(0.02)
		assert(stage.identities[0] == key and not done)
		effect._process(1.4)
		assert(done and stage.mega_effects[0] == null)
		await get_tree().process_frame
	assert(reveals == 2)
	stage.identities[0] = "charizard"
	stage.set_combatant(0,"charizard")
	assert(await stage.prepare_mega_form("p1","Charizard-Mega-Y",false))
	done = false
	_play_mega(func(): reveals += 1)
	assert(is_instance_valid(stage.mega_effects[0]))
	router.cancel_render()
	assert(done and reveals == 2, "Cancellation before the reveal beat must not transform a stale actor")
	stage.identities[0] = "pikachu"
	stage.set_combatant(0,"pikachu")
	assert(not Registry.supports("moltres-unreviewed-test-form"), "An unreviewed form must never substitute ordinary Moltres art")

func _coop_mega() -> void:
	var panel = load("res://scripts/battle/coop_battle_panel.gd").new()
	panel._native_mode = true
	panel.embedded_hosts = {"model_presenter":stage}
	panel._native_move_router = load("res://scripts/battle/coop_native_animation_router.gd").new()
	panel._native_move_router.model_presenter = stage
	stage.identities[2] = "charizard"
	stage.set_combatant(2,"charizard")
	panel._remember_pokemon_name("p3","Charizard-Mega-Y, L50")
	panel._animate_event({"kind":"-mega","actor":"p3","species":"Charizardite Y"})
	var effect: Node = stage.mega_effects[2]
	assert(is_instance_valid(effect) and stage.combatants[2].species == "charizard")
	effect._process(1.36)
	assert(stage.combatants[2].species == "charizard-mega-y" and stage.combatants[0].species == "pikachu")
	effect._process(1.4)
	panel.free()
	await get_tree().process_frame

func _audio() -> void:
	var item: Node = stage.create_common_effect("use_item","p1")
	item.set_process(false)
	item._process(item.duration*0.2)
	var first_y: float = item.particles[0].position.y
	item._process(item.duration*0.3)
	var peak_y: float = item.particles[0].position.y
	var peak_ring_y: float = item.rings[0].position.y
	assert(peak_y > first_y, "Item particles rise from the feet")
	item._process(item.duration*0.35)
	assert(item.particles[0].position.y < peak_y and item.rings[0].position.y < peak_ring_y, "Item band and particles return downward")
	item.cancel()
	for key in ["use_item","eat_berry"]:
		var plan: Dictionary = Common.audio_plan(router.audio_catalog.get_plan("effect",key),key)
		assert(plan.cues.size() == 1)
		var cue: Dictionary = plan.cues[0]
		var path: String = plan.sound_paths[cue.event.name]
		assert(ResourceLoader.load(path) is AudioStream)
		if key == "eat_berry":
			assert(path.ends_with("PRSFX- Bite.wav") and is_equal_approx(cue.at_seconds,plan.duration_seconds*0.32))
		else:
			assert(path.ends_with("UseItem.ogg") and cue.at_seconds == 0.0)


func _sleep_camera() -> void:
	stage.set_status_condition(0,"slp")
	var persistent: Node = stage.status_effects[0]
	var pulse: Node = stage.create_common_effect("status_sleeping","p1")
	for effect: Node in [persistent,pulse]:
		effect.set_process(false)
		effect.elapsed = effect.duration * 0.45
		var reference: Array[Vector2] = []
		for direction in [Vector3(0,1,6),Vector3(6,3,0),Vector3(0,4,-6),Vector3(-6,1,0)]:
			var anchor: Vector3 = effect.to_global(Vector3.UP * effect.height)
			stage.camera.position = anchor + direction.normalized() * 6.0
			stage.camera.look_at(anchor)
			effect._update_visuals()
			for index in effect.particles.size():
				var offset: Vector2 = stage.camera.unproject_position(effect.particles[index].global_position) - stage.camera.unproject_position(anchor)
				assert(offset.x > 0 and offset.y < 0, "Zs remain above and beside the model at every camera angle")
				if reference.size() <= index: reference.append(offset)
				else: assert(offset.distance_to(reference[index]) < 0.01, "Camera orbit must preserve the Z layout")
	stage.actors[0].position += Vector3(1,0.5,0)
	stage._sync_status_effects()
	assert(persistent.position.is_equal_approx(stage._effect_bounds(0).position), "Persistent Zs follow their Pokemon's anchor")
	stage.actors[0].position = Vector3.ZERO
	pulse.cancel()
	stage.set_status_condition(0,"")
