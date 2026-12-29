extends Node
## Run this scene with F6 to inspect the actual resources without a battle or save.
const Arenas := preload("res://scripts/battle/arenas/arena_catalog.gd")
const Catalog := preload("res://scripts/battle/battle_environment_catalog.gd")
const Lighting := preload("res://scripts/battle/battle_ui/material_response.gd")
const Clock := preload("res://scripts/world/day_night_controller.gd")

@onready var controls := $UI/Toolbar/Controls
@onready var selector: OptionButton = controls.get_node("Location")
@onready var backdrop: TextureRect = $Backdrop
@onready var mode: CheckButton = controls.get_node("Mode")
@onready var night: CheckButton = controls.get_node("Night")
@onready var orbit: CheckButton = controls.get_node("Orbit")
var ids: Array[String] = []
var world: Node3D
var camera: Camera3D
var sun: Node
var yaw := 0.0


func _ready() -> void:
	for id: String in Arenas.IDS:
		if id.begins_with("sevii_"):
			ids.append(id)
			selector.add_item(id.trim_prefix("sevii_").capitalize())
	selector.item_selected.connect(_show)
	controls.get_node("Previous").pressed.connect(func(): _show(selector.selected - 1))
	controls.get_node("Next").pressed.connect(func(): _show(selector.selected + 1))
	mode.toggled.connect(func(_value): _show(selector.selected))
	night.toggled.connect(func(_value): _light())
	_show(0)


func _show(index: int) -> void:
	if is_instance_valid(world):
		world.free()
	selector.select(posmod(index, ids.size()))
	var id := ids[selector.selected]
	var profile := Catalog.get_profile(StringName(id))
	night.disabled = not profile.background_uses_world_lighting
	orbit.disabled = not mode.button_pressed
	backdrop.visible = not mode.button_pressed
	if backdrop.visible:
		backdrop.texture = profile.background_texture
		backdrop.material = profile.background_material.duplicate()
		_light()
		return

	world = Node3D.new()
	add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("272536")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.add_child(environment)
	Lighting.apply_neutral_lighting(world)
	camera = Camera3D.new()
	camera.fov = Arenas.CAMERA_FOV
	world.add_child(camera)
	var arena := Arenas.build(id, world, camera)
	world.add_child(arena)
	sun = arena.get_node_or_null("OutdoorLighting")
	if sun:
		sun.set_process(false)
	_light()
	yaw = -0.16425
	_position_camera()


func _light() -> void:
	var seconds := 23 * 3600 if night.button_pressed and not night.disabled else 12 * 3600
	if backdrop.visible:
		backdrop.material.set_shader_parameter("night_amount", Clock.night_intensity_for_seconds(seconds))
		backdrop.self_modulate = Color.WHITE if night.disabled else Clock.color_for_seconds(seconds)
	elif is_instance_valid(sun):
		sun.apply_seconds(seconds)


func _process(delta: float) -> void:
	if is_instance_valid(camera) and orbit.button_pressed:
		yaw += delta * 0.35
		_position_camera()


func _position_camera() -> void:
	var id := ids[selector.selected]
	var target := Arenas.camera_target(id)
	var offset := (Arenas.camera_home(id) - target).rotated(Vector3.UP, yaw)
	camera.position = target + offset.rotated(offset.cross(Vector3.UP).normalized(), -0.0156437) * 0.7
	camera.look_at(target)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and event is InputEventKey:
		match event.keycode:
			KEY_LEFT: _show(selector.selected - 1)
			KEY_RIGHT: _show(selector.selected + 1)
