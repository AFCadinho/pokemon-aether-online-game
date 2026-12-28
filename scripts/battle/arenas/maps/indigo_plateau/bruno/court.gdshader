shader_type spatial;
#include "res://scripts/battle/arenas/maps/indigo_plateau/court.gdshaderinc"
void fragment() {
	float aa = pixel_width();
	vec2 q = abs(p);
	float r = length(p);
	vec2 b = vec2(p.x*0.26,p.y*1.41);
	b.x += floor(b.y)*0.43;
	vec3 wood = vec3(0.32,0.151,0.064)*(0.86+0.15*fract(sin(dot(floor(b),vec2(4.31,8.12)))*94.72));
	wood *= 1.0-0.33*grid(b,1.0,0.019,aa);
	wood *= 1.0-0.52*smoothstep(12.0,24.0,r);
	float edge = max(q.x-9.6,q.y-7.5);
	vec3 vermilion = vec3(0.30,0.034,0.02);
	vec3 mat = mix(vec3(0.46,0.405,0.345),vermilion,smoothstep(-1.78-aa,-1.78+aa,edge));
	mat *= 1.0+0.025*grain(p);
	float border = max(line(edge+0.22,0.085,aa),line(edge+0.49,0.026,aa));
	mat = mix(mat,vec3(0.91,0.51,0.14),border);
	float mark = max(line(r-1.89,0.065,aa),line(r-0.46,0.062,aa));
	mark = max(mark,line(p.y,0.068,aa)*step(0.46,r));
	mat = mix(mat,vermilion,mark*step(r,7.83));
	ALBEDO = mix(mat,wood,smoothstep(-aa,aa,edge));
	ROUGHNESS = 0.89;
	SPECULAR = 0.12;
}
