extends Node2D
## F6 preview of the imported artwork, independent of world access and game state.

const MAPS := {
	"Reception Gate": "pokemon_league_reception_gate",
	"Victory Road 1F": "victory_road_1f",
	"Victory Road 2F": "victory_road_2f",
	"Victory Road 3F": "victory_road_3f",
	"Indigo Plateau": "indigo_plateau",
	"Kanto League Hall": "indigo_plateau_kanto_league_hall",
	"Johto League Hall": "indigo_plateau_johto_league_hall",
	"Lorelei": "indigo_plateau_lorelei",
	"Bruno": "indigo_plateau_bruno",
	"Agatha": "indigo_plateau_agatha",
	"Lance": "indigo_plateau_lance",
	"Champion": "indigo_plateau_champion",
	"Hall of Fame": "indigo_plateau_hall_of_fame",
}
const HALL := "res://scenes/world/indigo_plateau/hall_of_fame.tscn"

var index := 0
var room: Node2D
var map_size: Vector2


func _ready() -> void:
	_show_map(0)
	get_viewport().size_changed.connect(_fit_map)


func _show_map(next: int) -> void:
	index = posmod(next, MAPS.size())
	var title: String = MAPS.keys()[index]
	var key: String = MAPS[title]
	var hall := key == "indigo_plateau_hall_of_fame"
	var path := HALL if hall else "res://generated/tiled_visuals/%s/%s.visual.tscn" % [key, key]
	if room:
		room.queue_free()
	room = (load(path) as PackedScene).instantiate()
	add_child(room)
	var visual: Node2D = room.get_node("Visual") if hall else room
	var info: Dictionary = visual.get_meta("tiled_visual_map")
	map_size = Vector2(info.width * info.tile_width, info.height * info.tile_height)
	_fit_map()
	$UI/Title.text = "%02d / %02d    %s" % [index + 1, MAPS.size(), title]
	$UI/Controls.text = "← / →   Change map     Esc   Close"
	if hall:
		$UI/Controls.text += "     Space   Register team"


func _fit_map() -> void:
	var view := get_viewport_rect().size
	var header: float = $UI/Header.size.y
	var scale_factor := minf(view.x / map_size.x, (view.y - header) / map_size.y)
	$Camera2D.zoom = Vector2.ONE * scale_factor
	$Camera2D.position = map_size / 2.0 - Vector2(0, header * 0.5 / scale_factor)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_LEFT:
				_show_map(index - 1)
			KEY_RIGHT, KEY_TAB:
				_show_map(index + 1)
			KEY_SPACE:
				if room.has_node("HallStation"):
					room.get_node("HallStation").play_registration(6)
			KEY_ESCAPE:
				get_tree().quit()
