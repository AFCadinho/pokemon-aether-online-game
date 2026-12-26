extends Node
## Generic two-pass response for offline-validated source-material endpoints.
## Textures live in the threaded-loaded PackedScene, never in a global cache.

const RESPONSE = preload("res://scripts/battle/battle_ui/material_response.gdshader")
const IRRADIANCE = preload("res://scripts/battle/battle_ui/material_irradiance.gdshader")
const META := "pokeaether_material_response"
const Effect = preload("res://scripts/battle/battle_ui/material_effect.gd")
var stage: Control
var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var source_world_id := 0
var source_ids := [0, 0, 0, 0]
var copies: Array = [null, null, null, null]
var pairs: Array = [[], [], [], []]
var sync_count := 0

static func apply_neutral_lighting(target: Node3D) -> void:
	for child in target.get_children():
		if child is WorldEnvironment:
			child.environment.ambient_light_color = Color.WHITE
			child.environment.ambient_light_energy = 0.14
	# Locked review baseline. Material work must not tune these lights.
	for spec in [[Vector3(-45, -30, 0), 1.15], [Vector3(-25, 45, 0), 0.25], [Vector3(-35, 150, 0), 0.45]]:
		var light := DirectionalLight3D.new()
		target.add_child(light)
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.light_angular_distance = 0.0
		light.shadow_blur = 2.0
		light.shadow_enabled = spec[1] == 1.15
		light.directional_shadow_max_distance = 25
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL

static func valid_material(original: Material) -> bool:
	if Effect.valid(original):
		return true
	if not original is StandardMaterial3D:
		return false
	var data: Variant = original.get_meta(META, {})
	return data is Dictionary and data.get("schema", 0) == 1 and data.get("endpoint_0") is Texture2D and data.get("endpoint_1") is Texture2D and data.get("specular") is float and is_finite(data.specular) and data.specular >= 0.0 and data.specular <= 1.0

static func supported_actor(node: Node) -> bool:
	if node is MeshInstance3D and node.mesh != null:
		for surface in node.mesh.get_surface_count():
			if not valid_material(node.get_active_material(surface)):
				return false
	for child in node.get_children():
		if not supported_actor(child):
			return false
	return true

func _ready() -> void:
	process_priority = 100 # After presenter pose/visibility, before render.
	RenderingServer.frame_pre_draw.connect(_sync)

func _material(original: StandardMaterial3D, light_pass: bool, priority: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = IRRADIANCE if light_pass else RESPONSE
	material.render_priority = priority
	material.set_shader_parameter("normal_tex", original.normal_texture)
	material.set_shader_parameter("normal_strength", original.normal_scale if original.normal_enabled else 0.0)
	if not light_pass:
		var data: Dictionary = original.get_meta(META)
		material.set_shader_parameter("light_map", viewport.get_texture())
		material.set_shader_parameter("base_color", original.albedo_color)
		material.set_shader_parameter("roughness_tex", original.roughness_texture)
		material.set_shader_parameter("roughness_value", original.roughness)
		material.set_shader_parameter("has_roughness", original.roughness_texture != null)
		var channels := [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(0.333333, 0.333333, 0.333333, 0)]
		material.set_shader_parameter("roughness_selector", channels[original.roughness_texture_channel])
		material.set_shader_parameter("specular_value", data.specular)
		material.set_shader_parameter("endpoint_0", data.endpoint_0)
		material.set_shader_parameter("endpoint_1", data.endpoint_1)
	return material

func _surface_order(source: Node) -> Dictionary:
	return preload("res://scripts/battle/battle_ui/material_surface_order.gd").priorities(source)

func _pair(source: Node, copy: Node, list: Array, priorities: Dictionary) -> void:
	list.append([source, copy])
	if copy is AnimationPlayer:
		copy.active = false
	if source is MeshInstance3D and source.mesh != null:
		for surface in source.mesh.get_surface_count():
			var original: Material = source.get_active_material(surface)
			if Effect.valid(original):
				# Effect shells are unlit and must not occlude the irradiance pass.
				var hidden := ShaderMaterial.new()
				hidden.shader = Shader.new()
				hidden.shader.code = "shader_type spatial; void fragment() { discard; }"
				copy.set_surface_override_material(surface, hidden)
				continue
			var priority: int=priorities.get(source,{}).get(surface,original.render_priority)
			copy.set_surface_override_material(surface, _material(original, true, priority))
			source.set_surface_override_material(surface, _material(original, false, priority))
	for index in source.get_child_count():
		_pair(source.get_child(index), copy.get_child(index), list, priorities)

func _drop() -> void:
	if is_instance_valid(viewport):
		if viewport.has_meta("pooled_forest_environment"):
			for copy in copies:
				if is_instance_valid(copy):
					copy.free()
		else:
			viewport.queue_free()
	viewport = null
	world = null
	camera = null
	source_world_id = 0
	source_ids = [0, 0, 0, 0]
	copies = [null, null, null, null]
	pairs = [[], [], [], []]

func _build() -> void:
	source_world_id = stage.world.get_instance_id()
	if stage.get("forest_lease") is Dictionary and not stage.forest_lease.is_empty():
		viewport = stage.forest_lease.response.viewport
		world = stage.forest_lease.response.world
		camera = stage.forest_lease.response.camera
		# A shader sampler alone does not order sibling viewport rendering.
		# Keep the pooled light pass alive under the pooled main pass, so it
		# renders first and this frame's pose samples this frame's irradiance.
		if viewport.get_parent() != stage.viewport:
			viewport.reparent(stage.viewport)
		return
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.use_hdr_2d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = stage.viewport.msaa_3d
	# Child viewports render before their parent. Sibling passes can sample
	# last frame's lighting even when both CPU skeletons are synchronized.
	stage.viewport.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	for child in stage.world.get_children():
		if child.has_meta("battle_weather_visual") or child.has_meta("battle_field_visual"):
			continue
		if child == stage.camera or child in stage.actors:
			continue
		if stage.has_method("build_response_arena") and child == stage.arena_root:
			continue
		var copy: Node = child.duplicate()
		if copy is WorldEnvironment:
			copy.environment = copy.environment.duplicate()
			copy.environment.ssr_enabled = false
			copy.environment.glow_enabled = false
		world.add_child(copy)
		if copy is MeshInstance3D:
			copy.material_override = StandardMaterial3D.new()
			copy.material_override.albedo_color = Color(0.8, 0.8, 0.8)
			copy.material_override.metallic_specular = 0.0
	camera = Camera3D.new()
	world.add_child(camera)
	if stage.has_method("build_response_arena"):
		var arena: Node3D = stage.build_response_arena(world,camera)
		if arena != null:
			var outdoor := arena.get_node_or_null("OutdoorLighting")
			if outdoor != null:
				outdoor.irradiance_only = true
			world.add_child(arena)
		for child in world.get_children():
			if child is WorldEnvironment:
				child.environment.ssr_enabled = false
				child.environment.glow_enabled = false

	if stage.get("quality_preset") == "low":
		preload("res://scripts/services/android_quality_policy.gd").apply_lights(world, "low")

func _process(_delta: float) -> void:
	if not is_instance_valid(stage.world):
		_drop()
		return
	if source_world_id != 0 and source_world_id != stage.world.get_instance_id():
		_drop()
	if stage.active and stage.has_method("_hidden_on_android") and stage._hidden_on_android():
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var slots: Array = []
	if stage.has_method("material_response_slots"):
		slots = stage.material_response_slots()
	else:
		var identities: Variant = stage.get("identities")
		for index in stage.actors.size():
			slots.append({"actor": stage.actors[index], "identity": identities[index] if identities is Array and index < identities.size() else ""})
	while copies.size() > slots.size():
		var retiring: Node = copies.pop_back()
		if is_instance_valid(retiring): retiring.queue_free()
		source_ids.pop_back()
		pairs.pop_back()
	while copies.size() < slots.size():
		copies.append(null)
		source_ids.append(0)
		pairs.append([])
	for index in slots.size():
		var source: Node = slots[index].actor
		var id := source.get_instance_id() if is_instance_valid(source) else 0
		if id == source_ids[index]:
			continue
		if is_instance_valid(copies[index]):
			copies[index].queue_free()
		copies[index] = null
		pairs[index] = []
		source_ids[index] = id
		if id == 0 or source.get_meta(META, 0) != 1 or not supported_actor(source):
			continue # Legacy prepared catalogs retain their standard materials.
		if viewport == null:
			_build()
		copies[index] = stage.packed[slots[index].identity].instantiate()
		world.add_child(copies[index])
		_pair(source, copies[index], pairs[index], _surface_order(source))
	if viewport != null:
		viewport.size = stage.viewport.size
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if stage.active else SubViewport.UPDATE_DISABLED

func _sync() -> void:
	if not is_instance_valid(viewport) or not is_instance_valid(stage.camera) or (OS.has_feature("android") and viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED):
		return
	camera.transform = stage.camera.transform
	camera.projection = stage.camera.projection
	camera.fov = stage.camera.fov
	camera.size = stage.camera.size
	camera.near = stage.camera.near
	camera.far = stage.camera.far
	for list in pairs:
		for pair in list:
			# Preview teardown may free an actor between reconciliation and the
			# pre-draw callback. Check the Variants before casting them to Node.
			if not is_instance_valid(pair[0]) or not is_instance_valid(pair[1]):
				continue
			var source: Node = pair[0]
			var copy: Node = pair[1]
			if source is Node3D:
				copy.transform = source.transform
				copy.visible = source.visible
			if source is Skeleton3D:
				for bone in source.get_bone_count():
					copy.set_bone_pose(bone, source.get_bone_pose(bone))
				copy.force_update_all_bone_transforms()
			if source is MeshInstance3D:
				for shape in source.get_blend_shape_count():
					copy.set_blend_shape_value(shape, source.get_blend_shape_value(shape))
	sync_count += 1

func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_sync)
	_drop()
