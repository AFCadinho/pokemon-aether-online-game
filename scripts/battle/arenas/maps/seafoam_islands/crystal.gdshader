shader_type spatial;
varying float height;
varying float facet;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	facet = sin(atan(VERTEX.z, VERTEX.x) * 2.0 + MODEL_MATRIX[3].x);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float light = clamp(0.27 + height * 0.07 + facet * 0.29 + rim * 0.4, 0.0, 1.0);
	vec3 frost = mix(vec3(0.025,0.12,0.45), vec3(0.13,0.79,1.0), light);
	frost = mix(frost, vec3(0.8,1.0,1.0), smoothstep(0.73,1.0,light));
	ALBEDO = frost * 0.76;
	EMISSION = frost * 0.21;
	ROUGHNESS = 0.28;
}
