extends "res://scripts/battle/arenas/maps/indigo_plateau/hall.gd"
## Flame channels flank a crimson processional carpet and a horned gate.
var basalt := surface(Color("43343a"), Color("28212b"), 1, 0.91)
var iron := matte(Color("352b34"))
var garnet := matte(Color("752131"))
var scale_plate := matte(Color("916345"))
var ash := matte(Color("938784"))
var eye := matte(Color("ff682e"),1.1)

func build() -> Node3D:
	var wall := surface(Color("733831"),Color("442734"),1,1.05)
	var arena := league_room("lance",wall,iron,preload("res://scripts/battle/arenas/maps/indigo_plateau/lance/court.gdshader"))
	var lanes := group(arena,"LavaRun")
	lanes.rotation.y = YAW
	var lava := ShaderMaterial.new()
	lava.shader = preload("res://scripts/battle/arenas/maps/cinnabar_gym/lava.gdshader")
	for side in [-1,1]:
		var duct := group(lanes,"Channel",Vector3(side*12.7,0,0))
		box(duct,lava,Vector3(0,0.024,0),Vector3(3.12,0.044,35))
		for edge in [-1,1]:
			box(duct,iron,Vector3(edge*1.63,0.09,0),Vector3(0.24,0.19,35.6))
			box(duct,brass,Vector3(edge*1.63,0.19,0),Vector3(0.08,0.04,35.6))
			box(duct,iron,Vector3(0,0.09,edge*17.53),Vector3(3.4,0.19,0.31))
	return arena

func _decorate(bay: Node3D, index: int) -> void:
	box(bay,basalt,Vector3(0,1.21,0.38),Vector3(WIDTH,2.42,0.96))
	box(bay,brass,Vector3(0,2.52,0.48),Vector3(WIDTH,0.16,1.2))
	if index in [0,4]:
		_dragon(bay)
		for side in [-1,1]:
			pennant(bay,side*7.26,garnet,brass)
	else:
		guardian(bay,0,ash,iron,eye)
		for side in [-1,1]:
			pillar(bay,side*6.41,basalt,brass)
			lamp(bay,Vector3(side*6.41,4.52,2.19),0,iron,eye)

func _dragon(bay: Node3D) -> void:
	var gate := group(bay,"DragonGate")
	doorway(gate,brass,garnet)
	var mask := group(gate,"Wyrm",Vector3(0,4.83,1.78))
	prop(mask,orb,iron,Vector3.ZERO,Vector3(5.36,5.25,2.0))
	prop(mask,orb,scale_plate,Vector3(0,0.17,0.56),Vector3(4.44,4.33,2.1))
	box(mask,shadow,Vector3(0,-1.32,1.12),Vector3(3.03,1.96,1.34))
	box(mask,brass,Vector3(0,-2.36,1.24),Vector3(3.34,0.48,1.8))
	prop(mask,orb,scale_plate,Vector3(0,-0.75,1.81),Vector3(3.65,1.66,1.82))
	for side in [-1,1]:
		var horn := cylinder(mask,brass,Vector3(side*2.35,2.12,0),0.73,4.1,0.0)
		horn.rotation.z = -side*0.52
		for i in 3:
			var frill := cylinder(mask,scale_plate,Vector3(side*2.8,0.95-i*0.84,0.08),0.83,3.8-i*0.43,0)
			frill.rotation.z = -side*(1.06+i*0.34)
		var socket := prop(mask,orb,shadow,Vector3(side*1.24,0.48,1.46),Vector3(1.95,0.98,0.34))
		socket.rotation.z = side*0.39
		var pupil := prop(mask,orb,eye,Vector3(side*1.24,0.49,1.64),Vector3(1.44,0.44,0.18))
		pupil.rotation.z = side*0.39
		beam(mask,brass,Vector3(side*0.28,0.55,1.76),Vector3(side*2.24,1.49,1.52),0.27)
		prop(mask,orb,shadow,Vector3(side*0.74,-0.63,2.62),Vector3(0.39,0.23,0.15))
		cylinder(mask,ivory,Vector3(side*1.07,-1.56,1.95),0.01,1.24,0.32)
	box(mask,eye,Vector3(0,1.62,1.55),Vector3(0.66,0.66,0.27)).rotation.z = PI/4
