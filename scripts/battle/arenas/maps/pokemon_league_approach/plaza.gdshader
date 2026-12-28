shader_type spatial;
varying vec2 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float line(float d, float width, float aa) {
	return 1.0 - smoothstep(width-aa,width+aa,abs(d));
}
void fragment() {
	vec2 at = abs(p);
	float edge = max(at.x,at.y);
	float aa = max(0.002, length(fwidth(p)) * 0.47);
	vec2 tile = p / 1.5;
	vec2 joint = abs(fract(tile + 0.5) - 0.5);
	float seam = line(min(joint.x,joint.y) * 1.5, 0.017,aa);
	float variation = fract(sin(dot(floor(tile), vec2(81.67,45.31))) * 234.58);
	vec3 paving = mix(vec3(0.18,0.22,0.26),vec3(0.26,0.285,0.31),variation);
	// The ivory centre and diagonal stone inlay echo the plaza map.
	vec3 ivory = vec3(0.53,0.47,0.36);
	vec3 gold = vec3(0.48,0.266,0.076);
	vec2 diagonal = abs(fract(vec2(p.x+p.y,p.x-p.y) / 3.0 + 0.5) - 0.5);
	float diamonds = line(min(diagonal.x,diagonal.y) * 2.12,0.037,aa);
	vec3 stone = mix(ivory,vec3(0.41,0.34,0.23),diamonds);
	stone *= 0.93 + 0.09 * variation - 0.085 * seam;
	vec3 color = mix(paving * (1.0 - 0.18 * seam),stone,1.0 - smoothstep(5.99,6.01,edge));
	float frame = line(edge - 5.57,0.13,aa) + line(edge - 5.86,0.045,aa);
	float r = length(p);
	float star = edge + min(at.x,at.y) * 1.9;
	float mark = line(r - 2.46,0.052,aa) + line(r - 2.65,0.028,aa);
	mark += line(star - 2.01,0.054,aa) + line(r - 0.56,0.042,aa);
	color = mix(color,gold,clamp(frame + mark * 0.65,0.0,1.0));
	float lawn = min(min(at.x,at.y) - 7.5, edge - 15.0);
	color = mix(color,ivory,line(lawn,0.24,aa));
	color = mix(color,vec3(0.116,0.305,0.092),smoothstep(0.2,0.28,lawn));
	color *= 1.0 - 0.45 * smoothstep(16.0,24.0,edge);
	ALBEDO = color;
	// Lantern spill stays near the garden beds, away from the combatants.
	vec2 lamp = vec2(min(at.x,at.y),edge) - vec2(8.0,21.0);
	EMISSION = vec3(0.18,0.083,0.019) * exp(-dot(lamp,lamp) * 0.093);
	ROUGHNESS = 0.85;
	SPECULAR = 0.14;
}
