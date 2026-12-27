shader_type spatial;
render_mode unshaded;

varying float height;

void vertex() {
	VERTEX.xz *= 1.0 - abs(VERTEX.y);
	float angle = TIME * 0.42;
	VERTEX.xz = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * VERTEX.xz;
	height = VERTEX.y;
	VERTEX.y += 0.09 * sin(TIME * 1.8);
}

void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float shine = abs(dot(facet, normalize(vec3(0.8, 0.2, 0.6))));
	vec3 col = mix(vec3(0.26, 0.06, 0.58), vec3(0.92, 0.57, 1.0), shine);
	col += vec3(0.25, 0.4, 0.38) * pow(shine, 9.0);
	col += vec3(0.26, 0.17, 0.24) * smoothstep(0.35, 1.0, abs(height));
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
}
