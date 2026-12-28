extends "res://scripts/battle/arenas/maps/indigo_plateau/hall.gd"
## A fighting mat between broken training stones, with bronze drums and fire bowls.
var red := matte(Color("752324"))
var bronze := matte(Color("88502e"))
var rock := [matte(Color("674237")), matte(Color("543637")), matte(Color("805439"))]
var skin := matte(Color("ad9175"))
var flame := ShaderMaterial.new()
var boulders := [_rock_mesh(5), _rock_mesh(44), _rock_mesh(12)]

func build() -> Node3D:
	flame.shader = preload("res://scripts/battle/arenas/maps/victory_road/fire.gdshader")
	var wall := surface(Color("956441"), Color("714930"), 1, 1.35)
	return league_room("bruno", wall, bronze, preload("res://scripts/battle/arenas/maps/indigo_plateau/bruno/court.gdshader"))

func _decorate(bay: Node3D, index: int) -> void:
	box(bay, rock[1], Vector3(0, 1.02, 0.39), Vector3(WIDTH, 2.04, 0.85))
	if index % 2 == 0:
		var drum := group(bay, "SummitDrum", Vector3(0, 4.12, 1.86))
		for side in [-1, 1]:
			beam(drum, shadow, Vector3(side*2.3,-4.12,0), Vector3(-side*2.9,-0.23,0), 0.46)
		cylinder(drum, red, Vector3.ZERO, 2.92, 1.87).rotation.x = PI / 2
		cylinder(drum, skin, Vector3(0,0,0.98), 2.65, 0.2).rotation.x = PI / 2
		cylinder(drum, red, Vector3(0,0,1.1), 1.24, 0.1).rotation.x = PI / 2
		for i in 16:
			var a := i*TAU/16.0
			prop(drum, orb, brass, Vector3(2.41*cos(a),2.41*sin(a),1.11),Vector3.ONE*0.22)
		for x in [-5.24,5.24]:
			pennant(bay,x,red,skin)
	else:
		for i in 8:
			var s := 1.32 + 0.77 * sin(i*4.12+index)
			prop(bay, boulders[i%3], rock[(i+index)%3], Vector3((i-3.5)*1.71,0.39,2.1+0.66*sin(i)),Vector3(s*1.03,s*1.3,s))
	for side in [-1,1]:
		pillar(bay,side*9.15,ivory,brass)
		_fire(bay,side*7.04)

func _fire(bay: Node3D, x: float) -> void:
	var bowl := group(bay,"FireBowl",Vector3(x,0,3.54))
	box(bowl,bronze,Vector3(0,0.34,0),Vector3(1.94,0.68,1.94))
	cylinder(bowl,ivory,Vector3(0,1.64,0),0.76,2,0.61)
	cylinder(bowl,shadow,Vector3(0,2.93,0),0.82,0.66,1.45)
	ring(bowl,brass,Vector3(0,3.27,0),1.4,0.1)
	for j in range(-1,2):
		cylinder(bowl,flame,Vector3(j*0.55,3.91,0),0.56,2.86 if j == 0 else 1.92,0.0).rotation.z = -j*0.41
