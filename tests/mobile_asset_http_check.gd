extends SceneTree
const Service := preload("res://scripts/services/mobile_asset_service.gd")
const Cache := preload("res://scripts/services/mobile_asset_cache.gd")
const HomeService := preload("res://scripts/services/web_home_icon_service.gd")
class FixtureService extends Service:
	func release_prefix() -> String:
		return OS.get_environment("POKEAETHER_MOBILE_FIXTURE_ORIGIN") + "/"

class FixtureHomeService extends HomeService:
	var mobile_service: Node
	func _download_relative(relative: String) -> PackedByteArray:
		var path: String = await mobile_service.fetch(relative)
		return FileAccess.get_file_as_bytes(path) if path != "" else PackedByteArray()

var failures := 0
var service: Node
var results: Array[String] = []

func _init() -> void:
	_run.call_deferred()

func _fetch(url: String) -> void:
	results.append(await service.fetch_url(url, "fixture-body".sha256_text(), 64))

func _run() -> void:
	service = FixtureService.new()
	var directory := "user://tests/mobile-http-" + str(Time.get_ticks_usec())
	service.cache = Cache.new(directory, 4 * 1024 * 1024)
	root.add_child(service)
	var origin := OS.get_environment("POKEAETHER_MOBILE_FIXTURE_ORIGIN")
	_check(origin.begins_with("http://127.0.0.1:"), "loopback fixture is configured")
	_fetch(origin + "/asset")
	_fetch(origin + "/asset")
	while results.size() < 2:
		await process_frame
	_check(results[0] != "" and results[0] == results[1], "concurrent requests share one cached file")
	_check(FileAccess.get_file_as_string(results[0]) == "fixture-body", "downloaded bytes are complete")
	var restarted := Service.new()
	restarted.cache = Cache.new(directory, 4096)
	root.add_child(restarted)
	ProjectSettings.set_setting("application/config/android_asset_build_id", "fixture-build-7")
	_check(await restarted.release_prefix() == "https://web-assets.pokeaether.com/android/releases/fixture-build-7/", "Android assets are pinned without fetching the active browser release")
	ProjectSettings.set_setting("application/config/android_asset_build_id", "../invalid")
	_check(await restarted.release_prefix() == "", "invalid pinned asset build is rejected")
	ProjectSettings.set_setting("application/config/android_asset_build_id", "")
	_check(await restarted.fetch_url(origin + "/asset", "fixture-body".sha256_text(), 64) == results[0], "restart reads disk without a second download")
	_check(await service.fetch_url(origin + "/bad", "correct".sha256_text(), 64) == "", "wrong response checksum is rejected")
	_check(await service.fetch_url(origin + "/missing", "", 64) == "", "404 does not enter cache")
	_check(await service.fetch_url(origin + "/large", "", 64) == "", "oversized response is rejected")
	_check(await service.fetch("cry with space.ogg") != "", "manifest-driven fetch validates size and checksum and encodes URL segments")
	_check(await service.fetch("oversized.ogg") == "", "manifest cannot allow an oversized asset")
	_check(await service.fetch("../escape") == "", "catalog traversal is refused")
	var home := FixtureHomeService.new()
	home.mobile_service = service
	root.add_child(home)
	var icon := home.get_icon("Pikachu")
	_check(icon.get_width() == 64, "HOME consumer starts with a mutable placeholder")
	await home.load_icon("Pikachu")
	_check(icon.get_width() == 20 and (home._files["home-icons/icon.png"] as Image).get_pixel(0, 0).is_equal_approx(Color.RED), "native manifest and PNG download replace the existing HOME placeholder")
	_check(await restarted.fetch_url(origin + "/home-icons/icon.png", FileAccess.get_sha256(service.cache.path_for(origin + "/home-icons/icon.png")), 1024) != "", "downloaded HOME image is reusable after restart")
	home.queue_free()
	await _check_battle_media(origin)
	var cry := AudioStreamOggVorbis.load_from_file("res://assets/audio/sfx/pokemon_cries/PIKACHU.ogg")
	_check(cry != null and cry.get_length() > 0, "native Ogg loader can decode a standalone cry")
	# Use a filename without an extension, as the persistent cache does.
	var video_path := directory.path_join("video.cache")
	var video_bytes := FileAccess.get_file_as_bytes("res://assets/video/login_background.ogv")
	var file := FileAccess.open(video_path, FileAccess.WRITE)
	file.store_buffer(video_bytes)
	file.close()
	var stream := VideoStreamTheora.new()
	stream.file = video_path
	var player := VideoStreamPlayer.new()
	root.add_child(player)
	player.stream = stream
	player.play()
	await create_timer(0.25).timeout
	_check(player.is_playing() and player.get_video_texture() != null, "external cached Theora video plays without an import")
	player.stop()
	player.queue_free()
	service.queue_free()
	restarted.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	for name in dir.get_files():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(directory.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))
	print("mobile_asset_http_check: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(failures)

func _check_battle_media(origin: String) -> void:
	root.get_node("SettingsManager").battle_presentation_mode = "2d"
	var battle = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(battle)
	battle._battle_video_service = service
	var player: VideoStreamPlayer = battle.battle_background_video
	battle.hide()
	battle._apply_battle_environment(&"ss_anne")
	await process_frame
	_check(service._pending.is_empty() and player.stream == null, "hidden battles defer video downloads")
	battle.show()
	battle._sync_battle_background_video()
	_check(not service._pending.is_empty() and battle.battle_background.visible, "the still is visible during download")
	battle._apply_battle_environment(&"mt_moon")
	while not service._pending.is_empty():
		await process_frame
	await process_frame
	_check(player.stream == null and battle.battle_background.texture.resource_path.ends_with("/mt_moon_fallback.jpg"),
		"missing media keeps its own still and ignores a late video for another battle")
	var path: String = service.cache.path_for(origin + "/battle-media/ss_anne.ogv")
	_check(not service.cache.pins.has(path), "stale video is not pinned")
	battle._apply_battle_environment(&"ss_anne")
	await process_frame
	_check(player.is_playing() and player.stream.file == path and service.cache.pins.has(path),
		"cached battle video plays from a pinned file")
	battle._apply_battle_environment(&"mt_moon")
	_check(not service.cache.pins.has(path), "switching environments releases the pinned file")
	battle._apply_battle_environment(&"ss_anne")
	battle.queue_free()
	await process_frame
	_check(not service.cache.pins.has(path), "leaving battle releases the pinned file")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
