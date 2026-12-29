shader_type spatial;
render_mode specular_disabled;

uniform vec3 soil : source_color;
uniform vec3 highlights : source_color;
uniform bool sea;
uniform bool paved;
uniform bool magma;
uniform bool ice;
uniform bool patterned;
uniform bool track;
uniform bool triangle;
uniform bool grass;
uniform vec3 stripe : source_color;
varying vec2 point;

float random_value(vec2 q) {
	vec3 p = fract(q.xyx * vec3(0.1031,0.1030,0.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

float noise_at(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(random_value(i), random_value(i+vec2(1,0)),f.x),
		mix(random_value(i+vec2(0,1)),random_value(i+vec2(1)),f.x),f.y);
}

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 p = point;
	float r = length(p);
	float a = noise_at(p * 0.53);
	float b = noise_at(p * 3.1);
	float c = noise_at(p * 14.0);
	float specks = smoothstep(0.7,0.9,c);
	float blend = 0.48*a + 0.22*b + 0.12*c + 0.12*specks;
	if (grass) {
		blend += smoothstep(4.0,8.0,r+2.0*b)*0.2;
	}
	if (patterned) {
		vec2 tile=floor((p + 0.12*b)*0.59);
		blend += step(1.0,mod(tile.x+tile.y,3.0))*0.26;
	}
	if (paved) {
		vec2 cell=abs(fract(p*0.52)-0.5);
		blend = 0.36*random_value(floor(p*0.52))+0.15*b+0.12*c;
		blend -= smoothstep(0.482,0.499,max(cell.x,cell.y))*0.38;
	}
	vec3 base=mix(soil,highlights,blend);
	if (sea) {
		float waves=noise_at(p*vec2(1.0,3.9)+vec2(0.28,0.43)*TIME + a*1.6);
		float caustic=abs(noise_at(p*1.8-vec2(TIME*0.21,0.0)+waves*0.64)-0.5);
		base = mix(soil,highlights,0.6*a+0.24*waves+0.13*b);
		base += (1.0-smoothstep(0.0,0.06,caustic))*0.065;
		base += smoothstep(0.77,0.94,waves)*0.32;
	}
	if (magma || ice) {
		vec2 grid = p * 0.52 + 0.025*b + a*0.27;
		float nearest=5.0;
		float next=5.0;
		for(int x=-1;x<=1;x++){
			for(int y=-1;y<=1;y++){
				vec2 cell=floor(grid)+vec2(float(x),float(y));
				float dist=distance(grid,cell+vec2(random_value(cell),random_value(cell+4.0)));
				next=min(next,max(dist,nearest));
				nearest=min(nearest,dist);
			}
		}
		float seam=(1.0-smoothstep(0.002,0.034,next-nearest))*smoothstep(2.8,7.2,r+b);
		EMISSION = stripe*seam*(magma ? 0.85+0.15*sin(TIME*2.0+p.y) : 0.44);
	}
	if (triangle || track) {
		float line_dist=abs(r-5.8);
		if (triangle) {
			line_dist=abs(max(p.y,abs(p.x)*0.866-p.y*0.5)-3.4);
		} else {
			line_dist=min(line_dist,abs(r-1.6));
			if (r>1.6 && r<5.8) {line_dist=min(line_dist,abs(p.x));}
		}
		float line=1.0-smoothstep(0.055,0.084,line_dist);
		base=mix(base,stripe,line);
		EMISSION=stripe*line*0.54;
	}
	ALBEDO=base * (OUTPUT_IS_SRGB ? 0.65 : 0.94);
	ROUGHNESS=0.93;
}
