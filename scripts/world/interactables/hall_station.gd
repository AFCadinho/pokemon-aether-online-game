extends StaticBody2D
## Visual ceremony only. The game owns eligibility, party data and the save.
signal registration_animation_finished(team_size: int)

const SLOT_SECONDS := 0.4
const HOLD_SECONDS := 0.8
const PHASE_SECONDS := 0.2
const TILE_SIZE := 32

@onready var display: Sprite2D = $Display
var _team_size := 0
var _elapsed := 0.0
var _screen_time := 0.0


## Optional adapter for a map using zero-based feet tiles and cardinal facing.
func try_interact(feet_tile: Vector2i, facing: Vector2i, team_size: int) -> bool:
	var approach := Vector2i(position / TILE_SIZE)
	if feet_tile != approach or facing != Vector2i.UP:
		return false
	return play_registration(team_size)


## Also callable directly from a cutscene. Busy and invalid requests are ignored.
func play_registration(team_size: int) -> bool:
	if _team_size != 0 or team_size < 1 or team_size > 6:
		return false
	_team_size = team_size
	_elapsed = 0.0
	return true


func _process(delta: float) -> void:
	_screen_time = fmod(_screen_time + delta, PHASE_SECONDS * display.hframes)
	var lit := 0
	if _team_size > 0:
		_elapsed += delta
		lit = mini(_team_size, floori(_elapsed / SLOT_SECONDS))
		if _elapsed >= _team_size * SLOT_SECONDS + HOLD_SECONDS:
			var finished := _team_size
			_team_size = 0
			lit = 0
			registration_animation_finished.emit(finished)
	display.frame_coords = Vector2i(floori(_screen_time / PHASE_SECONDS), lit)
