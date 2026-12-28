// Floor distances are in metres. Align paths with the octagonal gallery.
uniform float gallery_angle;
varying vec2 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	p = p * cos(gallery_angle) + vec2(-p.y,p.x)*sin(gallery_angle);
}
float line(float d, float width, float aa) {
	return 1.0 - smoothstep(width-aa, width+aa, abs(d));
}
float pixel_width() {
	return max(0.002, 0.5*length(fwidth(p)));
}
vec2 diagonal(vec2 point) {
	return vec2(point.x+point.y,point.x-point.y)*0.707107;
}
float octagon(vec2 point) {
	vec2 a = abs(point);
	return max(max(a.x,a.y), (a.x+a.y)*0.707107);
}
vec2 sector(vec2 pos, float count) {
	float step_angle = TAU/count;
	float angle = mod(atan(pos.y,pos.x+0.00001)+0.5*step_angle,step_angle)-0.5*step_angle;
	return length(pos)*vec2(cos(angle),abs(sin(angle)));
}
float grid(vec2 pos, float size, float width, float aa) {
	vec2 edge = abs(fract(pos/size+0.5)-0.5)*size;
	return line(min(edge.x,edge.y),width,aa);
}
float grain(vec2 pos) {
	return sin(pos.x*24.0+sin(pos.y*17.0))*sin(pos.y*28.0);
}
