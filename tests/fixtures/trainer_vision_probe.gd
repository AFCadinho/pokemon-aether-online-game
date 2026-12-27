extends TrainerNPC

var challenges := 0

# Exercise sensor physics without starting metadata or progression requests.
func _ready() -> void:
	set_process(false)
	set_physics_process(false)


func show_intro_dialogue() -> void:
	challenges += 1
