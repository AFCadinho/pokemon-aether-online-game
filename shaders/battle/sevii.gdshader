shader_type canvas_item;

uniform sampler2D rim : source_color, filter_nearest, repeat_disable;
uniform bool has_rim;
uniform float night_amount : hint_range(0.0, 1.0);
uniform bool sea;
uniform bool beach;
uniform bool cascade;
uniform bool leaves;
uniform bool sparks;
uniform bool tower;
uniform bool warehouse;
uniform bool frost;
uniform bool sky;
uniform vec3 accent : source_color = vec3(1.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 73.1))) * 12719.1);
}

void fragment() {
	vec2 pixel = TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV / pixel);
	float t = floor(TIME * 12.0) / 12.0;
	vec2 far_uv = p;
	if ((sea && UV.y > 0.49) || (beach && UV.y > 0.44 && UV.y < 0.55)) {
		far_uv.x += round(1.6 * sin(t * 1.6 + p.y * 0.33));
	} else if (sky && UV.y < 0.24) {
		far_uv.x += round(2.0 * sin(t * 0.27) * (1.0 - smoothstep(0.08, 0.24, UV.y)));
	}
	vec3 rgb = texture(TEXTURE, clamp((far_uv + 0.5) * pixel, pixel, 1.0 - pixel)).rgb;
	if (sky && UV.y < 0.26) {
		float mask = (1.0 - smoothstep(0.12, 0.26, UV.y)) * smoothstep(0.48, 0.82, rgb.b);
		float star = step(0.997, hash(p)) * (0.65 + 0.35 * sin(t * 2.0 + p.x));
		rgb = mix(rgb, vec3(0.13,0.18,0.38) + vec3(star), night_amount * mask);
	}
	if (sea && UV.y > 0.49) {
		rgb += 0.38 * smoothstep(0.95, 1.0, sin(p.x*0.15 + t) * sin(p.y*1.6 - t*1.5));
	}
	if (cascade && UV.y > 0.10 && UV.y < 0.45 && rgb.b > 0.64 && rgb.g > rgb.r + 0.28) {
		float drop = sin(t * 6.0 - p.y * 0.22 + 15.0 * hash(vec2(p.x, 1.0)));
		rgb += vec3(0.13,0.19,0.21) * smoothstep(0.72,1.0,drop);
	}
	if (tower && rgb.g > 0.93 && rgb.b > 0.93 && rgb.r < 0.06) {
		rgb = accent * (0.88 + 0.12 * sin(p.x * 0.023 + t * 2.4));
	}
	if (warehouse && rgb.r > 0.9 && rgb.g < 0.42) {
		rgb *= 0.72 + 0.28 * cos(3.0*t);
	}
	vec2 front = p;
	front.x += round(sin(t * 0.43) * 2.0 + (leaves ? 1.6 * sin(0.023 * p.y + t * 1.5) : 0.0));
	vec4 edge = texture(rim, (front + 0.5) * pixel);
	if (tower && edge.g > 0.93 && edge.b > 0.93 && edge.r < 0.06) {
		edge.rgb = accent * (0.85 + 0.15 * sin(p.x * 0.11 + t * 2.4));
	}
	rgb = mix(rgb, edge.rgb, has_rim ? edge.a : 0.0);
	if (leaves || sparks || frost) {
		vec2 drift = p + vec2(6.0*sin(t + p.y*0.008), t*(frost ? -8.0 : 7.0));
		vec2 grid = vec2(48.0, 64.0);
		vec2 cell = floor(drift / grid);
		vec2 seed = vec2(hash(cell),hash(cell+7.0));
		vec2 delta = abs(mod(drift, grid) - (0.2 + seed * 0.6) * grid);
		float glint = (1.0-smoothstep(0.4,1.7,length(delta))) * (0.45+0.45*sin(t*2.0+seed.x*21.0));
		rgb += accent * glint;
	}
	COLOR = vec4(rgb,1.0) * tint;
}
