extends SceneTree

const ROUTE := "res://scenes/overworld/kanto/routes/kanto_route_7.tscn"
const GATE := "res://scenes/overworld/kanto/transition_buildings/route_7_saffron_gate.tscn"
const CITY := "res://scenes/overworld/kanto/towns/saffron_city/saffron_city.tscn"
const TEMPLATE := "res://scenes/overworld/kanto/reusable_interiors/horizontal_transition_building_template.tscn"
const FUCHSIA_GYM := "res://scenes/overworld/kanto/towns/fuchsia_city/fuchsia_gym.tscn"
const CELADON_CONDOMINIUMS := "res://scenes/overworld/kanto/towns/celadon_city/celadon_condominiums_1f.tscn"
const SAFFRON_QUEST := "travel_to_saffron_from_celadon"
var failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var maps := {}
	for path in [ROUTE, GATE, CITY, TEMPLATE, FUCHSIA_GYM, CELADON_CONDOMINIUMS]:
		maps[path] = (load(path) as PackedScene).instantiate()
	var gate: Node = maps[GATE]
	_check(gate.lighting_profile == "indoor" and gate.weather_profile == "disabled", "gate uses indoor lighting and weather")
	_check(gate.get_node("Visuals").scene_file_path == maps[TEMPLATE].get_node("Visuals").scene_file_path, "gate reuses the approved horizontal interior")
	var guard: Node = gate.get_node("Entities/NPCs/GateNPC")
	_check(guard.guard_role == "transition_guard" and guard.guarded_transition_id == "kanto_route_7_saffron_gate__to_saffron_city", "guard controls the Saffron entry")
	_check(not guard.requires_party_pokemon and guard.movement_behavior == "idle", "guard uses Saffron access rules and stays at the counter")
	_check(not guard.separate_passage_dialogue, "talking to the west guard can hand over the tea")
	var request_hook: Node = guard.get_node_or_null("TeaRequestStoryHook")
	_check(request_hook != null and request_hook.interaction_id == "kanto_route_7_saffron_tea_request",
		"the west guard has a story interaction to ask for tea")
	var story := root.get_node("StoryService")
	for step_id in ["ask_west_guard", "give_tea"]:
		story.call("apply_story", {"quests": [{
			"questId": SAFFRON_QUEST,
			"status": "active",
			"steps": [{"stepId": step_id, "status": "active"}],
		}]})
		var expected_hook := request_hook if step_id == "ask_west_guard" else guard.get_node("SaffronStoryHook")
		_check(guard.call("_find_story_hook") == expected_hook, "guard chooses the correct dialogue for " + step_id)
	story.call("reset_story")
	var story_actors := [
		[FUCHSIA_GYM, "GymLeaderKoga", "kanto_fuchsia_city_gym_koga", "kanto_fuchsia_koga_dojo_referral"],
		[CELADON_CONDOMINIUMS, "TeaHost", "kanto_celadon_condominiums_tea_host", "kanto_celadon_tea_for_the_guard"],
		[GATE, "GateNPC", "kanto_route_7_saffron_gate_attendant", "kanto_route_7_saffron_tea_handover"],
	]
	for actor in story_actors:
		var npc: Node = maps[actor[0]].get_node_or_null("Entities/NPCs/" + actor[1])
		var hook: Node = npc.get_node_or_null("SaffronStoryHook") if npc != null else null
		_check(npc != null and npc.npc_id == actor[2] and hook != null and hook.interaction_id == actor[3],
			"scene binds Saffron quest interaction " + actor[3])
	guard.transition_access_resolved = true
	guard.transition_access = {"allowed": false}
	_check(not guard.call("is_gate_open"), "denied Saffron access keeps the guard closed")
	guard.transition_access = {"allowed": true}
	_check(guard.call("is_gate_open"), "allowed Saffron access opens the guard")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
	var legs := [
		[ROUTE, "ToSaffronGate", GATE, "FromWest", "right"],
		[GATE, "ToEast", CITY, "FromRoute7", "right"],
		[CITY, "ToRoute7Gate", GATE, "FromEast", "left"],
		[GATE, "ToWest", ROUTE, "FromSaffronGate", "left"]]
	for leg in legs:
		var source: Node = maps[leg[0]]
		var destination: Node = maps[leg[2]]
		var exit: Node = source.get_node("Exits/" + leg[1])
		_check(exit.target_scene_path == leg[2] and exit.target_spawn_name == leg[3] and exit.transition_facing_direction == leg[4], "destination and facing for " + exit.transition_id)
		_check(exit.is_connected("body_entered", Callable(exit, "_on_body_entered")), "trigger connected for " + exit.transition_id)
		var spawn: Vector2 = destination.get_node("Spawns/" + leg[3]).position
		for target_exit in destination.get_node("Exits").get_children():
			for offset in [Vector2.ZERO, Vector2(0,-16), Vector2(8,0), Vector2(-8,0)]:
				_check(not target_exit.contains_world_position(spawn + offset), "arrival avoids immediate return for " + leg[3])
		var record: Dictionary = catalog.transitions.get(exit.transition_id, {})
		_check(record.get("sourceMapId") == source.map_id and record.get("destinationAreaId") == destination.map_id, "server catalog matches " + exit.transition_id)
		_check(record.get("destination", {}).get("position", {}) == {"x":spawn.x,"y":spawn.y}, "server and scene agree on arrival position")
	_check(gate.get_node("FloorVisibilityMask").floor_regions[&"ground_floor"].has_point(gate.get_node("Spawns/FromWest").position), "west arrival is visible")
	_check(gate.get_node("FloorVisibilityMask").floor_regions[&"ground_floor"].has_point(gate.get_node("Spawns/FromEast").position), "east arrival is visible")
	var loader = load("res://scripts/services/web_asset_module_service.gd")
	_check(loader.module_for_scene(GATE) == loader.EXTENDED_MODULE_NAME, "browser loads the gate from the extended module")
	await _check_guard_marker(gate, guard, story)
	for map: Node in maps.values():
		map.free()
	print("ROUTE7_SAFFRON_GATE ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _check_guard_marker(gate: Node, guard: Node, story: Node) -> void:
	var metadata := root.get_node("NpcMetadataService")
	var cache_key: String = metadata.call("_get_cache_key", metadata.call("_get_http_locale"), guard.npc_id)
	metadata.npc_metadata_cache[cache_key] = {"success": true, "metadata": {
		"questMarkers": [
			{"questId": SAFFRON_QUEST, "stepId": "ask_west_guard", "statuses": ["active"]},
			{"questId": SAFFRON_QUEST, "stepId": "give_tea", "statuses": ["active"]},
		],
	}}
	# Admission is tested above. Exercise marker preloading without a live server.
	guard.guarded_transition_id = ""
	root.add_child(gate)
	await process_frame
	var marker := guard.get_node_or_null("QuestMarker") as Control
	_check(marker != null, "west guard preloads quest markers")
	if marker == null:
		return
	_check(not marker.visible, "west guard stays unmarked before the referral")
	for step_id in ["ask_west_guard", "collect_tea", "give_tea", "enter_saffron"]:
		story.call("apply_story", {"quests": [{
			"questId": SAFFRON_QUEST,
			"questType": "main",
			"status": "active",
			"steps": [{"stepId": step_id, "status": "active"}],
		}]})
		_check(marker.visible == (step_id in ["ask_west_guard", "give_tea"]),
			"west guard shows the marker only for his conversations: " + step_id)
	story.call("reset_story")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
