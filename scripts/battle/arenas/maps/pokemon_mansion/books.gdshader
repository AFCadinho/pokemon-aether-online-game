shader_type spatial;

// One shelf insert for a whole row of leather bindings.
void fragment() {
	float u = UV.x * 13.0;
	float v = UV.y;
	float book = fract(sin(floor(u) * 67.42) * 1234.5);
	vec3 leather = mix(vec3(0.03,0.07,0.064),vec3(0.19,0.035,0.021),book);
	float x = fract(u);
	float ridge = smoothstep(0.01,0.25,x) * (1.0 - smoothstep(0.73,1.0,x));
	float gilt = step(abs(v - 0.19),0.033) + step(abs(v - 0.85),0.025);
	ALBEDO = mix(leather,vec3(0.43,0.26,0.08),gilt) * (0.25 + 0.75 * ridge);
	ROUGHNESS = 0.9;
}
