extends RefCounted
## Visual layer for the NPC side of explicitly scripted trainer encounters.
const MODEL := "res://assets/models/battle/story_armor/mewtwo_armor.glb"
const FRONT := "res://assets/models/battle/story_armor/mewtwo_front.png"
const PARTS := ["head", "neck", "spine_01", "spine_02", "hips",
	"left_arm_01", "left_arm_02", "right_arm_01", "right_arm_02",
	"left_leg_01", "left_leg_02", "right_leg_01", "right_leg_02"]
# GLB Y up to the actor's negative Z up rest frame.
const REST_FRAME := Transform3D(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, Vector3.ZERO)

static func enabled(response: Dictionary) -> bool:
	var options: Variant = response.get("battleOptions")
	return options is Dictionary and is_same(options.get("storyMewtwoArmor"), true) \
		and not options.get("teamPreview", false) and not response.get("isRematch", false)

static func attach(actor: Node3D) -> Node3D:
	var rig := actor.find_child("Skeleton3D", true, false) as Skeleton3D
	var scene := load(MODEL) as PackedScene
	if not rig or not scene:
		return null
	var armor := scene.instantiate() as Node3D
	# Internal children inherit summon, substitute and faint visibility but stay
	# out of the paired material pass, which traverses the original packed tree.
	actor.add_child(armor, false, Node.INTERNAL_MODE_BACK)
	for part: String in PARTS:
		var plate := armor.get_node_or_null(part) as MeshInstance3D
		var bone := rig.find_bone(part)
		if bone < 0 or not plate or not plate.mesh:
			armor.free()
			return null
		var mount := BoneAttachment3D.new()
		armor.add_child(mount)
		mount.use_external_skeleton = true
		mount.external_skeleton = mount.get_path_to(rig)
		mount.bone_name = part
		plate.reparent(mount, false)
		plate.transform = rig.get_bone_global_rest(bone).affine_inverse() * REST_FRAME
		if part == "head":
			_pulse_visor(plate)
	return armor

static func _pulse_visor(helmet: MeshInstance3D) -> void:
	for surface in helmet.mesh.get_surface_count():
		var source := helmet.get_active_material(surface) as StandardMaterial3D
		if not source or source.resource_name != "glow":
			continue
		var glow := source.duplicate() as StandardMaterial3D
		helmet.set_surface_override_material(surface, glow)
		glow.emission_energy_multiplier = 0.65
		var pulse := helmet.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		pulse.tween_property(glow, "emission_energy_multiplier", 1.45, 1.2)
		pulse.tween_property(glow, "emission_energy_multiplier", 0.65, 1.2)
