// 眼线、睫毛、眉：一人一张笔触图，三个通道各管一样（pick 选），只画了半边，另一半镜像着用。边按屏幕像素收紧，凑近了也是利落的一笔。
#include "ink.gdshaderinc"
#include "backlight.gdshaderinc"
#include "anime_over.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform sampler2D ink_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 pick = vec3(1.0, 0.0, 0.0);
uniform vec3 col = vec3(0.10, 0.06, 0.08);
uniform vec3 warm = vec3(0.45, 0.20, 0.18);   // 两头透出来的暖色
uniform float cut = 0.48;
uniform float fade = 0.0;
uniform float thin_warm = 0.0;                // 双眼皮、下眼线这些细线用暖褐，不用墨

void fragment() {
	OWN_DEPTH
	float t = dot(texture(ink_tex, vec2(abs(UV.x - 0.5) * 2.0, UV.y)).rgb, pick);
	float w = clamp(fwidth(t) * 0.75, 0.04, 0.4);
	ALPHA = smoothstep(cut - w, cut + w, t) * (1.0 - fade);
	// 带子上离睫毛根远的（双眼皮线）和下眼皮那半：细线用暖褐
	float far = max(1.0 - smoothstep(0.26, 0.31, UV.y), smoothstep(0.463, 0.470, UV.y));
	vec3 c = mix(col, warm, smoothstep(0.85, 1.35, abs(UV2.x)) * 0.30);
	ALBEDO = mix(c, warm, far * thin_warm);
#ifdef OVER
	ALPHA *= seen(NORMAL, VIEW);
#endif
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float back = backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz);
	vec3 key = LIGHT_COLOR / PI * (1.0 - back);
	if (!LIGHT_IS_DIRECTIONAL) {
		key = skin_lamp(key) * ATTENUATION;
	}
	DIFFUSE_LIGHT += key * 0.7;
}
