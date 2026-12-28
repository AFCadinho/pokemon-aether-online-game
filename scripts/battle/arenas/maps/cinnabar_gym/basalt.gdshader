shader_type spatial;
varying vec2 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
float line(float d, float w, float aa) {
	return 1.0 - smoothstep(w-aa,w+aa,abs(d));
}
void fragment() {
	float r = length(p);
	float aa = max(0.003,length(fwidth(p))*0.48);
	vec2 cell = vec2(1.0,1.732);
	vec2 a = mod(p,cell*2.0)-cell;
	vec2 b = mod(p+cell,cell*2.0)-cell;
	vec2 h = dot(a,a)<dot(b,b) ? a : b;
	float edge = max(abs(h.x),dot(abs(h),vec2(0.5,0.866)));
	float tile = fract(sin(dot(floor(p-h+0.5),vec2(33.1,19.7))) * 172.13);
	float grit = sin(17.1*p.x + sin(9.0*p.y)) * sin(21.3*p.y);
	vec3 base = vec3(0.112,0.083,0.093)*(0.80+0.32*tile+0.04*grit);
	base *= 1.0-0.58*smoothstep(0.965-aa,0.99+aa,edge);
	float rim = line(r-6.64,0.078,aa)+line(r-6.97,0.032,aa);
	float seal = max(line(r-1.08,0.07,aa),line(p.y,0.06,aa)*step(1.08,r)*step(r,6.6));
	float heat = exp(-abs(r-15.5)*0.43);
	ALBEDO = mix(base,vec3(0.62,0.29,0.1),max(rim,seal*0.62));
	EMISSION = vec3(0.94,0.135,0.014)*(heat*(0.6+smoothstep(0.91,1.0,edge))+rim*0.26);
	ROUGHNESS = 0.72;
	SPECULAR = 0.11;
}
