extends "res://scripts/battle/arenas/maps/sevii/scenery.gd"
## The first five metres stay clear for the battle stage. Tall scenery wraps
## around the outside of the orbit so the reverse camera has its own skyline.
const FloorShader = preload("res://scripts/battle/arenas/maps/sevii/floor.gdshader")
const FLOORS := {
	"town": ["c79c71", "ffe3a3"],
	"beach": ["e3b073", "ffebba"],
	"ocean": ["106a9b", "30e6d1"],
	"meadow": ["b1ce62", "39995e"],
	"kindle": ["884d37", "e3a060"],
	"berry": ["accc63", "237552"],
	"pattern": ["bde15e", "298755"],
	"canyon": ["c26941", "efa962"],
	"ruins": ["d8c487", "529353"],
	"ember": ["392137", "794352"],
	"icefall": ["4281ac", "b6ecf5"],
	"icefall_water": ["112f64", "57cde4"],
	"lost": ["281c42", "67527d"],
	"tanoby": ["72504b", "bd976b"],
	"warehouse": ["464154", "798598"],
	"tower": ["243048", "6485a6"],
	"crater": ["562d38", "a05350"],
	"summit": ["975858", "fbc77a"],
	"depths": ["071b45", "178dae"],
	"birth": ["16566d", "55a99c"],
}
const TOWER_LIGHTS := ["35faff", "90f991", "ff7688", "da85ff", "ff9d45", "569aff", "fa57a9", "ffe078"]
const GREEN := ["196856", "218c59", "409f4b", "76b847"]
var location := ""
var theme := ""
var accent := Color("78eee9")
var arena: Node3D


func build() -> Node3D:
	theme = "tower" if location.begins_with("trainer_tower_") else location
	arena = Node3D.new()
	arena.name = "Sevii" + location.to_pascal_case()
	arena.set_meta("surface_height", 0.0)
	rng.seed = theme.hash()
	if theme == "tower":
		accent = Color(TOWER_LIGHTS[int(location.right(2).left(1)) - 2])
	elif theme in ["ember", "kindle", "crater"]:
		accent = Color("ff6b26")
	elif theme == "lost":
		accent = Color("ac67ff")
	elif theme == "birth":
		accent = Color("ff8bb7")
	var sea := theme in ["ocean", "icefall_water", "depths"]
	if sea or theme in ["beach", "town", "meadow", "ruins", "birth"]:
		_floor("Sea", 210.0, 0.0 if sea else -0.29, true)
	if not sea:
		_floor("BattleFloor", _diameter(), 0.0, false)
	match theme:
		"town", "beach", "ocean", "meadow", "berry", "pattern", "ruins":
			_coast()
		"ember", "icefall", "icefall_water", "lost", "depths":
			_grotto()
		"kindle", "crater", "canyon":
			_badlands()
		"warehouse", "tower", "tanoby":
			_interior()
		"summit", "birth":
			_heights()
	assemble(arena)
	if theme not in ["warehouse", "tower", "ocean", "beach", "town", "canyon"]:
		for i in 48:
			form(
				"rock",
				radial(i * 2.4, randf_between(7, 16), -0.4),
				Vector3.ONE * randf_between(0.03, 0.09),
				accent,
				Basis.IDENTITY,
				"flecks"
			)
	assemble(arena, false)
	return arena


func _diameter() -> float:
	match theme:
		"beach", "birth":
			return 24.0
		"town", "meadow", "ruins":
			return 43.0 * SKYLINE.x
		"summit":
			return 18.0
	return 86.0 * SKYLINE.x


func _floor(label: String, diameter: float, y: float, sea: bool) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = diameter * 0.5
	mesh.bottom_radius = mesh.top_radius * 1.01
	mesh.radial_segments = 64
	mesh.height = 0.8
	var material := ShaderMaterial.new()
	material.shader = FloorShader
	var palette: Array = FLOORS["ocean" if sea and theme not in ["icefall_water", "depths"] else theme]
	material.set_shader_parameter("soil", Color(palette[0]))
	material.set_shader_parameter("highlights", Color(palette[1]))
	material.set_shader_parameter("stripe", accent)
	material.set_shader_parameter("sea", sea)
	material.set_shader_parameter("grass", theme in ["meadow", "berry", "ruins", "pattern"])
	material.set_shader_parameter("paved", theme in ["tower", "warehouse", "tanoby"])
	material.set_shader_parameter("patterned", theme == "pattern")
	material.set_shader_parameter("track", theme == "tower")
	material.set_shader_parameter("triangle", theme == "birth" and not sea)
	material.set_shader_parameter("magma", theme in ["crater", "ember"])
	material.set_shader_parameter("ice", theme == "icefall")
	var surface := MeshInstance3D.new()
	surface.name = label
	surface.mesh = mesh
	surface.position.y = y - mesh.height * 0.5
	surface.material_override = material
	arena.add_child(surface)


func _palm(p: Vector3, scale: float) -> void:
	var base := p
	var lean := radial(randf_between(0, TAU), 0.95 * scale)
	for j in 8:
		var t := (j + 1) / 8.0
		var q := p + Vector3.UP * 4.1 * scale * t + lean * t * t
		between(base, q, scale * (0.53 - t * 0.24), Color("965538") if j % 2 else Color("be7d4a"), "taper")
		base = q
	for j in 12:
		var ray := radial(j * 2.4, randf_between(2.0, 3.25) * scale)
		var elbow := base + ray * 0.44 + Vector3.UP * scale * randf_between(0.3, 1.3)
		var tip := base + ray - Vector3.UP * scale * randf_between(-0.2, 1.1)
		var color := Color(choose(GREEN))
		between(base, elbow, scale * 0.39, color, "post", "wind")
		between(elbow, tip, scale * 0.83, color.lightened(0.08), "point", "wind")
		for k in 4:
			var start := elbow.lerp(tip, k / 5.0)
			var side := ray.cross(Vector3.UP) * (0.24 - k * 0.04)
			for sign_x in [-1, 1]:
				between(
					start,
					start + side * float(sign_x) + ray * 0.14 - Vector3.UP * scale * 0.22,
					0.28 * scale,
					color,
					"point",
					"wind"
				)
	for k in 3:
		form("rock", base + radial(k * 2.1, 0.24, -0.2) * scale, Vector3.ONE * 0.48 * scale, Color("713a27"))


func _shrub(p: Vector3, scale: float) -> void:
	for i in 6:
		var q := p + radial(i * 2.4, 0.44, randf_between(0.13, 0.51)) * scale
		form("rock", q, Vector3(1.05, 0.86, 1.1) * scale, Color(choose(GREEN)), Basis.IDENTITY, "wind")
		if theme == "berry":
			form(
				"rock",
				q + Vector3.UP * 0.42 * scale,
				Vector3.ONE * scale * 0.26,
				Color(choose(["e94753", "ff7941", "ffc244"]))
			)


func _clouds(y: float) -> void:
	for i in 17:
		var p := radial(i * 2.4, 49, y + randf_between(-2.2, 2.2))
		for j in 6:
			form(
				"rock",
				p + radial(j * 2.4, 4, randf_between(-1.0, 1.0)),
				Vector3(10, randf_between(2.0, 5.0), 7),
				Color("fff3dc")
			)


func _coast() -> void:
	var forest := theme in ["berry", "pattern"]
	if not forest:
		_clouds(6.7)
		for j in 17:
			form(
				"rock",
				radial(j * 2.4, 45, -0.42),
				Vector3(randf_between(11, 23), randf_between(3, 10), 14),
				Color(choose(["45958a", "3a807e", "85b07d"]))
			)
	if theme == "ocean" or theme == "beach":
		for j in 7:
			var p := radial(j * TAU / 7.0 + 0.12, 24 + 4 * sin(j * 9.0), -0.8)
			form("rock", p, Vector3(13.5, 2.9, 10), Color("eed392"))
			for k in 8:
				_shrub(p + radial(k * 2.4, 2.4, 1.25), 1.1)
			_palm(p + Vector3.UP * 1.9, 1.1)
			_palm(p + radial(j * 1.8, 2, 1.6), 0.73)
		for j in 5:
			var boat := radial(j * TAU / 5.0 + 0.47, 17, -0.17)
			var basis := Basis(Vector3.UP, j * TAU / 5.0 + 0.47)
			form("rock", boat, Vector3(3.0, 0.79, 1.1), Color("914738"), basis)
			between(boat, boat + Vector3.UP * 2.9, 0.064, Color("503249"))
			for i in 12:
				var w := 1.24 - i * 0.085
				block(
					boat + basis * Vector3(-w / 2, 0.64 + i * 0.19, 0),
					Vector3(w, 0.197, 0.05),
					Color("fff5d5") if i != 3 else Color("e45f4b"),
					basis
				)
		if theme == "ocean":
			assemble(arena)
			for j in 35:
				var p := radial(j * 2.4, randf_between(7.5, 12.0), -0.18)
				var coral := Color(choose(["dc5475", "fba66f", "338c98"]))
				for k in 5:
					var q := p + radial(k * 1.3, 0.28, randf_between(0.35, 0.71))
					between(p, q, 0.1, coral)
					between(q, q + Vector3.UP * 0.21, 0.09, coral)
			assemble(arena, false)
			return
		for i in 6:
			var islet := radial(i * TAU / 6.0 + 0.67, 16.3, -0.26)
			form("rock", islet, Vector3(4.5, 1.08, 4.0), Color("eac27a"))
			_palm(islet + Vector3.UP * 0.49, 0.88)
	if forest:
		for i in 66:
			var p := radial(i * 2.4, randf_between(17.2, 30.0))
			var h := randf_between(4.0, 7.3)
			between(
				p, p + Vector3.UP * h, randf_between(0.7, 1.65), Color(choose(["5b3b40", "7b5441", "613537"])), "taper"
			)
			for k in 4:
				var crown := p + radial(k * 1.57, 1.6, h + cos(k * 3.0))
				form("rock", crown, Vector3(5, 4.7, 5), Color(choose(GREEN)), Basis.IDENTITY, "wind")
				if k % 2 == 0:
					between(crown, crown - Vector3.UP * randf_between(3, 6), 0.08, Color("276252"), "post", "wind")
			_shrub(p, 2.8)
	if theme == "town":
		for j in 10:
			var angle := j * TAU / 10 + 0.16
			_house(radial(angle, 18), angle + PI, j)
			_palm(radial(angle + 0.23, 17.4), randf_between(0.85, 1.28))
	elif theme == "ruins":
		for j in 18:
			var a := j * TAU / 18.0 + 0.16
			var h := 5.2 if j % 3 != 2 else randf_between(1.3, 3.8)
			_pillar(radial(a, 17), h)
			if j % 3 == 0:
				block(
					radial(a + PI / 18, 16.74, h + 0.2),
					Vector3(8, 0.54, 1.68),
					Color("b8a489"),
					Basis(Vector3.UP, a + PI / 18)
				)
				_shrub(radial(a, 17, h + 0.5), 1.25)
	elif theme == "meadow":
		for j in 11:
			_palm(radial(0.6 * j, 18), randf_between(0.8, 1.4))
	for j in 40:
		if theme != "beach" or j % 3 == 0:
			_shrub(
				radial(j * 2.4, randf_between(9.4, 11.4) if theme == "beach" else randf_between(11.0, 16.0)),
				randf_between(0.8, 1.52)
			)
	assemble(arena)
	for j in 230 if android_quality == "low" else 540:
		var p := radial(j * 2.4, randf_between(6.8, 11.8))
		if theme in ["town", "beach"] and j % 2 == 1:
			form("rock", p, Vector3(0.18, 0.095, 0.14), Color("fff5ce"))
			continue
		if theme == "pattern":
			p.x = snappedf(p.x, 1.7) + randf_between(-0.25, 0.25)
		for k in 4:
			between(p, p + radial(k * 1.71, 0.21, randf_between(0.2, 0.46)), 0.14, Color(choose(GREEN)), "point", "wind")
		if j % 4 == 0:
			form(
				"rock",
				p + Vector3.UP * 0.34,
				Vector3(0.24, 0.15, 0.24),
				Color(choose(["fff1bc", "ff7586", "ffbe29"])),
				Basis.IDENTITY,
				"wind"
			)


func _house(p: Vector3, yaw: float, index: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var roof := Color(["d95138", "347495", "eba648"][index % 3])
	block(p + Vector3.UP * 1.75, Vector3(6, 3.5, 5), Color("ffe7ac"), b)
	for i in 9:
		block(
			p + Vector3.UP * (3.46 + i * 0.181),
			Vector3(7 - i * 0.29, 0.22, 6 - i * 0.57),
			roof.lightened(0.055 * (i % 2)),
			b
		)
	for x in [-2, 2]:
		block(p + b * Vector3(x, 1.86, 2.51), Vector3(1.36, 1.51, 0.1), Color("a85837"), b)
		for k in [-0.29, 0.29]:
			block(p + b * Vector3(x + k, 1.86, 2.58), Vector3(0.48, 1.26, 0.07), Color("4789ac"), b)
		block(p + b * Vector3(x, 1.07, 2.64), Vector3(1.6, 0.16, 0.35), Color("98594a"), b)
	block(p + b * Vector3(0, 1.2, 2.58), Vector3(1.34, 2.4, 0.16), Color("814541"), b)
	block(p + b * Vector3(0, 2.59, 2.86), Vector3(2, 0.21, 1.3), roof, b)


func _pillar(p: Vector3, h: float) -> void:
	between(p, p + Vector3.UP * h, 1.36, Color("b19d80"))
	for y in [0.26, 0.63, h - 0.55, h - 0.15]:
		block(p + Vector3.UP * y, Vector3(1.84, 0.31, 1.84), Color("e4c698"))


func _grotto() -> void:
	var fire := theme == "ember"
	var mist := theme == "lost"
	var deep := theme == "depths"
	var wall := Color("47233a") if fire else Color("332449") if mist else Color("1e4169")
	for i in 48:
		var a := i * TAU / 48.0
		var b := Basis(Vector3.UP, a)
		var h := randf_between(9, 14)
		form("taper", radial(a, 24, h / 2 - 1), Vector3(7, h + 2, 7), wall.lightened(randf_between(0, 0.12)), b)
		form("point", radial(a, 18.3, 7.4), Vector3(1.7, randf_between(4, 9), 1.7), wall, b.rotated(Vector3.RIGHT, PI))
		var p := radial(a, 16, 0)
		form("rock", p, Vector3(5, randf_between(1.8, 4.4), 4), wall.lightened(0.13), b)
		if (i + 2) % 6 == 0 and not mist:
			var width := 5.2 if deep else 3.2
			var flow := Color("fe5218") if fire else Color("46acdf")
			block(radial(a, 16.9, 4.0), Vector3(width, 9, 0.6), flow, b, "glow" if fire else "waterfall")
			for j in 17:
				form(
					"rock",
					(
						radial(a, 15.2, 0.48)
						+ (
							b
							* Vector3(
								randf_between(-width, width) * 0.63, randf_between(-0.2, 0.42), randf_between(-1.5, 1.3)
							)
						)
					),
					Vector3(1, 0.73, 1),
					flow.lightened(0.46),
					b,
					"steam" if fire else "wind"
				)
		if i % 6 == 1 and mist:
			var center := radial(a, 15.6, 0)
			for k in 13:
				var turn := PI * k / 12.0
				var arch := center + b * Vector3(cos(turn) * 2.6, 2.7 + sin(turn) * 2.6, 0)
				block(arch, Vector3(1.23, 0.67, 1.26), wall.lightened(0.23), b * Basis(Vector3.BACK, turn))
			for x in [-2.6, 2.6]:
				_pillar(center + b * Vector3(x, 0, 0), 2.6)
		if i % 3 == 0 or deep or (i + 2) % 6 == 0:
			continue
		for j in 3:
			var base := radial(a + randf_between(-0.09, 0.09), randf_between(10.2, 15.8), -0.18)
			var height := randf_between(0.4, 1.65) if base.length() < 14.2 else randf_between(1.1, 4.5)
			var dir := (Vector3.UP + radial(a + j * 1.6, randf_between(0, 0.25))).normalized()
			var end := base + dir * height
			var diameter := height * 0.36
			between(base, end, diameter, accent.darkened(0.32), "post", "glow")
			between(end, end + dir * diameter, diameter, accent.lightened(0.34), "point", "glow")
	# Low islands of stone and ice break up the shore in the near field.
	assemble(arena)
	for j in 55:
		var scale := randf_between(0.2, 1.25)
		form(
			"rock",
			radial(j * 2.4, randf_between(7, 11), -0.05),
			Vector3(scale * 1.7, scale * 0.64, scale),
			wall.lightened(0.15 if fire or mist else 0.62)
		)
	assemble(arena, false)
	if deep:
		for i in 11:
			_pillar(radial(i * TAU / 11.0, 15.2, -1.7), randf_between(4.0, 6.6))
	_light(accent, Vector3(-6, 2.4, -9), 3.2)
	_light(accent, Vector3(7, 2.8, 6), 2.4)


func _light(color: Color, p: Vector3, power: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = power
	lamp.omni_range = 9.0
	lamp.position = p
	arena.add_child(lamp)


func _badlands() -> void:
	var canyon := theme == "canyon"
	var rock := Color("ba6047") if canyon else Color("673a48")
	var cap := Color("f49e5c") if canyon else Color("995345")
	_clouds(8.6)
	for i in 21:
		var a := i * TAU / 21.0
		var p := radial(a, randf_between(20, 33))
		if canyon:
			var count := rng.randi_range(4, 13)
			for j in count:
				var scale := 10.1 - j * 0.42 + randf_between(-0.6, 0.6)
				form(
					"post",
					p + Vector3.UP * (j * 0.86),
					Vector3(scale, 0.9, scale),
					rock.lightened(randf_between(0, 0.16))
				)
				form("post", p + Vector3.UP * (j * 0.86 + 0.38), Vector3(scale + 0.1, 0.17, scale + 0.1), cap)
		else:
			form("rock", p, Vector3(14, randf_between(4, 11), 13), rock)
		for j in 5:
			var r := randf_between(7.5, 16)
			var size := randf_between(0.2, 0.82) if r < 12.5 else randf_between(1, 3.8)
			form(
				"rock",
				radial(a + j * 0.07, r),
				Vector3(1.6, 1.15, 1.1) * size,
				cap.lerp(rock, randf_between(0, 1)),
				Basis(Vector3.UP, j)
			)
	if canyon:
		for i in 16:
			var p := radial(i * 2.4, randf_between(9, 14))
			between(p, p + Vector3.UP * 1.4, 0.33, Color("487754"))
			for side in [-1, 1]:
				var q := p + Vector3(side * 0.36, 0.74, 0)
				between(p + Vector3.UP * 0.6, q, 0.21, Color("588651"))
				between(q, q + Vector3.UP * randf_between(0.22, 0.64), 0.21, Color("588651"))
		return
	for i in 3:
		var p := radial(i * TAU / 3 + (3.33 if theme == "kindle" else 2.88), 27)
		for k in 12:
			var size := 26.0 - k * 1.66
			form("taper", p + Vector3.UP * k * 0.78, Vector3(size, 1.38, size), rock.lightened((k % 3) * 0.043))
			for j in 7:
				form(
					"rock",
					p + radial(j * 0.9 + 0.045 * sin(k), size * 0.444, k * 0.78),
					Vector3(0.56, 1.45, 0.83),
					accent,
					Basis.IDENTITY,
					"glow"
				)
		for k in 9:
			form("rock", p + radial(k * 2.4, 1.4, 9.3), Vector3(3.2, 2, 3.2), Color("c39797"), Basis.IDENTITY, "steam")
	if theme == "crater":
		# A glowing sun behind the rim and a broken ring of molten vents.
		form("rock", Vector3(-16, 7.0, -54), Vector3.ONE * 6.3, Color("ffba49"), Basis.IDENTITY, "glow")
		for i in 64:
			form("rock", radial(i * TAU / 64, 9.3), Vector3(1.3, 0.42, 1.3), accent, Basis.IDENTITY, "glow")
		for j in 5:
			_light(accent, radial(j * TAU / 5.0, 11, 0.6), 1.15)
	else:
		for i in 6:
			for j in 5:
				form(
					"rock",
					radial(i * 1.05, 15) + radial(j * 1.4, 0.48),
					Vector3(1.1, 0.52, 0.8),
					Color("f1d0bc"),
					Basis.IDENTITY,
					"steam"
				)


func _interior() -> void:
	var tower := theme == "tower"
	var ruins := theme == "tanoby"
	var metal := Color("333552")
	var panels := Color("735849") if ruins else Color("444866")
	var lamps := accent if tower or ruins else Color("ff6134")
	var segments := 16
	for j in segments:
		var a := j * TAU / segments + 0.18
		var b := Basis(Vector3.UP, a)
		block(radial(a, 22, 6), Vector3(9, 13, 0.7), panels, b)
		block(radial(a, 21, 7), Vector3(8.6, 0.64, 1.5), metal, b)
		if ruins:
			_pillar(radial(a, 16), 6.8)
			block(
				radial(a + PI / segments, 15.7, 6.9),
				Vector3(6.6, 0.72, 1.8),
				Color("ae8975"),
				Basis(Vector3.UP, a + PI / segments)
			)
			for row in 6:
				block(
					radial(a, 20.7, 0.56 + row * 1.14),
					Vector3(8.2, 1.09, 0.6),
					panels.lightened(randf_between(0, 0.16)),
					b
				)
			_sigil(radial(a + PI / segments, 19.9, 3.3), Basis(Vector3.UP, a + PI / segments), j)
			for k in 4:
				form(
					"rock",
					radial(a + k * 0.11, randf_between(8.5, 13.5)),
					Vector3(1.15, 0.82, 1.1),
					panels.lightened(0.25)
				)
			continue
		block(radial(a, 19, 6.85), Vector3(6.8, 0.22, 0.5), Color("d8fbff"), b, "glow")
		if tower:
			for row in 5:
				var r := 15.4 + row
				block(radial(a, r, 0.47 + row * 0.59), Vector3(r * 0.405, 1.0, 1.12), metal, b)
				for k in 10:
					var spectator := radial(a + (k - 4.5) * 0.039, r, 1.24 + row * 0.59)
					form(
						"taper",
						spectator,
						Vector3(0.48, 0.63, 0.4),
						Color(choose(["dc6281", "4784bb", "71c7a6", "dab163", "876db6"]))
					)
					form(
						"rock",
						spectator + Vector3.UP * 0.46,
						Vector3.ONE * 0.4,
						Color(choose(["ecb981", "805043", "d49171"]))
					)
			for y in [0.85, 4.4, 6.42]:
				var r := 14.74 if y < 1 else 19.8
				block(radial(a, r, y), Vector3(r * 0.405, 0.16, 0.18), accent, b, "glow")
			if j % 2 == 0:
				block(radial(a, 19.6, 5.4), Vector3(5.8, 1.85, 0.38), Color("131a36"), b)
				for sign_x in [-1, 1]:
					for k in 4:
						for side in [-1, 1]:
							block(
								radial(a, 19.35, 5.4) + b * Vector3(sign_x * (0.66 + k * 0.52), side * 0.28, 0),
								Vector3(0.18, 0.77, 0.08),
								accent,
								b * Basis(Vector3.BACK, sign_x * side * 0.7),
								"glow"
							)
		else:
			if j % 4 == 0:
				# Recessed loading belt with metal rollers and hazard edging.
				block(radial(a, 14.1, 0.24), Vector3(4.8, 0.48, 5.9), metal, b)
				for k in 14:
					var roller := radial(a, 11.38 + k * 0.41, 0.51)
					between(roller - b.x * 2.26, roller + b.x * 2.26, 0.34, Color("98a3b8"))
					for side in [-1, 1]:
						block(
							roller + b.x * side * 2.34, Vector3(0.19, 0.38, 0.41), Color("efab29") if k % 2 else metal, b
						)
				for k in 15:
					block(radial(a, 17.4, k * 0.4), Vector3(7.05, 0.375, 0.46), Color("68778b"), b)
				for side in [-1, 1]:
					block(
						radial(a, 17, 5.86) + b * Vector3(side * 2.5, 0, 0), Vector3(0.75, 0.38, 0.51), lamps, b, "glow"
					)
				_light(lamps, radial(a, 15, 4.8), 2.5)
				continue
			for k in [-1, 1]:
				block(radial(a, 17, 3) + b * Vector3(k * 3.23, 0, 0), Vector3(0.22, 6.2, 1.9), metal, b)
			for row in 3:
				block(radial(a, 17, 0.18 + row * 2), Vector3(6.53, 0.22, 2.27), Color("df8432"), b)
				for k in 3:
					var p := radial(a, 17, 1.14 + row * 2) + b * Vector3(k * 2 - 2, 0, 0)
					block(p, Vector3(1.85, 1.67, 1.8), Color("985637").lightened(randf_between(0, 0.14)), b)
					for side in [-1, 1]:
						block(
							p + b * Vector3(0, 0, -0.932),
							Vector3(2.15, 0.14, 0.08),
							Color("efb968"),
							b * Basis(Vector3.BACK, 0.71 * side)
						)
					block(p + b * Vector3(0.48, 0.41, -0.99), Vector3(0.43, 0.31, 0.05), Color("eae2bc"), b)
	if ruins or tower:
		_light(lamps, Vector3(-5, 3, -11), 3.0)
		_light(lamps, Vector3(6, 3, 11), 3.0)


func _sigil(p: Vector3, b: Basis, index: int) -> void:
	for i in 16:
		var a := i * TAU / 16.0
		block(p + b * Vector3(sin(a), cos(a), 0), Vector3(0.43, 0.14, 0.12), accent, b * Basis(Vector3.BACK, -a), "glow")
	for side in [-1, 1]:
		var start := p + Vector3.UP * float(side)
		var end := start + Vector3.UP * float(side) * 0.92
		between(start, end, 0.14, accent, "post", "glow")
		between(
			end, end + b * Vector3(0.72 if (index + side) % 3 else -0.72, 0.42 * side, 0), 0.14, accent, "post", "glow"
		)
	form("rock", p, Vector3.ONE * 0.51, accent, b, "glow")


func _heights() -> void:
	if theme == "summit":
		for i in 55:
			var p := radial(i * 2.4, randf_between(16, 36), -1.58)
			for j in 5:
				form(
					"rock",
					p + radial(j * 1.3, 3, randf_between(-1, 1)),
					Vector3(8, randf_between(3, 7), 8),
					Color("ffefea")
				)
		assemble(arena)
		for j in 42:
			form("rock", radial(j * 2.4, 8.48), Vector3(1.4, randf_between(0.32, 1.0), 1.13), Color("ba7761"))
		assemble(arena, false)
		for i in 6:
			var rainbow := Color(["ff6b73", "ff9951", "fde86f", "77e694", "55daff", "b18aff"][i])
			for j in 56:
				var angle := j * PI / 56
				var p := Vector3(-3, -8, -21) + Vector3(cos(angle), sin(angle), 0) * (17.0 - 0.24 * i)
				block(p, Vector3(0.25, 1.02, 0.24), rainbow, Basis(Vector3.BACK, angle), "glow")
	else:
		for k in 170:
			form(
				"rock",
				radial(k * 2.4, 46, randf_between(0.4, 10.5)),
				Vector3.ONE * randf_between(0.06, 0.26),
				Color("c9e8ff"),
				Basis.IDENTITY,
				"glow"
			)
		for j in 3:
			var a := PI + 0.16 + j * TAU / 3
			var b := Basis(Vector3.UP, a)
			var p := radial(a, 16, 0.61)
			for i in 3:
				var w := 4.7 - i * 0.85
				var left := p + b * Vector3(-w, 0, 0)
				var right := p + b * Vector3(w, 0, 0)
				var top := p + Vector3.UP * w * 1.66
				between(left, right, 0.13, accent, "post", "glow")
				between(right, top, 0.13, accent, "post", "glow")
				between(top, left, 0.13, accent, "post", "glow")
			form("point", p + Vector3.UP * 2.42, Vector3(3.3, 4.3, 3.3), Color("3b295e"), b)
			_light(accent, radial(a, 13, 3), 4.6)
