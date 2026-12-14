extends SceneTree
const Arenas = preload("res://scripts/battle/arenas/arena_catalog.gd")
const Renderer = preload("res://scripts/battle/battle_ui/experimental_battle_3d.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	create_timer(60).timeout.connect(func(): quit(2))
	assert(Arenas.resolve("auto", &"pvp_stadium", "pvp") == "stadium")
	var settings := root.get_node("SettingsManager")
	settings.battle_presentation_mode = "3d"
	settings.battle_3d_camera_motion = false
	var stage := Renderer.new()
	root.add_child(stage)
	stage.set_process(false)
	stage.arena_id = "stadium"
	stage.viewport = SubViewport.new()
	stage.add_child(stage.viewport)
	stage.viewport.size = Vector2i(1280, 720)
	stage.size = Vector2(stage.viewport.size)
	var world := Node3D.new()
	stage.world = world
	stage.viewport.add_child(world)
	stage.camera = Camera3D.new()
	world.add_child(stage.camera)
	stage.camera.fov = Arenas.CAMERA_FOV
	stage.visual_bounds.fixture = {"idle": {"min": [-0.5, 0, -0.5], "size": [1, 4, 1]}}
	for index in 2:
		stage.actors[index] = Node3D.new()
		world.add_child(stage.actors[index])
		stage.identities[index] = "fixture"
	var arena := Arenas.build("stadium", world)
	world.add_child(arena)
	var audience := arena.get_node("StadiumAudience")
	var background := audience.get_node("BackgroundCrowd") as MultiMeshInstance3D
	assert(background.multimesh.instance_count == 4 * 9 * 65)
	assert(background.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(audience.get_child_count() == 97)
	var sides := [0, 0, 0, 0]
	var meshes: Array[MeshInstance3D] = []
	for spectator in audience.get_children():
		if spectator == background:
			continue
		var position: Vector3 = spectator.position
		var side := 0 if position.z < -19 else (2 if position.z > 19 else (1 if position.x < 0 else 3))
		sides[side] += 1
		assert((spectator.basis * Vector3.BACK).dot(Vector3(-position.x, 0, -position.z).normalized()) > 0.99)
		assert(spectator.has_node("Character/CharacterArmature/Skeleton3D"))
		assert(spectator.get_node("Character").find_children("Pistol", "MeshInstance3D", true, false).is_empty())
		for mesh in spectator.find_children("*", "MeshInstance3D", true, false):
			assert(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			meshes.append(mesh)
		# Headless tests have no camera visibility notifications.
		spectator.on_screen = true
		spectator.animation_player.active = true
		spectator.elapsed = 0.0
		spectator._process(0.5)
		assert(spectator.animation_player.current_animation == "Wave")
		spectator._process(4.0)
		assert(spectator.animation_player.current_animation == "Idle_Neutral")
	assert(sides == [24, 24, 24, 24])
	# Audience must remain outside the camera orbit and both combatants' sightlines.
	for yaw in range(0, 360, 10):
		for pitch in [-0.12, 0.0, 0.65]:
			for zoom in [Renderer.USER_CAMERA_ZOOM_MIN, 1.0, Renderer.USER_CAMERA_ZOOM_MAX]:
				# Use the game's fitted overview, including its current pitch and zoom limits.
				stage.user_camera_yaw = deg_to_rad(yaw)
				stage.user_camera_pitch = pitch
				stage.user_camera_zoom = zoom
				stage._update_camera(0)
				var camera := stage.camera.position
				for mesh in meshes:
					var inverse := mesh.global_transform.affine_inverse()
					var bounds := mesh.get_aabb()
					assert(not bounds.grow(0.12).has_point(inverse * camera))
					for side in 2:
						for height in [0.5, 2.0, 4.0]:
							assert(not bounds.intersects_segment(inverse * camera, inverse * (stage._position(side) + Vector3(0, height, 0))), "Audience occludes combatant at yaw=%s pitch=%s zoom=%s: %s" % [yaw, pitch, zoom, mesh.get_path()])
	stage.free()
	print("STADIUM_AUDIENCE_CHECK_OK 96 animated supporters, crowd batch, four sides and camera orbit")
	quit()
