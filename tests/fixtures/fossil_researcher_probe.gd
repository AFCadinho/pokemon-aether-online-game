extends "res://scripts/world/npcs/fossil_researcher.gd"

var last_dialogue := ""
var market_stub: Node


func _market_service() -> Node:
	return market_stub


func show_dialogue(lines: Array[String] = [], _speaker := "") -> bool:
	last_dialogue = " ".join(lines) if not lines.is_empty() else "default"
	return true
