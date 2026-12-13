extends RefCounted
## Reuse the story armor's bone mounts, without story encounter or HP logic.
const Armor := preload("res://scripts/battle/battle_ui/story_mewtwo_armor.gd")

# Only recolor the exposed tail. The metal and visor stay the same.
const SHINY_TAIL := {
	0x403050ff: Color("#507030"), 0x884888ff: Color("#689828"),
	0xb858d0ff: Color("#80c848"), 0xa868b0ff: Color("#78b038"),
	0xd090d8ff: Color("#a0d868"),
}


static func apply(actor: Node3D, _species: String, _shiny: bool) -> Array:
	if not ResourceLoader.exists(Armor.MODEL):
		return []
	var armor := Armor.attach(actor)
	return [armor] if armor != null else []


static func restore(previous: Array) -> void:
	for armor in previous:
		if is_instance_valid(armor):
			armor.free()


static func shiny_follower(sheet: Texture2D, _species: String) -> Texture2D:
	var source := sheet.get_image()
	if source == null:
		return null
	var image := source.duplicate() as Image
	if image.is_compressed() and image.decompress() != OK:
		return null
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y).to_rgba32()
			if SHINY_TAIL.has(color):
				image.set_pixel(x, y, SHINY_TAIL[color])
	return ImageTexture.create_from_image(image)
