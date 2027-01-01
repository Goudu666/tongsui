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
uniform float snowy = 1.0;    // 存得住几成雪：竹叶又窄又垂，只有梢头压得住
uniform float haze_k = 1.0;   // 隔着水的那排树是这张图的主角时，少给几成空气

varying vec3 wpos;
varying vec3 wnrm;
varying float dot_px;
varying flat float card;
varying float glassy;      // 这一点透不透光：叶尖透，叶柄、芯子不透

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

// 一小枝：一根梗上七片尖叶子。q 在 -0.5..0.5，返回 x：1 = 有叶子，y：从叶柄到叶尖 0..1，z：离叶脉多远 0..1，w：第几片
vec4 sprig(vec2 q) {
	vec4 hit = vec4(0.0);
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
		if (abs(l.x) < w && u > 0.0 && u < 1.0) hit = vec4(1.0, u, abs(l.x) / w, fi);
	}
	return hit;
}

// 四面走的时候镜头会钻进柳条、藤里头：离镜头两米六以内，叶片往自己的正中收小，到七十厘米就没了。
// 收小的边还是叶子的边，不用点阵去淡（手机上像马赛克）
float shy(float d) { return roam() ? smoothstep(0.7, 2.6, d) : 1.0; }

void fragment() {
	float rnd = 0.5;
	vec4 lf = vec4(0.0);
	float near = IN_SHADOW_PASS ? 1.0 : shy(length(VERTEX));
	if (IN_SHADOW_PASS) {
		// 树影是一团一团的圆边，不是一地碎叶子
		if (card > 0.5 && length(UV - vec2(2.5, 0.5)) > 0.46) discard;
	} else if (card > 0.5) {
		if (near < 0.04) discard;
		lf = sprig((UV - vec2(2.5, 0.5)) / near);
		if (lf.x < 0.5) discard;
		rnd = COLOR.r;
	} else if (near < 1.0 && noise(wpos * 7.0) * 0.96 > near) {
		discard;      // 芯子、灌木：从里往外开窟窿，窟窿越来越大
	} else if (dot(NORMAL, VIEW) < (distant ? 0.5 : 0.34) * noise(wpos * (distant ? vec3(2.0) : vec3(9.0, 13.0, 9.0)))) {
		discard;
	}
	// 叶子两面都按团的朝向受光，不按叶片自己的朝向
	NORMAL = normalize((VIEW_MATRIX * vec4(wnrm, 0.0)).xyz);
	// 底色分两档：上头、外头的浅，芯里、底下的深
	// 离人远的树、跟前花池里的灌木：叶子片片都清楚就碎了，只留大块的亮暗和剪出来的边
	float front = roam() ? 0.0 : smoothstep(0.9, 1.7, wpos.z);
	float still = max(hush(wpos), front);
	float up = wnrm.y * 0.9 + (rnd - 0.5) * 0.35 * (1.0 - 0.8 * still) + (noise(wpos * 1.1) - 0.5) * mix(0.8, 0.45, still) + 0.16 * still * (1.0 - front);   // 深浅成片：不是一片叶子一个色
	vec3 c = mix(leaf, leaf2, step(0.18, up) * (card > 0.5 || distant ? 1.0 : 0.6));
	if (card < 0.5) {
		c = mix(c, leaf * 0.72, distant ? 0.2 : 0.75);
		if (!distant) {
			// 芯也不是一坨死绿：外头插的叶片盖不满，露出来的地方画两层叶子，里层暗、外层亮
			vec3 an = abs(wnrm);
			vec2 q = an.y > max(an.x, an.z) ? wpos.xz : (an.x > an.z ? wpos.zy : wpos.xy);
			for (int k = 0; k < 2; k++) {
				vec2 g = q / (k == 0 ? 0.30 : 0.38) + float(k) * vec2(0.37, 0.61);
				vec2 id = floor(g);
				float h = hash(vec3(id, float(k) + 2.0));
				float a = h * 6.2832;
				vec2 f = fract(g) - 0.5;
				vec4 s = sprig(vec2(f.x * cos(a) - f.y * sin(a), f.x * sin(a) + f.y * cos(a)) * 1.02);
				if (s.x > 0.5) {
					vec3 tone = mix(k == 0 ? leaf * 0.92 : mix(leaf, leaf2, 0.18 + 0.30 * step(0.45, h + up * 0.4)), c, 0.75 * still);
					c = tone * mix(0.90, 1.06, s.y) * (1.0 - 0.08 * (1.0 - smoothstep(0.05, 0.18, s.z)));
				}
			}
		}
	}
	if (card > 0.5) {
		// 一片叶子不是一块色：叶柄那头深、叶尖透亮，中间一道叶脉，两片之间差一点；大片里再有深有浅
		float each = fract(lf.w * 0.37 + rnd * 5.3);
		// 一树的叶子片片都清楚，树冠就成了一团麻：一片片的花收着点，靠大块的亮暗说话
		float own = 1.0 - 0.8 * still;
		c *= mix(1.0, mix(0.90, 1.07, lf.y) * mix(0.95, 1.05, each), own);
		c *= 1.0 - 0.08 * own * (1.0 - smoothstep(0.05, 0.16, lf.z)) * step(lf.y, 0.86);
		c += leaf2 * 0.10 * own * smoothstep(0.55, 1.0, lf.y) * smoothstep(-0.2, 0.6, wnrm.y);
	}
	c = mix(c, leaf * 0.42, 0.78 * front);   // 跟前的灌木是一道深色的剪影，把画面兜住，不和人抢
	c *= mix(0.84, 1.08, noise(wpos * 0.8 + 4.0));
	glassy = card > 0.5 ? mix(0.35, 1.0, lf.y) : 0.30;
	// 雪只压在朝天的那几片上，而且压在叶尖那半截、底下还露着叶子：整丛刷白就成了一蓬纸花
	float cap = wnrm.y * 0.75 + (rnd - 0.5) * 0.5 + (card > 0.5 ? (lf.y - 0.55) * 0.5 : 0.0);
	float snow = step(0.46, g_snow * cap * snowy);
	c = mix(c, vec3(0.93, 0.95, 0.98) * mix(vec3(1.0), vec3(0.74, 0.78, 0.90), g_night), snow * step(0.3, g_snow) * (1.0 - 0.72 * front));
	ALBEDO = mix(mix(c, grouped(c, wpos), 0.5), HAZE, haze_at(wpos) * haze_k);
	ROUGHNESS = 1.0;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// 树冠自己的影子碎，不认；只按团的朝向分亮暗两块
		// 太阳在树后头：叶子是透的，树冠边上、叶尖上亮成一层金绿，芯子还是暗的。不然一逆光整棵树就是一坨褐
		float behind = smoothstep(0.15, 0.85, -LIGHT.z) * (0.40 + 0.60 * (1.0 - smoothstep(0.25, 0.95, dot(NORMAL, VIEW))));   // 正对着镜头的叶子也透得过一点光，不然逆光的柳树是一堵褐墙
		DIFFUSE_LIGHT += lc * max(vec3(ink_step(0.10, ndl)), vec3(1.55, 1.40, 0.70) * behind * glassy) * cloud_cover(wpos, mat3(INV_VIEW_MATRIX) * LIGHT);
	} else {
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, lamp_lit(lc, ndl, ATTENUATION, FRAGCOORD.xy, dot_px, 0.0) * 0.6 * lamp_reach(wpos));
	}
}
