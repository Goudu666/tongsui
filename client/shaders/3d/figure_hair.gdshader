shader_type spatial;
// 头发：大片的发束，两块明暗，高光是几块硬边的亮片。
// UV = (横过发束 -1~1, 顺着发束 0 根 ~ 1 梢)，UV2.x = 这一束的编号。
render_mode cull_disabled, diffuse_lambert;

#include "res://shaders/3d/set_light.gdshaderinc"

uniform float shade_form = 0.5; // 站在影子里还留几成明暗

uniform vec3 base = vec3(0.12, 0.12, 0.17);
uniform vec3 dark = vec3(0.078, 0.071, 0.102);
uniform vec3 shine = vec3(0.36, 0.50, 0.62);
uniform float radius = 0.113;
uniform float ring = 0.60;      // 亮片在头上多高
uniform float ring_w = 0.11;
uniform vec2 sway = vec2(0.0);
uniform vec3 shift = vec3(0.0); // 辫子的原点离头心多远

varying vec3 at;
varying float tone;

void vertex() {
	at = (VERTEX + shift) / radius;
	VERTEX.xz += sway * UV.y * UV.y;
	tone = UV2.x;
}

void fragment() {
	float u = abs(UV.x);
	float aa = fwidth(UV.x) + 0.001;
	vec3 c = mix(base, dark, 0.35 * step(0.55, fract(tone * 7.3)));
	// 发束的边压一条墨，离远了就收掉
	c = mix(c, dark, smoothstep(0.80 - aa, 0.80 + aa, u) * (1.0 - smoothstep(0.25, 0.7, aa)) * 0.8);
	c = mix(c, dark, 0.7 * (1.0 - smoothstep(0.02, 0.16, UV.y)));
	ALBEDO = FRONT_FACING ? c : dark;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	vec3 lc = LIGHT_COLOR / PI;
	float ndl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float sun = mix(shade_form, 1.0, smoothstep(0.42, 0.58, ATTENUATION));
		float lit = ink_step(0.18, ndl);
		DIFFUSE_LIGHT += lc * lit * sun;
		// 亮片：沿头顶一圈，每束错开，中间宽两边尖
		float s = fract(tone * 5.1) > 0.5 ? 1.0 : -1.0;
		float u = UV.x * s;
		float y = at.y - ring - 0.10 * (fract(tone * 3.7) - 0.5) - 0.10 * u;
		float hi = ring_w * (0.4 + 0.9 * fract(tone * 11.3)) * clamp((0.78 - abs(u)) * 1.6, 0.0, 1.0);
		float lo = ring_w * 1.5 * clamp(0.75 - abs(u - 0.25) * 2.4, 0.0, 1.0) * fract(tone * 7.9);
		float k = step(y, hi) * step(-hi * 0.25 - lo, y) * step(0.012, hi) * step(0.28, ndl) * step(0.2, dot(NORMAL, VIEW));
		SPECULAR_LIGHT += vec3(dot(lc, vec3(0.4, 0.4, 0.2))) * 1.8 * shine * k * sun;
	} else {
		vec3 c = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, c * 0.9 * smoothstep(0.196, 0.204, ATTENUATION * smoothstep(-0.12, 0.3, ndl)));
	}
}
