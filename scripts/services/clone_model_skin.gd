extends RefCounted
## Normal and shiny variants share UVs. Each path is drawn on both sides
## of a 448-unit atlas. Only the shell's centre plates use full-width paths.

const CHARIZARD_BODY = """
<path d="M22 44 L12 55 L28 54 Z M32 66 L16 81 L39 80 Z
 M40 92 L19 108 L46 106 Z M46 120 L22 136 L52 136 Z
 M53 149 Q43 160 26 165 L58 166 Z M59 180 L30 197 L66 198 Z
 M66 212 L36 230 L72 232 Z M73 246 L42 265 L81 268 Z
 M82 283 Q68 297 47 303 L92 307 Z M96 322 L55 348 L109 349 Z
 M100 362 Q92 376 67 386 L134 387 L110 350 Z"/>
<path d="M54 49 Q95 42 137 74 Q113 42 74 28 L61 33 Z
 M59 74 Q89 69 117 94 L108 108 Q85 109 73 98 Z
 M122 79 l6 2 2 5 -7 -1 Z
 M164 35 Q185 37 198 53 L179 48 L163 50 Z
 M158 61 Q181 65 193 82 L176 78 L154 77 Z
 M147 92 Q172 93 183 111 L162 105 L143 107 Z
 M128 160 Q152 175 166 171 Q157 199 128 191 Z
 M164 363 Q179 366 185 383 L153 379 L148 370 Z
 M192 392 Q215 405 225 402 L225 420 Q201 413 192 392 Z"/>
"""
const CHARIZARD_HEAD = """
<path d="M14 349 Q35 337 49 352 L42 362 L32 368 L24 357 Z
 M14 371 Q30 365 48 375 L39 380 L31 388 Z M19 393 Q31 389 46 394 L31 401 Z
 M159 86 Q174 76 189 80 Q203 84 209 101 L225 118 L225 126
 Q206 120 193 122 Q176 118 171 106 L175 99 Z
 M225 132 Q213 130 201 138 L205 143 Q215 140 225 140 Z
 M225 150 Q212 148 206 154 L211 160 Q220 157 225 158 Z"/>
"""
const BLASTOISE_HEAD = """
<path d="M172 32 Q177 50 177 63 L186 78 L184 48 L179 30 Z
 M192 20 Q200 42 198 65 L208 83 Q211 47 200 17 Z"/>
"""
const BLASTOISE_SIDES = """
<path d="M106 194 L120 159 Q124 151 130 157 L145 170 L157 173
 Q164 176 159 183 L149 204 Q147 212 140 208 L113 202 Z
 M109 244 L140 245 Q149 243 153 255 L172 282 Q175 287 168 295
 L150 310 Q144 312 139 303 L116 272 L108 253 Z
 M24 261 Q31 261 39 273 L54 288 Q62 300 51 316 L32 333 L24 334 Z"/>
"""
const BLASTOISE_CENTER = """
<path d="M182 226 L199 198 Q204 193 215 195 L240 195 L252 200
 L266 224 Q269 231 264 237 L250 262 L211 265 Q202 261 198 253 L183 235 Z
 M189 122 Q219 118 254 122 L248 146 Q246 155 237 154 L206 154 L198 151 Z
 M188 330 L203 306 Q207 302 214 303 L242 304 L262 332 L257 336
 Q228 331 195 336 Z"/>
"""
const VENUSAUR = """
<path d="M5 101 L27 85 L48 107 L70 88 L94 108 L116 85 L146 98
 L146 112 L119 101 L95 124 L70 105 L48 124 L25 103 L5 119 Z
 M0 211 L20 194 L43 218 L68 195 L90 210 L105 197 L108 216
 L89 227 L69 213 L43 237 L19 212 L0 228 Z
 M147 299 L160 274 L179 268 L202 301 L175 282 L162 288 L161 297 Z
 M215 315 L225 305 L225 319 L218 321 Z M207 323 l3 -4 3 4 -3 2 Z
 M134 275 L142 263 L151 272 L143 280 Z"/>
"""
const MASKS = {
	"charizard": {"body_a": CHARIZARD_BODY, "body_b": CHARIZARD_HEAD},
	"blastoise": {"body_a": BLASTOISE_HEAD, "body_b": BLASTOISE_SIDES},
	"venusaur": {"body_a": VENUSAUR},
}

# The approved 2x sheets use these colours exclusively for Clone markings.
# Copy just that ink onto the matching shiny atlas once per species.
const SHINY_INK := {
	"charizard": {0x803033ff: Color("#271b2b"), 0x692733ff: Color("#1c1323"), 0x541f2cff: Color("#110e18")},
	"blastoise": {0x38497cff: Color("#4c3578"), 0x263664ff: Color("#362352"),
		0x442114ff: Color("#314119"), 0x32151aff: Color("#213011")},
	"venusaur": {0xc1fffbff: Color("#faffad"), 0x78ebdcff: Color("#d0f264")},
}


static func shiny_follower(sheet: Texture2D, species: String) -> Texture2D:
	var path := "res://assets/followers_shiny/%s.png" % species.to_upper()
	if not SHINY_INK.has(species) or not ResourceLoader.exists(path):
		return null
	var original := load(path) as Texture2D
	if original == null or sheet.get_size() != original.get_size():
		return null
	var marked := sheet.get_image()
	var shiny := original.get_image()
	if marked == null or shiny == null:
		return null
	# Some rendering backends return the cached image itself.
	shiny = shiny.duplicate()
	var ink: Dictionary = SHINY_INK[species]
	for y in range(0, shiny.get_height(), 2):
		for x in range(0, shiny.get_width(), 2):
			var key := marked.get_pixel(x, y).to_rgba32()
			if ink.has(key):
				shiny.fill_rect(Rect2i(x, y, 2, 2), ink[key])
	return ImageTexture.create_from_image(shiny)


static func _overlay(source: Texture2D, art: String, shiny: bool) -> Texture2D:
	if not source:
		return null
	var base := source.get_image()
	if not base or base.get_width() != base.get_height():
		return null
	base = base.duplicate()
	if base.is_compressed() and base.decompress() != OK:
		return null
	base.clear_mipmaps()
	base.convert(Image.FORMAT_RGBA8)
	var style := 'fill="#120f1b" opacity=".95"' if shiny else 'fill="#642930" opacity=".82"'
	var centre := ""
	if art == BLASTOISE_SIDES:
		var outline := "#263712" if shiny else "#43291e"
		style = 'fill="none" stroke="%s" stroke-width="9" stroke-linejoin="round" opacity=".84"' % outline
		centre = BLASTOISE_CENTER
	elif art == BLASTOISE_HEAD:
		style = 'fill="#392455" opacity=".88"' if shiny else 'fill="#1b3659" opacity=".88"'
	elif art == VENUSAUR:
		style = 'fill="#f7ff94" opacity=".93"' if shiny else 'fill="#91fff5" opacity=".93"'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="448" height="448">'
	svg += '<g %s>%s<g transform="translate(448 0) scale(-1 1)">%s</g>%s</g></svg>' % [
		style, art, art, centre]
	var mask := Image.new()
	if mask.load_svg_from_string(svg, base.get_width() / 448.0) != OK:
		return null
	base.blend_rect(mask, Rect2i(Vector2i.ZERO, base.get_size()), Vector2i.ZERO)
	base.generate_mipmaps()
	return ImageTexture.create_from_image(base)


## Duplicate materials per actor. Meshes, imported textures and other actors stay untouched.
static func apply(actor: Node, species: String, shiny := false) -> Array:
	if not MASKS.has(species):
		return []
	var previous := []
	var textures := {}
	for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		for index in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(index) as StandardMaterial3D
			if not material or not MASKS[species].has(material.resource_name):
				continue
			var key := material.resource_name
			if not textures.has(key):
				textures[key] = _overlay(material.albedo_texture, MASKS[species][key], shiny)
			if not textures[key]:
				restore(previous)
				return []
			previous.append([mesh, index, mesh.get_surface_override_material(index), material])
			var clone := material.duplicate() as StandardMaterial3D
			clone.albedo_texture = textures[key]
			mesh.set_surface_override_material(index, clone)
	if textures.size() != MASKS[species].size():
		restore(previous)
		return []
	return previous


static func restore(previous: Array) -> bool:
	var restored := true
	for entry in previous:
		var mesh: MeshInstance3D = entry[0]
		mesh.set_surface_override_material(entry[1], entry[2])
		if mesh.get_active_material(entry[1]) != entry[3]:
			restored = false
	return restored
