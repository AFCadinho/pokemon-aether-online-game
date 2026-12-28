shader_type spatial;
varying vec2 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	vec2 q = p + 0.22 * sin(p.yx * 1.74 + TIME * 0.51);
	float wake = sin(2.1*q.x + TIME) + sin(3.8*q.y + q.x - TIME * 0.8);
	float foam = 1.0 - smoothstep(0.0,0.67,abs(length(q * vec2(1.0,1.315)) - 12.92));
	float ripple = smoothstep(0.84,1.0,sin(q.y * 5.7 + wake)) * smoothstep(0.15,1.7,wake);
	float falloff = 1.0 - smoothstep(18.0,35.0,length(q));
	vec3 water = vec3(0.012,0.165,0.165) * (0.78 + wake * 0.09);
	water += vec3(0.11,0.26,0.23) * (foam * 0.78 + ripple);
	float lanterns = exp(-abs(sin(q.x * 0.262)) * 8.0) * smoothstep(13.0,23.0,-p.y);
	water += vec3(0.53,0.18,0.03) * lanterns * (0.63 + 0.3 * wake);
	ALBEDO = water * falloff;
	ROUGHNESS = 0.5;
	SPECULAR = 0.14;
}
