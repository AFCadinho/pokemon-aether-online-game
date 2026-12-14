extends SceneTree

const PartySlotScript := preload("res://scripts/battle/battle_ui/party_slot.gd")
const PartySlotScene := preload("res://scenes/battle/party_slot.tscn")

var failed := false


func _init() -> void:
	var slot = PartySlotScript.new()

	_check_equal(
		slot.call("_get_max_hp_from_data", {"species": "Pikachu", "stats": {"hp": 141}}),
		141,
		"party slot max HP falls back to stats HP"
	)
	_check_equal(
		slot.call("_get_current_hp_from_data", {"species": "Pikachu", "stats": {"hp": 141}}, 141),
		141,
		"party slot treats missing HP as full HP"
	)
	_check_equal(
		slot.call("_get_fainted_from_data", {"species": "Pikachu", "stats": {"hp": 141}}, 141),
		false,
		"party slot does not faint payloads with missing HP"
	)
	_check_equal(
		slot.call("_get_fainted_from_data", {"condition": "0 fnt"}, 0),
		true,
		"party slot still respects fainted conditions"
	)

	slot.free()

	var visual_slot := PartySlotScene.instantiate()
	visual_slot.icon_only_mode = true
	root.add_child(visual_slot)
	await process_frame
	visual_slot.set_pokemon_data({
		"species": "Pikachu",
		"condition": "0 fnt",
		"hp": 0,
		"maxHp": 100,
		"fainted": true,
	})
	var pokemon_icon := visual_slot.get_node("MarginContainer/HBoxContainer/PokemonIcon") as TextureRect
	var margin_container := visual_slot.get_node("MarginContainer") as MarginContainer
	var faint_badge := visual_slot.get_node("MarginContainer/HBoxContainer/PokemonIcon/IconStatusBadge") as Label
	_check_equal(visual_slot.custom_minimum_size, Vector2(52.0, 52.0), "icon-only preview slot keeps its compact footprint")
	_check_equal(pokemon_icon.custom_minimum_size, Vector2(46.0, 46.0), "preview icon fills more of its slot")
	_check_equal(margin_container.get_theme_constant("margin_left"), 2, "preview icon uses compact left padding")
	_check_equal(margin_container.get_theme_constant("margin_right"), 2, "preview icon uses matching right padding")
	var localization_manager := root.get_node_or_null("LocalizationManager")
	var expected_fainted_text := (
		str(localization_manager.call("text", "battle.status.compact.fainted"))
		if localization_manager != null
		else "battle.status.compact.fainted"
	)
	_check_equal(faint_badge.text, expected_fainted_text, "fainted icon-only slot shows localized fainted text")
	_check_equal(faint_badge.visible, true, "fainted icon-only slot shows its badge")
	_check_equal(pokemon_icon.modulate, Color.WHITE, "FNT badge parent no longer passes a dark modulate to its children")
	_check_equal(faint_badge.self_modulate, Color.WHITE, "FNT badge keeps its full text and pill brightness")
	_check_equal(
		pokemon_icon.self_modulate.r >= 0.3 and pokemon_icon.self_modulate.r < 0.5,
		true,
		"fainted Pokemon silhouette uses a readable grayscale treatment"
	)
	_check_equal(pokemon_icon.self_modulate.a < 1.0, true, "fainted Pokemon silhouette remains visibly subdued")
	var faint_style: StyleBox = visual_slot.get_theme_stylebox("normal")
	visual_slot.set_pokemon_data({"species": "Pikachu", "hp": 70, "maxHp": 100})
	var ready_style: StyleBox = visual_slot.get_theme_stylebox("normal")
	_check_equal(faint_style != ready_style, true, "Reviving resets fainted style")
	visual_slot.set_pokemon_data({"species": "Pikachu", "hp": 55, "maxHp": 100})
	_check_equal(visual_slot.get_theme_stylebox("normal"), ready_style, "Damage reuses matching style")
	_check_equal(visual_slot.hp_bar, null, "Icon-only slots omit hidden HP bars")
	_check_equal(visual_slot.current_pokemon_data.hp, 55, "Icon-only slots retain current HP for hover")
	visual_slot.set_empty()
	visual_slot.set_empty()
	_check_equal(visual_slot.visible, false, "Unused icon slot stays hidden")
	visual_slot.set_empty_visible(true)
	_check_equal(visual_slot.visible, true, "Preview can reveal an empty slot")
	visual_slot.queue_free()
	_check_rail_refresh()
	quit(1 if failed else 0)


func _check_rail_refresh() -> void:
	var rail := PartyGrid.new()
	var slot := PartySlotScene.instantiate() as Button
	rail.add_child(slot)
	root.add_child(rail)
	var party := [{"species": "Pikachu", "hp": 70, "maxHp": 100}]
	var snapshots := []
	rail.party_changed.connect(func(snapshot: Array) -> void: snapshots.append(snapshot))
	rail.set_selection_enabled(true)
	rail.set_party(party)
	rail.set_input_disabled(true)
	rail.set_party(party)
	_check_equal(slot.disabled, true, "Identical party refresh respects input lock")
	rail.set_input_disabled(false)
	_check_equal(slot.disabled, false, "Healthy slot selectable after unlock")
	snapshots[1][0].hp = 99
	_check_equal(rail.get_pokemon_data_for_visual_slot(1).hp, 70, "Observers receive independent copies")
	party[0].hp = 55
	rail.set_party(party)
	_check_equal(slot.hp_bar.value, 55.0, "Damage still changes the full slot HP bar")
	party[0].hp = 0
	rail.set_party(party)
	_check_equal(slot.disabled, true, "Changed HP disables a fainted slot")
	_check_equal(snapshots[0][0].hp, 70, "Previously emitted state stays isolated")
	rail.free()


func _check_equal(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		return

	failed = true
	push_error("%s expected=%s actual=%s" % [label, var_to_str(expected), var_to_str(actual)])
