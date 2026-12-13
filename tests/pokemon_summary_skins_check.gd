extends SceneTree
## Optional SUMMARY_MODEL_CATALOG points to a verified local model catalog.
class OfflineSprites extends "res://scripts/services/web_pokemon_sprite_service.gd":
	func is_available() -> bool:
		return false


var failed := false
var ui
var models := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _run() -> void:
	root.get_node("WebPokemonSpriteService").set_script(OfflineSprites)
	var settings := root.get_node("SettingsManager")
	var catalog := OS.get_environment("SUMMARY_MODEL_CATALOG")
	models = not catalog.is_empty()
	settings.battle_presentation_mode = "3d" if models else "2d"
	settings.battle_3d_catalog_path = catalog
	settings._manual_model_catalog_this_session = true
	var save := root.get_node("PlayerSave")
	var locales := root.get_node("LocalizationManager")
	var old_locale: String = locales.current_locale
	ui = load("res://scenes/interface/ui_overlay.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var index := 0
	for species in ["charizard", "blastoise", "venusaur", "charizard", "pikachu"]:
		var p := Pokemon.new(species, 50, "leftovers")
		p.owned_pokemon_id = index + 1
		p.shiny = index == 3
		p.types = [["fire", "flying"], ["water"], ["grass", "poison"], ["fire"], ["electric"]][index]
		p.max_hp = 150
		p.current_hp = 150
		save.party.append(p)
		index += 1
	for slot in [0, 1, 2, 3]:
		if models:
			settings.battle_presentation_mode = "2.5d" if slot == 1 else "3d"
		await _check_card(slot, save.party[slot])
		ui._hide_pokemon_summary_popup()
		await process_frame
	if not models:
		_check_competing_cards()
	locales.set_locale(old_locale)
	ui.queue_free()
	for tick in 10:
		await process_frame
	print("Summary skin checks ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)


func _check_competing_cards() -> void:
	ui._show_pokemon_summary(0)
	ui.pokemon_summary_tab_buttons.skins.pressed.emit()
	var first = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	first.rows["charizard-clone"].pressed.emit()
	first.action.pressed.emit()
	ui._show_pokemon_summary(3)
	ui.pokemon_summary_tab_buttons.skins.pressed.emit()
	var second = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	second.rows["charizard-clone"].pressed.emit()
	_check(second.action.disabled, "Second card can preview but cannot equip a reserved copy")
	_check(not second.session.equip(second.pokemon, "charizard-clone"), "One copy per test skin")
	_check(not second.session.equip(second.pokemon, "venusaur-clone"), "Species restriction")
	first.action.pressed.emit()
	_check(not second.action.disabled, "Removing a skin frees the copy on the other open card")
	second.action.pressed.emit()
	_check(first.selected == "" and second.selected == "charizard-clone", "Independent selection")
	ui._hide_pokemon_summary_popup("interactive:owned:1")
	ui._hide_pokemon_summary_popup("interactive:owned:4")
	ui._show_pokemon_summary(4)
	ui.pokemon_summary_tab_buttons.skins.pressed.emit()
	var empty = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	_check(empty.rows.size() == 1 and empty.action.disabled, "Unsupported species has only Original")
	ui._hide_pokemon_summary_popup()


func _check_card(slot: int, pokemon: Pokemon) -> void:
	var skin_id := pokemon.species + "-clone"
	print("Checking ", skin_id, " slot ", slot)
	var before := pokemon.to_battle_state_dict()
	var locale: String = ["nl", "pt_BR", "zh_CN", "en"][slot]
	root.get_node("LocalizationManager").set_locale(locale)
	ui._show_pokemon_summary(slot)
	var popup: PanelContainer = ui.pokemon_summary_popup
	var tabs: Dictionary = ui.pokemon_summary_tab_buttons
	for tick in 4:
		await process_frame
	var info_size := popup.size
	tabs.skins.pressed.emit()
	var tab = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	_check(tab.rows.size() == 2, "Original and one compatible skin")
	tab.rows[skin_id].pressed.emit()
	_check(tab.session.equipped(pokemon).is_empty(), "Selection does not equip")
	for frame in 5:
		await process_frame
	_check(popup.size == info_size, "Fixed card size in " + locale + str(popup.size))
	_check(tab.action.get_global_rect().end.y <= ui.pokemon_summary_content_panel.get_global_rect().end.y, "Visible button")
	_check(tab.walkers.get_child_count() == 4, "Four walking directions")
	_check(tab.rows[skin_id].get_global_rect().end.y <= tab.walkers.get_global_rect().position.y, "Visible rows")
	_check(tabs.skins.get_global_rect().end.x <= popup.get_global_rect().end.x, "Last tab fits")
	for button: Button in tab.rows.values():
		var font := button.get_theme_font("font")
		var ink := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size"))
		var status := button.get_node("Status") as Label
		_check(ink.x + 50 < status.size.x - status.get_minimum_size().x, "Choice fits")
	for cell in tab.walkers.get_children():
		var walk: AnimatedSprite2D = cell.get_child(0)
		var frame := walk.sprite_frames.get_frame_texture(walk.animation, 0) as AtlasTexture
		_check(walk.is_playing() and frame.atlas.resource_path.ends_with(skin_id + ".png"), "Clone follower")
	if models:
		var preview = ui.pokemon_summary_sprite.get_parent().get_node("SummaryModelPreview")
		await _wait_for_preview(preview)
		_check(not preview.skin_overrides.is_empty(), "Applied mask on " + skin_id)
		if preview.actor != null:
			preview.rotate_by(-55 if pokemon.species != "blastoise" else -270)
			var actor = preview.actor
			if not pokemon.shiny:
				preview.play_clip("idle")
				preview.set_zoom(2.0)
				var pose = actor.transform
				tab.rows[""].pressed.emit()
				_check(preview.skin_overrides.is_empty(), "Original restored")
				tab.rows[skin_id].pressed.emit()
				_check(preview.actor == actor and actor.transform == pose and preview.zoom_factor == 2.0, "Actor and zoom retained")
				preview.set_zoom(1.0)
	var output := OS.get_environment("SKIN_CAPTURE")
	if not output.is_empty():
		for tick in 10:
			await process_frame
		RenderingServer.force_draw()
		var area := root.get_final_transform() * popup.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, popup.size)
		var shot := root.get_texture().get_image().get_region(Rect2i(area.grow(3)))
		_check(shot.save_png(output.path_join(locale + ".png")) == OK, "Save preview")
	tabs.general.pressed.emit()
	_check(ui._summary_skin_id(pokemon) == "", "Leaving preview cancels selection")
	tabs.skins.pressed.emit()
	tab = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	tab.rows[skin_id].pressed.emit()
	tab.action.pressed.emit()
	tabs.general.pressed.emit()
	_check(ui._summary_skin_id(pokemon) == skin_id, "Equipped appearance survives tab switch")
	tabs.skins.pressed.emit()
	tab = ui.pokemon_summary_content_stack.get_node("SummarySkins")
	tab.action.pressed.emit()
	_check(tab.selected == "" and tab.session.equipped(pokemon).is_empty(), "Remove restores Original")
	_check(before == pokemon.to_battle_state_dict(), "Battle data unchanged")
	if models:
		var preview = ui.pokemon_summary_sprite.get_parent().get_node("SummaryModelPreview")
		await _wait_for_preview(preview)
		_check(preview.actor != null and preview.skin_overrides.is_empty(), "Original 3D appearance")
		_check(preview.requested_key.ends_with("@shiny") == pokemon.shiny, "Restored shiny identity")


func _wait_for_preview(preview: Control) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while preview.is_loading() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not preview.is_loading(), "Model loaded before timeout")
