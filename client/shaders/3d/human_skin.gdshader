shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// 半写实的皮肤（docs/CHARACTERS.md 第二部分）。
//   漫反射：预积分次表面散射（Penner），按 N·L 和曲率查表，明暗交界自己渗出一线暖红；红光用磨平的法线，蓝光用带毛孔的法线。
//   高光：两层 GGX，粗糙度按 T 区、颊、唇分开；掠射角一层绒毛光。
//   薄的地方（耳朵、鼻翼）背光时透红。
// 光的约定见 ink.gdshaderinc：环境光 = 影色，LIGHT_COLOR / PI = 主光色 - 影色；颜色都是 sRGB 原值。
#include "ink.gdshaderinc"
#include "backlight.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform sampler2D skin_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap_anisotropic, repeat_disable; // R 遮蔽 G 曲率 B 粗糙 A 厚薄
uniform sampler2D lut : filter_linear, repeat_disable;
uniform bool plain = false;            // 身上的皮肤：没有自己的贴图，用平色
uniform vec3 tone = vec3(0.95, 0.80, 0.72);
uniform float bump = 1.0;
uniform float shrink = 0.017;
uniform float flush : hint_range(0.0, 1.0) = 0.0;
uniform vec3 fill = vec3(0.050, 0.034, 0.020);  // 暗面里兜回来的一点暖（皮下散射 + 环境反弹）

global uniform float g_night;

varying vec3 geo_n;
varying float v_curv;
varying float v_rough;
varying float v_thin;
varying float v_ao;

void vertex() {
	NORMAL = normalize(NORMAL);
	// 投影子的那一趟，整个人顺着光往后退一厘米：脸不给自己投锯齿影，鼻子、下巴落在远处的影还在
	if (IN_SHADOW_PASS) {
		vec3 ray = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, -1.0, 0.0)).xyz;
		VERTEX += ray * shrink;
	}
}

void fragment() {
	OWN_DEPTH
	geo_n = normalize(NORMAL);
	vec3 col = tone;
	vec4 m = vec4(1.0, 0.12, 0.55, 1.0);
	if (!plain) {
		col = texture(skin_tex, UV).rgb;
		// 站远了眉眼只剩几个像素，平均下来就淡没了：越远把比肤色深的地方压得越深，和舞台妆一个道理
		float away = smoothstep(0.0012, 0.0060, max(fwidth(UV.x), fwidth(UV.y)));
		float deep = clamp(dot(col, vec3(0.30, 0.55, 0.15)) / dot(tone, vec3(0.30, 0.55, 0.15)), 0.05, 1.0);
		col *= mix(1.0, pow(deep, 0.8), away * (1.0 - smoothstep(0.62, 0.86, deep)));
		m = texture(mask_tex, UV);
		// 切线空间按屏幕导数现算，蒙皮和形变以后也不会歪
		vec3 dp1 = dFdx(VERTEX), dp2 = dFdy(VERTEX);
		vec2 du1 = dFdx(UV), du2 = dFdy(UV);
		vec3 a = cross(dp2, geo_n), b = cross(geo_n, dp1);
		vec3 T = a * du1.x + b * du2.x, B = a * du1.y + b * du2.y;
		float s = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
		vec3 n = texture(normal_tex, UV).rgb * 2.0 - 1.0;
		n.y = -n.y;
		NORMAL = normalize(T * s * n.x * bump + B * s * n.y * bump + geo_n * n.z);
	}
	col = mix(col, col * vec3(1.02, 0.80, 0.78), flush);
	v_curv = m.g;
	v_rough = m.b;
	v_thin = 1.0 - m.a;
	v_ao = m.r;
	ALBEDO = skin_night(col, g_night * 0.20);
	ROUGHNESS = m.b;
	SPECULAR = 0.0;
	// 遮蔽带颜色：缝里不是黑的，是血色的
	vec3 ao = pow(vec3(clamp(m.r * 1.08, 0.02, 1.0)), vec3(0.42, 0.56, 0.60));
	AO = 1.0;
	AO_LIGHT_AFFECT = 0.0;
	float up = NORMAL.y * 0.5 + 0.5;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO *= ao;
	EMISSION = own_glow(vec3(0.05, 0.055, 0.07) * f * m.r);
}

float ggx(float nh, float a) {
	float d = nh * nh * (a * a - 1.0) + 1.0;
	return a * a / (PI * d * d);
}

void light() {
	float back = backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz);
	SPECULAR_LIGHT += edge_glow(LIGHT_COLOR / PI, NORMAL, VIEW, LIGHT, ATTENUATION, back, 0.3);
	vec3 key = LIGHT_COLOR / PI * (1.0 - back);
	if (!LIGHT_IS_DIRECTIONAL) {
		key = skin_lamp(key);
	}
	float nl = dot(NORMAL, LIGHT), gl = dot(geo_n, LIGHT);
	// 三个颜色各看各的法线：红的散得远，看磨平的
	vec3 nd = vec3(mix(nl, gl, 0.85), mix(nl, gl, 0.45), mix(nl, gl, 0.25));
	// 太阳不是一个点，云和墙会把交界再抹开一点；灯箱、橱窗是一大片光，抹得更开，不然几盏灯的交界在脸上拼成一块块脏
	float wrap = LIGHT_IS_DIRECTIONAL ? 0.24 : 0.75;
	nd = (nd + wrap) / (1.0 + wrap);
	float cv = clamp(v_curv * 0.7 + 0.30, 0.02, 0.98);
	vec3 d = vec3(texture(lut, vec2(nd.r * 0.5 + 0.5, cv)).r, texture(lut, vec2(nd.g * 0.5 + 0.5, cv)).g, texture(lut, vec2(nd.b * 0.5 + 0.5, cv)).b);
	if (!LIGHT_IS_DIRECTIONAL) {
		d = mix(d, vec3(dot(d, vec3(0.30, 0.55, 0.15))), 0.8);  // 几盏灯各渗一圈红，叠起来就是一张醉脸
	}
	d.r = mix(d.r, d.g, 0.35);  // 红得太开，眼窝、鼻梁边会像哭过
	// 影子的边也渗红
	// 明暗交界自己会暗下去，影子贴图在那儿只会添锯齿：越贴近交界越不看它
	float sha = mix(1.0, clamp(ATTENUATION, 0.0, 1.0), smoothstep(0.05, 0.5, gl) * (LIGHT_IS_DIRECTIONAL ? 0.62 : 0.35));
	vec3 att = pow(vec3(sha), vec3(0.62, 0.95, 1.05));
	float open = smoothstep(0.1, 0.75, v_ao);
	DIFFUSE_LIGHT += key * pow(d, vec3(1.30)) * att * mix(0.55, 1.0, open);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += fill * (1.0 - pow(d, vec3(1.3)) * att) * (1.0 - 0.7 * g_night);
	}
	// 透光
	float thru = clamp(dot(-geo_n, LIGHT) * 0.7 + 0.35, 0.0, 1.0) * v_thin * v_thin;
	DIFFUSE_LIGHT += key * vec3(0.85, 0.20, 0.10) * thru * (LIGHT_IS_DIRECTIONAL ? 0.55 : 0.10);  // 灯照不透人，夜里透红只剩耳朵尖一点
	// 两层高光
	vec3 H = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, H), 0.0, 1.0), nv = clamp(dot(NORMAL, VIEW), 0.02, 1.0), vh = clamp(dot(VIEW, H), 0.0, 1.0);
	float a1 = v_rough * v_rough, a2 = a1 * 0.42;
	float F = 0.028 + 0.972 * pow(1.0 - vh, 5.0);
	float D = ggx(nh, a1) * 0.72 + ggx(nh, a2) * 0.28;
	float n = clamp(nl, 0.0, 1.0);
	float V = 0.25 / mix(n * nv, 1.0, 0.25);
	float sp = D * V * F * n * 4.6;
	SPECULAR_LIGHT += key * sqrt(sp) * smoothstep(0.0, 0.25, sp) * 0.62 * sha * open;
}
