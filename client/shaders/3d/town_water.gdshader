shader_type spatial;
// 那片街南边的河：从哪边看都行的水。平着看映天，低头看见水的颜色；太阳、月亮在水上铺一条碎金子，朝着它的方向走。
// 一块块平涂，边是横着的波纹剪出来的，和天上的云一个画法。天的颜色由 town_air3d.gd 每次改钟点倒进来。
render_mode unshaded, fog_disabled;
#include "ink.gdshaderinc"

uniform vec3 sky_hor : source_color = vec3(0.84, 0.93, 0.99);
uniform vec3 sky_mid : source_color = vec3(0.42, 0.68, 0.95);
uniform vec3 sky_top : source_color = vec3(0.16, 0.42, 0.86);
uniform vec3 disc_col : source_color = vec3(0.96, 0.94, 0.90);
uniform vec3 sun_dir = vec3(0.0, 0.5, 1.0);
uniform vec3 deep : source_color = vec3(0.18, 0.38, 0.42);
uniform vec3 bank : source_color = vec3(0.34, 0.33, 0.36);
uniform vec2 shore = vec2(-8.6, 16.3);     // 两岸在哪（世界 z）：贴着岸的水里是岸的倒影

varying vec3 wpos;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float dist = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	vec2 fwd = normalize(v.xz + vec2(1e-4));
	vec2 p = vec2(dot(wpos.xz, vec2(-fwd.y, fwd.x)), dot(wpos.xz, fwd));      // 横着看的、往远处的
	float t = TIME;
	float n = noise(vec2(p.x * 0.35 + t * 0.12, p.y * 1.5 + t * 0.5)) * 0.6 + noise(vec2(p.x * 1.1 - t * 0.2, p.y * 4.2 + t * 0.8)) * 0.4;
	float graze = 1.0 - clamp(-v.y * 2.6, 0.0, 1.0);
	float up = clamp(-v.y * 1.8 + (n - 0.5) * 0.35, 0.0, 1.0);
	vec3 sky = mix(sky_hor, sky_mid, smoothstep(0.03, 0.30, up));
	sky = mix(sky, sky_top, smoothstep(0.30, 0.75, up));
	vec3 c = mix(deep, sky, 0.30 + 0.55 * graze);
	c = mix(c, deep, 0.45 * step(0.60, n));
	// 对岸的影子：离岸越近越实，边是横着碎的
	float far_off = v.z < 0.0 ? wpos.z - shore.x : shore.y - wpos.z;
	float hang = 5.5 + (noise(vec2(wpos.x * 0.22, 3.0)) - 0.4) * 6.0 + (n - 0.5) * 5.0;
	c = mix(c, bank, 0.62 * (1.0 - smoothstep(hang - 1.2, hang, far_off)) * smoothstep(0.1, 0.35, abs(v.z)));
	// 碎金子
	vec3 h = normalize(sun_dir) - v;
	vec2 off = h.xz / max(h.y, 0.02);
	float along = dot(off, normalize(sun_dir.xz + vec2(1e-4)));
	float across = length(off - normalize(sun_dir.xz + vec2(1e-4)) * along);
	float path = exp(-across * across * 60.0) * exp(-along * along * 2.4);
	c = mix(c, disc_col, step(1.0 - path * 0.85, noise(vec2(p.x * 2.6 + t * 0.6, p.y * 7.0 - t * 1.2))));
	c = mix(c, sky_hor, 0.35 * smoothstep(30.0, 130.0, dist));
	ALBEDO = c;
}
