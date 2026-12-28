shader_type spatial;
varying vec2 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
float line(float d, float w, float aa) {
	return 1.0 - smoothstep(w-aa,w+aa,abs(d));
}
void fragment() {
	vec2 at = abs(p);
	float r = length(p);
	float aa = max(0.002,length(fwidth(p))*0.46);
	vec2 grid = abs(fract(p / 1.72 + 0.5) - 0.5) * 1.72;
	float tile = fract(sin(dot(floor(p / 1.72),vec2(13.71,87.57)))*173.8);
	float grain = sin(p.x*19.0 + sin(p.y*11.0))*sin(p.y*21.0);
	vec3 sand = vec3(0.45,0.276,0.143) * (0.94 + 0.13*tile + 0.023*grain);
	sand *= 1.0 - 0.22 * line(min(grid.x,grid.y),0.018,aa);
	sand *= 1.0 - 0.18 * line(grid.x + grid.y - 0.19,0.03,aa);
	// A pale diamond at the crossing. The chevrons run around the outside.
	float d = at.x + at.y;
	vec3 red = vec3(0.28,0.042,0.033);
	vec3 gold = vec3(0.71,0.43,0.105);
	vec3 stone = mix(sand,vec3(0.59,0.47,0.33),0.70*(1.0-smoothstep(5.0-aa,5.0+aa,d)));
	stone = mix(stone,red,line(d-5.0,0.11,aa)+line(d-5.44,0.04,aa));
	stone = mix(stone,gold,line(d-5.21,0.065,aa));
	float crest = line(d-1.6,0.07,aa)+line(d-1.31,0.031,aa);
	stone = mix(stone,red,crest*0.68);
	float angle = atan(p.y,p.x+0.0001);
	float lane = mod(angle + PI/8.0,PI/4.0) - PI/8.0;
	vec2 q = vec2(r*cos(lane)-10.0,r*sin(lane));
	float band = 1.0-smoothstep(1.4-aa,1.4+aa,abs(q.x));
	float slot = mod(q.y+1.25,2.5)-1.25;
	float arrow = line(slot-0.42+abs(q.x)*0.84,0.14,aa)*step(abs(q.x),0.87);
	vec3 belt = mix(vec3(0.035,0.163,0.126),vec3(0.57,0.75,0.48),arrow);
	belt *= 1.0 - 0.63 * line(abs(slot)-1.25,0.055,aa);
	stone = mix(stone,belt,band);
	stone = mix(stone,gold,line(abs(q.x)-1.48,0.063,aa));
	stone *= 1.0-0.48*smoothstep(16.0,25.0,r);
	ALBEDO = stone;
	ROUGHNESS = 0.83;
	SPECULAR = 0.13;
}
