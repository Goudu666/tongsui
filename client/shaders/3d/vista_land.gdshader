shader_type spatial;
// 远山、山上的树、盘在山脊上的城墙（网格由 tools/art/build_vista.gd 烘好）。
// 太远，用不着阴影图和灯：太阳、影色、天边的颜色由 vista3d.gd 每次换钟点时喂进来，自己分亮面暗面；
// 越远越往天边的颜色里化（空气透视），越低越泡在雾里。顶点颜色：r 树多密 / 砖的深浅，g 岩石，b 沟里多暗，a 山 1、城墙 0.5、树 0。
#include "ink.gdshaderinc"
render_mode unshaded, shadows_disabled;

global uniform float g_snow;
global uniform float g_night;
uniform vec3 to_sun = vec3(-0.6, 0.5, 0.6);
uniform vec3 key : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 shade : source_color = vec3(0.45, 0.42, 0.62);
uniform vec3 haze : source_color = vec3(0.85, 0.93, 0.97);     // 天边
uniform vec3 haze_up : source_color = vec3(0.45, 0.68, 0.85);  // 半空：高的山尖往这个颜色化
uniform vec3 glow : source_color = vec3(1.0, 0.9, 0.7);        // 太阳那一片天
uniform vec3 sun_az = vec3(0.0, 0.1, -1.0);
uniform vec3 leaf_a : source_color = vec3(0.36, 0.55, 0.27);
uniform vec3 leaf_b : source_color = vec3(0.52, 0.66, 0.30);
uniform vec3 leaf_c : source_color = vec3(0.24, 0.42, 0.26);
uniform vec3 bloom : source_color = vec3(0.95, 0.75, 0.80);    // 一片片另外的颜色：春天的山杏花、秋天的红叶
uniform float bloom_k = 0.0;                                    // 有几成是它
uniform vec3 rock : source_color = vec3(0.55, 0.50, 0.46);
uniform vec3 brick : source_color = vec3(0.86, 0.76, 0.58);
uniform float thick = 0.0085;   // 空气多厚
uniform float mist_y = -6.0;    // 雾到多高
uniform float snow_min = 0.0;   // 高山上的雪不等今天下不下
uniform float turf = 0.0;       // 1：坡上是草不是树，不画一颗颗的树冠，只有大片的深浅
uniform float cliff = 0.0;      // 1：草坡边上露着石头的崖（turf 本来不画石头）
uniform float terrace = 0.0;    // 梯田修到多高（0 没有）：照高度一级一级切，田埂一道深线，每块田种的不一样
uniform vec3 paddy_a : source_color = vec3(0.55, 0.74, 0.32);
uniform vec3 paddy_b : source_color = vec3(0.80, 0.78, 0.38);
uniform vec3 bund : source_color = vec3(0.30, 0.42, 0.22);
uniform float dune = 0.0;       // 1：沙山。脊像刀刃，朝太阳的一面整片亮、背着的一面整片暗，不管太阳多高
uniform float lit_wall = 0.0;   // 夜里城墙上的灯亮几成

uniform float flip = 0.0;       // 1：这一份是翻在水里的倒影，明暗、雾、颜色都照岸上那座的算
uniform float flip_at = 0.0;    // 水面多高

varying vec3 wp;
varying vec3 wn;
varying float crest;   // 沙山：朝着太阳几成 × 离脊多远（COLOR.g），过零的地方正好在脊上，明暗的边才不锯齿

float h2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (flip > 0.5) {
		wp.y = 2.0 * flip_at - wp.y;
		wn.y = -wn.y;
	}
	crest = (dot(wn.xz, vec2(to_sun.x < 0.0 ? -0.95 : 0.95, -0.31)) + 0.06) * COLOR.g;
}

vec3 leaves(vec2 at, float roll) {
	float big = n2(at * 0.045) * 0.65 + n2(at * 0.13 + 9.0) * 0.35;
	vec3 c = mix(leaf_a, leaf_b, smoothstep(0.35, 0.62, big));
	c = mix(c, leaf_c, smoothstep(0.55, 0.9, roll) * 0.8);
	float patch_k = n2(at * 0.07 + 31.0) * 0.6 + roll * 0.4;
	return mix(c, bloom, smoothstep(1.0 - bloom_k - 0.04, 1.0 - bloom_k + 0.04, patch_k) * step(0.01, bloom_k));
}

void fragment() {
	vec3 n = normalize(wn);
	float d = distance(wp, CAMERA_POSITION_WORLD);
	vec3 base;
	float lit;
	float dip = COLOR.b;
	if (COLOR.a > 0.75) {
		// 山：远看是一颗颗挨着的树冠，近处的坡上再压真的树
		float fine = (1.0 - smoothstep(70.0, 190.0, d)) * (1.0 - turf);
		vec2 q = wp.xz * 0.52;
		vec2 c0 = floor(q);
		float best = 9.0;
		vec2 to = vec2(0.0);
		float roll = 0.5;
		if (fine > 0.01) {
			for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
					vec2 c = c0 + vec2(float(i), float(j));
					vec2 at = c + vec2(h2(c), h2(c + 17.0)) * 0.8 + 0.1;
					float r = length(q - at) / mix(0.7, 1.15, h2(c + 5.0));
					if (r < best) {
						best = r;
						to = q - at;
						roll = h2(c + 41.0);
					}
				}
			}
		}
		float crown = clamp(1.0 - best, 0.0, 1.0);
		base = leaves(wp.xz, mix(0.5, roll, fine));
		vec3 bump = normalize(n + vec3(to.x, 0.0, to.y) * 0.85 * fine * COLOR.r);
		if (turf > 0.0) {   // 风在草上走：一道一道的，近处看得见，远处化掉
			float comb = n2(vec2(wp.x * 0.16 + wp.z * 0.10, wp.z * 0.62));
			base *= 1.0 + turf * mix(0.16, 0.05, dune) * (step(0.52, comb) - 0.5) * (1.0 - smoothstep(40.0, 130.0, d));
		}
		float stone = smoothstep(0.25, 0.75, COLOR.g + (n2(wp.xz * 0.35 + wp.y) - 0.5) * 0.7) * max(1.0 - turf, cliff);
		vec3 rk = rock * (0.82 + 0.3 * n2(vec2(wp.x + wp.z, wp.y * 2.6) * 0.8));
		if (cliff > 0.0) {   // 崖：边一刀切，竖着的裂缝、横着的层，水线上头一道湿的
			stone = smoothstep(0.42, 0.50, stone);
			float crack = n2(vec2((wp.x - wp.z) * 1.3, wp.y * 0.35)) * 0.6 + n2(vec2((wp.x + wp.z) * 0.5, wp.y * 2.4)) * 0.4;
			rk = rock * mix(0.70, 1.08, smoothstep(0.38, 0.46, crack)) * mix(0.62, 1.0, smoothstep(-0.55, -0.25, wp.y + 0.3 * n2(wp.xz)));
		}
		base = mix(base * mix(1.0, 0.72 + 0.42 * smoothstep(0.0, 0.55, crown), fine), rk, stone);
		if (terrace > 0.0) {
			float up = wp.y + 0.35 * n2(wp.xz * 0.12);
			float in_field = step(up, terrace * (0.55 + 0.9 * n2(wp.xz * 0.045 + 3.0))) * (1.0 - smoothstep(70.0, 110.0, d));
			float tall = 0.62;
			float k = floor(up / tall);
			float f = fract(up / tall);
			float plot = h2(vec2(k, floor((wp.x + k * 3.7) / (9.0 + 5.0 * h2(vec2(k, 2.0))))));
			vec3 crop = mix(paddy_a, paddy_b, step(0.52, plot)) * (0.90 + 0.18 * h2(vec2(plot * 91.0, k)));
			crop = mix(crop, bund, 1.0 - step(0.24, f));
			base = mix(base, crop, in_field);
			bump = normalize(mix(bump, vec3(0.0, 1.0, 0.0), in_field * 0.7));
		}
		lit = smoothstep(-0.06, 0.20, dot(mix(bump, n, stone), to_sun));
		if (dune > 0.0) {
			// 当太阳偏在后头一点：正对着人的坡是分界，脊两边才一亮一暗。沙纹：坡越陡越密，顺着坡横着走，背光那面看不见
			lit = smoothstep(-0.012, 0.012, crest);
			float side = dot(n.xz, vec2(to_sun.x < 0.0 ? -0.95 : 0.95, -0.31));
			float rip = sin((wp.y * 7.0 + n2(wp.xz * 0.35) * 5.0 + n2(wp.xz * 0.09) * 9.0));
			base *= 1.0 + 0.07 * smoothstep(0.35, 0.60, rip) * smoothstep(0.02, 0.16, 1.0 - n.y) * lit * (1.0 - smoothstep(22.0, 75.0, d));
			base = mix(base, leaf_b * 1.06, smoothstep(0.10, 0.34, side) * 0.55);
		}
	} else if (COLOR.a > 0.25) {
		base = brick * mix(1.06, 0.80, COLOR.r) * (0.9 + 0.2 * n2(wp.xz * 1.7 + wp.y * 3.0));
		base = mix(base, INK * 1.6, step(0.9, COLOR.r));
		lit = smoothstep(-0.05, 0.12, dot(n, to_sun));
		dip = 0.0;
	} else {
		base = leaves(wp.xz, COLOR.r) * mix(0.9, 1.12, COLOR.r);
		lit = smoothstep(-0.02, 0.22, dot(n, to_sun));
	}
	// 雪：平的地方、树顶都落得住；没下雪的冬天只有一层薄的
	float sn = max(g_snow, snow_min);
	float cover = smoothstep(0.55 - 0.35 * sn, 0.80 - 0.25 * sn, n.y + (n2(wp.xz * 0.5) - 0.5) * 0.35) * smoothstep(0.02, 0.35, sn);
	cover *= COLOR.a < 0.25 ? 1.0 - 0.75 * smoothstep(0.22, 0.48, COLOR.b) : 1.0;   // 树底下那圈雪落不着，露着本来的颜色
	base = mix(base, vec3(0.93, 0.95, 0.99), cover * (COLOR.a > 0.25 && COLOR.a < 0.75 ? 0.8 : 0.92));
	vec3 c = base * mix(shade * mix(vec3(1.12), vec3(1.14, 1.00, 1.30), dune), key, lit) * (1.0 - 0.42 * dip);
	if (dune > 0.0) {
		c *= mix(1.0, 0.80, dune * smoothstep(-8.5, -4.8, wp.z));                                        // 跟前的沙地在云影里，接过来别有一道硬边
		c = mix(c, dot(c, vec3(0.3, 0.6, 0.1)) * vec3(0.66, 0.74, 1.45), 0.75 * g_night * dune);          // 月亮底下的沙是蓝的
	}
	// 城墙上一溜灯：夜里顺着山脊亮一条
	if (lit_wall > 0.0 && COLOR.a > 0.25 && COLOR.a < 0.75) {
		c += vec3(1.0, 0.62, 0.26) * lit_wall * (0.55 * smoothstep(0.35, 1.0, n2(vec2(wp.x + wp.z, wp.y) * 0.9)) + 0.25) * (1.0 - step(0.9, COLOR.r));
		c += vec3(1.0, 0.75, 0.40) * lit_wall * step(0.9, COLOR.r) * 0.9;
	}
	// 空气：先化进天边的颜色，越高越偏半空那层；太阳那一片透着光
	vec3 ray = normalize(wp - CAMERA_POSITION_WORLD);
	float toward = pow(clamp(dot(normalize(vec3(ray.x, 0.0, ray.z)), normalize(vec3(sun_az.x, 0.0, sun_az.z))), 0.0, 1.0), 14.0);
	vec3 air = mix(mix(haze, haze_up, 0.30 + 0.25 * smoothstep(0.0, 16.0, wp.y)), glow, toward * 0.55);
	float deep = 1.0 - exp(-max(d - 14.0, 0.0) * thick);
	float low = (1.0 - smoothstep(mist_y - 1.0, mist_y + 7.0, wp.y)) * smoothstep(18.0, 60.0, d) * 0.65;
	deep *= COLOR.a > 0.25 && COLOR.a < 0.75 ? 0.72 : 1.0;   // 城墙是看点，淡得慢一点
	deep *= 1.0 - 0.45 * dune * lit;                           // 沙山晒着的那面留住金黄，暗面照样往紫里化
	c = mix(c, air, clamp(max(deep, 0.0) + low * (1.0 - deep), 0.0, 0.96));
	ALBEDO = c;
}
