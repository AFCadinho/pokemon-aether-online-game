extends WorldInteractable

const BOOK := preload("res://assets/items/icons/BRIARSBOOK.png")

@export var page_key := ""


func _ready() -> void:
	# Face either edge of the two-tile desk without adding another movement blocker.
	blocks_movement = false
	blocked_tile_footprint = Vector2i(1, 2)
	interaction_shape_size = Vector2(96, 160)
	super._ready()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = floori(position.y)
	StoryService.story_changed.connect(_refresh)
	_refresh()


func _refresh(_revision := 0) -> void:
	visible = StoryService.is_requirement_met("secrets_of_the_mansion", "", "started")
	set_process(visible)


func interact_with_player(_player: Node2D) -> void:
	if not visible:
		return
	var lines: Array[String] = [LocalizationManager.text(page_key)]
	if LocalizationManager.has_key(page_key + ".continued"):
		lines.append(LocalizationManager.text(page_key + ".continued"))
	await show_dialogue(lines, LocalizationManager.text("world.mansion.journal.title"))


func _draw() -> void:
	draw_set_transform(Vector2(0, 8))
	draw_texture_rect(BOOK, Rect2(-15, -15, 30, 30), false)
	draw_rect(Rect2(10, -20, 2, 10), Color("#ffce52"))
	draw_rect(Rect2(6, -16, 10, 2), Color("#ffce52"))
	draw_rect(Rect2(9, -17, 4, 4), Color.WHITE)
