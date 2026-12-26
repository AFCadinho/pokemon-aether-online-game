extends "res://scripts/battle/coop_battle_panel.gd"

# Use the doubles renderer and input widgets, but no online co-op session.
# Progression belongs to the two server-validated turns with the masked trainer.
signal chosen(slot: int)
const Mask := preload("res://scripts/world/story/future_self_appearance.gd")
const MOVES := {
	"normalium": "breakneck-blitz", "firium": "inferno-overdrive",
	"waterium": "hydro-vortex", "electrium": "gigavolt-havoc",
	"grassium": "bloom-doom", "icium": "subzero-slammer",
	"fightinium": "all-out-pummeling", "poisonium": "acid-downpour",
	"groundium": "tectonic-rage", "flyinium": "supersonic-skystrike",
	"psychium": "shattered-psyche", "buginium": "savage-spin-out",
	"rockium": "continental-crush", "ghostium": "never-ending-nightmare",
	"dragonium": "devastating-drake", "darkinium": "black-hole-eclipse",
	"steelium": "corkscrew-crash", "fairium": "twinkle-tackle"
}

var team := {}
var moves: Array = []
var strike := false
var broken := false
var waiting := false
var selected := {}
var z_move := ""


func _bind_session() -> void:
	_native_utility.set_action_visible("run", false)
	_native_utility.set_action_visible("bag", false)
	_native_utility.hide()
	_wait_button.hide()
	_cancel_target_button.hide()
	_native_party.set_selection_enabled(false)
	_native_moves.hide()
	_native_turn.hide_timer()
	_set_native_mechanic_buttons(false, false)
	_playing = true


func _text(key: String) -> String:
	return LocalizationManager.text("story.kanto.silph_bond." + key)


func _trainer_name(controller: String) -> String:
	return PlayerSave.player_name if controller == "p1" else _text("partner")


func _process(_delta: float) -> void:
	if not _native_mode:
		return
	_sync_model_sprite_anchors()
	_native_turn.hide_timer()
	_position_native_targets()
	_update_coop_sprite_hover()


func setup(data: Dictionary, stats: Dictionary) -> void:
	team = data
	var battle := get_parent()
	battle.battle_type = battle.BattleType.TRAINER
	battle._apply_battle_environment(&"silph_co")
	battle._set_story_armor(true)
	var lead: Dictionary = stats.duplicate(true)
	lead.merge({"species": team.starterSpeciesName, "active": true})
	var ally := {"species": team.partnerSpeciesName, "level": 80, "active": true, "hp": 100, "maxHp": 100}
	var details := str(lead.species) + (", shiny" if lead.shiny else "")
	_latest = {"participant": "p1", "turn": 1, "opponentPartySize": 1,
		"ownTeam": [lead], "partnerTeam": [ally], "positions": [
			{"controller": "p1", "details": details, "level": lead.level, "types": lead.types,
				"hpPercent": 100.0 * float(lead.hp) / maxf(float(lead.maxHp), 1.0)},
			{"controller": "p3", "details": ally.species, "level": ally.level, "hpPercent": 100},
			{"controller": "p2", "details": "Mewtwo", "level": 80, "types": ["Psychic"], "hpPercent": 100},
		]}
	_apply_native_positions(_latest)
	_native_party.hide()  # The starter stays on the field for both turns.
	battle.get_node("%UtilityActions").hide()
	var enemy_hud: Control = embedded_hosts.enemy_hud
	enemy_hud.active_info_rows[1].hide()
	enemy_hud.active_info_rows[0].get_node("CoopOwnerLabel").text = "Giovanni"
	_native_vs.set_names(_trainer_name("p1") + "  +  " + _trainer_name("p3"), "Giovanni")
	var player := PlayerSave.to_appearance_state()
	_first_trainer.show_player(player, Vector2.RIGHT)
	_second_trainer.show_player(Mask.build_state(player), Vector2.RIGHT)
	_first_trainer.hide()
	_second_trainer.hide()
	# Longer dialogue can wrap upwards without covering the trainer.
	_second_trainer.callout_rest_scale = Vector2.ONE * 0.9
	var bubble := _second_trainer.command_callout as TrainerCommandCallout
	bubble.panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bubble.panel.size.x = 308.0
	_opponent_trainer.hide()
	var crystal := str(team.crystalName).get_slice(" ", 0).to_lower()
	z_move = MOVES[crystal]
	set_moves_for_turn(stats.moves)


func set_moves_for_turn(list: Array) -> void:
	moves = list.duplicate(true)
	for i in moves.size():
		var move: Dictionary = moves[i]
		move.slot = i + 1
		if move.zEligible:
			move.zMove = {"name": z_move.replace("-", " ").capitalize(), "type": move.type}


func _mechanic_moves() -> Array:
	return moves


func _toggle_z_move() -> void:
	if waiting and strike:
		_z_move_selected = not _z_move_selected
		_refresh_moves()


func _refresh_moves() -> void:
	var display := []
	for value: Dictionary in moves:
		var move := value.duplicate()
		move.disabled = int(move.pp) <= 0 or (strike and (not _z_move_selected or not move.zEligible))
		move.zMove = strike and _z_move_selected and move.zEligible
		move.zMoveUnavailable = strike and _z_move_selected and not move.zEligible
		if move.zMove:
			move.id = z_move + "--" + str(move.category).to_lower()
			move.name = ContentLocalization.display_name("moves", move.id, z_move.replace("-", " ").capitalize())
		display.append(move)
	var prompt := "battle.ui.choose_action"
	if strike:
		prompt = "battle.mechanic.z_move_choose" if _z_move_selected else "battle.mechanic.z_move"
	embedded_hosts.prompt.set_message(LocalizationManager.text(prompt))
	_native_moves.set_input_disabled(false)
	_native_moves.set_moves(display)
	_native_moves.show()
	_set_native_mechanic_buttons(false, strike)


func _select_move(slot: int) -> void:
	if not waiting or slot < 1 or slot > moves.size():
		return
	var move: Dictionary = moves[slot - 1]
	if int(move.pp) <= 0 or (strike and (not _z_move_selected or not move.zEligible)):
		return
	waiting = false
	_native_moves.set_input_disabled(true)
	_playing = true
	_set_native_mechanic_buttons(false, false)
	_hide_coop_move_hover()
	chosen.emit(slot)


func _message(text: String) -> void:
	embedded_hosts.prompt.set_message(text)
	_native_log.add_message(text)


func play_turn(is_strike: bool, line: String) -> void:
	strike = is_strike
	_z_move_selected = false
	_native_turn.set_turn(2 if strike else 1)
	_native_log.add_turn_header(2 if strike else 1)
	_native_log.add_message(line)
	_position_native_trainers()
	_second_trainer.callout_rest_position.x += 26.0
	_second_trainer.reveal_for_command()
	_second_trainer.show_command(line, INF)
	_playing = false
	waiting = true
	_refresh_moves()
	var slot: int = await chosen
	_second_trainer.hide_after_command()
	selected = moves[slot - 1]
	if strike:
		return
	await _move("p3", "p3", "Wide Guard")
	await _move("p2", "p1", "Expanding Force")
	_message(_text("blocked"))
	await get_tree().create_timer(0.9).timeout
	var target := "p1" if str(selected.get("target", "")) == "self" else "p2"
	await _move("p1", target, str(selected.name))


func _move(actor: String, target: String, move: String) -> void:
	var event := {"kind": "move", "actor": actor, "target": target, "move": move}
	_message(ContentLocalization.display_name("moves", move.to_lower().replace(" ", "-"), move))
	if SettingsManager.battle_animations:
		if not _native_move_router.call("uses_realtime_3d"):
			await _play_native_attack(actor)
		await _play_native_catalog_move(event, [])
	await get_tree().create_timer(0.45).timeout


func break_armor() -> void:
	if broken:
		return
	broken = true
	_message(LocalizationManager.text("battle.mechanic.z_move"))
	if SettingsManager.battle_animations:
		await _play_native_mechanic_effect("p1", "z_power")
	await _move("p1", "p2", z_move.replace("-", " ").capitalize())
	await get_parent()._break_story_armor(false)
	_message(_text("broken") + "  " + _text("free"))
	await get_tree().create_timer(2.2).timeout
