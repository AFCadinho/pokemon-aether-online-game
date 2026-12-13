extends Node2D

class_name OverworldNightLight

@export var light_color := Color("ffd08a")
@export_range(0.0, 4.0, 0.05) var max_energy := 0.9
@export_range(0.1, 3.0, 0.05) var light_texture_scale := 0.8

@onready var point_light: PointLight2D = $PointLight2D

var _day_night_controller: Node


func _ready() -> void:
	point_light.color = light_color
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null and OS.has_feature("android"):
		settings.settings_changed.connect(_refresh_light_radius)
		settings.android_visual_budget_changed.connect(_refresh_light_radius)
	_refresh_light_radius()
	set_night_intensity(0.0)
	call_deferred("_connect_day_night_controller")


# Only decorative lights. Preserve the day/night tint, cave visibility and Flash.
func _refresh_light_radius() -> void:
	var settings := get_node_or_null("/root/SettingsManager")
	var profile: String = settings.android_visual_profile if settings != null else "manual"
	var radius := 0.55 if profile == "performance" else 0.8 if profile == "balanced" else 1.0
	point_light.texture_scale = light_texture_scale * radius


func _exit_tree() -> void:
	if _day_night_controller == null or not is_instance_valid(_day_night_controller):
		return
	var lighting_callable := Callable(self, "_on_lighting_changed")
	if _day_night_controller.is_connected("lighting_changed", lighting_callable):
		_day_night_controller.disconnect("lighting_changed", lighting_callable)


func set_night_intensity(night_intensity: float) -> void:
	var normalized_intensity: float = clampf(night_intensity, 0.0, 1.0)
	var eased_intensity: float = smoothstep(0.0, 1.0, normalized_intensity)
	point_light.energy = max_energy * eased_intensity
	point_light.enabled = eased_intensity > 0.001


func _connect_day_night_controller() -> void:
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		set_night_intensity(0.0)
		return

	_day_night_controller = world.get_node_or_null("DayNightController")
	if _day_night_controller == null or not _day_night_controller.has_signal("lighting_changed"):
		set_night_intensity(0.0)
		return

	var lighting_callable := Callable(self, "_on_lighting_changed")
	if not _day_night_controller.is_connected("lighting_changed", lighting_callable):
		_day_night_controller.connect("lighting_changed", lighting_callable)
	set_night_intensity(float(_day_night_controller.get("current_night_intensity")))


func _on_lighting_changed(_world_color: Color, night_intensity: float) -> void:
	set_night_intensity(night_intensity)
