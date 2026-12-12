extends SceneTree
## Offline story costume viewer. It never writes to the model pack or player data.

const CATALOG := "res://data/model_pair_release_v16_catalog.json"
const ARMOR := "res://tools/story_armor/mewtwo_armor.glb"
const ACTIONS := ["idle", "physical_attack", "physical_attack_2", "special_attack", "damage"]
const PARTS := ["head", "neck", "spine_01", "spine_02", "hips",
	"left_arm_01", "left_arm_02", "right_arm_01", "right_arm_02",
	"left_leg_01", "left_leg_02", "right_leg_01", "right_leg_02"]
# The armor GLB uses Y up, the actor's skeleton uses negative Z up.
const REST_FRAME := Transform3D(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, Vector3.ZERO)

var rig: Skeleton3D
var player: AnimationPlayer
var armor: Node3D
var camera: Camera3D
var yaw := -0.5
var zoom := 3.1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not _load_actor(args[0]):
		push_error("Pass the local v16 Mewtwo base PCK after --")
		quit(1)
		return
	if not _fit():
		push_error("Armor attachment check failed")
		quit(1)
		return
	if DisplayServer.get_name() == "headless":
		if not await _check_poses():
			push_error("Armor pose check failed")
			quit(1)
			return
		print("Verified %d armor parts in %d poses" % [PARTS.size(), ACTIONS.size() * 9])
		quit()
		return
	root.title = "Mewtwo  |  Story armor     •     Drag to rotate     Scroll to zoom     1–5 poses     Space toggles armor"
	root.msaa_3d = Viewport.MSAA_4X
	_lighting()
	camera = Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	root.window_input.connect(_input_event)
	player.animation_finished.connect(func(_action): player.play("idle", 0.15))
	_play(0)

func _load_actor(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	for asset: Dictionary in catalog.assets:
		if asset.asset_id != "pokemon_3d:mewtwo:base":
			continue
		if FileAccess.get_sha256(path) != asset.sha256:
			return false
		if not ProjectSettings.load_resource_pack(path, false):
			return false
		var scene := load(asset.pair_manifest.resource_root + "/models/normal.scn") as PackedScene
		if not scene:
			return false
		var actor := scene.instantiate()
		root.add_child(actor)
		rig = actor.find_child("Skeleton3D", true, false) as Skeleton3D
		player = actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		return rig != null and player != null and rig.find_bone("waist") >= 0 and rig.find_bone("tail_12") >= 0
	return false

func _fit() -> bool:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ARMOR, state) != OK:
		return false
	armor = document.generate_scene(state) as Node3D
	if not armor:
		return false
	root.add_child(armor)
	if armor.get_child_count() != PARTS.size():
		return false
	for part: String in PARTS:
		var plate := armor.get_node_or_null(part) as MeshInstance3D
		var bone := rig.find_bone(part)
		if bone < 0 or not plate or not plate.mesh:
			push_error("Missing mesh or joint for " + part)
			return false
		# Keep attachments outside the actor, including its material response pass.
		var mount := BoneAttachment3D.new()
		armor.add_child(mount)
		mount.use_external_skeleton = true
		mount.external_skeleton = mount.get_path_to(rig)
		mount.bone_name = part
		plate.reparent(mount, false)
		plate.transform = rig.get_bone_global_rest(bone).affine_inverse() * REST_FRAME
	return true

func _check_poses() -> bool:
	for action: String in ACTIONS:
		if not player.has_animation(action):
			return false
		player.play(action)
		player.pause()
		for step in 9:
			player.seek(player.current_animation_length * step / 8.0, true)
			await process_frame
			for mount: BoneAttachment3D in armor.get_children():
				var bone := mount.bone_idx
				if bone < 0:
					return false
				var target := rig.global_transform * rig.get_bone_global_pose(bone)
				if not mount.global_transform.is_equal_approx(target):
					push_error("%s / pose %d / %s" % [action, step, mount.bone_name])
					return false
	return true

func _lighting() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("202039")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8dbff")
	env.ambient_light_energy = 0.45
	world.environment = env
	root.add_child(world)
	for spec in [[Vector3(-36, -38, 0), 1.07, Color("fff4df")],
			[Vector3(-20, 63, 0), 0.49, Color("95c8ff")],
			[Vector3(-22, 155, 0), 1.75, Color("cbb6ff")]]:
		var light := DirectionalLight3D.new()
		root.add_child(light)
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.light_color = spec[2]

func _play(index: int) -> void:
	player.stop()
	player.play(ACTIONS[index])

func _input_event(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.009
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(0.9, zoom - 0.15)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(5.5, zoom + 0.15)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			quit()
		elif event.keycode == KEY_SPACE:
			armor.visible = not armor.visible
		elif event.keycode >= KEY_1 and event.keycode <= KEY_5:
			_play(event.keycode - KEY_1)

func _process(_delta: float) -> bool:
	if camera:
		var center := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("waist")).origin
		var tail := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("tail_12")).origin
		var right := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		# Leave room for the tail at full length. Focus zoomed views on the helmet.
		center += right * (tail - center).dot(right) * 0.32 * smoothstep(1.7, 3.1, zoom)
		center.y += clampf((2.85 - zoom) * 0.32, 0.0, 0.63)
		camera.size = zoom
		camera.position = center + Vector3(0, 1.05, 7).rotated(Vector3.UP, yaw)
		camera.look_at(center)
	return false
