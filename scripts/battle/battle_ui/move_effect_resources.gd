extends RefCounted
# Only fixed shader sources from the effect scripts enter this table.
# Materials, parameters and animation state always belong to one cast.
# Keep immutable geometry outside the renderer subclasses. Static fields on
# those scripts can keep the whole deferred move library alive after 2D.
static var wave: ArrayMesh
static var foam: ArrayMesh
static var plume: ArrayMesh
static var helix: ArrayMesh
static var neck: ArrayMesh
static var leaf: ArrayMesh
static var crest: ArrayMesh
static var feather: ArrayMesh
static var flame: ArrayMesh
static var _programs := {}

static func program(source: String) -> Shader:
	if not _programs.has(source):
		var program := Shader.new()
		program.code = source
		_programs[source] = program
	return _programs[source]

static func clear() -> void:
	_programs.clear()
	wave = null
	foam = null
	plume = null
	helix = null
	neck = null
	leaf = null
	crest = null
	feather = null
	flame = null
