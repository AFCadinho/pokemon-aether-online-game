shader_type spatial;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	float reflectivity = abs(dot(facet,normalize(vec3(0.8,0.3,0.42))));
	float shine = 0.48*reflectivity + 0.48*smoothstep(1.2,6.8,world.y);
	float beam = pow(max(0.0,sin(world.y*1.3 + world.x*0.81 + world.z*0.63 + TIME*0.37)),14.0);
	vec3 col = mix(vec3(0.016,0.15,0.39),vec3(0.19,0.96,0.84),shine);
	ALBEDO = col;
	EMISSION = col*0.24 + vec3(0.24,0.42,0.5)*(beam*0.42+pow(reflectivity,8.0));
	ROUGHNESS = 0.33;
}
