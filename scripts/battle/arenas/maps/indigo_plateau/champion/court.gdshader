shader_type spatial;
#include "res://scripts/battle/arenas/maps/indigo_plateau/court.gdshaderinc"
float rosette(vec2 point, float aa) {
	float r = length(point);
	vec2 petals = sector(point,8.0);
	float gem = length(petals-vec2(1.37,0.0));
	return max(line(r-0.76,0.062,aa),max(line(gem-0.48,0.055,aa),1.0-smoothstep(0.0,0.5,gem)));
}
void fragment() {
	float aa = pixel_width();
	float r = length(p);
	vec2 q = abs(p);
	vec2 tile = floor(diagonal(p)*0.5);
	vec3 marble = mix(vec3(0.32,0.33,0.39),vec3(0.53,0.45,0.38),mod(tile.x+tile.y,2.0));
	marble *= (1.0-0.15*grid(diagonal(p),2.0,0.018,aa))*(1.0-0.42*smoothstep(13.0,25.0,r));
	float edge = max(q.x-9.74,q.y-9.74);
	float runner = max(q.x-3.52,q.y-24.0);
	float hem = min(edge,runner);
	float border = max(line(hem+0.22,0.09,aa),line(hem+0.54,0.033,aa));
	float chain = abs(fract((q.x+q.y)*0.92)-0.5)+abs(hem+0.88);
	border = max(border,line(chain-0.25,0.042,aa));
	vec3 velvet = mix(vec3(0.025,0.068,0.189),vec3(0.012,0.022,0.071),smoothstep(2.0,11.0,r));
	velvet *= 1.0+0.049*grain(p);
	float corners = rosette(q-vec2(5.92),aa);
	float medallion = max(line(r-2.71,0.087,aa),line(r-2.41,0.04,aa));
	vec2 ray = sector(p,16.0);
	medallion = max(medallion,line(ray.x+ray.y*2.28-2.22,0.061,aa));
	medallion = max(medallion,rosette(p*1.3,aa));
	float gilt = max(max(medallion,corners),border);
	vec3 gold = mix(vec3(0.51,0.245,0.064),vec3(0.94,0.67,0.24),0.5+0.5*cos(p.x*0.84+p.y*0.62));
	ALBEDO = mix(mix(velvet,gold,gilt),marble,smoothstep(-aa,aa,hem));
	ROUGHNESS = 0.79;
	SPECULAR = 0.12;
}
