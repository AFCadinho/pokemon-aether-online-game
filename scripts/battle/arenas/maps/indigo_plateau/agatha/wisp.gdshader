shader_type spatial;
render_mode unshaded;
varying float height;
void vertex() {
	float t = TIME*1.9 + MODEL_MATRIX[3].x*0.67 + MODEL_MATRIX[3].z;
	height = VERTEX.y+0.5;
	VERTEX.xz *= 1.32-height;
	VERTEX.x += height*height*sin(t+height*4.0)*0.26;
	VERTEX.y += 0.23*sin(t);
}
void fragment() {
	float core = smoothstep(0.0,1.0,dot(NORMAL,VIEW))*(1.0-height);
	ALBEDO = mix(vec3(0.16,0.06,0.73),vec3(0.43,1.0,1.0),min(1.0,core*1.82));
}
