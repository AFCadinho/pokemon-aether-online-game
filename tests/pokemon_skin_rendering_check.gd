extends SceneTree

const ITEM := "skin-charizard-clone"
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _run() -> void:
	_check_followers()
	var settings := root.get_node("SettingsManager")
	var catalog := OS.get_environment("SUMMARY_MODEL_CATALOG")
	settings.battle_presentation_mode = "2d" if catalog.is_empty() else "3d"
	settings.battle_3d_arena = "classic"
	settings.battle_3d_camera_motion = false
	settings.battle_3d_catalog_path = catalog
	settings._manual_model_catalog_this_session = true
	var host = load("res://scenes/battle/battle_screen_host.tscn").instantiate()
	var battle = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(host)
	host.mount(battle)
	var stage = battle.animation_router.model_presenter
	var team := [{"species": "Charizard", "active": true, "partySlot": 1},
		{"species": "Charizard", "active": false, "partySlot": 2, "skinItemId": ITEM, "shiny": true}]
	battle.battle_state.requests = {"p2": {"side": {"pokemon": team}}}
	_check(battle._battle_skin_item("p2") == "", "Opponent cannot use our save")
	_check(battle._battle_skin_item("p2", {"partySlot": 2, "toIdent": "p2a: Charizard"}) == ITEM, "Switch uses canonical slot")
	_check(battle._get_switch_event_is_shiny("p2", "p2a: Charizard", "Charizard", {"partySlot": 2}), "Shiny follows slot")
	var skins := []
	var keys = stage._preview_identities(team, skins)
	_check(keys == ["charizard", "charizard"] and skins == ["", "charizard-clone"], "Preview keeps identical species distinct")
	stage.set_combatant(0, "Charizard", true, true, ITEM)
	_check(stage._combatant_key(0) == "charizard", "Shiny clone uses normal atlas")
	stage.set_combatant(0, "Charizard-Mega-X", true, true, ITEM)
	_check(stage._combatant_key(0).ends_with("@shiny") and stage.combatants[0].skin == "", "Unsupported forms keep own look")
	if not catalog.is_empty():
		stage.set_team_preview(team, [{"species": "Blastoise", "skinItemId": "skin-blastoise-clone"}])
		await stage.await_prepared(true, 20000)
		await process_frame
		if is_instance_valid(stage.preview_visual):
			var slots: Array = stage.preview_visual.slots
			_check(slots.size() == 3 and not slots[0].actor.has_meta("pokemon_skin") and slots[1].actor.get_meta("pokemon_skin", "") == "charizard-clone" and slots[2].actor.get_meta("pokemon_skin", "") == "blastoise-clone", "Team Preview skins")
		else:
			_check(false, "Team Preview failed " + str(stage.reason))
		stage.clear_team_preview()
		for species: String in ["charizard", "blastoise", "venusaur"]:
			await _check_pair(stage, species)
		settings.battle_presentation_mode = "2.5d"
		await _check_pair(stage, "blastoise")
	host.queue_free()
	for frame in 8:
		await process_frame
	print("Skin rendering checks ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)


func _check_pair(stage: Node, species: String) -> void:
	var skin := species + "-clone"
	print("Battle pair ", species)
	stage.set_combatant(0, species, true, true, "skin-" + skin)
	stage.set_combatant(1, species, false, true)
	await stage.await_prepared(true, 20000)
	if not stage.active or not stage.handles("p1") or not stage.handles("p2"):
		_check(false, str(stage.reason))
		return
	var actor: Node = stage.actors[0]
	_check(actor.get_meta("pokemon_skin", "") == skin, "Mask on " + species)
	_check(not stage.actors[1].has_meta("pokemon_skin"), "Opponent remains original")
	var original_id := actor.get_instance_id()
	var packed = stage.packed[species]
	stage.set_combatant(0, species, false, true)
	await stage.await_switch_actor("p1")
	_check(original_id != stage.actors[0].get_instance_id() and not stage.actors[0].has_meta("pokemon_skin"), "Same-species switch removes mask")
	_check(stage.packed[species] == packed, "Shared base model stays cached")
	stage.set_combatant(1, species, false, true, "skin-" + skin)
	await stage.await_switch_actor("p2")
	_check(stage.actors[1].get_meta("pokemon_skin", "") == skin, "Remote skin on reused model")


func _check_followers() -> void:
	var follower = load("res://scripts/world/pokemon_follower.gd").new()
	var remote = load("res://scripts/world/remote_player_avatar.gd").new()
	var world = load("res://scripts/world/world.gd").new()
	var save := root.get_node("PlayerSave")
	var state_service := root.get_node("GameState")
	state_service.show_follower = true
	for species: String in ["charizard", "blastoise", "venusaur"]:
		var p := Pokemon.new(species, 50)
		p.shiny = true
		p.skin_item_id = "skin-" + species + "-clone"
		follower.set_pokemon(p)
		var state := {"visible": true, "species": species, "shiny": true, "skinItemId": p.skin_item_id}
		save.party.clear()
		save.party.append(p)
		_check(world._get_current_follower_presence_state() == state, "Presence includes only equipped lead")

		remote._apply_follower_state(state)
		for node in [follower, remote.pokemon_follower]:
			_check(node.current_shiny, "Shiny sparkle retained")
			for direction in ["down", "left", "right", "up"]:
				var frame: AtlasTexture = node.sprite.sprite_frames.get_frame_texture("walk_" + direction, 0)
				_check(frame.atlas.resource_path.ends_with(species + "-clone.png"), "Follower skin " + direction)
		p.skin_item_id = ""
		follower.set_pokemon(p)
		state.erase("skinItemId")
		_check(world._get_current_follower_presence_state() == state, "Presence removes old equipment")
		remote._apply_follower_state(state)
		_check(follower.current_skin == "" and remote.pokemon_follower.current_skin == "", "Removal refreshes both followers")
	remote._apply_follower_state({"visible": false})
	_check(not remote.pokemon_follower.visible, "Hidden follower")
	follower.free()
	save.party.clear()
	world.free()
	remote.free()
