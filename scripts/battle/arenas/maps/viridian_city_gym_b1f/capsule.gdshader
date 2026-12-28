shader_type spatial;
render_mode unshaded;
uniform vec4 tint : source_color;
void fragment() {
	float y = UV.y;
	float facing = max(0.0,dot(NORMAL,VIEW));
	float rim = pow(1.0-facing,1.3);
	float wave = 0.5 + 0.5*sin(9.0*y + TIME*1.6 + 4.0*UV.x);
	float glow = 0.21 + 0.33*wave + 0.7*rim + 0.63*pow(abs(y*2.0-1.0),5.0);
	vec2 cells = UV * vec2(20.0,12.0);
	cells.y += TIME * (0.54 + 0.29 * sin(floor(cells.x)*73.15));
	vec2 bubble = fract(cells)-0.5;
	float size = fract(sin(dot(floor(cells),vec2(65.81,13.43)))*896.24);
	float foam = (1.0-smoothstep(0.022,0.055,abs(length(bubble)-size*0.16))) * step(0.65,size);
	float shine = smoothstep(0.94,0.99,cos(UV.x*31.416)) * facing;
	ALBEDO = tint.rgb * glow + vec3(0.55,0.84,1.0)*(0.18*shine+foam*0.31);
}
