shader_type spatial;
render_mode unshaded;
uniform float district = 0.0;

varying vec2 facade_uv;

void vertex() {
	facade_uv = VERTEX.xy + vec2(0.5);
}

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 103.0), vec2(12.71, 47.31))) * 4375.13);
}

// A distant city behind the mullions with lit office windows and rooftop aerials.
vec3 skyline(vec2 p, vec3 sky, vec3 facade, float seed) {
	float block = floor(p.x);
	float x = fract(p.x);
	float top = 1.1 + 4.9 * hash(vec2(block, seed));
	float y = p.y - top;
	if (y < 0.0 || (abs(x - 0.5) < 0.27 && y < 0.28) || (abs(x - 0.51) < 0.014 && y < 1.07)) {
		vec2 pane = vec2(x * 7.0, y * 1.85);
		vec2 uv = fract(pane);
		float light = hash(floor(pane) + vec2(block, seed));
		float lit = step(0.43, light) * step(0.34, uv.x) * step(0.51, uv.y) * step(0.08, x) * step(x, 0.91) * step(y, -0.22);
		return facade * (0.75 + 0.35 * step(0.82, x)) + lit * mix(vec3(0.2, 0.54, 0.65), vec3(1.0, 0.72, 0.37), step(0.86, light));
	}
	return sky;
}

void fragment() {
	vec2 p = facade_uv * vec2(50.0, 16.0) + vec2(district, 0.0);
	vec3 sky = mix(vec3(1.0, 0.60, 0.40), vec3(0.16, 0.57, 0.83), smoothstep(1.1, 8.0, p.y));
	sky = skyline(p * vec2(0.64, 0.83), sky, vec3(0.34, 0.47, 0.62), 7.0);
	sky = skyline(p * vec2(0.36, 1.05), sky, vec3(0.10, 0.23, 0.40), 2.0);
	float glint = fract((p.x + 0.47 * p.y) * 0.093);
	ALBEDO = mix(sky, vec3(0.15, 0.43, 0.61), 0.24) + 0.05 * step(0.80, glint) + 0.035 * step(0.95, glint);
}
