extends "res://scripts/battle/arenas/maps/indigo_plateau/hall.gd"
## Funeral garden. Blue will-o'-the-wisps hover over weathered markers.
var violet := matte(Color("512663"))
var trim := matte(Color("865789"))
var stone := matte(Color("524963"))
var bark := matte(Color("603947"))
var spirit := ShaderMaterial.new()
var moon := matte(Color("b584ef"), 0.56)

func build() -> Node3D:
	spirit.shader = preload("res://scripts/battle/arenas/maps/indigo_plateau/agatha/wisp.gdshader")
	var wall := surface(Color("463251"),Color("342339"),1,1.14)
	return league_room("agatha",wall,shadow,preload("res://scripts/battle/arenas/maps/indigo_plateau/agatha/court.gdshader"))

func _decorate(bay: Node3D, index: int) -> void:
	box(bay,trim,Vector3(0,0.8,0.45),Vector3(WIDTH,0.19,0.72))
	if index in [0,4]:
		_veil(bay)
	else:
		_tree(bay)
		for side in [-1,1]:
			_grave(bay,3.54*side,0.83)
	for side in [-1,1]:
		_grave(bay,side*7.46,1.14)
		lamp(bay,Vector3(side*9.39,5.3,0.6),0.0,brass,moon)

func _veil(bay: Node3D) -> void:
	var veil := group(bay,"VioletVeil")
	doorway(veil,trim,shadow)
	for side in [-1,1]:
		drape(veil,side*4.12,violet,brass)
		var loop := prop(veil,orb,brass,Vector3(side*1.35,6.7,1.83),Vector3(3.43,1.83,0.92))
		loop.rotation.z = side*0.32
		box(veil,brass,Vector3(side*0.85,5.17,1.86),Vector3(0.69,3.44,0.26)).rotation.z = side*0.47
	prop(veil,orb,candle,Vector3(0,6.4,2.1),Vector3.ONE*1.03)

func _grave(bay: Node3D, x: float, size: float) -> void:
	var grave := group(bay,"Memorial",Vector3(x,0,2.63))
	grave.scale = Vector3.ONE*size
	box(grave,shadow,Vector3(0,0.21,0),Vector3(3,0.42,1.94))
	box(grave,stone,Vector3(0,0.54,0),Vector3(2.46,0.31,1.48))
	box(grave,stone,Vector3(0,1.52,0),Vector3(1.86,1.72,0.65))
	cylinder(grave,stone,Vector3(0,2.34,0),0.93,0.62).rotation.x = PI/2
	box(grave,shadow,Vector3(0,1.62,0.34),Vector3(1.41,1.13,0.09))
	for y in [1.46,1.8]:
		box(grave,trim,Vector3(0,y,0.4),Vector3(0.94,0.11,0.06))
	ring(grave,trim,Vector3(0,2.59,0.36),0.27,0.067).rotation.x = PI/2
	prop(grave,orb,spirit,Vector3(0,4.24,0),Vector3(0.76,1.16,0.76))

func _tree(bay: Node3D) -> void:
	var tree := group(bay,"BareBranches",Vector3(0,0,1.7))
	cylinder(tree,stone,Vector3(0,0.56,0),0.8,1.12,1.18)
	cylinder(tree,bark,Vector3(0,3.26,0),0.48,4.53,0.17)
	for side in [-1,1]:
		for i in 3:
			var root := Vector3(0,2.16+i*1.46,0)
			var fork := root+Vector3(side*(1.71-i*0.42),1.04,0.24)
			beam(tree,bark,root,fork,0.26)
			beam(tree,bark,fork,fork+Vector3(side*0.34,1.66,0),0.16)
			beam(tree,bark,fork,fork+Vector3(side*1.12,0.72,0.28),0.13)
