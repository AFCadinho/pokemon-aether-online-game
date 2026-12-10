extends SceneTree

var failed := false

func _init() -> void:
    _run.call_deferred()

func _run() -> void:
    var paths: Array[String] = ["res://scenes/overworld/kanto/transition_buildings/safari_zone_gate.tscn"]
    for i in range(1, 5):
        paths.append("res://scenes/overworld/kanto/safari_zone/safari_%d.tscn" % i)
    var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/world_access_catalog.json"))
    var loader = load("res://scripts/services/web_asset_module_service.gd")
    for path in paths:
        var map := (load(path) as PackedScene).instantiate()
        root.add_child(map)
        _check(loader.scene_for_map(map.map_id) == path, "browser map lookup")
        _check(map.get_node_or_null("Visuals") != null, "visual scene attached")
        if path.contains("/safari_zone/"):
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
            _check(not map.get_node("Entities/NPCs/GateNPC").passage_closed, "Safari passage opens")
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
            var entry: Dictionary = catalog.transitions[exit_node.transition_id]
            _check(entry.sourceMapId == map.map_id and entry.destinationAreaId == target.map_id, "catalog matches endpoints")
            target.free()
        map.free()
    print("SAFARI_ZONE_GATE ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)

func _check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)
