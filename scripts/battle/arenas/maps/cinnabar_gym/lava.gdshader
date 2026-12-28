shader_type spatial;
render_mode unshaded;
varying vec3 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float t = TIME * 0.72;
	vec2 q = p.xz + vec2(0.0,p.y * 0.54 + t);
	q += 0.31 * sin(q.yx * 2.45 + t) + 0.12 * sin(q.yx * 5.6 - t);
	float flow = sin(q.x * 2.7) + cos(q.y * 3.8) + sin(q.x * 3.9 + q.y * 2.6 - t);
	vec3 heat = mix(vec3(0.42,0.038,0.008),vec3(1.0,0.29,0.014),smoothstep(-2.2,0.8,flow));
	ALBEDO = mix(heat,vec3(1.0,0.85,0.22),smoothstep(0.48,2.4,flow));
}
