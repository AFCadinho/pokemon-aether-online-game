extends SceneTree

var failed := false

class WorldStub extends Node:
	var offers: Array = []
	var purchases := []
	var pending := ""

	func sync_player_position_for_world_action() -> Dictionary:
		return {"success": true}

	func load_market(_id: String) -> Dictionary:
		return {"success": true, "market": {"items": offers}}

	func pending_prize_item(_market: String) -> String:
		return pending

	func purchase_item(market: String, box: String, quantity: int) -> Dictionary:
		purchases.append([market, box, quantity])
		return {"success": true, "purchase": {"itemId": box}, "inventory": [
			{"itemId": box, "quantity": 1, "useAction": "open_pokemon_prize_box"}]}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var lab = load("res://scenes/overworld/kanto/towns/cinnabar_island/cinnabar_lab.tscn").instantiate()
	var npc = lab.get_node("Entities/NPCs/DrNova")
	_check(npc.get_script().resource_path.ends_with("/fossil_researcher.gd"), "Researcher script")
	_check(npc.npc_id == "kanto_cinnabar_lab_dr_nova" and npc.position == Vector2(1872, 464), "Server location")
	var stub := WorldStub.new()
	root.add_child(stub)
	stub.add_to_group("world")
	npc.set_script(load("res://tests/fixtures/fossil_researcher_probe.gd"))
	npc.display_name = "Dr. Nova"
	npc.market_stub = stub
	for actor in lab.get_node("Entities/Pokemon").get_children():
		root.get_node("OverworldPokemonMetadataService").overworld_pokemon_metadata_cache[actor.overworld_pokemon_id] = {"success": true, "metadata": {}}
	root.add_child(lab)
	npc.set_process(false)
	root.get_node("LocalizationManager").set_locale("en")
	await npc.interact_with_player(null)
	_check(npc.last_dialogue == "default" and stub.purchases.is_empty(), "Explain fossils on empty inventory")

	var recipes := {
		"omanyte": ["helix-fossil"], "kabuto": ["dome-fossil"], "aerodactyl": ["old-amber"],
		"lileep": ["root-fossil"], "anorith": ["claw-fossil"], "cranidos": ["skull-fossil"],
		"shieldon": ["armor-fossil"], "tirtouga": ["cover-fossil"], "archen": ["plume-fossil"],
		"tyrunt": ["jaw-fossil"], "amaura": ["sail-fossil"],
		"dracozolt": ["fossilized-bird", "fossilized-drake"],
		"arctozolt": ["fossilized-bird", "fossilized-dino"],
		"dracovish": ["fossilized-fish", "fossilized-drake"],
		"arctovish": ["fossilized-fish", "fossilized-dino"],
	}
	var items = root.get_node("ItemLocalization")
	for species: String in recipes:
		var box := species + "-box"
		var costs := []
		for fossil: String in recipes[species]:
			costs.append({"currency": fossil, "amount": 1})
		stub.offers.append({"itemId": box, "name": box, "costs": costs})
		for locale in ["en", "nl", "pt_BR", "zh_CN"]:
			for fossil: String in recipes[species]:
				var hint: String = items.short_description(fossil, "", locale)
				_check("Nova" in hint or "诺瓦" in hint, fossil + " lab hint " + locale)
			_check(not items.display_name(box, "", locale).is_empty(), box + " name " + locale)
			_check("30" in items.short_description(box, "", locale), box + " level " + locale)
	_resolve.call_deferred(npc, -1)
	await npc.interact_with_player(null)
	_check(stub.purchases.is_empty(), "Cancel keeps the fossil")
	await process_frame
	_resolve.call_deferred(npc, 1)
	await npc.interact_with_player(null)
	_check(stub.purchases == [["cinnabar_fossil_revival", "kabuto-box", 1]], "Submit only the selected fossil")
	_check("Kabuto" in npc.last_dialogue, "Name the received box")
	var inventory = root.get_node("InventoryService")
	_check(inventory.cached_inventory_items[0].useAction == "open_pokemon_prize_box", "Bag updates immediately")
	await process_frame
	_resolve.call_deferred(npc, recipes.keys().find("dracovish"))
	await npc.interact_with_player(null)
	_check(stub.purchases.back() == ["cinnabar_fossil_revival", "dracovish-box", 1], "Select a Galar combination")
	stub.offers.clear()
	stub.pending = "aerodactyl-box"
	await npc.interact_with_player(null)
	_check(stub.purchases.back()[1] == "aerodactyl-box", "Recover last confirmed exchange")
	for sound in root.get_node("SfxManager").get_children():
		if sound is AudioStreamPlayer:
			sound.stop()
			sound.queue_free()
	await process_frame
	await process_frame
	lab.free()
	stub.free()
	print("FOSSIL_REVIVAL ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _resolve(npc: Node, index: int) -> void:
	var dialog = npc.get_child(-1).get_child(0)
	var row: Node = dialog.custom_content.get_child(0)
	var select: OptionButton = row.get_child(0)
	var ingredients: Node = dialog.custom_content.get_child(1)
	_check(select.item_count == 15 and "Omanyte" in select.get_item_text(0), "All choices shown")
	_check(row.get_child(1).texture != null and ingredients.get_child(0).texture != null, "Preview and fossil icons")
	_check(ingredients.get_child_count() == 2 and "Helix" in ingredients.get_child(1).text, "Single fossil cost")
	if index < 0:
		dialog.cancel_button.pressed.emit()
	else:
		select.select(index)
		select.item_selected.emit(index)
		var offer: Dictionary = npc.market_stub.offers[index]
		_check(ingredients.get_child_count() == offer.costs.size() * 3 - 1, "All required items shown")
		for i in range(offer.costs.size()):
			var fossil: String = offer.costs[i].currency
			_check(ingredients.get_child(3 * i).texture != null, "Icon for " + fossil)
			_check(ingredients.get_child(3 * i + 1).text == root.get_node("ItemLocalization").display_name(fossil), "Name for " + fossil)
		dialog.confirm_button.pressed.emit()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
