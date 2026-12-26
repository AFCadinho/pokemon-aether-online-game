extends SceneTree

const DIALOGUE_BOX_SCRIPT := "res://scripts/ui/dialogue_box.gd"
const TRAINER_NPC_SCENE := "res://scenes/npcs/trainer_npc.tscn"
const KANTO := "res://scenes/overworld/kanto/"
const CARD_ROOT := "res://assets/sprites/trainer_cards/showdown/"
const CARD_FILES: Array[String] = [
	"acetrainer-gen6.png",
	"bugcatcher-gen6.png",
	"fisherman-gen6.png",
]

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var dialogue_text := _read_text(DIALOGUE_BOX_SCRIPT)
	_check_true(dialogue_text.contains("TRAINER_CARD_TEXTURE_ROOT"), "Dialogue box recognizes trainer-card textures")
	_check_true(dialogue_text.contains("STRETCH_KEEP_ASPECT_CENTERED"), "Trainer cards fill the portrait while preserving their aspect ratio")
	_check_true(dialogue_text.contains("TEXTURE_FILTER_NEAREST"), "Trainer cards use nearest-neighbour filtering")

	for file_name: String in CARD_FILES:
		_check_true(FileAccess.file_exists(CARD_ROOT + file_name), "Trainer card exists: %s" % file_name)

	var trainer_text := _read_text(TRAINER_NPC_SCENE)
	_check_true(trainer_text.contains(CARD_ROOT + "bugcatcher-gen6.png"), "Bug Catcher uses the trainer-card test portrait")

	_check_portrait("towns/pallet_town/pallet_town", "RouteGateNPC", "policeman-gen7.png")
	_check_portrait("towns/vermilion_city/house1", "FishingGuru", "fisherman-gen6.png")
	_check_portrait("towns/cerulean_city/cerulean_city", "AceTrainerBram", "acetrainer-gen6.png")
	_check_portrait("towns/saffron_city/saffron_fighting_dojo", "DojoGuide", "trialguide.png")
	_check_portrait("towns/saffron_city/silph_co_5f", "PatrolJuggler2", "juggler.tres")
	_check_portrait("towns/fuchsia_city/fuchsia_gym", "JugglerNate", "juggler.tres")
	_check_portrait("routes/kanto_route_12", "fisherman_ned", "fisherman-gen6.png")

	quit(1 if failed else 0)


func _check_portrait(location: String, npc_name: String, expected: String) -> void:
	var scene := (load(KANTO + location + ".tscn") as PackedScene).instantiate()
	var npc := scene.get_node("Entities/NPCs/" + npc_name) as BaseNPC
	# Run the placed NPC's normal portrait setup without starting map services.
	npc.owner = null
	npc.get_parent().remove_child(npc)
	root.add_child(npc)
	_check_true(npc.mugshot != null and npc.mugshot.resource_path.get_file() == expected,
		"%s resolves %s" % [npc_name, expected])
	npc.free()
	scene.free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_as_text() if file != null else ""


func _check_true(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
		return
	failed = true
	push_error("FAIL %s" % label)
