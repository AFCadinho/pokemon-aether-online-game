extends SceneTree

const Pair = preload("res://scripts/services/model_pair_pack.gd")
const CloneSkin = preload("res://tools/clone_skin_preview/model_skin.gd")
# Camera centre, orthographic width, elevation in degrees.
const SHOTS = {
	"charizard": [Vector3(0, 1.63, -0.37), 3.68, 7.0],
	"blastoise": [Vector3(0, 0.74, 0), 2.1, 13.0],
	"venusaur": [Vector3(0, 0.92, 0), 2.95, 6.0],
}
var stage := SubViewport.new()
var camera := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _setup() -> void:
	stage.size = Vector2i(640, 640)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.msaa_3d = Viewport.MSAA_4X
	root.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("edf1ff")
	env.ambient_light_energy = 0.59
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	for spec in [
		[Vector3(-36, -38, 0), 0.98, Color("fff4df")],
		[Vector3(-20, 63, 0), 0.54, Color("bcdfff")],
		[Vector3(-22, 155, 0), 1.28, Color("dfd6ff")],
	]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.rotation_degrees = spec[0]
		light.light_color = spec[2]
		light.light_energy = spec[1]


func _render(folder: String, output: String, count: int) -> bool:
	var asset = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("asset.json")))
	if not asset is Dictionary or asset.get("appearances", []).is_empty():
		return false
	var species: String = asset.appearances[0].get("runtime_identity", "")
	if not SHOTS.has(species):
		return false
	var pck := folder.path_join("candidate.pck")
	var error := Pair.mount_checked(pck, asset, Pair.inspect(pck, asset))
	if not error.is_empty():
		printerr(error)
		return false
	var model: Node = load(asset.pair_manifest.resource_root + "/models/normal.scn").instantiate()
	stage.add_child(model)
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	player.play("idle")
	player.pause()
	var target: Vector3 = SHOTS[species][0]
	camera.size = SHOTS[species][1]
	var previous := []
	for variant in ["original", "clone"]:
		if variant == "clone":
			previous = CloneSkin.apply(model, species)
			if previous.is_empty():
				return false
		for i in count:
			var angle := TAU * i / count
			var offset := Vector3.BACK.rotated(Vector3.LEFT, deg_to_rad(SHOTS[species][2]))
			camera.look_at_from_position(target + offset.rotated(Vector3.UP, angle) * 6, target)
			player.seek(fposmod(2.0 * i / count, 1.0) * player.current_animation_length, true)
			await RenderingServer.frame_post_draw
			var frame := stage.get_texture().get_image()
			var name := "%s-%s-%02d.webp" % [species, variant, i]
			if frame.save_webp(output.path_join(name), true, 0.94) != OK:
				return false
	var restored := CloneSkin.restore(previous)
	model.free()
	if not restored:
		return false
	print(species, " OK")
	return true


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or args[1].to_int() <= 0:
		printerr("Expected OUTPUT_DIR FRAME_COUNT PACK_DIR ...")
		quit(1)
		return
	_setup()
	for folder in args.slice(2):
		if not await _render(folder, args[0], args[1].to_int()):
			printerr("Preview failed for ", folder)
			quit(1)
			return
	quit()
