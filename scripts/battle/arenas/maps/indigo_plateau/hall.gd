extends "res://scripts/battle/arenas/shared/octagonal_gym.gd"
## Architectural details repeated along the Indigo Plateau procession.
var brass := matte(Color("ba853e"))
var ivory := matte(Color("bfb6ad"))
var shadow := matte(Color("191727"))
var candle := matte(Color("ffd993"), 0.9)
var orb := SphereMesh.new()

func pillar(bay: Node3D, x: float, stone: Material, trim: Material) -> void:
	var pier := group(bay, "LeagueColumn", Vector3(x, 0, 1.26))
	cylinder(pier, stone, Vector3(0, 5.2, 0), 0.82, 9.5, 0.71)
	for y in [0.48, 9.98]:
		box(pier, stone, Vector3(0, y, 0), Vector3(2.12, 0.96, 2.12))
		cylinder(pier, trim, Vector3(0, y + (0.62 if y < 1 else -0.62), 0), 1.04, 0.29)

func doorway(bay: Node3D, trim: Material, panel: Material) -> void:
	var doors := group(bay, "Passage", Vector3(0, 0, 0.69))
	box(doors, shadow, Vector3(0, 3.92, 0), Vector3(7.7, 7.84, 0.85))
	for side in [-1, 1]:
		box(doors, panel, Vector3(side * 1.6, 3.6, 0.48), Vector3(3.08, 7.2, 0.27))
		box(doors, trim, Vector3(side * 3.64, 3.92, 0.6), Vector3(0.43, 7.84, 0.68))
		box(doors, trim, Vector3(side * 0.33, 3.11, 0.67), Vector3(0.14, 1.38, 0.13))
	box(doors, trim, Vector3(0, 7.87, 0.58), Vector3(8.76, 0.45, 0.87))

func pennant(bay: Node3D, x: float, cloth: Material, trim: Material) -> void:
	var flag := group(bay, "Standard", Vector3(x, 5.35, 0.78))
	box(flag, cloth, Vector3.ZERO, Vector3(3.0, 6.3, 0.16))
	for y in [-2.84, 2.84]:
		box(flag, trim, Vector3(0, y, 0.1), Vector3(3.15, 0.22, 0.14))
	for i in 3:
		box(flag, trim, Vector3(0, 1.49 * (i - 1), 0.11), Vector3.ONE * (1.32 if i == 1 else 0.53) * Vector3(1,1,0.12)).rotation.z = PI / 4

func drape(bay: Node3D, x: float, cloth: Material, clasp: Material) -> void:
	var curtain := group(bay, "Curtain", Vector3(x, 0, 1.22))
	for i in 7:
		var y := 0.38 + 0.12 * absf(i - 3)
		cylinder(curtain, cloth, Vector3((i - 3) * 0.56, 5.25 + y * 0.5, 0), 0.42, 10.5 + y, 0.34)
	box(curtain, clasp, Vector3(0, 3.12, 0.37), Vector3(4.22, 0.29, 0.17))
	box(curtain, clasp, Vector3(0, 3.12, 0.55), Vector3(0.75, 0.75, 0.23)).rotation.z = PI / 4

# Heraldic sculptures found in the ice, dragon and champion chambers.
func guardian(bay: Node3D, x: float, body: Material, plinth: Material, eyes: Material) -> void:
	var bird := group(bay, "WingedSentinel", Vector3(x, 0, 2.54))
	bird.rotation.y = -signf(x) * 0.55
	box(bird, plinth, Vector3(0, 0.43, 0), Vector3(2.96, 0.86, 2.94))
	cylinder(bird, plinth, Vector3(0, 1.49, 0), 1.12, 1.42, 0.85)
	box(bird, body, Vector3(0, 2.23, 0), Vector3(2.53, 0.36, 2.53))
	prop(bird, orb, body, Vector3(0, 3.63, 0), Vector3(1.95, 2.72, 1.89))
	prop(bird, orb, body, Vector3(0, 5.1, 0.43), Vector3(1.56, 1.62, 1.57))
	cylinder(bird, body, Vector3(0, 4.99, 1.49), 0.42, 1.22, 0.04).rotation.x = 1.77
	for side in [-1, 1]:
		prop(bird, orb, eyes, Vector3(side * 0.45, 5.29, 1.05), Vector3.ONE * 0.25)
		cylinder(bird, body, Vector3(side * 0.49, 5.83, 0.23), 0.28, 1.34, 0).rotation.z = -side * 0.32
		for i in 3:
			var wing := cylinder(bird, body, Vector3(side * (1.27 + i * 0.24), 4.85 - i * 0.53, -0.42), 0.7, 4.2 - i * 0.33, 0)
			wing.scale.z = 0.46
			wing.rotation.z = -side * (0.4 + i * 0.34)

func league_room(id: String, wall: Material, trim: Material, shader: Shader) -> Node3D:
	var arena := chamber(id.capitalize() + "Arena", "kanto_indigo_plateau_" + id, wall, trim, shader)
	var floor_mesh := arena.get_node("BattleFloor") as MeshInstance3D
	floor_mesh.material_override.set_shader_parameter("gallery_angle", YAW)
	return arena
