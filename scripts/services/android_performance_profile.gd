extends RefCounted
## Local presentation policy. Neither the battle format nor game simulation
## depends on a device estimate. "manual" preserves pre-profile settings.
const CHOICES := ["manual", "auto", "performance", "balanced", "quality", "ultra"]
const MIB := 1024 * 1024

static func validate(value: Variant) -> String:
	return value if value is String and value in CHOICES else "manual"

static func physical_memory_bytes() -> int:
	return memory_snapshot().physical

static func memory_snapshot() -> Dictionary:
	var memory := OS.get_memory_info()
	var physical := int(memory.get("physical", 0))
	var result := {"physical": physical, "available": int(memory.get("available", 0))}
	if (physical > 0 and result.available > 0) or OS.get_name() != "Android":
		return result
	# Android's virtual /proc files report zero length. Read the first few lines
	# with a line reader instead of relying on the size reported to Godot.
	if not Engine.has_singleton("JavaClassWrapper"):
		return result
	var wrapper := Engine.get_singleton("JavaClassWrapper")
	var reader: Object = wrapper.call("wrap", "java.io.RandomAccessFile")
	if wrapper.call("get_exception") != null or reader == null:
		return result
	var stream: Object = reader.call("RandomAccessFile", "/proc/meminfo", "r")
	if wrapper.call("get_exception") != null or stream == null:
		return result
	for index in 5:
		var line: Variant = stream.call("readLine")
		if wrapper.call("get_exception") != null or not line is String:
			break
		if line.begins_with("MemTotal:"):
			result.physical = maxi(physical, parse_mem_total(line))
		elif line.begins_with("MemAvailable:"):
			result.available = _parse_kib(line, "MemAvailable:")
			break
	stream.call("close")
	wrapper.call("get_exception")
	return result

static func parse_mem_total(line: String) -> int:
	return _parse_kib(line, "MemTotal:")

static func _parse_kib(line: String, key: String) -> int:
	var parts := line.strip_edges().split(" ", false)
	if parts.size() != 3 or parts[0] != key or parts[2] != "kB" or not parts[1].is_valid_int():
		return 0
	return maxi(0, parts[1].to_int()) * 1024

static func recommend(physical_bytes: int) -> String:
	# Android may report less usable RAM than the nominal device size.
	# RAM is only a hint, never a GPU rating. Ultra remains an explicit choice.
	if physical_bytes < 5 * 1024 * MIB:
		return "performance"
	if physical_bytes < 7 * 1024 * MIB:
		return "balanced"
	return "quality"

static func resolve(choice: String, recommended: String, battery_saver: bool) -> String:
	if battery_saver:
		return "performance"
	return recommended if choice == "auto" else validate(choice)

static func battle_quality(profile: String) -> String:
	match profile:
		"performance", "balanced": return "low"
		"quality": return "medium"
		_: return "ultra"

static func fps(profile: String) -> int:
	return 60 if profile in ["quality", "ultra"] else 30

static func cache_bytes(profile: String) -> int:
	match profile:
		"performance": return 24 * MIB
		"balanced": return 40 * MIB
		_: return 64 * MIB

static func weather_scale(profile: String) -> float:
	match profile:
		"performance": return 0.25
		"balanced": return 0.55
		_: return 1.0

static func particle_scale(profile: String) -> float:
	return 0.8 if profile == "quality" else weather_scale(profile)
