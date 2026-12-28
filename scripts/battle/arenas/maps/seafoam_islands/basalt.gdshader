shader_type spatial;
varying vec3 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float u = p.x + p.z;
	float band = p.y * 1.4 + sin(u * 0.62) * 0.45 + sin(u * 1.81) * 0.07;
	float layer = fract(band) * 0.19 + fract(band * 0.31) * 0.23;
	float bounce = exp(-abs(p.y - 0.4) * 0.59);
	float light = 1.0 - smoothstep(21.0, 30.0, length(p.xz));
	ALBEDO = mix(vec3(0.006,0.012,0.04),vec3(0.075,0.14,0.28),light * (0.36 + layer));
	EMISSION = vec3(0.0,0.08,0.13) * bounce * light;
	ROUGHNESS = 0.9;
}
