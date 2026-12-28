shader_type spatial;
#include "res://scripts/battle/arenas/maps/indigo_plateau/court.gdshaderinc"
void fragment() {
	float aa = pixel_width();
	float r = length(p);
	float edge = max(max(abs(p.x),abs(p.y)),(abs(p.x)+abs(p.y))*0.57);
	vec2 waves = p + 0.39*sin(p.yx*1.28+TIME*0.67) + 0.11*cos(p.yx*3.1-TIME*0.42);
	float glint = sin(1.61*waves.x+TIME*0.5)+sin(2.05*waves.y+sin(p.x)-TIME*0.62);
	glint += 0.38*cos(waves.y*4.8-waves.x*1.3+TIME*0.63);
	vec3 water = vec3(0.025,0.16,0.29)+vec3(0.02,0.15,0.19)*smoothstep(-1.6,2.0,glint);
	water += vec3(0.11,0.21,0.26)*smoothstep(1.65,2.26,glint);
	water += vec3(0.11,0.32,0.34)*exp(-abs(edge-8.6+0.15*glint)*2.1);
	vec2 d = diagonal(p);
	float streak = 0.5+0.28*sin(d.x*2.7)+0.13*sin(8.7*d.x)+0.08*sin(d.x*15.0);
	vec3 ice = mix(vec3(0.15,0.32,0.43),vec3(0.31,0.51,0.58),streak);
	ice += vec3(0.07,0.12,0.12)*smoothstep(6.6,8.6,edge);
	float mark = max(line(r-2.46,0.054,aa),line(octagon(p)-2.87,0.098,aa));
	vec2 ray = sector(p,6.0);
	mark = max(mark,line(ray.y,0.045,aa)*step(r,1.96));
	mark = max(mark,line(ray.x-ray.y-1.10,0.065,aa)*step(r,1.96));
	ice = mix(ice,vec3(0.035,0.31,0.37),0.66*mark);
	ice += 0.18*line(edge-8.23,0.052,aa);
	ALBEDO = mix(ice,water,smoothstep(8.52-aa,8.52+aa,edge))*(1.0-0.42*smoothstep(16.0,25.0,r));
	ROUGHNESS = 0.44;
	SPECULAR = 0.13;
}
