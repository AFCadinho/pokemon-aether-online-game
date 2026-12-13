extends RefCounted

static func recording() -> Dictionary:
	var p1 := {"ident": "p1a: Pikachu", "details": "Pikachu, L50", "species": "Pikachu", "condition": "100/100", "hp": 100, "maxHp": 100, "active": true}
	var p2 := {"ident": "p2a: Eevee", "details": "Eevee, L50", "species": "Eevee", "condition": "100/100", "hp": 100, "maxHp": 100, "active": true}
	var first := {"success": true, "battleId": "fixture", "formatId": "gen9nationaldex", "players": {"p1": {"name": "Player"}, "p2": {"name": "Scholar"}},
		"ownTeam": [{"species": "Pikachu", "level": 50}], "trainerTeam": [{"species": "Eevee", "level": 50}], "trainerName": "Scholar",
		"requests": {"p1": {"side": {"pokemon": [p1]}}, "p2": {"side": {"pokemon": [p2]}}},
		"state": {"turn": 1, "ended": false}, "events": [{"type": "turn", "turn": 1, "eventSeq": 0}]}
	var second := first.duplicate(true)
	second["state"] = {"turn": 2, "ended": false}
	second["requests"]["p1"]["side"]["pokemon"][0]["condition"] = "50/100 par"
	second["requests"]["p1"]["side"]["pokemon"][0]["hp"] = 50
	second["events"] = [{"type": "damage", "target": "p1a: Pikachu", "condition": "50/100 par", "eventSeq": 1}, {"type": "turn", "turn": 2, "eventSeq": 2}]
	var terminal := second.duplicate(true)
	terminal["state"] = {"turn": 2, "ended": true, "winner": "Player"}
	terminal["requests"] = {}
	terminal["events"] = [{"type": "faint", "target": "p2a: Eevee", "eventSeq": 3}, {"type": "win", "winner": "Player", "eventSeq": 4}]
	return {"schemaVersion": 1, "frames": [first, second, terminal]}
