extends RefCounted

static func states(map_id: String, count: int, step: int) -> Array:
	var states := []
	for i in count:
		var x := 384 + (i % 5) * 112 + (32 if step > 0 else 0)
		var y := 304 + floori(i / 5.0) * 80
		var target := {"x": x, "y": y}
		var movement := {"isMoving": step != 0}
		if step != 0:
			movement.merge({"startPosition": {"x": x - step * 32, "y": y},
				"targetPosition": target, "duration": 0.22})
		states.append({"userId": i + 1, "mapId": map_id, "username": "Trainer%d" % i,
			"displayName": "Trainer%d" % i, "roles": [], "appearance": {"body": "Red"},
			"position": target, "movement": movement, "facingDirection": "right" if step > 0 else "left"})
	return states
