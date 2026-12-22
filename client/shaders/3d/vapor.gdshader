shader_type spatial;
// 热气、锅炉的白烟：一片朝着镜头的板，两层噪声往上走，边是散的。一处一片，只画一次（set3d.vapor）。
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "grain.gdshaderinc"

global uniform float g_night;
uniform vec4 tint : source_color = vec4(0.97, 0.95, 0.92, 1.0);
uniform float dense = 0.6;
uniform vec2 size = vec2(0.6, 1.0);   // 板有多大（米）
uniform float speed = 0.35;           // 一秒升几米
uniform float seed = 0.0;

void fragment() {
	float v = 1.0 - UV.y;  // 0 锅沿，1 到顶
	float t = TIME * speed;
	vec2 p = vec2((UV.x - 0.5) * size.x, v * size.y);
	float unit = max(size.x, 0.12);
	// 越往上摆得越开，柱子也越宽
	float sway = texture(grain, vec3(seed, (p.y - t) * 0.22 / unit, G_DIRT)).r - 0.5;
	float x = (UV.x - 0.5) * 2.0 - sway * 1.1 * v;
	float wide = mix(0.24, 0.72, sqrt(v));
	float body = 1.0 - smoothstep(0.1, 1.0, abs(x) / wide);
	vec4 a = texture(grain, vec3(p.x * 0.30 / unit + seed, -(p.y - t) * 0.17 / unit, G_DIRT));
	vec4 b = texture(grain, vec3(p.x * 0.52 / unit - seed * 1.7, -(p.y - t * 1.45) * 0.34 / unit, G_DIRT));
	float wisp = a.r * 0.62 + b.g * 0.38;
	// 越往上，剩下的丝越少
	float cut = mix(0.22, 0.62, v);
	float d = smoothstep(cut, cut + 0.36, wisp) * body;
	d *= smoothstep(0.0, 0.1, v) * (1.0 - smoothstep(0.5, 1.0, v));
	ALBEDO = tint.rgb * mix(1.0, 0.62, g_night);
	ALPHA = clamp(d * dense, 0.0, 1.0);
}
