extends Panel

const SYMBOL_SPACING := 52.0

@export var lit_frame: StyleBox

@onready var current: Sprite2D = %Current
@onready var incoming: Sprite2D = %Incoming

var stop_tween: Tween


func reset(symbol: int) -> void:
	if stop_tween != null:
		stop_tween.kill()
	remove_theme_stylebox_override("panel")
	current.frame = symbol
	current.position.y = 0.0
	current.show()
	incoming.hide()
	tooltip_text = ""


func scroll(symbol: int, next_symbol: int, offset: float) -> void:
	current.frame = symbol
	incoming.frame = next_symbol
	current.position.y = offset
	incoming.position.y = offset - SYMBOL_SPACING
	current.show()
	incoming.show()


func reveal(symbol: int, symbol_name: String) -> void:
	incoming.hide()
	current.frame = symbol
	current.position.y = -7.0
	current.show()
	tooltip_text = symbol_name
	stop_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	stop_tween.tween_property(current, "position:y", 0.0, 0.16)


func light_up() -> void:
	add_theme_stylebox_override("panel", lit_frame)
