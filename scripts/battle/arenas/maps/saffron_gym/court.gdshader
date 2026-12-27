shader_type spatial;
uniform float gallery_yaw;
varying vec2 court;

void vertex() {
	court = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float line(float d, float w, float aa) {
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

void fragment() {
	vec2 p = court;
	float r = length(p);
	float a = atan(p.y, p.x + 0.0001) + gallery_yaw;
	float aa = max(0.001, max(fwidth(p.x), fwidth(p.y)) * 0.52);
	vec3 gold = vec3(0.96, 0.73, 0.49);
	vec3 rose = vec3(0.99, 0.68, 0.84);
	vec3 ink = vec3(0.135, 0.083, 0.24);
	// Polished indigo tiles beyond the carpet, picking up the alcoves' light.
	vec2 tile = abs(fract(p / 2.0 + 0.5) - 0.5) * 2.0;
	float gleam = pow(max(0.0, cos(a * 12.0)), 4.0);
	vec3 col = mix(vec3(0.14, 0.12, 0.26), vec3(0.44, 0.29, 0.66), gleam * smoothstep(8.0, 24.0, r));
	col += 0.065 * smoothstep(0.0, 0.24, min(tile.x, tile.y));
	col *= 1.0 - 0.48 * line(min(tile.x, tile.y), 0.028, aa);
	float pad_angle = mod(a + PI / 12.0, PI / 6.0) - PI / 12.0;
	vec2 bay = vec2(r * cos(pad_angle), abs(r * sin(pad_angle)));
	// Soft contact at the stairs, column feet and raised warp pads.
	float shade = smoothstep(18.5, 22.8, bay.x);
	col *= 1.0 - 0.5 * shade;
	vec2 pad = abs(bay - vec2(12.2, 0.0));
	float edge = max(pad.x, pad.y);
	float glyph = max(line(edge - 1.27, 0.055, aa), line(edge - 1.08, 0.028, aa));
	glyph = max(glyph, line(pad.x + pad.y - 0.79, 0.08, aa));
	col = mix(col, vec3(0.83, 0.62, 1.0), glyph);
	col += vec3(0.42, 0.25, 0.48) * exp(-dot(pad, pad));

	float oct = r * cos(mod(a + PI / 8.0, PI / 4.0) - PI / 8.0);
	vec3 velvet = mix(vec3(0.54, 0.16, 0.37), vec3(0.29, 0.075, 0.28), smoothstep(0.0, 9.2, oct));
	vec2 weave = abs(fract(vec2(p.x + p.y, p.x - p.y) * 0.7 + 0.5) - 0.5);
	velvet *= 1.0 - 0.13 * line(min(weave.x, weave.y), 0.017, aa);
	velvet = mix(velvet, ink, smoothstep(7.7, 7.75, oct));
	float trim = max(line(oct - 7.58, 0.045, aa), line(oct - 8.48, 0.08, aa));
	trim = max(trim, line(oct - 8.28, 0.02, aa));
	float braid = abs(oct - 8.0) + abs(fract(a * 12.0 / PI + 0.5) - 0.5) * 0.48;
	trim = max(trim, line(braid - 0.22, 0.027, aa));
	velvet = mix(velvet, gold, trim);
	col = mix(velvet, col, smoothstep(8.66 - aa, 8.66 + aa, oct));

	// Eight petals around a cut gem, echoing the emblem beneath Sabrina.
	float theta = mod(a + PI / 8.0, PI / 4.0) - PI / 8.0;
	vec2 petal = vec2(r * cos(theta), abs(r * sin(theta)));
	float leaf = length((petal - vec2(1.02, -0.44)) * vec2(1.0, 0.87)) - 0.825;
	col = mix(col, rose, (0.28 + 0.23 * smoothstep(0.38, 1.8, r)) * (1.0 - smoothstep(-aa, aa, leaf)));
	float inset = abs(petal.x - 1.0) + petal.y * 2.3;
	col = mix(col, rose, 0.48 * line(inset - 0.54, 0.018, aa));
	col = mix(col, ink, 1.0 - smoothstep(0.34 - aa, 0.34 + aa, r));
	col = mix(col, gold, 1.0 - smoothstep(0.22 - aa, 0.22 + aa, abs(p.x) + abs(p.y)));
	float flower = max(line(leaf, 0.029, aa), line(r - 0.38, 0.046, aa));
	flower = max(flower, line(r - 1.98, 0.027, aa));
	col = mix(col, gold, flower);
	col = mix(col, rose, line(r - 2.1, 0.016, aa));
	col = mix(col, rose, line(r - 5.44, 0.028, aa) * 0.64);
	col = mix(col, gold, line(r - 5.56, 0.017, aa) * 0.75);
	ALBEDO = OUTPUT_IS_SRGB ? col * 0.72 : pow(col, vec3(2.2));
	ROUGHNESS = mix(0.94, 0.54, smoothstep(8.5, 8.7, oct));
	SPECULAR = 0.14;
}
