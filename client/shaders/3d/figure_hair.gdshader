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
uniform float ring_w = 0.115;
uniform vec2 sway = vec2(0.0);
uniform vec3 shift = vec3(0.0); // 辫子的原点离头心多远

varying vec3 at;
varying float tone;

void vertex() {
	at = (VERTEX + shift) / radius;
	VERTEX.xz += sway * UV.y * UV.y;
	tone = UV2.x;
	// 太阳投影的时候整个人顺着光往后退一截：地上的影子位置不变，自己身上不落碎影（头发、胳膊、领子的影都是画的）
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX -= (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.75, 0.0)).xyz;
	}
}

void fragment() {
	float u = abs(UV.x);
	float aa = fwidth(UV.x) + 0.001;
	float near = 1.0 - smoothstep(0.10, 0.35, aa);
	// 每束有自己的层次（tone）：里层压暗，外层亮；离远了只剩两块
	vec3 c = mix(base, dark, 0.45 * step(tone, 0.30));
	c = mix(c, min(base * 1.22 + 0.012, vec3(max(0.86, base.g))), step(0.68, tone));
	// 束里顺着发丝的一两笔：从中段起，往发梢收
	float seed = fract(tone * 23.7);
	float at_x = UV.x - mix(-0.45, 0.35, seed);
	float stroke = 0.07 * sin(clamp((UV.y - 0.22 - 0.2 * seed) / 0.7, 0.0, 1.0) * PI);
	c = mix(c, mix(base, dark, 0.7), near * step(abs(at_x), stroke));
	// 束的边压一条暗，发根埋进里层
	c = mix(c, dark, smoothstep(0.86 - aa, 0.86 + aa, u) * near * 0.6);
	c = mix(c, dark, 0.55 * (1.0 - step(0.06, UV.y)));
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
		// 天使环：绕头一圈的亮带，前低后高。每束一片，上下都出尖，片和片挨着，远看连成环，近看是一瓣一瓣
		float u = abs(UV.x - 0.3 * (fract(tone * 3.7) - 0.5));
		float mid = ring - 0.10 * at.z - 0.10 * at.x * at.x + 0.09 * (fract(tone * 5.1) - 0.5);
		float h = ring_w * (0.55 + 0.75 * fract(tone * 7.9)) * max(0.0, 1.0 - 1.15 * u * u);
		float y = at.y - mid;
		float k = step(y, h * 0.55) * step(-h, y) * step(0.16, fract(tone * 11.3));
		// 亮带里留一道暗缝，像两笔画的
		k *= 1.0 - step(abs(y - h * 0.12), 0.010) * step(u, 0.75);
		k *= step(0.48, ndl) * step(0.15, dot(NORMAL, VIEW));
		SPECULAR_LIGHT += vec3(dot(lc, vec3(0.4, 0.4, 0.2))) * 1.5 * shine * k * sun;
	} else {
		vec3 c = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, c * 0.9 * smoothstep(0.196, 0.204, ATTENUATION * smoothstep(-0.12, 0.3, ndl)));
	}
}
