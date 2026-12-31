// 虹膜：一片贴图，UV2 是这只眼里的位置（-1..1）。眼珠比眼皮深一截，侧看时往里错开；高光是画死的，不跟灯跑。
#include "ink.gdshaderinc"
#include "backlight.gdshaderinc"
#include "anime_over.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform sampler2D iris_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float glint = 1.0;
uniform float lid = 0.9;              // 上眼皮压到虹膜的哪儿（figure3d.gd 的 _lid）：窄眼睛只露下半截，花样和高光都收进露着的那一截里
uniform float ripe : hint_range(0.0, 1.0) = 0.0;   // 上了岁数：眼睛窄，露着的一小截还是亮红亮青就像发炎，压深、收一点艳
uniform float tear : hint_range(0.0, 1.0) = 0.0;
global uniform float g_night;

float pane(vec2 p, vec2 c, vec2 r, float a, float aa) {
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (p - c) / r;
	float d = pow(pow(abs(q.x), 2.6) + pow(abs(q.y), 2.6), 1.0 / 2.6);
	return 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
}

void fragment() {
	OWN_DEPTH
	vec2 p = UV2;
	vec3 dp1 = dFdx(VERTEX), dp2 = dFdy(VERTEX);
	vec2 du1 = dFdx(UV2), du2 = dFdy(UV2);
	vec3 n = normalize(NORMAL);
	vec3 a = cross(dp2, n), b = cross(n, dp1);
	vec3 T = normalize(a * du1.x + b * du2.x), B = normalize(a * du1.y + b * du2.y);
	vec2 v = vec2(dot(VIEW, T), dot(VIEW, B));
	vec2 q = p - v * 0.10 * (1.0 - smoothstep(0.2, 1.0, length(p)));
	float fit = 1.85 / (0.92 + clamp(lid, 0.2, 0.93));
	q.y = (q.y + 1.0) * fit - 1.0;
	vec4 t = texture(iris_tex, clamp(vec2(q.x, -q.y) * 0.5 + 0.5, 0.0, 1.0));
	float aa = fwidth(p.y) * 1.2;
	vec3 c = t.rgb;
	c = max(mix(vec3(dot(c, vec3(0.30, 0.55, 0.15))), c, 1.22 - 0.42 * ripe), vec3(0.0)) * (1.0 - 0.34 * ripe);   // 太阳底下颜色会被冲淡，先浓一点
	vec2 sway = tear * vec2(0.045 * sin(TIME * 9.0) + 0.02 * sin(TIME * 23.0), 0.035 * sin(TIME * 11.0 + 1.0));   // 含着泪：高光在水面上晃
	p += sway;
	float top = (0.38 + 1.0) / fit - 1.0;                     // 大高光的高度
	float g = pane(p, vec2(-0.30, top), vec2(0.27, 0.21) * (1.0 + 0.25 * tear), 0.5, max(aa * 3.0, 0.08));
	float g2 = pane(p, vec2(0.34, -0.40), vec2(0.12, 0.10), 0.5, max(aa * 6.0, 0.15));
	float g3 = pane(p, vec2(-0.46, top - 0.33), vec2(0.06, 0.055), 0.0, max(aa * 8.0, 0.2));
	float hi = clamp(g + g2 * 0.75 + g3 * 0.7 + tear * pane(p, vec2(0.0, -0.66), vec2(0.62, 0.17), 0.0, 0.2) * 0.9 + tear * pane(p, vec2(0.48, 0.10), vec2(0.13, 0.12), 0.3, 0.3) * 0.7, 0.0, 1.0) * glint;
	c = mix(c, vec3(1.0, 0.99, 0.97), hi);
	ALBEDO = c * 0.80;
	EMISSION = own_glow(c * (0.12 + 0.45 * hi) * (1.0 - 0.35 * g_night));
	ALPHA = 1.0 - smoothstep(1.0 - max(aa, 0.02), 1.0, length(UV2));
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
	DIFFUSE_LIGHT += key * 0.92;
}
