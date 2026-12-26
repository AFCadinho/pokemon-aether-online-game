extends "res://scripts/world/npcs/viridian_gym_guard.gd"

var access := {"allowed": false, "reasonCode": "VIRIDIAN_PROOF_REQUIRED"}
var completed := false
var denials := 0
var admissions := 0

func _load_gate_metadata() -> Dictionary:
	return {"success": true}

func _refresh_transition_access(_force_refresh := false) -> Dictionary:
	transition_access = access
	transition_access_resolved = true
	_sync_guard_presence()
	return {"success": true, "access": access}

func _show_transition_denied_dialogue(_access: Dictionary) -> void:
	denials += 1

func _resolve_dialogue_lines(_id: String, _fallback: Array) -> Array[String]:
	return ["Welcome."]

func show_dialogue(_lines: Array[String] = [], _speaker := "") -> bool:
	return completed

func _request_admission() -> Dictionary:
	admissions += 1
	access = {"allowed": true}
	return {"success": true, "access": access}
