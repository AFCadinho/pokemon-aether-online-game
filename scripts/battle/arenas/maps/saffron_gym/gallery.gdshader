shader_type spatial;
render_mode unshaded;

uniform vec2 panel_size;
uniform bool eye = false;

float stroke(float d, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(d));
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y) * panel_size - vec2(0.0, 0.5);
	float aa = max(fwidth(p.x), fwidth(p.y)) * 0.65;
	float x = abs(p.x);
	float y = p.y;
	// Recessed arch with a gilded reveal and a band of inset diamonds.
	float arch = length(vec2(x, max(y - 7.3, 0.0)));
	float rim = max(arch - 4.65, 0.85 - y);
	vec3 gold = vec3(0.90, 0.66, 0.38);
	vec3 ink = vec3(0.088, 0.064, 0.19);
	vec3 stone = mix(ink, vec3(0.28, 0.20, 0.43), 0.5 + 0.5 * cos(arch * 4.0));
	stone *= 1.0 - 0.65 * smoothstep(4.9, 6.5, x);
	stone = mix(stone, gold, stroke(rim - 0.32, 0.055, aa) + stroke(rim, 0.068, aa));
	float upper = abs(fract(p.x / 2.0) - 0.5) + abs((y - 15.7) / 4.0);
	stone += vec3(0.24, 0.14, 0.21) * stroke(upper - 0.46, 0.024, aa * 0.45);

	// Indigo glass. Fine points of light stay fixed in each pane.
	float wash = exp(-0.15 * abs(y - 3.2) - 0.055 * x * x);
	vec3 glass = mix(vec3(0.066, 0.055, 0.19), vec3(0.60, 0.31, 0.85), wash);
	vec2 cell = p * 1.75;
	vec2 seed = floor(cell);
	float star = fract(52.982 * fract(dot(seed, vec2(0.06711, 0.00584))));
	float twinkle = 0.72 + 0.28 * sin(2.0 * TIME + 89.0 * star);
	float dist = length(fract(cell) - vec2(0.2 + 0.6 * star, 0.5));
	glass += smoothstep(0.67, 1.0, star) * twinkle * (1.0 - smoothstep(0.01, 0.10 + aa, dist));

	if (eye) {
		vec2 q = p - vec2(0.0, 4.35);
		float r = length(q);
		float a = atan(q.y, q.x + 0.0001);
		float rays = abs(sin(a * 24.0));
		glass = mix(glass, ink, 0.84 * (1.0 - smoothstep(2.85, 3.0, r)));
		glass += vec3(0.45, 0.23, 0.12) * (1.0 - smoothstep(0.0, 0.24, rays)) * stroke(r - 2.53, 0.43, aa);
		glass = mix(glass, gold, stroke(r - 2.0, 0.033, aa));
		// Almond-shaped eye behind the floating crystal pupil.
		float lid = length(vec2(x, abs(q.y) + 4.0)) - 5.67;
		vec3 iris = mix(vec3(0.63, 0.32, 0.93), vec3(0.93, 0.80, 1.0), smoothstep(0.18, 1.9, r));
		glass = mix(glass, iris, 1.0 - smoothstep(-aa, aa, lid));
		glass = mix(glass, ink, stroke(lid, 0.16, aa));
		glass = mix(glass, gold, stroke(lid, 0.079, aa));
		glass = mix(glass, ink, stroke(r - 1.56, 0.08, aa) * step(lid, 0.0));
		float crest = x + abs(y - 9.35) * 0.65;
		glass = mix(glass, gold, stroke(crest - 1.04, 0.075, aa));
		glass += vec3(0.98, 0.72, 0.48) * (1.0 - smoothstep(0.0, 0.65, crest));
	} else {
		// Overlapping leaded lancets and a four-point star.
		vec2 q = vec2(x, y - 6.9);
		float frame = x + abs(q.y) * 0.63;
		float lead = abs(length(vec2(x + 1.65, max(q.y + 2.0, 0.0))) - 5.28);
		lead = min(lead, abs(x - 2.32));
		lead = min(lead, abs(frame - 2.58));
		glass += vec3(0.14, 0.31, 0.42) * exp(-0.86 * abs(frame - 2.5));
		glass = mix(glass, ink, stroke(lead, 0.10, aa));
		glass = mix(glass, gold, stroke(lead, 0.025, aa));
		float sparkle = pow(x, 0.58) + pow(abs(q.y) * 0.55, 0.58);
		glass += vec3(0.92, 0.80, 0.67) * (1.0 - smoothstep(1.0, 1.08 + aa, sparkle));
		glass += vec3(0.5, 0.23, 0.3) * exp(-0.65 * dot(q, q));
	}

	glass *= 0.55 + 0.45 * smoothstep(0.0, 1.25, -rim);
	vec3 col = mix(glass, stone, smoothstep(-aa, aa, rim + 0.1));
	col *= 0.42 + 0.58 * smoothstep(0.0, 1.9, y);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
}
