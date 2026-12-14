extends "res://scripts/ui/pokedex_model_preview.gd"
## Card-owned playback, using the card's existing animation menu.
const OrbitInput = preload("res://scripts/ui/orbit_camera_input.gd")
const IDLE_SAMPLES := 12
const Skins = preload("res://scripts/services/pokemon_skin_catalog.gd")

var skin_id := ""
var skin_overrides := []

var sampled_idle_bounds: Dictionary[String, AABB] = {}

var configured_player: AnimationPlayer
var animation_button: MenuButton
var base_transforms: Dictionary = {}
var selected_clip := "idle"
var camera_target := Vector3.ZERO
var camera_distance := 1.0
var zoom_factor := 1.0
var arena_background: SubViewportContainer
var idle_bounds := AABB()
var frame_height := 1.0
var pitch := 0.0
var gestures := OrbitInput.new()
var reset_button := Button.new()
var zoom_button: Button
var sprite_zoomed := false

func _ready() -> void:
	super._ready()
	# Unlike the Pokédex, summary cards configure their camera immediately.
	_ensure_viewport()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	mouse_force_pass_scroll_events = false
	add_child(gestures)
	gestures.orbit.connect(_orbit)
	gestures.zoom.connect(_zoom_by)
	visibility_changed.connect(gestures._clear_pointer)
	reset_button.name = "ResetCameraButton"
	reset_button.text = "↺"
	reset_button.tooltip_text = "Reset camera and zoom"
	reset_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	reset_button.focus_mode = Control.FOCUS_NONE
	reset_button.add_theme_color_override("font_color", Color("#8ce7ff"))
	reset_button.hide()
	add_child(reset_button)
	reset_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	reset_button.offset_left = 6
	reset_button.offset_top = -66
	reset_button.offset_right = 34
	reset_button.offset_bottom = -38
	reset_button.pressed.connect(reset_camera)
	preview_floor.hide()
	arena_background = preload("res://scripts/ui/summary_arena_background.gd").new()
	add_child(arena_background)
	move_child(arena_background, 0)
	resized.connect(_frame_pose)

func bind_zoom_button(button: Button) -> void:
	if zoom_button == button:
		return
	zoom_button = button
	sprite_zoomed = button.button_pressed
	reset_button.add_theme_stylebox_override("normal", button.get_theme_stylebox("normal"))
	set_zoom(2.0 if button.button_pressed else 1.0)

func set_pokemon_types(types: Array) -> void:
	var id: String = arena_background.arena_for_types(types)
	if id != arena_background.arena_id:
		arena_background.select_arena(id)

func bind_animation_button(button: MenuButton) -> void:
	animation_button = button
	if button != null:
		button.set_meta("model_preview", weakref(self))
	_update_menu()

func _update_menu() -> void:
	if not is_instance_valid(animation_button):
		return
	animation_button.show()
	animation_button.disabled = configured_player == null
	animation_button.tooltip_text = "Animations are loading…" if configured_player == null else "Preview animation"
	var popup := animation_button.get_popup()
	popup.clear()
	if configured_player == null:
		return
	for clip in player.get_animation_list():
		if clip == "RESET":
			continue
		popup.add_item(String(clip).replace("_", " ").capitalize())
		popup.set_item_metadata(popup.item_count - 1, clip)

func _process(delta: float) -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	if not is_visible_in_tree():
		if player != null:
			player.active = false
		return
	if player != null:
		player.active = true
	super._process(delta)
	if player == null or player == configured_player:
		return
	configured_player = player
	base_transforms.clear()
	for node in actor.find_children("*", "Node3D", true, false):
		base_transforms[node] = node.transform
	# Temporary skin attachments must not be reset after the skin is removed.
	_apply_summary_skin()
	selected_clip = "idle" if player.has_animation("idle") else String(player.get_animation_list()[0])
	play_clip(selected_clip)
	_fit_model()
	status.text = "Review candidate" if profile.get("review_candidate", false) else ""
	_update_menu()

func play_clip(clip: String) -> void:
	if player == null or not player.has_animation(clip):
		return
	selected_clip = clip
	player.stop()
	# Clips key different subsets of the rig. Clear previous action transforms.
	for node: Node3D in base_transforms:
		node.transform = base_transforms[node]
		if node is Skeleton3D:
			(node as Skeleton3D).reset_bone_poses()
	if player.has_animation("RESET"):
		player.play("RESET")
		player.advance(0)
	if player.has_animation("idle"):
		player.play("idle")
		player.advance(0)
	if clip == "faint_loop" and player.has_animation("faint_start"):
		player.play("faint_start")
		player.seek(player.get_animation("faint_start").length, true)
	player.play(clip)
	player.seek(0, true)
	player.advance(0)

func toggle_pause() -> void:
	if player == null:
		return
	if player.is_playing():
		player.pause()
	else:
		player.play()

func _fit_model() -> void:
	# Reviewed bounds are in actor space and cover the entire idle loop.
	var measured: Dictionary = profile.get("bounds", {}).get(selected_clip, {})
	if not measured.is_empty():
		idle_bounds = AABB(Vector3(measured.min[0], measured.min[1], measured.min[2]),
				Vector3(measured.size[0], measured.size[1], measured.size[2]))
	else:
		idle_bounds = _sample_idle_bounds()
	_frame_pose()

func _sample_idle_bounds() -> AABB:
	# Reopening a card can reuse the measurement for this model revision.
	var digest := str(profile.get("grounding", {}).get("sha256", ""))
	if sampled_idle_bounds.has(digest):
		return sampled_idle_bounds[digest]
	var skeletons := actor.find_children("*", "Skeleton3D", true, false)
	var meshes := actor.find_children("*", "MeshInstance3D", true, false)
	var playback_time := player.current_animation_position
	var can_bake := DisplayServer.get_name() != "headless"
	var samples := IDLE_SAMPLES if can_bake and selected_clip == "idle" else 1
	var bounds := AABB()
	for sample in samples:
		if samples > 1:
			player.seek(player.current_animation_length * sample / samples, true, true)
		# Skinning normally updates after _process. Flush just this rig before
		# each bake so the camera never measures the previous or bind pose.
		for skeleton in skeletons:
			skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
		var to_actor := actor.global_transform.affine_inverse()
		for mesh: MeshInstance3D in meshes:
			if mesh.mesh == null or not mesh.is_visible_in_tree():
				continue
			var posed: Mesh = mesh.mesh
			if can_bake and mesh.skin != null and mesh.get_node_or_null(mesh.skeleton) is Skeleton3D:
				posed = mesh.bake_mesh_from_current_skeleton_pose()
				if posed == null:
					posed = mesh.mesh
			var box := (to_actor * mesh.global_transform) * posed.get_aabb()
			bounds = bounds.merge(box) if bounds.has_surface() else box
	if samples > 1:
		player.seek(playback_time, true, true)
		if not digest.is_empty() and bounds.has_volume():
			sampled_idle_bounds[digest] = bounds
	return bounds

func _frame_pose() -> void:
	if actor == null or not idle_bounds.has_surface():
		return
	# Project the idle envelope onto the camera axes without rotating the actor.
	camera.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	camera_target = actor.global_transform * idle_bounds.get_center()
	var view := Transform3D(camera.basis.transposed(), Vector3.ZERO)
	var bounds := (view * actor.global_transform) * idle_bounds
	var aspect := maxf(size.x / maxf(size.y, 1.0), 0.1)
	# Keep room for badges without letting a long tail shrink the front view.
	var vertical_fill := clampf((size.y - 50.0) / maxf(size.y, 1), 0.55, 0.80)
	frame_height = maxf(bounds.size.y / vertical_fill, bounds.size.x / (aspect * 0.86))
	camera_distance = bounds.size.z + frame_height
	camera.near = maxf(camera_distance * 0.001, 0.001)
	camera.far = maxf(camera_distance * 12, 10)
	set_zoom(zoom_factor)

func _gui_input(event: InputEvent) -> void:
	if actor != null and gestures.handle_pointer(event):
		accept_event()

func rotate_by(delta_x: float) -> void:
	_orbit(Vector2(delta_x, 0.0))

func _orbit(delta: Vector2) -> void:
	var angles := OrbitInput.angles(yaw, pitch, delta)
	yaw = angles.x
	pitch = angles.y
	_frame_pose()

func _zoom_by(distance_factor: float) -> void:
	if is_finite(distance_factor) and distance_factor > 0.0:
		set_zoom(zoom_factor / distance_factor)

func reset_camera() -> void:
	gestures._clear_pointer()
	yaw = 0.0
	pitch = 0.0
	zoom_factor = 1.0
	_frame_pose()

func set_zoom(factor: float) -> void:
	# Battle zoom is a distance multiplier. Here the magnifier uses 2 for 2×.
	zoom_factor = clampf(factor, 1.0 / OrbitInput.ZOOM_LIMITS.y, 1.0 / OrbitInput.ZOOM_LIMITS.x)
	camera.size = frame_height / zoom_factor
	# Orthographic zoom changes size. Keep the nearest wing in front of the lens.
	camera.position = camera_target + camera.basis.z * (camera_distance / minf(zoom_factor, 2.0))
	arena_background.set_orbit(yaw, pitch, zoom_factor)
	reset_button.visible = not (is_zero_approx(yaw) and is_zero_approx(pitch) and is_equal_approx(zoom_factor, 1.0))
	if is_instance_valid(zoom_button):
		var zoomed := zoom_factor > 1.0 and not is_equal_approx(zoom_factor, 1.0)
		zoom_button.set_pressed_no_signal(zoomed)
		zoom_button.tooltip_text = "Zoom out (normal view)" if zoomed else "Zoom in (2×)"

func set_summary_skin(id: String) -> void:
	if id == skin_id:
		return
	if not skin_overrides.is_empty():
		Skins.SKINS[skin_id].model.restore(skin_overrides)
		skin_overrides.clear()
	skin_id = id
	_apply_summary_skin()


func _apply_summary_skin() -> void:
	if actor == null or not skin_overrides.is_empty():
		return
	skin_overrides = Skins.apply_model(actor, requested_key, skin_id)


func _clear_actor() -> void:
	gestures._clear_pointer()
	yaw = 0.0
	pitch = 0.0
	reset_button.hide()
	zoom_factor = 1.0
	if is_instance_valid(zoom_button):
		zoom_button.set_pressed_no_signal(sprite_zoomed)
		zoom_button.tooltip_text = "Zoom out (normal view)" if sprite_zoomed else "Zoom in (2×)"
		zoom_button = null
	skin_id = ""
	skin_overrides.clear()
	configured_player = null
	idle_bounds = AABB()
	base_transforms.clear()
	super._clear_actor()
	tooltip_text = "Drag to orbit · Scroll or pinch to zoom"
	preview_floor.hide()
	_update_menu()
