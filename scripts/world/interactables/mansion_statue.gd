extends WorldInteractable

const Wing := preload("res://assets/guild_base/furniture/icons/statue_right.png")
const Seal := preload("res://scripts/world/interactables/mansion_seal.gd")

var _read_page := false

@onready var mansion: Node = get_node("../../..")


func _ready() -> void:
	super._ready()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = floori(position.y)
	mansion.gates_changed.connect(_refresh)


func _refresh(_moon_open: bool, _animate: bool) -> void:
	queue_redraw()


func interact_with_player(_player: Node2D) -> void:
	mansion.toggle_statue()
	SfxManager.play("sliding_door")
	var key := "world.mansion.moon" if GameState.mansion_moon_open else "world.mansion.sun"
	var lines: Array[String] = [LocalizationManager.text(key)]
	# A page tucked under the switch should not interrupt repeat puzzle moves.
	if not _read_page and StoryService.is_requirement_met("secrets_of_the_mansion", "", "started"):
		var page_key := "world.mansion.journal." + interactable_id
		if LocalizationManager.has_key(page_key):
			lines.append(LocalizationManager.text("world.mansion.journal.found"))
			lines.append(LocalizationManager.text(page_key))
			if LocalizationManager.has_key(page_key + ".continued"):
				lines.append(LocalizationManager.text(page_key + ".continued"))
			_read_page = true
	await show_dialogue(lines, LocalizationManager.text("world.mansion.statue"))


func _draw() -> void:
	draw_rect(Rect2(-16, 8, 32, 8), Color(0.13, 0.08, 0.11, 0.35))
	draw_texture_rect(Wing, Rect2(-24, -36, 48, 48), false)
	draw_rect(Rect2(-14, 9, 28, 5), Color("514137"))
	draw_rect(Rect2(-13, 9, 26, 3), Color("c29c65"))
	Seal.draw(self, Vector2(0, 3), GameState.mansion_moon_open)
