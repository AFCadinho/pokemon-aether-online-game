extends SceneTree
## Pixel art on the original 32 px grid. A stamp is [x, y, rows], with
## slash-separated rows. Only the listed base colours accept ink.

const Followers = preload("res://scripts/services/follower_sprite_service.gd")
const INKS = {
	"charizard": {"f87838": "803033", "c85828": "692733", "904020": "541f2c"},
	"blastoise": {"9088e8": "38497c", "6060a8": "263664", "b07018": "442114", "805008": "32151a"},
	"venusaur": {"68d8c0": "c1fffb", "409860": "78ebdc"},
}
# Front, left and rear. Right-facing art is reflected with the base frame.
const ART = {
	"charizard": [
		[[11, 12, "##.../####./.####/....#"], [13, 18, ".##/##."],
		 [10, 21, "##/.#"], [9, 24, "##./.##"]],
		[[8, 11, "..##../.####./######/#...##"], [5, 13, "#.#/.#.#"],
		 [13, 17, "..##/.##./...#/.##."], [16, 11, "#.#./.#.#"],
		 [14, 22, "##/.#"], [15, 24, "####/..##/##.."], [20, 24, "#..#..#/.#..#.."]],
		[[11, 9, ".##../..##./##.../.##.."], [11, 14, "###/..#"]],
	],
	"blastoise": [
		[[11, 8, "#.#./#.##/.#.#/.#.#/...#"]],
		[[8, 9, "...###/.###../##..../...###/..#..."],
		 [22, 18, "..#./.#.#/#..#/.##."], [20, 20, ".#/##"]],
		[[11, 8, ".#.#/.#.#/#.#./#.#."],
		 [9, 17, ".##./#..#/.##."], [13, 19, "..#/##./#../.##"],
		 [10, 21, ".#/#./.#"]],
	],
	"venusaur": [
		[[9, 22, ".###./##..#"], [12, 24, "#..#/.#../..#."], [7, 24, "#./.#/#."]],
		[[8, 21, "..###./.#...#/#....."], [7, 23, ".#/#."],
		 [14, 24, "#..../.##.#/...#."], [22, 24, "...#./#.#../.#..."]],
		[[7, 23, "..#../.#.#./#...#"], [10, 26, ".#/#."]],
	],
}


static func _stamp(sheet: Image, origin: Vector2i, ink: Dictionary, stamp: Array, flip: bool) -> void:
	var y: int = stamp[1]
	for row in stamp[2].split("/"):
		for i in row.length():
			if row[i] != "#":
				continue
			var x: int = stamp[0] + i
			var pos := origin + Vector2i(31 - x if flip else x, y) * 2
			var colour := sheet.get_pixelv(pos).to_html(false)
			if ink.has(colour):
				sheet.fill_rect(Rect2i(pos, Vector2i(2, 2)), Color(ink[colour]))
		y += 1


static func paint(base: Image, species: String) -> Image:
	var sheet := base.duplicate() as Image
	for row in 4:
		var stamps: Array = ART[species][[0, 1, 1, 2][row]]
		for col in 4:
			var origin := Vector2i(col, row) * 64 + Vector2i(0, (col % 2) * 2)
			for stamp in stamps:
				if row != 2:
					_stamp(sheet, origin, INKS[species], stamp, false)
				if row != 1:
					_stamp(sheet, origin, INKS[species], stamp, true)
			if row == 3 and species == "charizard":
				# The raised tail obscures different parts of the back on each step.
				var tail := [14, 22, "###/.##/.../###"] if col < 2 else [14, 24, "###/.##/.../###"]
				_stamp(sheet, origin, INKS[species], tail, false)
	return sheet


static func _verify(base: Image, sheet: Image, species: String) -> bool:
	var changed := {}
	for y in 256:
		for x in 256:
			var pixel := sheet.get_pixel(x, y)
			if pixel.a != base.get_pixel(x, y).a or pixel != sheet.get_pixel(x & ~1, y & ~1):
				return false
			if pixel != base.get_pixel(x, y):
				changed[Vector2i(x >> 6, y >> 6)] = true
	var frames := Followers._build_sprite_frames(ImageTexture.create_from_image(sheet), species)
	for direction in ["down", "left", "right", "up"]:
		if frames.get_frame_count("walk_" + direction) != 4:
			return false
		if frames.get_frame_count("idle_" + direction) != 1:
			return false
	return changed.size() == 16


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Expected an output directory")
		quit(1)
		return
	for species: String in ART:
		var path := "res://assets/followers/%s.png" % species.to_upper()
		var base := Image.new()
		if base.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			quit(1)
			return
		if base.get_size() != Vector2i(256, 256):
			quit(1)
			return
		var sheet := paint(base, species)
		if not _verify(base, sheet, species):
			printerr("Bad follower sheet for ", species)
			quit(1)
			return
		if sheet.save_png(args[0].path_join(species + "-clone.png")) != OK:
			quit(1)
			return
		print(species, " follower OK")
	quit()
