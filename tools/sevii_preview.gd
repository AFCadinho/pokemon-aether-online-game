extends Node2D
## F6 atlas. Loads the actual overworld scenes, without moving a saved player.

const MapBorder := preload("res://scripts/world/outdoor_map_mask.gd")
const Maps := preload("res://scripts/services/web_asset_module_service.gd").SEVII_MAP_SCENES

@onready var selector: OptionButton = $UI/Header/Row/Map
@onready var links: MenuButton = $UI/Header/Row/Links
var room: Node2D
var map_size := Vector2.ZERO
var indices := {}
var history: Array[int] = []


func _ready() -> void:
	for id: String in Maps:
		var path: String = Maps[id]
		indices[path] = selector.item_count
		var title := id.trim_prefix("sevii_").capitalize().replace("Pokemon", "Pokémon")
		selector.add_item("%03d   %s" % [selector.item_count + 1, title])
	selector.item_selected.connect(_visit)
	links.get_popup().id_pressed.connect(_follow_exit)
	$UI/Header/Row/Back.pressed.connect(_back)
	get_viewport().size_changed.connect(_fit_map)
	_show_map(0)


func _visit(index: int) -> void:
	history.append(indices[room.scene_file_path])
	_show_map(posmod(index, Maps.size()))


func _back() -> void:
	if not history.is_empty():
		_show_map(history.pop_back())


func _follow_exit(id: int) -> void:
	var exit_node := room.get_node("Exits").get_child(id)
	_visit(indices[exit_node.target_scene_path])


func _show_map(index: int) -> void:
	var path: String = Maps.values()[index]
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Missing scene: " + path)
		return
	if is_instance_valid(room):
		room.queue_free()
	room = scene.instantiate()
	add_child(room)
	selector.select(index)
	selector.set_item_text(index, "%03d   %s" % [index + 1, room.map_display_name])
	$UI/Header/Row/Back.disabled = history.is_empty()
	var popup := links.get_popup()
	popup.clear()
	for exit_node in room.get_node("Exits").get_children():
		var label: String = exit_node.name.capitalize()
		if exit_node.transition_id.contains("__ferry_to_"):
			label = "Ferry   ·   " + exit_node.destination_label
		popup.add_item(label, exit_node.get_index())
	links.disabled = popup.item_count == 0
	links.text = "Exits  (%d)" % popup.item_count
	var info: Dictionary = room.get_node("Visual").get_meta("tiled_visual_map")
	map_size = Vector2(info.width * info.tile_width, info.height * info.tile_height)
	MapBorder.apply(room, Rect2(room.global_position, map_size))
	_fit_map()


func _fit_map() -> void:
	if map_size == Vector2.ZERO:
		return
	var view := get_viewport_rect().size
	var header: float = $UI/Header.size.y
	var factor := maxf(0.01, minf(view.x / map_size.x, (view.y - header) / map_size.y))
	$Camera2D.zoom = Vector2.ONE * factor
	$Camera2D.position = map_size / 2.0 - Vector2(0, header * 0.5 / factor)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT:
				_visit(selector.selected - 1)
			KEY_RIGHT:
				_visit(selector.selected + 1)
			KEY_BACKSPACE:
				_back()
			KEY_ESCAPE:
				get_tree().quit()
