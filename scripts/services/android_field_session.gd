extends RefCounted
## One voluntary session. Fixed-size counters only, independent of upload windows.
const SCENES := ["world", "battle2d", "battle3d", "loading", "pc", "pokedex", "bag", "settings", "other"]
const FrameWindow := preload("res://scripts/services/android_performance_window.gd")

class Section:
	var frames := FrameWindow.new()
	var visits := 0
	var first_entry_usec := 0
	var entry_peak_usec := 0
	# 0.1 ms upper bounds up to 100 ms, then one overflow bucket.
	var bins := PackedInt32Array()

	func _init() -> void:
		bins.resize(1002)

	func record(usec: int, entering: bool) -> void:
		if entering:
			if visits == 0:
				first_entry_usec = usec
			visits += 1
			entry_peak_usec = maxi(entry_peak_usec, usec)
		frames.record(usec, 0)
		bins[mini(1001, ceili(usec / 100.0))] += 1

	func p95() -> String:
		var rank := ceili(frames.count * 0.95)
		for i in 1001:
			rank -= bins[i]
			if rank <= 0:
				return "%.1f" % (i / 10.0)
		return ">100"

var sections := {}
var active_usec := 0
var resumes := 0
var pss_samples := 0
var peak_pss := 0
var peak_thermal := -1
var profile := ""
var fps_limit := 0
var settings_changed := false
var _last_tick := 0
var _previous_scene := ""

func interrupt() -> void:
	_last_tick = 0

func tick(now: int, scene: String, current_profile: String, limit: int) -> void:
	if scene not in SCENES:
		return
	if profile.is_empty():
		profile = current_profile
		fps_limit = limit
	elif current_profile != profile or limit != fps_limit:
		settings_changed = true
	var elapsed := now - _last_tick
	var record_frame := _last_tick > 0 and elapsed > 0
	_last_tick = now
	if not record_frame:
		return
	if not sections.has(scene):
		sections[scene] = Section.new()
	# Charge the frame that made a menu visible to that menu. This is
	# an engine frame interval, not a server response or a tap-to-draw time.
	sections[scene].record(elapsed, scene != _previous_scene)
	active_usec += elapsed
	_previous_scene = scene

func native_sample(sample: Dictionary) -> void:
	var pss := int(sample.get("processPssBytes", 0))
	if pss > 0:
		peak_pss = maxi(peak_pss, pss)
		pss_samples += 1
	var status := int(sample.get("thermalStatus", -1))
	if status >= 0 and status <= 6:
		peak_thermal = maxi(peak_thermal, status)

func summary() -> Dictionary:
	var rows := {}
	for scene in SCENES:
		if not sections.has(scene):
			continue
		var section: Section = sections[scene]
		var frames := section.frames
		rows[scene] = {
			"seconds": snappedf(frames.total_usec / 1000000.0, 0.01),
			"visits": section.visits, "frames": frames.count,
			"fps": snappedf(frames.count * 1000000.0 / frames.total_usec, 0.01),
			"p95": section.p95(), "maxMs": frames.maximum_usec / 1000.0,
			"firstEntryMs": section.first_entry_usec / 1000.0,
			"entryPeakMs": section.entry_peak_usec / 1000.0,
			"over50": frames.over_50, "over100": frames.over_100,
		}
	var result := {"activeSeconds": int(active_usec / 1000000), "resumes": resumes,
		"profile": profile, "fpsLimit": fps_limit, "settingsChanged": settings_changed,
		"pssSamples": pss_samples, "sections": rows}
	if pss_samples > 0:
		result.peakPssMiB = snappedf(peak_pss / 1048576.0, 0.01)
	if peak_thermal >= 0:
		result.peakThermalStatus = peak_thermal
	return result
