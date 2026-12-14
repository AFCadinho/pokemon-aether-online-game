extends RefCounted
## Keep large 3D tables out of sprite-only sessions. Reading an approved
## model can also happen on a storage worker while a battle is preparing.
const MODELS := "res://scripts/battle/battle_ui/reviewed_model_catalog.json"
const ATTACHMENTS := "res://data/battle_move_attachments_3d.json"

static var _resources: Dictionary = {}
static var _pending: Dictionary = {}
static var _lock := Mutex.new()
static var _retain := true

static func read(path: String) -> JSON:
	# The sprite-only web export omits both tables. Shared battle scripts
	# still initialize their static JSON references during startup.
	if OS.has_feature("web"):
		var empty := JSON.new()
		empty.data = {"models": {}, "profiles": {}}
		return empty
	_lock.lock()
	var resource := _resources.get(path) as JSON
	_lock.unlock()
	if resource == null:
		# ResourceLoader shares in-flight requests. Never block on disk under
		# the lock. The requesting coroutine still collects its own ticket.
		resource = load(path) as JSON
		_remember(path, resource)
	return resource

static func _remember(path: String, resource: JSON) -> void:
	_lock.lock()
	if _retain and resource != null:
		_resources[path] = resource
	_lock.unlock()

# Called on the main thread only. Finish outstanding requests even if the
# player switches back to 2D, without retaining their results afterwards.
static func configure(tree: SceneTree, enabled: bool) -> void:
	if OS.has_feature("web"):
		return
	_lock.lock()
	_retain = enabled
	if not enabled:
		_resources.clear()
	var resident := _resources.keys()
	_lock.unlock()
	if enabled:
		for path: String in [MODELS, ATTACHMENTS]:
			if path not in resident and not _pending.has(path):
				_request(tree, path)

static func _request(tree: SceneTree, path: String) -> void:
	if ResourceLoader.load_threaded_request(path, "JSON") != OK:
		return
	_pending[path] = true
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	_remember(path, ResourceLoader.load_threaded_get(path) as JSON)
	_pending.erase(path)
