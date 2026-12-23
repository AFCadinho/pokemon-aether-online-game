shader_type spatial;
uniform vec3 straw_color : source_color = vec3(0.65, 0.55, 0.38);
uniform vec3 ink_color : source_color = vec3(0.50, 0.15, 0.10);
uniform vec3 trim_color : source_color = vec3(0.13, 0.16, 0.20);
varying vec2 court;

void vertex() {
	court = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = court;
	vec2 tile = p / vec2(3.0, 1.5);
	float alternate = mod(floor(tile.x) + floor(tile.y), 2.0);
	float thread = mix(p.x, p.y, alternate);
	float weave = sin(thread * 110.0) * (1.0 - smoothstep(0.01, 0.05, fwidth(thread)));
	vec2 seam = abs(fract(tile + 0.5) - 0.5);
	vec2 edge = smoothstep(vec2(0.003), vec2(0.003) + fwidth(tile), seam);
	vec3 straw = straw_color * (0.96 + 0.04 * alternate + 0.035 * weave);
	straw *= 0.68 + 0.32 * edge.x * edge.y;

	float border = min(9.0 - abs(p.x), 7.5 - abs(p.y));
	float radius = length(p);
	float ink = min(abs(radius - 1.6) - 0.055, abs(radius - 1.78) - 0.014);
	ink = min(ink, max(abs(p.y) - 0.055, radius - 1.6));
	ink = min(ink, radius - 0.42);
	ink = min(ink, abs(border - 1.02) - 0.04);
	vec3 mat = mix(ink_color, straw, smoothstep(0.0, max(0.001, fwidth(ink)), ink));
	mat = mix(trim_color, mat, smoothstep(0.83, 0.85, border));
	mat = mix(mat, straw, 1.0 - smoothstep(0.025, 0.045, abs(border - 0.68)));
	ALBEDO = mat * (0.75 + 0.25 * smoothstep(0.0, 5.0, border));
	ROUGHNESS = 0.92;
}
