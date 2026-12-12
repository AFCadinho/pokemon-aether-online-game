extends Control

signal closed(watch_round_id: String)

const TEXT_ROOT := "world.celadon.exhibition."
const SIDES := ["p1", "p2"]

var status_label := Label.new()
var watch_button := Button.new()
var request := HTTPRequest.new()
var teams := {}
var round_data := {}
var lineup_id := ""
var server_clock_offset_ms := 0
var request_pending := false
var finished := false


func _ready() -> void:
	_build_board()
	request.timeout = 5.0
	add_child(request)
	var refresh := Timer.new()
	refresh.wait_time = 1.0
	refresh.autostart = true
	refresh.timeout.connect(_refresh)
	add_child(refresh)
	_refresh()


func _build_board() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := ColorRect.new()
	shade.color = Color("#070c18ae")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centered := CenterContainer.new()
	add_child(centered)
	centered.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	centered.add_child(panel)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#152138")
	surface.border_color = Color("#526680")
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(10)
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		surface.set_content_margin(side, 16)
	panel.add_theme_stylebox_override("panel", surface)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	var title := Label.new()
	title.text = _t("screen")
	title.add_theme_font_size_override("font_size", 22)
	content.add_child(title)
	status_label.text = _t("loading")
	content.add_child(status_label)

	var lineup := HBoxContainer.new()
	lineup.add_theme_constant_override("separation", 18)
	content.add_child(lineup)
	for side: String in SIDES:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 140
		lineup.add_child(column)
		var heading := Label.new()
		heading.text = _t("red" if side == "p1" else "blue")
		heading.modulate = Color("#ffa0a7") if side == "p1" else Color("#98d5ff")
		column.add_child(heading)
		var roster := VBoxContainer.new()
		column.add_child(roster)
		teams[side] = roster

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(buttons)
	var close_button := Button.new()
	close_button.text = _t("close")
	close_button.custom_minimum_size.y = 36
	close_button.pressed.connect(_close.bind(false))
	buttons.add_child(close_button)
	watch_button.text = _t("watch")
	watch_button.custom_minimum_size.y = 36
	watch_button.disabled = true
	watch_button.pressed.connect(_close.bind(true))
	buttons.add_child(watch_button)

func _unhandled_key_input(event: InputEvent) -> void:
	if not finished and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close(false)


func _process(_delta: float) -> void:
	if not round_data.is_empty() and round_data.get("status") == "preview":
		var now := Time.get_ticks_msec() + server_clock_offset_ms
		var seconds := maxi(0, ceili(float(int(round_data.get("startsAtMs", 0)) - now) / 1000.0))
		status_label.text = _t("countdown", {"seconds": seconds}) if seconds > 0 else _t("starting")


func _refresh() -> void:
	if finished or request_pending:
		return
	request_pending = true
	var response := await BattleApiClient.send_get_request(request, "/game/casino/exhibition")
	request_pending = false
	if finished:
		return
	if not bool(response.get("success", false)):
		round_data = {}
		status_label.text = _t("refresh_failed")
		watch_button.disabled = true
		return
	_apply_board(response)


func _apply_board(response: Dictionary) -> void:
	var value: Variant = response.get("round")
	round_data = value if value is Dictionary else {}
	server_clock_offset_ms = int(response.get("serverNowMs", 0)) - Time.get_ticks_msec()
	watch_button.disabled = round_data.get("status") != "running"
	var round_id := str(round_data.get("roundId", ""))
	if round_id != lineup_id:
		lineup_id = round_id
		_show_lineups(round_data.get("teams", {}))
	match str(round_data.get("status", "")):
		"preview":
			_process(0.0)
		"starting":
			status_label.text = _t("starting")
		"running":
			status_label.text = _t("live")
		"finished":
			var winner := str(round_data.get("winner", "")) if round_data.get("winner") != null else ""
			var side := _t("red" if winner == "p1" else "blue")
			status_label.text = _t("draw") if winner.is_empty() else _t("winner", {"side": side})
		"aborted":
			status_label.text = _t("aborted")
		_:
			status_label.text = _t("unavailable")


func _show_lineups(rosters: Dictionary) -> void:
	for side: String in SIDES:
		var roster: VBoxContainer = teams[side]
		for child: Node in roster.get_children():
			child.queue_free()
		for value: Variant in rosters.get(side, []):
			var species := str(value)
			var line := HBoxContainer.new()
			roster.add_child(line)
			var icon := TextureRect.new()
			icon.custom_minimum_size = Vector2(26, 26)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture = PokemonAssets.load_party_icon(species)
			line.add_child(icon)
			var species_label := Label.new()
			species_label.text = ContentLocalization.display_name("species", species, species)
			line.add_child(species_label)


func _close(watch: bool) -> void:
	if not finished:
		finished = true
		hide()
		closed.emit(lineup_id if watch else "")
		queue_free()


func _t(key: String, values: Dictionary = {}) -> String:
	return LocalizationManager.text(TEXT_ROOT + key, values)
