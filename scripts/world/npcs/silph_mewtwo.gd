extends DialogueNPC


func _ready() -> void:
	npc_sprite_frames = FollowerSpriteService._build_sprite_frames(
		preload("res://assets/npcs/story/armored_mewtwo.png"), "Mewtwo"
	)
	super._ready()
