shader_type spatial;
#include "res://scripts/battle/arenas/maps/indigo_plateau/court.gdshaderinc"
void fragment() {
	float aa = pixel_width();
	float r = length(p);
	float edge = max(abs(p.x),abs(p.y)*0.81);
	vec2 slab = diagonal(p);
	vec3 stone = vec3(0.108,0.056,0.117)*(1.0+0.32*grid(slab,1.43,0.05,aa));
	stone += vec3(0.016,0.07,0.24)*smoothstep(14.0,23.0,r)*pow(abs(cos(atan(p.y,p.x+0.0001)*12.0)),4.0);
	vec3 velvet = vec3(0.046,0.035,0.119)*(1.0+grain(p)*0.065);
	float hem = line(edge-7.82,0.087,aa)+line(edge-7.26,0.034,aa);
	float braid = abs(edge-7.54)+abs(fract((abs(p.x)+abs(p.y))*1.12)-0.5)*0.41;
	hem = max(hem,line(braid-0.18,0.04,aa));
	velvet = mix(velvet,vec3(0.52,0.263,0.105),hem);
	vec2 petal = sector(p,8.0);
	float rose = length((petal-vec2(1.54,0.0))*vec2(0.61,1.0));
	vec3 pink = mix(vec3(0.34,0.085,0.26),vec3(0.78,0.36,0.52),rose);
	velvet = mix(velvet,pink,1.0-smoothstep(0.67-aa,0.67+aa,rose));
	velvet = mix(velvet,vec3(0.79,0.43,0.48),1.0-smoothstep(0.64-aa,0.64+aa,r));
	vec2 stars = abs(abs(p)-vec2(5.33,5.79));
	float spark = length(stars)*0.31+min(stars.x,stars.y);
	ALBEDO = mix(velvet,stone,smoothstep(7.99-aa,7.99+aa,edge));
	EMISSION = vec3(0.69,0.38,1.0)*(0.71+0.27*sin(TIME*2.0))*exp(-spark*6.4);
	ROUGHNESS = 0.92;
	SPECULAR = 0.08;
}
