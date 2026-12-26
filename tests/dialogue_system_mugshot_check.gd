extends SceneTree

const DIALOGUE_BOX_SCENE_PATH := "res://scripts/ui/dialogue_box.tscn"
const SYSTEM_MUGSHOT_PATH := "res://assets/sprites/mugshots/aether_system_core.png"

var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var dialogue_scene := load(DIALOGUE_BOX_SCENE_PATH) as PackedScene
	var dialogue_layer := dialogue_scene.instantiate()
	root.add_child(dialogue_layer)
	await process_frame
	var dialogue_box := dialogue_layer.get_node("Box")
	var npc_sprite := dialogue_box.get_node(
		"PanelContainer/MarginContainer/HBoxContainer/VBoxContainer/PortraitPanel/PortraitMargin/NPCSprite"
	) as TextureRect
	var panel: Control = dialogue_box.portrait_panel
	var oak: Texture2D = root.get_node("TrainerPortraitCatalog").get_texture("showdown_oak")
	_check(oak != null and npc_sprite.texture == null, "Dialogue has no baked-in NPC")
	var system_mugshot := load(SYSTEM_MUGSHOT_PATH) as Texture2D

	dialogue_box.start_dialogue(["System notice"], "System")
	_check(npc_sprite.texture == system_mugshot, "System dialogue uses the Aether Core mugshot")
	_check(
		npc_sprite.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		"System mugshot remains fully visible in the portrait frame"
	)
	dialogue_box.hide_dialogue()

	dialogue_box.start_dialogue(["Ordinary dialogue"], "Professor Oak", oak)
	_check(panel.visible and npc_sprite.texture == oak, "Oak retains his assigned portrait")
	dialogue_box.hide_dialogue()

	dialogue_box.start_dialogue(["Missing portrait"], "Visitor")
	_check(not panel.visible and npc_sprite.texture == null, "Unknown speakers never inherit Oak")
	dialogue_box.hide_dialogue()

	dialogue_box.start_quest_offer({}, "Visitor")
	await process_frame
	await process_frame
	_check(not panel.visible and npc_sprite.texture == null, "Missing quest portraits leave no empty frame")
	dialogue_box.hide_dialogue()

	dialogue_box.start_dialogue(["Portrait disabled"], "System", oak, false)
	_check(not panel.visible and npc_sprite.texture == null, "Explicitly hidden portraits stay hidden")
	dialogue_box.hide_dialogue()

	dialogue_box.start_dialogue(["Explicit override"], "System", oak)
	_check(panel.visible and npc_sprite.texture == oak, "An explicit mugshot overrides the System default")
	dialogue_box.hide_dialogue()

	var trainer_portrait := BattlePlayerTrainerCatalog.build_dialogue_portrait({"gender": "female"})
	dialogue_box.start_dialogue(["Player dialogue"], "Player", trainer_portrait)
	_check(npc_sprite.texture == trainer_portrait, "Player dialogue displays the layered trainer-card portrait")
	_check(npc_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Trainer pixel art stays sharp in dialogue")
	_check(npc_sprite.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "Full trainer remains visible without cropping in dialogue")
	dialogue_box.hide_dialogue()

	dialogue_layer.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS %s" % label)
		return
	failed = true
	push_error("FAIL %s" % label)
