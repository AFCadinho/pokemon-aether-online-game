shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform bool wind;
uniform bool waterfall;
uniform bool glow;
uniform bool flecks;
uniform bool steam;
varying vec3 point;

void vertex() {
	// A fitted doubles overview can move beyond the nominal orbit. Drop
	// whole near-side props from that view, including their shadow pass.
	vec2 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xz;
	float distance_to_center = length(eye);
	if (distance_to_center > 20.0 && dot(eye, MODEL_MATRIX[3].xz) > distance_to_center * 10.0) {
		VERTEX = vec3(0.0);
	}
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wind) {
		VERTEX.x += 0.045 * sin(TIME * 1.7 + dot(point.xz, vec2(0.61, 0.31))) * (VERTEX.y + 0.5);
	}
	if (steam || flecks) {
		float phase = fract(TIME * (steam ? 0.095 : 0.14) + float(INSTANCE_ID) * 0.618);
		VERTEX *= 4.0 * phase * (1.0 - phase);
		VERTEX.y += phase * (steam ? 4.0 : 6.5) / max(length(MODEL_MATRIX[1].xyz), 0.001);
		VERTEX.x += sin(phase * 5.0 + point.z) * 0.38 / max(length(MODEL_MATRIX[0].xyz), 0.001);
	}
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		base = mix(base / 12.92, pow((base + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), base));
	}
	float grain = sin(dot(point, vec3(5.1, 7.3, 3.2))) * sin(dot(point, vec3(8.7, 6.6, 9.0)));
	ALBEDO = base * (0.97 + 0.03 * grain);
	if (OUTPUT_IS_SRGB) {ALBEDO *= 0.76;}
	ROUGHNESS = 0.94;
	if (glow || flecks) {
		EMISSION = base * (0.73 + 0.17 * sin(TIME * 2.4 + point.x));
	}
	if (waterfall) {
		float foam = sin(point.y * 1.9 + TIME * 5.0 + 2.8 * sin((point.x + point.z) * 11.0) + sin(point.z * 15.0 + point.x * 9.0));
		ALBEDO = mix(base, vec3(0.8, 0.99, 1.0), 0.12 + smoothstep(0.78,1.0,foam)*0.46);
		EMISSION = base * 0.38;
	}
}
