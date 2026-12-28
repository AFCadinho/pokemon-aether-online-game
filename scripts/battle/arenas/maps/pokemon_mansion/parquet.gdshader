shader_type spatial;
varying vec2 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 id) {
	vec3 v = fract(id.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise(vec2 point) {
	vec2 x = floor(point);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(mix(hash(x), hash(x + vec2(1,0)), w.x),
		mix(hash(x + vec2(0,1)), hash(x + vec2(1,1)), w.x), w.y);
}

float stripe(float d, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(d));
}

void fragment() {
	vec2 board = vec2(p.x / 3.8, p.y / 0.6);
	board.x += 0.5 * mod(floor(board.y), 2.0);
	vec2 edge = abs(fract(board) - 0.5);
	vec2 seam = smoothstep(vec2(0.496,0.478) - fwidth(board), vec2(0.5), edge);
	float grain = noise(p * vec2(1.4,27.0));
	vec3 wood = vec3(0.16,0.084,0.062) * (0.50 + hash(floor(board)) * 0.45 + grain * 0.24);
	wood *= 1.0 - 0.38 * max(seam.x, seam.y);

	float x = abs(p.x);
	float aa = max(0.005, length(fwidth(p)) * 0.5);
	float wear = noise(p * 0.95) * 0.57 + noise(p * 4.2) * 0.28 + noise(p * 24.0) * 0.15;
	float tear = max(wear - 0.56, 0.0) * 4.7;
	float runner = 1.0 - smoothstep(4.35 - aa, 4.35 + aa, x + tear);
	vec3 wine = vec3(0.185,0.021,0.043) * (0.7 + 0.43 * wear);
	float diamond = abs(fract(p.y * 0.86) - 0.5) + abs(x - 3.79);
	float braid = stripe(diamond - 0.32, 0.033, aa);
	braid += stripe(x - 4.2, 0.043, aa) + stripe(x - 3.38, 0.043, aa);
	float r = length(p);
	float theta = atan(p.y, p.x);
	float seal = stripe(r - 2.1, 0.026, aa) + stripe(r - 2.2, 0.04, aa);
	seal += stripe(r - 1.27 - 0.59 * cos(8.0 * theta), 0.038, aa);
	seal += stripe(r - 0.52, 0.046, aa);
	wine = mix(wine, vec3(0.53,0.30,0.103), clamp(braid * 0.68 + seal * 0.32,0.0,1.0) * smoothstep(0.2,0.52,wear));
	vec3 color = mix(wood, wine, runner);
	// Scorching creeps in from the edges. Cold spill from the transoms.
	color *= 1.0 - 0.73 * smoothstep(0.57,0.75,wear) * smoothstep(2.5,6.0,x);
	color += vec3(0.028,0.054,0.096) * smoothstep(4.0,18.0,x) * smoothstep(0.45,0.91,cos(p.y * 0.628 + 3.14 + p.x * 0.16));
	ALBEDO = color * (1.0 - 0.55 * smoothstep(16.0,25.0,max(x,abs(p.y))));
	ROUGHNESS = mix(0.56,0.98,runner);
	SPECULAR = 0.11;
}
