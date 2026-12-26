shader_type spatial;
varying vec2 tile;

void vertex() {
	tile = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float line(float dist, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(dist));
}

void fragment() {
	vec2 p = tile;
	float aa = max(0.004, length(fwidth(p)) * 0.44);
	vec2 at = abs(p);
	vec2 grid = abs(fract(p / 1.6 + 0.5) - 0.5) * 1.6;
	float seam = line(min(grid.x, grid.y), 0.012, aa);
	vec2 corner = at - vec2(7.5, 5.5);
	float rim = max(max(corner.x, corner.y), (corner.x + corner.y + 1.35) * 0.7071);
	float r = length(p);
	float center = 1.0 - smoothstep(-aa, aa, rim);
	vec3 steel = mix(vec3(0.064, 0.119, 0.177), vec3(0.245, 0.391, 0.491), center);
	steel *= 1.0 - 0.22 * seam;
	// Inlaid perimeter tracks and a broken guide to the side shutters.
	float service = line(rim - 3.75, 0.055, aa) + line(rim - 4.0, 0.025, aa);
	float guide = line(at.y - 3.1, 0.065, aa) * step(11.6, at.x) * step(0.21, fract(at.x * 0.54));
	steel += vec3(0.19, 0.30, 0.37) * (service + guide);
	float reflection = exp(-abs(rim - 1.4) * 0.42) * (1.0 - center);
	steel += vec3(0.027, 0.087, 0.145) * reflection;
	steel += vec3(0.06, 0.10, 0.14) * (1.0 - center) * exp(-abs(sin(p.x * 0.42)) * 5.0) * smoothstep(7.0, 18.0, at.y);
	steel *= 1.0 - 0.55 * line(rim - 0.36, 0.37, aa);
	steel *= 1.0 - 0.42 * line(r - 2.25, 0.13, aa);
	float stripe = max(line(rim + 0.39, 0.034, aa), line(r - 2.25, 0.043, aa));
	stripe = max(stripe, line(p.y, 0.05, aa) * step(0.58, r) * center);
	stripe = max(stripe, line(r - 0.58, 0.05, aa));
	float rail = line(rim - 0.32, 0.075, aa);
	float dashes = step(0.5, fract((p.x + p.y) * 1.35));
	float amber = line(rim - 0.65, 0.11, aa) * dashes * step(5.8, at.x) * step(4.0, at.y);
	// Soft blue spill below the perimeter lighting.
	steel += vec3(0.025, 0.115, 0.17) * exp(-abs(rim - 0.32) * 2.4);
	steel += vec3(0.11, 0.21, 0.28) * smoothstep(13.0, 27.0, max(at.x, at.y));
	ALBEDO = mix(steel, vec3(0.79, 0.94, 1.0), stripe);
	EMISSION = vec3(0.07, 0.85, 1.0) * rail + vec3(1.0, 0.35, 0.05) * amber;
	ROUGHNESS = 0.43;
	SPECULAR = 0.22;
}
