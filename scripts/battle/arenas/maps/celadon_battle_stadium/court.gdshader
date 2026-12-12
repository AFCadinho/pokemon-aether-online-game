shader_type spatial;
render_mode cull_back;

varying vec2 court;

void vertex() {
	court = VERTEX.xz;
}

float stripe(float distance_to_line, float width, float feather) {
	return 1.0 - smoothstep(width - feather, width + feather, abs(distance_to_line));
}

void fragment() {
	vec2 p = abs(court);
	float aa = max(fwidth(court.x), fwidth(court.y)) * 0.6;
	vec3 navy = vec3(0.026, 0.062, 0.14);
	vec3 gold = vec3(0.74, 0.45, 0.13);
	vec3 ink = vec3(0.54, 0.065, 0.074);
	vec3 team = court.x < 0.0 ? ink : vec3(0.018, 0.29, 0.33);
	float border = max(p.x - 9.0, p.y - 5.6);
	float radius = length(p);
	vec3 mat = vec3(0.62, 0.61, 0.52);
	float marking = max(stripe(radius - 2.45, 0.069, aa), stripe(p.x, 0.052, aa));
	marking *= smoothstep(0.62 - aa, 0.62 + aa, radius);
	marking = max(marking, stripe(radius - 0.62, 0.075, aa));
	mat = mix(mat, ink, marking);
	vec3 base = mix(mat, navy, smoothstep(-aa, aa, border));
	base = mix(base, ink, stripe(border, 0.11, aa));
	base = mix(base, gold, stripe(border - 0.25, 0.025, aa));
	vec2 pad = abs(vec2(p.x - 12.0, p.y));
	float edge = max(pad.x, pad.y);
	base = mix(base, team, 1.0 - smoothstep(1.63 - aa, 1.63 + aa, edge));
	base = mix(base, gold, stripe(edge - 1.47, 0.04, aa));
	float trim = max(p.x - 15.0, p.y - 9.0);
	base = mix(base, gold, stripe(abs(trim) - 0.14, 0.035, aa));
	ALBEDO = base;
	ROUGHNESS = 0.82;
}
