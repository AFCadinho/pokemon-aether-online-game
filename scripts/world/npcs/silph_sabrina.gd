extends DialogueNPC


func _ready() -> void:
	npc_sprite_frames = FollowerSpriteService._build_sprite_frames(
		preload("res://assets/npcs/Ultimate Gen 4 Overworlds Pack/All Official Overworlds/NPC_152_Gym_Leader_Sabrina.png"),
		"Sabrina"
	)
	super._ready()
