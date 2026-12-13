extends "res://scripts/services/web_pokemon_sprite_service.gd"
## Replace only transport for the offline validation APK. Preserve the game's
## sprite decoder, atlas metadata, frame cache and memory budget.
func _download(url: String) -> Dictionary:
	const ORIGIN := "http://127.0.0.1:8091/qa-sprites/"
	if not url.begins_with(ORIGIN):
		return {}
	var archive := ZIPReader.new()
	if archive.open("res://scripts/battle_entry_qa_generated/replay.zip") != OK:
		return {}
	var path := url.trim_prefix(ORIGIN)
	var result := {"body": archive.read_file(path)} if archive.file_exists(path) else {}
	archive.close()
	return result
