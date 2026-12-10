extends SceneTree

var failed := false

func _init() -> void:
    _run.call_deferred()

func _run() -> void:
    var paths: Array[String] = ["res://scenes/overworld/kanto/transition_buildings/safari_zone_gate.tscn"]
    var house_paths: Array[String] = []
    for i in range(1, 5):
        paths.append("res://scenes/overworld/kanto/safari_zone/safari_%d.tscn" % i)
        var house_kind := "secret" if i == 4 else "rest"
        house_paths.append("res://scenes/overworld/kanto/safari_zone/safari_%d_%s_house.tscn" % [i, house_kind])
    var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
    var loader = load("res://scripts/services/web_asset_module_service.gd")
    var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
    player.set_script(load("res://tests/support/fuchsia_movement_probe.gd"))
    for path in paths + house_paths:
        var map := (load(path) as PackedScene).instantiate()
        root.add_child(map)
        _check(loader.scene_for_map(map.map_id) == path, "browser map lookup")
        _check(map.get_node_or_null("Visuals") != null, "visual scene attached")
        if path in house_paths:
            var zone_path := paths[house_paths.find(path) + 1]
            var return_exit: Area2D = map.get_node("Exits/ToSafariZone")
            _check(return_exit.target_scene_path == zone_path, "house returns to its own Safari zone")
            _check(return_exit.transition_facing_direction == "down", "house return faces away from the door")
            _check(map.lighting_profile == "indoor" and map.weather_profile == "disabled", "house uses indoor lighting and weather")
            _check(loader.module_for_scene(path) == "kanto-extended-maps", "house loads from the extended browser module")
        elif path.contains("/safari_zone/"):
            var house_exit: Area2D = map.get_node("Exits/ToHouse")
            _check(house_exit.target_scene_path == house_paths[paths.find(path) - 1], "Safari doorway leads to its own house")
            _check(house_exit.transition_facing_direction == "up", "house arrival faces into the room")
            _check(map.get_wild_encounter_area_id() == map.map_id, "Safari map uses its own encounter table")
            _check(map.get_node("Entities/NPCs").get_child_count() >= 2, "Safari map has dialogue NPCs")
            _check(map.get_node("Entities/Pokemon").get_child_count() >= 3, "Safari map has overworld Pokémon")
            var default_spawn: Marker2D = map.get_node("Spawns/DefaultSpawn")
            var collision: TileMapLayer = map.get_node("Tiles/Collision")
            _check(map.get_safe_restored_player_position(collision.global_position) == default_spawn.global_position, "legacy origin restores at the default spawn")
            var saved_position := default_spawn.global_position + Vector2(32, 0)
            _check(map.get_safe_restored_player_position(saved_position) == saved_position, "ordinary saved positions are preserved")
            var validator := preload("res://addons/tiled_tmx_importer/importer/tmx_atlas_layout_validator.gd").new()
            var tileset_path := "res://generated/tiled_visuals/%s/%s.visual.tileset.tres" % [map.map_id, map.map_id]
            _check(validator.validate(map.get_node("Visuals"), tileset_path).is_empty(), "compact atlas is valid")
            _check(map.get_node("Visuals/ObjectsTop").z_index > map.get_node("Entities").z_index, "tree crowns draw over players")
            var grass := map.get_node_or_null("Visuals/Grass") as TileMapLayer
            _check(grass != null and grass.get_meta("tiled_name", "") == "Grass" and not grass.get_used_cells().is_empty(), "tall grass has a dedicated depth-sorted visual layer")
        if path.contains("safari_zone_gate"):
            var guard := map.get_node("Entities/NPCs/GateNPC")
            var entry: Area2D = map.get_node("Exits/ToNorth")
            _check(entry.automatic_transition, "pass holders can walk directly through the entrance")
            _check(guard.handles_world_transition(entry.transition_id), "Safari guard handles admission for the north entrance")
            current_scene = map
            var weekly_and_hourly: Array[String] = ["safari-ticket-hour", "safari-ticket-week"]
            _answer_ticket_dialog.call_deferred(map, weekly_and_hourly, 1)
            _check(await guard._choose_ticket(weekly_and_hourly) == "safari-ticket-week", "confirmation returns the selected owned ticket")
            await process_frame
            var daily_only: Array[String] = ["safari-ticket-day"]
            _answer_ticket_dialog.call_deferred(map, daily_only, -1)
            _check(await guard._choose_ticket(daily_only) == "", "canceling single-ticket confirmation returns no ticket")
            await process_frame
            current_scene = null
            var seller := map.get_node_or_null("Entities/NPCs/SafariTicketVendor")
            _check(seller != null, "Safari gate has a market attendant for tickets")
            if seller != null:
                _check(seller.npc_definition_id == "kanto_fuchsia_safari_ticket_vendor", "seller uses the Safari NPC definition")
                _check(seller.market_id == "safari_ticket_shop" and seller.market_mode == "player_buys", "seller opens the Safari ticket shop")
        for exit_node in map.get_node("Exits").get_children():
            if not exit_node is Area2D:
                continue
            var target := (load(exit_node.target_scene_path) as PackedScene).instantiate()
            var arrival: Marker2D = target.get_node("Spawns/" + exit_node.target_spawn_name)
            _check(exit_node.monitoring and not exit_node.get_node("CollisionShape2D").disabled, "transition enabled")
            _check(exit_node.is_connected("body_entered", Callable(exit_node, "_on_body_entered")), "transition signal")
            for return_exit in target.get_node("Exits").get_children():
                if return_exit is Area2D:
                    _check(not return_exit.contains_world_position(arrival.position), "arrival avoids return trigger")
                    if return_exit.name in [&"ToHouse", &"ToSafariZone"]:
                        _check(not player.overlaps_exit_at(return_exit, arrival.position), "player body clears the return doorway")
            var entry: Dictionary = catalog.transitions[exit_node.transition_id]
            _check(entry.sourceMapId == map.map_id and entry.destinationAreaId == target.map_id, "catalog matches endpoints")
            _check(entry.destination.position == {"x": arrival.position.x, "y": arrival.position.y}, "%s catalog arrival %s matches scene marker %s" % [exit_node.transition_id, entry.destination.position, arrival.position])
            target.free()
        map.free()
    player.free()
    print("SAFARI_ZONE_GATE ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)

func _answer_ticket_dialog(map: Node, ticket_ids: Array[String], selected: int) -> void:
    var dialog := map.get_child(-1).get_child(0)
    var options := dialog.find_children("*", "OptionButton", true, false)
    var item_localization := root.get_node("ItemLocalization")
    if ticket_ids.size() > 1:
        _check(options.size() == 1, "multiple owned ticket types use a selector")
        if not options.is_empty():
            var menu := options[0] as OptionButton
            _check(menu.item_count == ticket_ids.size(), "selector only shows owned ticket types")
            for index in range(ticket_ids.size()):
                _check(menu.get_item_text(index) == item_localization.display_name(ticket_ids[index]), "selector shows the localized ticket name")
            menu.select(selected)
    else:
        _check(options.is_empty(), "a single ticket uses a direct confirmation")
    if selected < 0:
        dialog.emit_signal("canceled")
    else:
        dialog.emit_signal("confirmed")

func _check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)
