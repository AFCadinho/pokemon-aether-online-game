shader_type spatial;
#include "res://scripts/battle/arenas/maps/indigo_plateau/court.gdshaderinc"
void fragment() {
	float aa = pixel_width();
	float r = length(p);
	float edge = max(abs(p.x)-7.35,abs(p.y)-13.5);
	vec3 slate = vec3(0.081,0.069,0.086)*(1.0-0.44*grid(p,1.84,0.024,aa));
	float heat = exp(-abs(abs(p.x)-12.7)*0.63)*(1.0-smoothstep(15.0,18.5,abs(p.y)));
	vec3 red = mix(vec3(0.25,0.017,0.037),vec3(0.092,0.008,0.015),smoothstep(0.0,11.0,r));
	red *= 1.0+grain(p)*0.038;
	float border = max(line(edge+0.12,0.063,aa),line(edge+0.93,0.043,aa));
	float tooth = abs(fract((abs(p.x)+abs(p.y))*0.56)-0.5);
	border = max(border,line(edge+0.23+tooth*1.2,0.065,aa));
	float mark = max(line(r-2.27,0.071,aa),line(r-2.04,0.026,aa));
	// Three swept tongues within the flame seal.
	vec2 q = vec2(p.x,0.58-p.y);
	float fire = length(q*vec2(0.87,1.17))-1.0;
	for(int i=-1;i<=1;i++) {
		float offset = float(i);
		float y = (-p.y+0.42)/(2.17-abs(offset)*0.83);
		float tip = abs(p.x-offset*(0.66+y*0.55)-0.19*y+0.09*sin(5.0*y)) - 0.53*(1.0-y);
		fire = min(fire,max(-y,tip));
	}
	vec3 carpet = mix(red,vec3(0.71,0.33,0.064),max(border,mark));
	vec3 ember = mix(vec3(0.77,0.079,0.014),vec3(1.0,0.51,0.027),smoothstep(-1.3,1.1,p.y));
	carpet = mix(carpet,ember,1.0-smoothstep(-aa,aa,fire));
	ALBEDO = mix(carpet,slate,smoothstep(-aa,aa,edge));
	EMISSION = heat*vec3(0.93,0.13,0.02);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
