extends SceneTree

const WebMaps := preload("res://scripts/services/web_asset_module_service.gd")
const Journal := preload("res://scripts/ui/quest_journal_view.gd")
const LOCAL := "sevii_local_network"
const NETWORK := "sevii_network_machine"
const VISITS := {
	"meet_bill": ["one_island_pokemon_network_center", "Bill"],
	"meet_celio": ["one_island_pokemon_network_center", "Celio"],
	"find_father": ["two_island_joyful_game_corner", "Father"],
	"rescue_lostelle": ["berry_forest", "Lostelle"],
	"reunite": ["two_island_joyful_game_corner", "Father"],
	"restore_link": ["one_island_pokemon_network_center", "Machine"],
	"collect_ruby": ["ruby_path_ruby_chamber", "Ruby"],
	"deliver_ruby": ["one_island_pokemon_network_center", "Celio"],
	"trace_signal": ["icefall_cave_back_chamber", "Technician"],
	"find_sapphire": ["dotted_hole_sapphire_chamber", "Scientist"],
	"recover_sapphire": ["rocket_warehouse", "Grunt"],
	"connect_islands": ["one_island_pokemon_network_center", "Machine"],
}

class GuardHook extends Node:
	var called := false
	func is_configured() -> bool:
		return true
	func try_handle_interaction(_host: Node, _player: Node, _trigger: String) -> Dictionary:
		called = true
		return {"success": true, "handled": true}

class Box extends Node:
	signal dialogue_finished
	var shown := false
	func start_dialogue(_lines: Array[String], _speaker: String, _portrait: Texture2D = null, _show := false) -> void:
		shown = true
		dialogue_finished.emit.call_deferred()

var failures := 0
var story: Node
var world: Node2D
var hosts := {}


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _load_hosts(id: String) -> void:
	var scene := (load(WebMaps.scene_for_map(id)) as PackedScene).instantiate()
	for container in ["NPCs", "Interactables"]:
		for host: Node in scene.get_node("Entities/" + container).get_children():
			if not host.name.begins_with("Sevii"):
				continue
			if container == "NPCs":
				host.preload_quest_markers = false
			hosts[host.name.trim_prefix("Sevii")] = host
			host.owner = null
			host.get_parent().remove_child(host)
			world.add_child(host)
	scene.free()


func _chapter(id: String, status: String, step := "") -> Dictionary:
	var steps := []
	if not step.is_empty():
		steps.append({"stepId": step, "status": "active"})
	if step in ["reunite", "restore_link"] or (id == LOCAL and status == "completed"):
		steps.append({"stepId": "rescue_lostelle", "status": "completed"})
	return {"questId": id, "questType": "side", "status": status, "steps": steps}


func _run() -> void:
	story = root.get_node("StoryService")
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	var dialogue := Node.new()
	dialogue.name = "DialogueBox"
	world.add_child(dialogue)
	var box := Box.new()
	box.name = "Box"
	dialogue.add_child(box)
	var main := {"questId": "challenge_cinnabar_gym", "status": "completed"}
	_load_hosts("kanto_cinnabar_island")
	_check(not hosts.Guide.visible, "The guide must wait for Blaine")
	var network := false
	for step: String in VISITS:
		var visit: Array = VISITS[step]
		if not hosts.has(visit[1]):
			_load_hosts("sevii_" + visit[0])
		network = network or step == "collect_ruby"
		var chapters := [main, _chapter(LOCAL, "completed"), _chapter(NETWORK, "active", step)] if network else [main, _chapter(LOCAL, "active", step)]
		story.apply_story({"quests": chapters})
		var host: Node = hosts[visit[1]]
		var hook := host.get_node("StoryHook")
		_check(host.visible and hook.is_configured(), step + " is reachable")
		_check(hook.interaction_id == "sevii_" + step and hook.sync_position_before_interaction, step + " server binding")
		_check(hook.entity_id == "sevii_" + str(visit[1]).to_lower(), step + " entity")
		if hosts.has("Home"):
			_check(hosts.Home.visible == (network or step in ["reunite", "restore_link"]), step + " Lostelle at home")
		if hosts.has("Lostelle"):
			_check(hosts.Lostelle.visible == (step == "rescue_lostelle"), step + " Lostelle in forest")
		if hosts.has("Ruby"):
			_check(hosts.Ruby.visible == (step == "collect_ruby"), step + " Ruby collected")
	_check(hosts.Guide.visible, "Bill remains available after the first chapter")
	hosts.Guide.interact_with_player(null)
	var prompt := hosts.Guide.get_child(-1).get_child(0) as AetherConfirmationDialog
	prompt._cancel()
	_check(not hosts.Guide._depart, "Cancel boarding and stay on Cinnabar")
	hosts.Guide.interact_with_player(null)
	prompt = hosts.Guide.get_child(-1).get_child(0) as AetherConfirmationDialog
	prompt._confirm()
	_check(hosts.Guide._depart, "Accept boarding after postponing the journey")
	var guard: Node = hosts.Grunt
	guard.get_node("StoryHook").free()
	var mock := GuardHook.new()
	guard.add_child(mock)
	for code in ["37", "73"]:
		guard._run_story_or_legacy_interaction(null, "interact")
		prompt = guard.get_child(-1).get_child(0) as AetherConfirmationDialog
		var choices := prompt.custom_content.get_child(0) as OptionButton
		for i in choices.item_count:
			if choices.get_item_text(i) == code:
				choices.select(i)
		prompt._confirm()
		await process_frame
		_check(mock.called == (code == "73") and box.shown, code + " cargo check")
	var one := (load(WebMaps.scene_for_map("sevii_one_island")) as PackedScene).instantiate()
	for count in [1, 3, 7, 9]:
		var quests := []
		if count >= 3:
			quests.append(_chapter(LOCAL, "completed" if count >= 7 else "active"))
		if count >= 7:
			quests.append(_chapter(NETWORK, "completed" if count == 9 else "active"))
		story.apply_story({"quests": quests})
		var available := 0
		for exit: Node in one.get_node("Exits").get_children():
			if exit.has_method("is_route_available") and exit.is_route_available():
				available += 1
		_check(available == count, "Expected %d unlocked destinations" % count)
	one.free()
	var journal := Journal.new()
	journal.selected_filter = "sevii"
	_check(journal._entry_matches_filter(_chapter(LOCAL, "completed")), "Sevii history")
	_check(journal._entry_matches_filter(_chapter(NETWORK, "active")), "Sevii active")
	_check(not journal._entry_matches_filter(main), "Kanto has its own filter")
	journal.free()
	world.free()
	if not failures:
		print("PASS Sevii chapters, NPCs, devices, boarding, password, ferry unlocks and journal")
	quit(int(failures > 0))
