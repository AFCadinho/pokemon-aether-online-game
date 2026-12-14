extends SceneTree

const TREE_SCENE := "res://scenes/world/interactables/cuttable_tree.tscn"
const TREE_MUGSHOT := "res://assets/sprites/mugshots/cuttable_tree.png"
var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree_scene := load(TREE_SCENE) as PackedScene
	var tree := tree_scene.instantiate()
	_check(not ResourceLoader.has_cached(TREE_MUGSHOT), "Map placement does not load the portrait")
	var mugshot: Texture2D = tree._dialogue_mugshot()
	_check(mugshot != null and mugshot.resource_path == TREE_MUGSHOT, "The original portrait is used for dialogue")
	_check(mugshot != null, "Cuttable Tree mugshot imports as a Texture2D")
	_check(mugshot != null and mugshot.get_width() > 0 and mugshot.get_height() > 0, "Cuttable Tree mugshot has image data")
	tree.free()
	quit(1 if failed else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: %s" % label)
	else:
		push_error("FAIL: %s" % label)
		failed = true
