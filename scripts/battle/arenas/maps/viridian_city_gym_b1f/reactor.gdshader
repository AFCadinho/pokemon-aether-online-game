shader_type spatial;
varying vec2 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
float line(float d, float width, float aa) {
	return 1.0-smoothstep(width-aa,width+aa,abs(d));
}
void fragment() {
	vec2 at = abs(p);
	float aa = max(0.003,length(fwidth(p))*0.5);
	float r = length(p);
	float a = atan(p.y,p.x+0.0001);
	float oct = max(max(at.x,at.y), (at.x+at.y)*0.707107);
	vec2 tile = abs(fract(p / 2.5 + 0.5)-0.5)*2.5;
	float joint = line(min(tile.x,tile.y),0.024,aa);
	float rivet = line(length(tile-vec2(0.13)),0.036,aa);
	vec3 steel = mix(vec3(0.108,0.138,0.187),vec3(0.04,0.059,0.084),smoothstep(3.0,9.0,oct));
	steel *= 1.0 - 0.63*joint - 0.54*rivet;
	float stripe = line(oct-6.5,0.072,aa)+line(oct-6.84,0.025,aa);
	stripe += line(r-1.83,0.049,aa)+line(r-0.58,0.062,aa);
	stripe += line(p.y,0.048,aa)*step(0.58,r)*step(oct,6.52);
	float rail = line(oct-8.28,0.076,aa)+line(oct-10.2,0.076,aa);
	float hazard = line(oct-7.85,0.18,aa)*step(0.5,fract((a/6.283185)*72.0+oct*0.63));
	float runway = line(oct-9.24,0.89,aa);
	steel = mix(steel,vec3(0.012,0.026,0.039),runway);
	steel = mix(steel,vec3(0.63,0.37,0.08),hazard);
	steel = mix(steel,vec3(0.68,0.087,0.065),clamp(stripe,0.0,1.0));
	// Pulses follow the red and turquoise circuits on the basement map.
	float pulse = 0.52+0.48*cos(a*8.0-TIME*1.5);
	float track = line(oct-9.24,0.44,aa)*step(0.21,fract(a*10.1859));
	vec3 bright = vec3(0.82,0.023,0.016);
	vec3 cyan = vec3(0.055,0.72,0.68);
	vec3 spill = mix(cyan,bright,0.5+0.5*cos(a*8.0+1.26))*smoothstep(12.0,24.0,oct);
	ALBEDO = steel;
	EMISSION = bright*(rail+0.25*stripe) + cyan*track*(0.2+0.48*pulse) + spill*0.12;
	ROUGHNESS = 0.54;
	SPECULAR = 0.17;
}
