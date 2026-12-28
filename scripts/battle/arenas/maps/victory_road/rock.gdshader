shader_type spatial;
uniform bool path = false;
varying vec3 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hash(vec2 cell) {
	vec3 v = fract(cell.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}
float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 w = smoothstep(vec2(0),vec2(1),fract(q));
	return mix(mix(hash(i),hash(i+vec2(1,0)),w.x),mix(hash(i+vec2(0,1)),hash(i+1.0),w.x),w.y);
}
void fragment() {
	vec2 uv = p.xz + p.y * vec2(0.15,0.35);
	float weather = noise(uv * 0.8) * 0.55 + noise(uv * 3.2) * 0.3 + noise(uv * 17.0) * 0.15;
	vec3 rock;
	if (path) {
		float d = length(p.xz * vec2(1.0,1.31));
		float worn = 1.0 - smoothstep(4.0,10.0,d + 3.0 * weather);
		float grain = noise(uv * vec2(0.6,5.3) + weather);
		rock = mix(vec3(0.17,0.094,0.058), vec3(0.295,0.179,0.104),worn);
		rock *= 0.55 + weather * 0.61 + grain * 0.23;
		// Broken bands of sediment exposed by the trail.
		float seam = abs(fract(uv.y * 0.31 + noise(uv * 0.24) + weather * 0.2) - 0.5);
		rock *= 1.0 - (1.0 - smoothstep(0.0,0.029,seam)) * smoothstep(0.29,0.68,weather) * 0.56;
		rock += vec3(0.077,0.054,0.034) * smoothstep(0.68,0.77,noise(uv * 8.0)) * (1.0 - worn);
	} else {
		float layer = fract(0.67 * p.y + 0.11 * sin(uv.x + uv.y) + weather * 0.42);
		float face = (0.36 + weather * 0.55 + layer * 0.24) * (1.0 - smoothstep(26.0,43.0,length(p.xz)));
		rock = mix(vec3(0.011,0.009,0.021),vec3(0.18,0.088,0.052),face);
		rock *= 1.0 - 0.78 * smoothstep(4.0,18.0,p.y);
	}
	ALBEDO = rock;
	EMISSION = vec3(0.008,0.054,0.053) * exp(-abs(p.y + 0.75) * 1.8);
	ROUGHNESS = 0.94;
	SPECULAR = 0.08;
}
