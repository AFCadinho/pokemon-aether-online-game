extends "res://scripts/world/npcs/league_official.gd"

var reason := "LEAGUE_BADGES_REQUIRED"
var badge_region := "kanto"
var prompts := 0
var accept := false
var lines_shown := 0


func _refresh_transition_access(_force_refresh := false) -> Dictionary:
	transition_access = {"allowed": false, "reasonCode": reason}
	return {"success": true, "access": transition_access}


func _confirm_passage(_prompt: String, _accept: String, _decline: String) -> bool:
	prompts += 1
	return accept


func show_dialogue(lines: Array[String] = [], _speaker_name_override := "") -> bool:
	lines_shown = lines.size()
	return true


func _load_badges() -> Dictionary:
	var badges := []
	for i in 8:
		badges.append({"region": badge_region, "badgeId": str(i), "earned": true})
	return {"success": true, "badges": badges}


func _sync_position() -> Dictionary:
	return {"success": true}
