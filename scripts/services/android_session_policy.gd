extends RefCounted
## Local only. Fixed-size counters, measured in wall time rather than clamped game delta.
const WINDOW_USEC := 5_000_000
const IDLE_USEC := 60_000_000
const RECOVERY_WINDOWS := 36
const MODERATE_SAMPLES := 7 # 30 seconds from the first reading
const THERMAL_LIGHT := 1
const THERMAL_MODERATE := 2
const THERMAL_SEVERE := 3
const THERMAL_CRITICAL := 4

var thermal_level := 0
var hot: bool:
	get: return thermal_level >= THERMAL_SEVERE
var power_save := false
var slow := false
var _warm_samples := 0
var _moderate_samples := 0
var _thermal_cap := false
var _strained_windows := 0
var _stable_windows := 0
var cautious_start := false
var _cool_samples := 0
var _bad_windows := 0
var _good_windows := 0
var _elapsed := 0
var _frames := 0
var _late := 0

func reduced() -> bool:
	return thermal_level >= THERMAL_LIGHT or power_save or slow

func reduce_raster() -> bool:
	return raster_scale() < 1.0

func raster_scale() -> float:
	if thermal_level >= THERMAL_MODERATE or power_save or slow:
		return 0.8
	return 0.9 if thermal_level >= THERMAL_LIGHT else 1.0

func gameplay_fps(configured: int) -> int:
	return mini(30, configured) if _thermal_cap or power_save else configured

func reset_frames(keep_recovery := false) -> void:
	_elapsed = 0
	_frames = 0
	_late = 0
	_bad_windows = 0
	if not keep_recovery:
		_good_windows = 0

func interrupt() -> void:
	reset_frames()
	_warm_samples = 0
	_moderate_samples = 0
	_cool_samples = 0

func sample_power(thermal: int, saver: bool) -> void:
	var previous := gameplay_fps(60)
	power_save = saver
	# Respond early, but require confirmation before forcing the lowest preset.
	_warm_samples = mini(2, _warm_samples + 1) if thermal >= THERMAL_SEVERE else 0
	var level := clampi(thermal, 0, THERMAL_SEVERE)
	if thermal >= THERMAL_SEVERE and thermal < THERMAL_CRITICAL and _warm_samples < 2 and not hot:
		level = THERMAL_MODERATE
	if level >= thermal_level:
		thermal_level = level
		_cool_samples = 0
	else:
		_cool_samples += 1
		if _cool_samples >= RECOVERY_WINDOWS:
			thermal_level -= 1
			_cool_samples = 0
	# Try the smaller raster first. Severe heat and power saving take priority.
	_moderate_samples = mini(MODERATE_SAMPLES, _moderate_samples + 1) if thermal >= THERMAL_MODERATE else 0
	if hot or _moderate_samples >= MODERATE_SAMPLES:
		_thermal_cap = true
	elif thermal_level < THERMAL_MODERATE:
		_thermal_cap = false
	if previous != gameplay_fps(60):
		reset_frames()

func record_frame(usec: int, target: int, learn := false) -> void:
	if usec <= 0 or usec >= WINDOW_USEC:
		reset_frames()
		return
	_elapsed += usec
	_frames += 1
	if usec * target > 1_200_000:
		_late += 1
	if _elapsed < WINDOW_USEC:
		return
	# Require both low throughput and repeated missed deadlines. A single
	# multisecond stall does not qualify as sustained load.
	var bad := _frames * 1_000_000 < _elapsed * target * 0.90 and _late * 5 >= _frames
	var good := _frames * 1_000_000 >= _elapsed * target * 0.95 and _late * 10 < _frames
	_bad_windows = mini(3, _bad_windows + 1) if bad else 0
	_good_windows = mini(RECOVERY_WINDOWS, _good_windows + 1) if good else 0
	if _bad_windows >= 3:
		slow = true
	elif _good_windows >= RECOVERY_WINDOWS:
		slow = false
	if learn and not power_save:
		_learn_window(bad, good)
	_elapsed = 0
	_frames = 0
	_late = 0

# Only measured 3D battle windows count. Menus and short fights pause the history.
func _learn_window(bad: bool, good: bool) -> void:
	var strained := bad or _moderate_samples > 0
	_strained_windows = mini(24, _strained_windows + 1) if strained else 0
	_stable_windows = mini(RECOVERY_WINDOWS, _stable_windows + 1) if good and not reduced() else 0
	if _strained_windows >= 24:
		cautious_start = true
	elif _stable_windows >= RECOVERY_WINDOWS:
		cautious_start = false

static func reduced_size(size: Vector2i, scale := 0.8) -> Vector2i:
	return Vector2i(maxi(2, roundi(size.x * scale)), maxi(2, roundi(size.y * scale)))
