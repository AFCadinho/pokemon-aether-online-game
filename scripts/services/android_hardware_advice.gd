extends RefCounted
## Only the resulting tier is saved locally. No network or 3D assets.
const Profile := preload("res://scripts/services/android_performance_profile.gd")
const SAMPLES := 24
const WARMUP := 5
const TIMEOUT_US := 2000000
const TIERS := ["performance", "balanced", "quality"]

static func inspect_device() -> Dictionary:
	var memory := Profile.memory_snapshot()
	var device := RenderingServer.get_rendering_device()
	var screen := DisplayServer.screen_get_size()
	return {
		"memory_mib": memory.physical >> 20,
		"available_mib": memory.available >> 20,
		"gpu": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		# Godot reports SDK_INT.build on Android (e.g. 33.12342917).
		"android_api": OS.get_version().get_slice(".", 0).to_int() if OS.get_name() == "Android" else 0,
		"screen_width": screen.x, "screen_height": screen.y,
		"etc2": device != null and device.texture_is_format_supported_for_usage(
			RenderingDevice.DATA_FORMAT_ETC2_R8G8B8A8_UNORM_BLOCK, RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT),
	}

static func ceiling(info: Dictionary) -> String:
	var gpu := str(info.get("gpu", "")).strip_edges().to_lower()
	var api := int(info.get("android_api", 0))
	var pixels := int(info.get("screen_width", 0)) * int(info.get("screen_height", 0))
	var available := int(info.get("available_mib", 0))
	# Unknown and software renderers start conservatively. Do not rank GPU
	# models by their names or infer a higher tier from a fast emulator.
	var known_gpu := false
	for family in ["adreno", "mali", "immortalis", "powervr", "xclipse", "tegra", "nvidia", "intel"]:
		if family in gpu:
			known_gpu = true
			break
	if not known_gpu or "swiftshader" in gpu or "llvmpipe" in gpu \
			or info.get("driver") != "vulkan" or info.get("renderer") != "mobile" \
			or not info.get("etc2", false) or api < 28 or pixels <= 0 or available < 512:
		return "performance"
	var tier := Profile.recommend(int(info.get("memory_mib", 0)) << 20)
	if tier == "quality" and (pixels > 3200000 or api < 30 or available < 1024):
		return "balanced"
	return tier

static func evaluate(info: Dictionary, intervals: Array[int], cap: int) -> Dictionary:
	var result := {"profile": "performance", "samples": intervals.size(), "cap": cap}
	if intervals.size() != SAMPLES:
		return result
	intervals.sort()
	var median := intervals[SAMPLES / 2]
	var p95 := intervals[ceili(SAMPLES * 0.95) - 1]
	result["median_us"] = median
	result["p95_us"] = p95
	# A 30 FPS limit is a player choice. Allow for pacing before judging stalls.
	var budget := 33334 if cap == 30 else 16667
	if median <= 0 or median > budget * 1.35 or p95 > budget + 18000:
		return result
	var tier := ceiling(info)
	if tier == "quality" and (median > budget * 1.12 or p95 > budget + 8000):
		tier = "balanced"
	result.profile = tier
	return result
