extends RefCounted
## Local only. Fixed-size counters, measured in wall time rather than clamped game delta.
const WINDOW_USEC := 5_000_000
const IDLE_USEC := 60_000_000
const RECOVERY_WINDOWS := 12
const THERMAL_SEVERE := 3
const THERMAL_CRITICAL := 4

var hot := false
var power_save := false
var slow := false
var _warm_samples := 0
var _cool_samples := 0
var _bad_windows := 0
var _good_windows := 0
var _elapsed := 0
var _frames := 0
var _late := 0

func reduced() -> bool:
	return hot or power_save or slow

func gameplay_fps(configured: int) -> int:
	return mini(30, configured) if hot or power_save else configured

func reset_frames() -> void:
	_elapsed = 0
	_frames = 0
	_late = 0
	_bad_windows = 0
	_good_windows = 0

func interrupt() -> void:
	reset_frames()
	_warm_samples = 0
	_cool_samples = 0

func sample_power(thermal: int, saver: bool) -> void:
	var capped := hot or power_save
	power_save = saver
	# A missing sensor must neither trigger a reduction nor keep one forever.
	if thermal >= THERMAL_SEVERE:
		_warm_samples = mini(2, _warm_samples + 1)
		_cool_samples = 0
		if thermal >= THERMAL_CRITICAL or _warm_samples >= 2:
			hot = true
	else:
		_warm_samples = 0
		_cool_samples = mini(RECOVERY_WINDOWS, _cool_samples + 1)
		if _cool_samples >= RECOVERY_WINDOWS:
			hot = false
	if capped != (hot or power_save):
		reset_frames()

func record_frame(usec: int, target: int) -> void:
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
	var bad := _frames * 1_000_000 < _elapsed * target * 0.8 and _late * 4 >= _frames
	var good := _frames * 1_000_000 >= _elapsed * target * 0.95 and _late * 10 < _frames
	_bad_windows = mini(3, _bad_windows + 1) if bad else 0
	_good_windows = mini(RECOVERY_WINDOWS, _good_windows + 1) if good else 0
	if _bad_windows >= 3:
		slow = true
	elif _good_windows >= RECOVERY_WINDOWS:
		slow = false
	_elapsed = 0
	_frames = 0
	_late = 0

static func reduced_size(size: Vector2i) -> Vector2i:
	return Vector2i(maxi(2, roundi(size.x * 0.8)), maxi(2, roundi(size.y * 0.8)))
