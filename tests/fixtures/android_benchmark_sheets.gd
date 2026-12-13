extends ZIPReader
## APK entries can themselves be compressed. ZIPReader seeks backwards for
## each member, so stage the offline fixture once outside the timed sections.
const SOURCE := "res://scripts/battle_entry_qa_generated/sheets.zip"
const TEMP := "user://android-validation-sheets.zip"

func open_fixture() -> Error:
	var bytes := FileAccess.get_file_as_bytes(SOURCE)
	if bytes.is_empty():
		return ERR_FILE_NOT_FOUND
	var output := FileAccess.open(TEMP, FileAccess.WRITE)
	if output == null:
		return FileAccess.get_open_error()
	var written := output.store_buffer(bytes)
	output.close()
	if not written:
		return ERR_FILE_CANT_WRITE
	return open(TEMP)

func close_fixture() -> void:
	close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
