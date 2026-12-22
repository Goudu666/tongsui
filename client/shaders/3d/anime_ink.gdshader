shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// 眼线、睫毛、眉：一张笔触图，三个通道各管一样（pick 选）。边按屏幕像素收紧，凑近了也是利落的一笔。
#include "ink.gdshaderinc"

uniform sampler2D ink_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 pick = vec3(1.0, 0.0, 0.0);
uniform vec3 col = vec3(0.10, 0.06, 0.08);
uniform vec3 warm = vec3(0.45, 0.20, 0.18);   // 两头透出来的暖色
uniform float cut = 0.42;
uniform float fade = 0.0;

void fragment() {
	float t = dot(texture(ink_tex, UV).rgb, pick);
	float w = clamp(fwidth(t) * 0.75, 0.04, 0.4);
	ALPHA = smoothstep(cut - w, cut + w, t) * (1.0 - fade);
	ALBEDO = mix(col, warm, smoothstep(0.85, 1.35, abs(UV2.x)) * 0.35);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	vec3 key = LIGHT_COLOR / PI;
	if (!LIGHT_IS_DIRECTIONAL) {
		key = skin_lamp(key) * ATTENUATION;
	}
	DIFFUSE_LIGHT += key * 0.7;
}
