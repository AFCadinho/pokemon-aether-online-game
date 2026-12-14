extends RefCounted
## Capture and summon share one request. Only live players retain the texture.
const PATH := "res://assets/battles/capture/capture_balls_gen4.png"

class Request extends RefCounted:
	signal completed
	var loading := false
	var texture: Texture2D

static var _pending: Request

static func request(tree: SceneTree, threaded := OS.has_feature("android") or OS.has_feature("pc")) -> Request:
	if _pending != null:
		return _pending
	var sheet := Request.new()
	if (threaded and not OS.has_feature("web") and not ResourceLoader.has_cached(PATH)
			and ResourceLoader.load_threaded_request(PATH, "Texture2D") == OK):
		_pending = sheet
		sheet.loading = true
		_finish(tree, sheet)
	else:
		sheet.texture = load(PATH) as Texture2D
	return sheet

# Reap the request even if the initiating battle closes during loading.
static func _finish(tree: SceneTree, sheet: Request) -> void:
	while ResourceLoader.load_threaded_get_status(PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	sheet.texture = ResourceLoader.load_threaded_get(PATH) as Texture2D
	_pending = null
	sheet.loading = false
	sheet.completed.emit()
