extends Panel

const SYMBOL_SPACING := 42.0
const SYMBOL_DISPLAY_HEIGHT := 41.0

@export var lit_frame: StyleBox
@export_range(1, 4) var symbol_step := 1

@onready var strip: Node2D = %Strip
@onready var current: Sprite2D = %Current
@onready var frames: Array[Node] = strip.get_children()

var stop_tween: Tween


func fit_symbols(output_scale: float) -> void:
	var source_height := current.texture.get_height()
	var ideal_scale := SYMBOL_DISPLAY_HEIGHT / source_height
	var whole_pixels := floorf(ideal_scale * output_scale)
	# Keep each source pixel the same size whenever a full output pixel fits.
	var symbol_scale := whole_pixels / output_scale if whole_pixels >= 1.0 else ideal_scale
	for frame in frames:
		(frame as Sprite2D).scale = Vector2.ONE * symbol_scale


func reset(symbol: int) -> void:
	if stop_tween != null:
		stop_tween.kill()
	remove_theme_stylebox_override("panel")
	_set_symbols(symbol, 0.0)
	tooltip_text = ""


func scroll(cell: int, offset: float) -> void:
	_set_symbols(posmod(cell * symbol_step, current.hframes), offset)


func reveal(symbol: int, symbol_name: String) -> void:
	_set_symbols(symbol, -7.0)
	tooltip_text = symbol_name
	stop_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	stop_tween.tween_property(strip, "position:y", 0.0, 0.16)


func light_up() -> void:
	add_theme_stylebox_override("panel", lit_frame)


func _set_symbols(center_symbol: int, offset: float) -> void:
	strip.position.y = offset
	for node in frames:
		var frame := node as Sprite2D
		var row := roundi(frame.position.y / SYMBOL_SPACING)
		frame.frame = posmod(center_symbol - row * symbol_step, frame.hframes)
