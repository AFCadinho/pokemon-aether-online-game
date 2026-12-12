extends Node

const BATTLE_SCENE := preload("res://scenes/battle/battle.tscn")

const ALPHA_APPEARANCE := {
	"gender": "male",
	"body": "Gen4_Base_v1",
	"hair": "Adinho_Hair",
	"facial_hair": "Adinho_Beard",
	"skin_tone": "#f8d0b8",
	"hair_color": "#9b5a2e",
	"facial_hair_color": "#6b321d",
	"eye_color": "#2774d8",
}
const BRAVO_APPEARANCE := {
	"gender": "female",
	"body": "Gen4_Base_v2",
	"hair": "Caitlin_Hair",
	"skin_tone": "#3f271f",
	"hair_color": "#d7c06c",
	"eye_color": "#56b86c",
}

var failed := false


func _ready() -> void:
	var battle := BATTLE_SCENE.instantiate()
	add_child(battle)
	await get_tree().process_frame

	var canonical_snapshot := _build_snapshot()
	var spectator_lead: Pokemon = battle._build_spectator_active_pokemon(canonical_snapshot, "p1")
	_check(spectator_lead != null and spectator_lead.level == 37, "spectator bootstrap reads the level from public details")
	battle.battle_type = 1 # BattleType.TRAINER
	battle.pvp_room_code = "spectator-test"
	battle.pvp_viewer_role = "spectator"
	battle.action_flow.set_local_player_id("p1")
	battle.spectator_latest_raw_response = canonical_snapshot.duplicate(true)
	battle.battle_state.load_from_api_response(canonical_snapshot, false)
	battle._show_pvp_trainers(canonical_snapshot)
	battle._update_battle_presentation("snapshot_reconciliation")
	await get_tree().process_frame
	# Realtime spectator updates historically contained names but omitted the
	# already-public appearance. Treat the omission as unchanged so a later
	# perspective swap still owns a complete canonical player identity.
	battle._remember_spectator_raw_response({
		"battleId": canonical_snapshot.get("battleId"),
		"players": {
			"p1": {"name": "Alpha"},
			"p2": {"name": "Bravo"},
		},
		"requests": canonical_snapshot.get("requests"),
	})
	_check(
		not (battle.spectator_latest_raw_response.get("players", {}).get("p1", {}).get("appearance", {}) as Dictionary).is_empty(),
		"partial spectator snapshots preserve canonical p1 appearance"
	)
	_check(
		not (battle.spectator_latest_raw_response.get("players", {}).get("p2", {}).get("appearance", {}) as Dictionary).is_empty(),
		"partial spectator snapshots preserve canonical p2 appearance"
	)

	_check_side_identities(
		battle,
		"Alpha", ALPHA_APPEARANCE, "Bravo", BRAVO_APPEARANCE,
		"Pikachu", "Eevee", "initial"
	)
	_check_public_levels(battle, 37, 5, "initial")
	_check(battle._apply_spectator_late_join_snapshot(canonical_snapshot), "late-join snapshot applies without switch history")
	_check_public_levels(battle, 37, 5, "late join")
	battle.player_trainer_sprite.show_command("Alpha command")
	battle.enemy_trainer_sprite.show_command("Bravo command")

	battle._on_spectator_switch_sides_pressed()
	await get_tree().process_frame

	_check(battle.action_flow.local_player_id == "p2", "spectator perspective maps canonical p2 to the left side")
	_check_side_identities(
		battle,
		"Bravo", BRAVO_APPEARANCE, "Alpha", ALPHA_APPEARANCE,
		"Eevee", "Pikachu", "swapped"
	)
	_check_public_levels(battle, 5, 37, "swapped")
	battle.battle_state.load_from_api_response(battle.action_flow.map_response_for_local_player(canonical_snapshot), false)
	battle._update_hud_panels()
	_check_public_levels(battle, 5, 37, "reconnected")
	_check(not battle.player_trainer_sprite.command_callout.visible, "left trainer callout is cleared when its owner changes")
	_check(not battle.enemy_trainer_sprite.command_callout.visible, "right trainer callout is cleared when its owner changes")

	var original_mode := SettingsManager.battle_presentation_mode
	SettingsManager.battle_presentation_mode = "3d"
	var stage: Node = battle.animation_router.model_presenter
	battle._on_spectator_switch_sides_pressed()
	_check(stage.spectator_broadcast and battle.action_flow.local_player_id == "p1", "second trainer returns to broadcast")
	battle._on_spectator_switch_sides_pressed()
	_check(not stage.spectator_broadcast and battle.action_flow.local_player_id == "p1", "first trainer keeps canonical sides")
	battle._on_spectator_switch_sides_pressed()
	_check(not stage.spectator_broadcast and battle.action_flow.local_player_id == "p2", "second trainer swaps sides")
	SettingsManager.battle_presentation_mode = original_mode

	await _check_celadon_presentation(battle)
	await _check_celadon_preview(battle)

	remove_child(battle)
	battle.free()
	await get_tree().process_frame
	get_tree().quit(1 if failed else 0)


func _check_celadon_presentation(battle: Node) -> void:
	battle.pvp_match_id = "ai:celadon-test"
	var red_id := "showdown_acetrainerf_gen6"
	var blue_id := "showdown_acetrainer_gen6"
	var players := {"p1": {"battleSpriteId": red_id}, "p2": {"battleSpriteId": blue_id}}
	var display: Dictionary = battle.action_flow.map_response_for_local_player({"players": players})
	battle._show_pvp_trainers(display)
	_check(
		battle.player_trainer_sprite.catalog_sprite.texture == TrainerPortraitCatalog.get_texture(blue_id)
		and battle.enemy_trainer_sprite.catalog_sprite.texture == TrainerPortraitCatalog.get_texture(red_id),
		"both Celadon NPC sprites follow the swapped spectator perspective"
	)
	for side: String in ["p1", "p2"]:
		var callout: Dictionary = battle._show_trainer_command({
			"kind": "move", "player_id": side, "pokemon": "Pikachu", "move": "Tackle",
		})
		_check(bool(callout.get("shown", false)), "Celadon trainer %s can show a move callout" % side)

	battle.pvp_event_queue.current_event_batch_id = "celadon-test:1"
	var started := Time.get_ticks_msec()
	await battle._render_battle_events([{"type": "turn", "turn": 2}], true, "celadon-test")
	_check(Time.get_ticks_msec() - started >= 3800, "Celadon pauses for four seconds even when the next turn is buffered")
	_check(
		battle.current_action_panel.message_label.text == battle._get_spectator_status_message(),
		"the thinking message is visible during the Celadon turn boundary"
	)
	battle.pvp_event_queue.current_event_batch_id = ""


func _check_celadon_preview(battle: Node) -> void:
	var live := _build_snapshot()
	live["battleId"] = "celadon-test"
	live["nextPhase"] = "turn_open"
	live["state"] = {"turn": 1, "ended": false}
	var preview := live.duplicate(true)
	preview["eventSeq"] = -1
	preview["phase"] = "team_preview"
	preview["nextPhase"] = "team_preview"
	for side: String in ["p1", "p2"]:
		preview["requests"][side]["teamPreview"] = true
		for pokemon: Dictionary in preview["requests"][side]["side"]["pokemon"]:
			pokemon["active"] = false
	_check(battle._apply_team_preview_battle_response(preview), "the Celadon preview applies without an active Pokémon")
	battle._watch_celadon_team_preview.call_deferred()
	await get_tree().process_frame
	_check(
		battle.team_preview_lead_selection_active
		and battle.player_team_preview_layer.visible and battle.enemy_team_preview_layer.visible,
		"both Celadon rosters are visible before the live battle"
	)
	_check(battle.spectator_leave_button.is_visible_in_tree(), "Celadon spectators can leave during preview")
	battle.pvp_realtime_updates.append({"type": "pvp.render_batch", "response": live})
	for frame: int in range(10):
		if not battle.team_preview_lead_selection_active:
			break
		await get_tree().process_frame
	_check(
		not battle.team_preview_lead_selection_active
		and not battle.player_team_preview_layer.visible and not battle.enemy_team_preview_layer.visible,
		"the same Celadon scene leaves team preview when the live batch arrives"
	)


func _build_snapshot() -> Dictionary:
	return {
		"success": true,
		"viewerRole": "spectator",
		"battleId": "spectator-identity-test",
		"players": {
			"p1": {"name": "Alpha", "appearance": ALPHA_APPEARANCE.duplicate(true)},
			"p2": {"name": "Bravo", "appearance": BRAVO_APPEARANCE.duplicate(true)},
		},
		"requests": {
			"p1": _build_request("p1", ["Pikachu", "Garchomp"]),
			"p2": _build_request("p2", ["Eevee", "Snorlax"]),
		},
		"state": {"turn": 1},
		"field": {"effects": []},
		"events": [],
		"eventBatches": [],
	}


func _build_request(player_id: String, species_list: Array[String]) -> Dictionary:
	var team: Array = []
	for species in species_list:
		team.append({
			"ident": "%sa: %s" % [player_id, species],
			"details": "%s, L%d" % [species, 37 if player_id == "p1" else 5],
			"species": species,
			"displaySpecies": species,
			"active": team.is_empty(),
			"condition": "100/100",
			"hp": 100,
			"maxHp": 100,
			"fainted": false,
		})
	return {
		"wait": true,
		"side": {"pokemon": team},
		"active": [{"moves": []}] if not team.is_empty() else [],
	}


func _check_side_identities(
	battle: Node,
	left_name: String,
	left_appearance: Dictionary,
	right_name: String,
	right_appearance: Dictionary,
	left_lead_species: String,
	right_lead_species: String,
	phase: String
) -> void:
	var left_stage := _stage_appearance(battle.player_trainer_sprite)
	var right_stage := _stage_appearance(battle.enemy_trainer_sprite)
	var panel := battle.vs_panel_container as BattleVsPanelContainer
	_check(left_stage.get("skin_tone") == left_appearance.get("skin_tone"), "%s left trainer avatar follows its player" % phase)
	_check(right_stage.get("skin_tone") == right_appearance.get("skin_tone"), "%s right trainer avatar follows its player" % phase)
	_check(panel.player_1_label.text == left_name, "%s left name follows its player" % phase)
	_check(panel.player_2_label.text == right_name, "%s right name follows its player" % phase)
	_check(
		panel.player_1_portrait.appearance_state.get("eye_color") == left_appearance.get("eye_color"),
		"%s left name portrait follows its player" % phase
	)
	_check(
		panel.player_2_portrait.appearance_state.get("eye_color") == right_appearance.get("eye_color"),
		"%s right name portrait follows its player" % phase
	)
	_check(
		_portrait_avatar_appearance(panel.player_1_portrait).get("eye_color") == left_appearance.get("eye_color"),
		"%s left portrait renderer follows its player" % phase
	)
	_check(
		_portrait_avatar_appearance(panel.player_2_portrait).get("eye_color") == right_appearance.get("eye_color"),
		"%s right portrait renderer follows its player" % phase
	)
	_check(
		_battle_stage_lead_species(battle.player_stage_party_grid) == left_lead_species,
		"%s left party rail follows its player" % phase
	)
	_check(
		_battle_stage_lead_species(battle.opponent_party_grid) == right_lead_species,
		"%s right party rail follows its player" % phase
	)
	_check(
		_battle_stage_lead_species(battle.player_stage_party_grid) == left_lead_species,
		"%s visible left party icons follow their player" % phase
	)
	_check(
		_battle_stage_lead_species(battle.opponent_party_grid) == right_lead_species,
		"%s visible right party icons follow their player" % phase
	)


func _check_public_levels(battle: Node, left_level: int, right_level: int, phase: String) -> void:
	_check(battle.battle_state.get_active_pokemon_level("p1") == left_level, "%s left HUD receives the actual level" % phase)
	_check(battle.battle_state.get_active_pokemon_level("p2") == right_level, "%s right HUD receives the actual level" % phase)
	_check(int(battle.player_hud_panel.active_info_rows[0].get_meta("battle_hud_data").get("level")) == left_level, "%s visible left HUD preserves the level" % phase)
	_check(int(battle.enemy_hud_panel.active_info_rows[0].get_meta("battle_hud_data").get("level")) == right_level, "%s visible right HUD preserves the level" % phase)
	_check(int(battle.player_stage_party_grid.current_party_data[0].get("level", 100)) == left_level, "%s left party rail preserves the level" % phase)
	_check(int(battle.opponent_party_grid.current_party_data[0].get("level", 100)) == right_level, "%s right party rail preserves the level" % phase)


func _battle_stage_lead_species(party_grid: PartyGrid) -> String:
	if party_grid == null or party_grid.current_party_data.is_empty():
		return ""
	var first_value: Variant = party_grid.current_party_data[0]
	return str((first_value as Dictionary).get("species", "")) if first_value is Dictionary else ""


func _portrait_avatar_appearance(portrait: TrainerHeadPortrait) -> Dictionary:
	if portrait == null or portrait.avatar == null:
		return {}
	var appearance_value: Variant = portrait.avatar.get("current_appearance_state")
	return appearance_value as Dictionary if appearance_value is Dictionary else {}


func _stage_appearance(trainer_sprite: BattleTrainerSprite) -> Dictionary:
	if trainer_sprite == null:
		return {}
	return trainer_sprite.player_appearance_state


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS %s" % label)
		return
	failed = true
	push_error("FAIL %s" % label)
