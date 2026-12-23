shader_type spatial;
render_mode cull_back;
// 日漫脸的皮肤（docs/CHARACTERS.md 第三套）。脸、脖子、手共用：明暗只切一刀，刀口窄窄一道渗红；脸的切法由贴图里画的偏置改，
// 鼻影、远眼底下那块三角亮都是画的，不靠真鼻子去投。UV2 = (1 有贴图 0 平色, 1 不描线，给 figure_line 用)。
#include "ink.gdshaderinc"
#include "backlight.gdshaderinc"

uniform sampler2D skin_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable; // R 偏置（光从人的左手来） G 恒暗 B 高光 A 脸红
uniform vec3 tone = vec3(0.98, 0.88, 0.82);
uniform bool body = false;            // 手和身上：没有贴图
uniform float flush : hint_range(0.0, 1.0) = 0.0;   // 脸红：两颊到鼻梁一条红，带几道斜线；整张脸只跟着暖一点
uniform float edge = 0.46;            // 半兰伯特过了这个数算亮
uniform float blur = 0.055;
uniform vec3 seep = vec3(0.30, 0.02, -0.03);   // 交界那一道往红里偏多少
uniform vec3 head_x = vec3(1.0, 0.0, 0.0);
global uniform float g_night;

varying vec3 k;
varying float own;
varying float flip;

void vertex() {
	own = body ? 0.0 : UV2.x;
	NORMAL = normalize(NORMAL);
	// 太阳投影的那一趟整个人顺着光往后退：地上的影子不变，自己身上不落碎影
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX -= (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.75, 0.0)).xyz;
	}
}

void fragment() {
	vec3 col = tone;
	k = vec3(0.0, 1.0, 0.0);
	flip = 0.0;
	if (own < 0.5) {
		k.g = 1.0 - 0.9 * smoothstep(0.35, 0.65, UV.x);   // 下巴落在脖子上的影
	}
	if (own > 0.5) {
		col = texture(skin_tex, UV).rgb;
		vec4 m = texture(mask_tex, UV);
		k = m.rgb;
		col = mix(col, vec3(0.93, 0.45, 0.42), flush * 0.62 * smoothstep(0.0, 0.49, m.a));
		col = mix(col, vec3(0.80, 0.26, 0.28), flush * 0.85 * smoothstep(0.62, 0.90, m.a));
		k.r = k.r * 2.0 - 1.0;
		flip = texture(mask_tex, vec2(1.0 - UV.x, UV.y)).r * 2.0 - 1.0;   // 光从右手来，偏置左右翻过来用
	}
	col = mix(col, col * vec3(1.0, 0.95, 0.94), flush);
	ALBEDO = skin_night(col, g_night * 0.50);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.62, 0.86, f) * smoothstep(-0.3, 0.5, NORMAL.y + 0.4 * abs(NORMAL.x));
	EMISSION = own_glow(col * vec3(0.10, 0.085, 0.09) * rim * k.g * (own > 0.5 ? 1.0 : 0.35) + col * vec3(0.14, 0.10, 0.08) * g_night);
}

void light() {
	float back = backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz);
	SPECULAR_LIGHT += edge_glow(LIGHT_COLOR / PI, NORMAL, VIEW, LIGHT, ATTENUATION, back, 0.3);
	vec3 key = LIGHT_COLOR / PI * (1.0 - back);
	float nl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 hx = normalize((VIEW_MATRIX * vec4(head_x, 0.0)).xyz);
		float side = dot(LIGHT, hx);
		float bias = mix(flip, k.r, step(0.0, side)) * smoothstep(0.05, 0.35, abs(side));
		float h = nl * 0.5 + 0.5 + bias;
		float lit = smoothstep(edge - blur, edge + blur, h) * k.g;
		lit *= mix(1.0, smoothstep(0.35, 0.65, ATTENUATION), 0.55);
		float band = lit * (1.0 - lit) * 4.0;
		vec3 c = mix(SKIN_SHADE * 0.92, vec3(1.0), lit) + seep * band * 0.35;
		DIFFUSE_LIGHT += key * c;
		SPECULAR_LIGHT += key * k.b * lit * 0.42;
	} else {
		// 灯是橙的，脸跟着暖三四成就够；几盏叠上来收着亮。屋里的环境光偏紫，灯这一份多给点红，脸才有血色
		float l = dot(key, vec3(0.30, 0.55, 0.15));
		key = mix(vec3(l), key, 0.42) * vec3(1.22, 0.92, 0.74) * 1.0 / (1.0 + 1.1 * l);
		float w = smoothstep(-0.55, 0.75, nl);
		DIFFUSE_LIGHT += key * w * ATTENUATION * mix(0.7, 1.0, k.g);
		SPECULAR_LIGHT += key * k.b * w * ATTENUATION * 0.25;
	}
}
