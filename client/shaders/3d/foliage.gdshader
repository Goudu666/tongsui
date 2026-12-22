shader_type spatial;
// 叶子：里头一团深色的芯，外头插一圈叶片（set3d._crown），每片是一小枝尖叶子。
// 只有两块颜色——朝着光的一块、背着光的一块，边是叶子剪出来的（docs/ART_DIRECTION.md 第 2 节）。
// 季节：leaf / leaf2 由 set3d.set_season 按春夏秋冬设；冬天整团藏起来只剩枝子。
// UV.x > 1.5 的是叶片（UV - 2 是片上的位置，COLOR.r 一片一个随机数），别的是实心的芯、柳条、灌木。
render_mode cull_disabled, specular_disabled;
#include "set_light.gdshaderinc"

global uniform float g_snow;
global uniform float g_night;
uniform vec3 leaf : source_color = vec3(0.16, 0.36, 0.30);
uniform vec3 leaf2 : source_color = vec3(0.46, 0.62, 0.26);
uniform float sway = 1.0;
uniform bool distant = false;

varying vec3 wpos;
varying vec3 wnrm;
varying float dot_px;
varying flat float card;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	card = step(1.5, UV.x);
	float s = sin(TIME * 1.3 + w.x * 0.7 + w.y * 0.4) * 0.035 + sin(TIME * 2.7 + w.z * 2.0 + COLOR.r * 6.0 * card) * 0.014;
	VERTEX.x += s * sway * clamp(VERTEX.y + 0.5, 0.0, 1.5);
	wpos = w;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// 一小枝：一根梗上七片尖叶子。q 在 -0.5..0.5，返回 1 = 有叶子
float sprig(vec2 q) {
	float hit = 0.0;
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		float side = mod(fi, 2.0) * 2.0 - 1.0;
		float a = i == 6 ? 0.0 : side * (0.95 - fi * 0.06);
		vec2 root = vec2(0.0, -0.36 + fi * 0.095);
		vec2 d = q - root;
		vec2 l = vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
		float ln = 0.36 - abs(fi - 2.5) * 0.018;
		float u = l.y / ln;
		float w = 0.098 * sin(3.1416 * pow(clamp(u, 0.0, 1.0), 0.72));
		hit = max(hit, step(abs(l.x), w) * step(0.0, u) * step(u, 1.0));
	}
	return hit;
}

void fragment() {
	float rnd = 0.5;
	if (card > 0.5) {
		if (sprig(UV - vec2(2.5, 0.5)) < 0.5) discard;
		rnd = COLOR.r;
	} else if (dot(NORMAL, VIEW) < (distant ? 0.5 : 0.34) * noise(wpos * (distant ? vec3(2.0) : vec3(9.0, 13.0, 9.0)))) {
		discard;
	}
	// 叶子两面都按团的朝向受光，不按叶片自己的朝向
	NORMAL = normalize((VIEW_MATRIX * vec4(wnrm, 0.0)).xyz);
	// 底色分两档：上头、外头的浅，芯里、底下的深
	float up = wnrm.y * 0.7 + (rnd - 0.5) * 0.9 + (noise(wpos * 1.1) - 0.5) * 0.7;
	vec3 c = mix(leaf, leaf2, step(0.18, up) * (card > 0.5 || distant ? 1.0 : 0.6));
	c = card > 0.5 ? c : mix(c, leaf * 0.72, distant ? 0.2 : 0.75);
	float snow = step(0.36, g_snow * (wnrm.y * 0.6 + rnd * 0.5));
	c = mix(c, vec3(0.93, 0.95, 0.98), snow * step(0.3, g_snow));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// 树冠自己的影子碎，不认；只按团的朝向分亮暗两块
		DIFFUSE_LIGHT += lc * ink_step(0.10, ndl);
	} else {
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, lamp_lit(lc, ndl, ATTENUATION, FRAGCOORD.xy, dot_px) * 0.6);
	}
}
