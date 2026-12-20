shader_type spatial;
// 标题页天上的几片云：一块朝着镜头的面片，噪声挖出云的形状；朝太阳那边的底和边被照成橙粉、背着的一面是灰紫。
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform float seed = 1.0;
uniform vec3 sky_hor : source_color = vec3(0.98, 0.62, 0.42);
uniform vec3 sky_top : source_color = vec3(0.36, 0.38, 0.62);
uniform vec3 sun_col : source_color = vec3(1.0, 0.7, 0.45);
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	// 一条长长的云带：中间厚、两头和上下薄；慢慢往一边飘
	vec2 p = vec2(uv.x * 4.0 + TIME * 0.004 + seed * 13.0, uv.y * 1.4 + seed);
	float d = fbm(p) + fbm(p * 2.3 + 4.0) * 0.35;
	float shape = smoothstep(0.0, 0.35, uv.x) * (1.0 - smoothstep(0.65, 1.0, uv.x)) * smoothstep(0.0, 0.45, uv.y) * (1.0 - smoothstep(0.55, 1.0, uv.y));
	float a = smoothstep(0.55, 0.95, d * (0.55 + shape * 0.75));
	// 底下（uv.y 大）被太阳照亮；离太阳越近越亮
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 v = normalize(wpos - cam);
	float toward = pow(max(dot(v, normalize(sun_dir)), 0.0), 6.0);
	float under = smoothstep(0.3, 0.95, uv.y) * (0.6 + 0.4 * d);
	vec3 shadow = mix(sky_top, vec3(0.42, 0.3, 0.42), 0.45) * 0.9;
	vec3 lit = mix(sky_hor, sun_col, 0.45) * 1.15 + vec3(0.1, 0.02, 0.04);
	vec3 c = mix(shadow, lit, clamp(under * 0.75 + toward * 0.9, 0.0, 1.0));
	ALBEDO = c;
	ALPHA = a * 0.85;
}
