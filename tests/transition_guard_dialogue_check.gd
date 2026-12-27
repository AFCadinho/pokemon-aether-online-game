extends SceneTree

class PassageStoryHook extends Node:
	var attempts := 0
	var handled := true
	func is_configured() -> bool:
		return true
	func try_handle_interaction(_host: Node, _player: Node2D, trigger: String) -> Dictionary:
		assert(trigger == "interact")
		attempts += 1
		return {"success": true, "handled": handled}

class Visitor extends Node2D:
	var last_direction := Vector2.DOWN

var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var directory := "res://scenes/overworld/kanto/transition_buildings/"
	var count := 0
	for file in DirAccess.get_files_at(directory):
		if not file.ends_with(".tscn"): continue
		var scene: Node = load(directory + file).instantiate()
		if scene.map_id == "kanto_pokemon_league_reception_gate":
			_check_league_reception(scene)
			scene.free()
			continue
		# Talking to the west Saffron guard can hand over the quest tea.
		var separates_dialogue := file != "route_7_saffron_gate.tscn"
		_check(scene.get_node("Entities/NPCs/GateNPC").separate_passage_dialogue == separates_dialogue,
			file + " uses its configured conversation and access denial behavior")
		count += 1
		scene.free()
	_check(count == 13, "all thirteen single-counter gates audited")
	var guard: Node = load("res://scenes/npcs/gate_npc.tscn").instantiate()
	guard.set_script(load("res://tests/fixtures/transition_guard_dialogue_probe.gd"))
	guard.separate_passage_dialogue = true
	guard.guard_role = "transition_guard"
	guard.requires_party_pokemon = false
	guard.allowed_dialogue_id = "greeting"
	guard.blocked_dialogue_id = "closed"
	guard.passage_closed = true
	root.add_child(guard)
	var player := Node2D.new()
	root.add_child(player)
	var hook := PassageStoryHook.new()
	guard.add_child(hook)
	await guard._run_story_or_legacy_interaction(player, "interact")
	_check(guard.spoken == ["greeting"] and hook.attempts == 0 and guard.access_refreshes == 0, "talking at a closed gate greets without running denial or story")
	await guard.on_route_gate_blocked(player)
	_check(hook.attempts == 1 and guard.spoken == ["greeting"], "blocked grid movement runs the quest hook without a duplicate warning")
	hook.handled = false
	await guard.on_route_gate_blocked(player)
	_check(guard.spoken.back() == "closed", "unhandled passage attempt uses local closure dialogue")
	await guard.present_world_transition_denied({"allowed": false, "dialogueId": "server_denial"}, player)
	_check(hook.attempts == 3 and guard.spoken.back() == "server_denial", "exit denial falls back to the authoritative server dialogue")
	hook.handled = true
	var before: int = guard.spoken.size()
	await guard.present_world_transition_denied({"allowed": false, "dialogueId": "server_denial"}, player)
	_check(hook.attempts == 4 and guard.spoken.size() == before, "exit denial also runs quest completion without duplicate dialogue")
	guard.passage_closed = false
	guard.transition_access = {"allowed": true}
	guard.transition_access_resolved = true
	guard._sync_guard_presence()
	_check(guard.visible and guard.is_gate_open(), "counter attendant stays available after passage opens")
	await guard.interact_with_player(player)
	_check(guard.spoken.back() == "greeting", "open gate still uses the ordinary greeting")
	guard.separate_passage_dialogue = false
	guard.passage_closed = true
	await guard.interact_with_player(player)
	_check(guard.spoken.back() == "closed", "other GateNPC users retain their existing behavior")
	player.free()
	guard.free()
	print("TRANSITION_GUARD_DIALOGUE ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check_league_reception(scene: Node) -> void:
	var silver := scene.get_node("Entities/NPCs/MtSilverGuard")
	var johto := scene.get_node("Entities/NPCs/JohtoGuard")
	for guard in [silver, johto]:
		guard.npc_metadata_loaded = true
	root.add_child(scene)
	var visitor := Visitor.new()
	scene.add_child(visitor)
	for guard in [silver, johto]:
		visitor.global_position = guard.get_feet_position() + Vector2.UP * 64
		_check(guard.separate_passage_dialogue and guard._is_player_facing_npc(visitor),
			guard.name + " can be addressed across the counter")
		_check(guard.allowed_dialogue_id != guard.blocked_dialogue_id and not guard.is_gate_open(),
			guard.name + " separates conversation from passage denial")
	for offset in [-32, 0, 32]:
		_check(scene.get_closed_route_gate_npc(Vector2(240, 368 + offset)) == silver, "Mt. Silver guard covers west passage")
		_check(scene.get_closed_route_gate_npc(Vector2(464 + offset, 592)) == johto, "Johto guard covers south passage")
	for exit in scene.get_node("Exits").get_children():
		_check(scene.get_closed_route_gate_npc(exit.global_position) == null, exit.name + " remains accessible")
	var mask := scene.get_node("FloorVisibilityMask")
	_check(mask.get_active_floor_region() == Rect2(0, 0, 960, 640), "Mask fits the reception artwork")
	for side in mask.get_children():
		_check(side.color == Color.BLACK and not side.polygon.is_empty(), "Black reception border on " + side.name)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
