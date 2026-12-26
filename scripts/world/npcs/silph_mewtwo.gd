extends DialogueNPC

const Reveal := preload("res://scripts/world/story/silph_reveal.gd")
var revealed := false


func _ready() -> void:
	npc_sprite_frames = FollowerSpriteService._build_sprite_frames(
		preload("res://assets/npcs/story/armored_mewtwo.png"), "Mewtwo"
	)
	super._ready()
	sprite.modulate.a = 0.0
	nameplate.modulate.a = 0.0


func show_dialogue(lines: Array[String] = [], speaker_name_override := "") -> bool:
	if not lines.is_empty() and not revealed:
		await _reveal()
	return await super.show_dialogue(lines, speaker_name_override)


func _reveal() -> void:
	if revealed:
		return
	revealed = true
	var overlay := CanvasLayer.new()
	overlay.layer = 5
	add_child(overlay)
	var effect := Reveal.new()
	overlay.add_child(effect)
	await effect.play(sprite)
	overlay.queue_free()
	_show_actor()


func abort_story_sequence() -> void:
	# Leave a visible interaction target if the server could not start the encounter.
	_show_actor()


func _show_actor() -> void:
	revealed = true
	sprite.modulate = Color.WHITE
	sprite.self_modulate = Color.WHITE
	nameplate.modulate.a = 1.0
