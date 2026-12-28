shader_type spatial;
render_mode unshaded;
varying float tip;
void vertex() {
	tip = 1.0 - UV.y;
	float t = TIME * 4.7 + MODEL_MATRIX[3].x * 1.8 + MODEL_MATRIX[3].z;
	VERTEX.x += tip * tip * (0.17 * sin(t) + 0.1 * cos(t * 2.3));
	VERTEX.y += tip * (0.21 * cos(t) + 0.07 * sin(t * 3.1));
}
void fragment() {
	ALBEDO = mix(vec3(1.0,0.84,0.16), vec3(1.0,0.12,0.008), smoothstep(0.26,1.0,tip));
}
