extends "res://scripts/battle/arenas/maps/indigo_plateau/hall.gd"
## Victory hall. A gold laurel frames the crown above the champion's steps.
var gold := matte(Color("d99a3f"),0.12)
var porcelain := matte(Color("aeabb0"))
var silk := matte(Color("8e2133"))
var royal := matte(Color("183776"))
var jewel := matte(Color("64b9ef"),0.65)

func build() -> Node3D:
	var wall := surface(Color("b2a398"),Color("988274"),1,1.35)
	return league_room("champion",wall,brass,preload("res://scripts/battle/arenas/maps/indigo_plateau/champion/court.gdshader"))

func _decorate(bay: Node3D, index: int) -> void:
	box(bay,porcelain,Vector3(0,0.83,0.47),Vector3(WIDTH,1.66,0.97))
	box(bay,gold,Vector3(0,1.7,0.54),Vector3(WIDTH,0.17,1.12))
	for side in [-1,1]:
		pillar(bay,side*9.41,porcelain,gold)
	if index in [0,4]:
		_crown(bay)
		for side in [-1,1]:
			drape(bay,side*6.7,silk,gold)
	elif index % 2:
		guardian(bay,0,gold,porcelain,royal)
		for side in [-1,1]:
			pennant(bay,side*5.11,royal,gold)
	else:
		doorway(bay,gold,royal)
		for side in [-1,1]:
			drape(bay,side*6.8,silk,gold)
			lamp(bay,Vector3(side*4.29,4.7,1.62),0,brass,candle)

func _crown(bay: Node3D) -> void:
	var dais := group(bay,"LaurelCrown")
	box(dais,porcelain,Vector3(0,0.61,1.29),Vector3(10,1.22,2.58))
	stairs(dais,porcelain,Vector3(0,0,2.85),9.42,5)
	box(dais,royal,Vector3(0,6.12,0.63),Vector3(11,10,0.89))
	var crown := group(dais,"Diadem",Vector3(0,4.56,1.62))
	ring(crown,brass,Vector3.ZERO,3.16,0.097).rotation.x = PI/2
	box(crown,gold,Vector3(0,-0.84,0.23),Vector3(3.94,0.72,0.46))
	for j in range(-1,2):
		var prong := prop(crown,PrismMesh.new(),gold,Vector3(j*1.41,0.37,0.24),Vector3(1.77,2.77-absf(j)*0.52,0.43))
		prong.rotation.z = -j*0.42
		prop(crown,orb,candle,Vector3(j*1.89,1.79-absf(j)*0.39,0.24),Vector3.ONE*0.43)
	box(crown,jewel,Vector3(0,-0.59,0.55),Vector3(0.69,0.69,0.24)).rotation.z = PI/4
	for side in [-1,1]:
		for i in 9:
			var a := -1.12+i*0.244
			var leaf := prop(crown,orb,gold,Vector3(side*3.86*cos(a),3.48*sin(a),0),Vector3(0.55,1.36,0.35))
			leaf.rotation.z = side*(a+0.54)
