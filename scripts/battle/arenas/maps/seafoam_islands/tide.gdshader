shader_type spatial;
uniform bool frozen = false;
varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

// Distance to the seams between ice plates.
float fracture(vec2 uv) {
	vec2 best = vec2(8.0);
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 cell = vec2(float(i), float(j));
			vec2 id = floor(uv) + cell;
			vec2 seed = fract(sin(vec2(dot(id,vec2(13.7,91.3)),dot(id,vec2(54.1,37.9)))) * 1572.13);
			vec2 d = cell + 0.15 + seed * 0.7 - fract(uv);
			float dist = dot(d,d);
			best = vec2(min(best.x,dist),min(best.y,max(best.x,dist)));
		}
	}
	return best.y - best.x;
}

void fragment() {
	float r = length(p * vec2(1.0,1.205));
	float t = frozen ? 0.0 : TIME * 0.65;
	vec2 q = p + 0.19 * sin(p.yx * 1.8 + t) + 0.04 * sin(p.yx * 6.0 - t);
	float wave = sin(q.x * 2.1 + t) + sin(q.y * 3.1 - t) + sin(q.x + q.y * 2.3 + t);
	vec3 col;
	if (frozen) {
		float seam = fracture(p * 0.43 + q * 0.12);
		float edge = smoothstep(6.7,9.6,r + wave * 0.3);
		col = mix(vec3(0.12,0.265,0.40),vec3(0.37,0.61,0.72),edge + wave * 0.045);
		col += vec3(0.31,0.39,0.42) * (1.0 - smoothstep(0.0,0.025,seam)) * (0.17 + edge);
		col += 0.042 * exp(-seam * 7.0);
	} else {
		float glint = smoothstep(2.15,2.85,wave);
		float shallows = smoothstep(11.0,23.0,length(q));
		col = mix(vec3(0.014,0.12,0.24),vec3(0.025,0.47,0.62),shallows);
		col += vec3(0.025,0.22,0.25) * (glint + 0.06 * wave);
		col += vec3(0.024,0.082,0.095) * pow(abs(sin(q.y * 3.5 + wave + t)), 18.0);
	}
	ALBEDO = col;
	EMISSION = col * 0.07;
	ROUGHNESS = 0.48;
	SPECULAR = 0.17;
}
