@tool
extends DialogueNPC

## Empty for the attendant. The two contestants use the exhibition's team sides.
@export var team_side := ""

@onready var exhibition := get_node_or_null("../../Exhibition")
var resting_direction := Vector2.DOWN


func _ready() -> void:
	resting_direction = facing_direction
	super._ready()


func _get_npc_metadata_id() -> String:
	# The scene defines these NPCs, and the exhibition API supplies their round data.
	return ""


func _prefetches_dialogue_metadata_on_approach() -> bool:
	return false


func _can_start_manual_interaction() -> bool:
	return _can_talk() and super._can_start_manual_interaction()


func _can_talk() -> bool:
	return team_side.is_empty() or (exhibition != null and exhibition.contestants_can_talk())


func interact_with_player(_player: Node2D) -> void:
	if not _can_talk():
		return
	var overlay := get_tree().get_first_node_in_group("ui_overlay")
	if overlay != null:
		await overlay.call("open_celadon_exhibition_board", team_side)
	_set_idle_frame(resting_direction)
