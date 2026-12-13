extends RefCounted
## In-process prepared resource LRU, never a scene/node pool or disk cache.
## Source bytes are an admission limit, not a claim about decoded RAM/VRAM.
const Budget := preload("res://scripts/battle/battle_ui/model_texture_budget.gd")
const TEXTURE_MIB := {"low": 32, "medium": 64, "high": 96, "ultra": 160}
const IDLE_SECONDS := {"low": 20, "medium": 45, "high": 90, "ultra": 120}
const MAX_ENTRIES := 2
const MAX_SOURCE_BYTES := 67108864
static var items := {}
static var order: Array[String] = []
static var source_bytes := 0
static var texture_bytes := 0
static var _texture_limit := -1 # Desktop/browser retain their existing policy.
static var _idle_ms := 0
static var _paused_until := 0
static var _live := {} # Weak references only, independent of warm admission.

static func configure_android(preset: String, enabled: bool) -> void:
	_texture_limit = int(TEXTURE_MIB.get(preset, 32)) * 1048576 if enabled else 0
	_idle_ms = int(IDLE_SECONDS.get(preset, 20)) * 1000
	if not enabled:
		clear()
		return
	trim_idle()
	while texture_bytes > _texture_limit:
		_remove(order[0])

static func memory_warning() -> void:
	clear()
	_paused_until = Time.get_ticks_msec() + 30000

static func trim_idle(now := Time.get_ticks_msec()) -> void:
	while not order.is_empty() and _idle_ms > 0 and now - int(items[order[0]].used) >= _idle_ms:
		_remove(order[0])

static func _combined_bytes(extra: Dictionary = {}) -> int:
	var union := extra.duplicate()
	for id in order:
		union.merge(items[id].textures)
	return Budget.total(union)


static func key(path: String, hash: String, timing: Dictionary, pack_identity := "") -> String:
	return path + ":" + hash + ":" + JSON.stringify(timing, "", true).sha256_text() + (":" + pack_identity if not pack_identity.is_empty() else "")

static func fetch(cache_key: String) -> PackedScene:
	if _idle_ms > 0:
		trim_idle()
	if not items.has(cache_key):
		return null
	order.erase(cache_key)
	order.append(cache_key)
	items[cache_key].used = Time.get_ticks_msec()
	return items[cache_key].scene

# Use only after validation. A second presenter can borrow a still-live
# scene even if it is too large to keep warm. Never use as a disk receipt.
static func borrow_verified(cache_key: String) -> PackedScene:
	var cached := fetch(cache_key)
	if cached != null or not _live.has(cache_key):
		return cached
	return _live[cache_key].get_ref()

static func retain(cache_key: String, scene: PackedScene, bytes: int) -> void:
	if scene == null or bytes <= 0 or _texture_limit == 0:
		return
	var now := Time.get_ticks_msec()
	if now < _paused_until:
		return
	var textures := {}
	if _texture_limit > 0:
		_live.erase(cache_key)
		if _live.size() >= 4:
			_live.erase(_live.keys()[0])
		_live[cache_key] = weakref(scene)
		trim_idle(now)
	if bytes > MAX_SOURCE_BYTES:
		return
	_remove(cache_key)
	if _texture_limit > 0:
		textures = Budget.inspect(scene)
		if Budget.total(textures) > _texture_limit:
			return # Don't displace reusable models for one oversized model.
	while not order.is_empty() and (order.size() >= MAX_ENTRIES or source_bytes + bytes > MAX_SOURCE_BYTES
			or (_texture_limit > 0 and _combined_bytes(textures) > _texture_limit)):
		_remove(order[0])
	items[cache_key] = {"scene": scene, "bytes": bytes, "textures": textures, "used": now}
	order.append(cache_key)
	source_bytes += bytes
	if _texture_limit > 0:
		texture_bytes = _combined_bytes()

static func mark_rendered(cache_key: String, render_key: String) -> void:
	if items.has(cache_key):
		items[cache_key]["render_key"] = render_key

static func was_rendered(cache_key: String, render_key: String) -> bool:
	return not render_key.is_empty() and items.has(cache_key) and str(items[cache_key].get("render_key", "")) == render_key

static func _remove(cache_key: String) -> void:
	if items.has(cache_key):
		source_bytes -= int(items[cache_key].bytes)
		items.erase(cache_key)
	order.erase(cache_key)
	if _texture_limit > 0:
		texture_bytes = _combined_bytes()

static func clear() -> void:
	_live.clear()
	items.clear()
	order.clear()
	source_bytes = 0
	texture_bytes = 0
