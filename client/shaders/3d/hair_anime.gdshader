shader_type spatial;
// 日漫手办的头发：明暗软、根深梢浅、发束缝里暗，
// 头顶一圈「天使环」（顺着发丝方向的各向异性高光，Kajiya-Kay），每一缕高低错开一点，环就断成一截一截。
// 网格自带：COLOR.rgb = 发丝方向（物体空间，×0.5+0.5），COLOR.a = 从根到梢 0→1；UV.x = 这一缕的编号（0~1，随机），UV.y = 横跨发绺的坐标。
// 天使环画在底色里（像手办上漆的那道亮），亮度跟着场景的光走，白天晚上都在、不会曝；真的光再加一点细高光。
render_mode cull_disabled, diffuse_lambert;

uniform vec3 base : source_color = vec3(0.3, 0.2, 0.18);
uniform vec3 tip_col : source_color = vec3(0.5, 0.35, 0.28);   // 发梢透光的颜色（浅一点、暖一点）
uniform float tip_amt = 0.45;
uniform float root_k = 0.72;      // 发根压暗
uniform vec3 spec_col : source_color = vec3(0.9, 0.8, 0.75);   // 天使环的颜色（青偏冷蓝，梅偏暖）
uniform float ring_amt = 0.75;    // 天使环多亮（混进底色的比例）
uniform float ring_shift = 0.12;  // 环往上 / 往下挪（沿法线偏发丝方向）
uniform float ring_jit = 0.13;    // 每缕错开多少（环断开的程度）
uniform float ring_pow = 110.0;    // 环多窄
uniform float sheen = 0.18;       // 第二道宽的、带颜色的光泽
uniform float inner_k = 0.5;      // 发束里头那面 / 背面
uniform vec3 shade_tint : source_color = vec3(0.72, 0.62, 0.72);
uniform float band = 0.0;
uniform float soft = 0.05;
uniform float shade_floor = 1.0;
uniform float lit_k = 0.36;
uniform float rim = 0.3;
uniform vec3 rim_col : source_color = vec3(1.0, 0.96, 0.9);
uniform float sat = 1.0;
uniform float paper = 0.0;
uniform float glow = 0.035;       // 晚上：环自己留一点亮（很少）

varying vec3 tang;
varying float along;
varying float sid;
varying vec3 obj;

float hash1(float x) { x = fract(x * 0.1031); x *= x + 33.33; return fract(x * (x + x)); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash1(i), hash1(i + 1.0), f);
}
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	obj = VERTEX;
	vec3 t = COLOR.rgb * 2.0 - 1.0;
	if (COLOR.a > 0.999 && min(COLOR.r, min(COLOR.g, COLOR.b)) > 0.999) {
		// 没带方向的网格：当它往下垂
		t = vec3(0.0, -1.0, 0.0);
	}
	t = t - NORMAL * dot(NORMAL, t);
	tang = normalize((MODELVIEW_MATRIX * vec4(t + vec3(0.0, 1e-4, 0.0), 0.0)).xyz);
	along = COLOR.a;
	sid = UV.x;
}

// Kajiya-Kay：沿法线把发丝方向挪一点，环就上下错开
float kk(vec3 T, vec3 N, vec3 H, float shift, float p) {
	vec3 t = normalize(T + N * shift + vec3(0.0, 1e-5, 0.0));
	float th = dot(t, H);
	float s = sqrt(max(0.0, 1.0 - th * th));
	return smoothstep(-1.0, 0.0, th) * pow(max(s, 0.0001), p);
}

void fragment() {
	// 每一缕：编号定柔和深浅和丝滑天使环高低起伏
	float strand = noise1(sid * 37.0);
	float strand2 = noise1(sid * 113.0 + along * 2.4);
	// 同一绺内部也有沿发束走的深浅笔触，缩到街景距离后自动淡出，避免点状闪烁。
	float u = UV.y + 0.11 * (strand2 - 0.5);
	float near_k = 1.0 - smoothstep(0.065, 0.22, fwidth(u));
	float fiber = mix(0.5, noise1(sid * 197.0 + u * 6.7 + along * 0.8), near_k);
	vec3 c = base * (0.94 + 0.09 * strand + 0.19 * (fiber - 0.5));
	// 发根沉静、发梢柔透
	c = mix(c * root_k, c, smoothstep(0.0, 0.42, along));
	c = mix(c, tip_col, smoothstep(0.42, 1.0, along) * tip_amt);
	if (!FRONT_FACING) {
		c *= inner_k;
	}
	vec3 N = normalize(NORMAL);
	vec3 V = normalize(VIEW);
	// 丝滑手绘天使环：温和的顶斜向“画上去的光”
	vec3 Lv = normalize(vec3(-0.18, 0.82, 0.96));
	vec3 H = normalize(Lv + V);
	float sh = ring_shift + (strand - 0.5) * ring_jit + (strand2 - 0.5) * 0.05;
	// 柔化过窄的金属反光指数，改为丝滑笔触弧光
	float soft_pow = clamp(ring_pow * 0.8, 34.0, 94.0);
	float k1 = kk(tang, N, H, sh, soft_pow);
	float aa = fwidth(k1) * 1.4 + 0.03;
	// 分段手绘天使环：细腻柔边主光带 + 丝绸过渡晕层，带发丝竖向断口
	float band1 = smoothstep(0.56 - aa, 0.78 + aa, k1) * 0.62 + smoothstep(0.24, 0.68, k1) * 0.38;
	float break_k = mix(0.58, 1.0, smoothstep(0.22, 0.65, fiber));
	float ring = band1 * break_k;
	ring *= smoothstep(0.06, 0.24, along) * (1.0 - smoothstep(0.5, 0.78, along));
	ring *= smoothstep(0.02, 0.38, dot(N, V));
	if (!FRONT_FACING) {
		ring = 0.0;
	}
	// 第二道极柔和的发丝衬光（与发色融合，绝不发塑料白）
	float k2 = kk(tang, N, H, sh - 0.22, 11.0) * smoothstep(0.05, 0.35, dot(N, V));
	vec3 halo_col = mix(mix(base * 1.38, tip_col, 0.32), spec_col, 0.77);
	float sheen_k = FRONT_FACING ? k2 * sheen * 0.72 : 0.0;
	c += mix(base, halo_col, 0.35) * sheen_k;
	c = mix(c, halo_col, clamp(ring * ring_amt * 0.97, 0.0, 0.56));
	// 发梢淡淡柔和空气感
	c = mix(c, tip_col * 1.04, smoothstep(0.72, 1.0, along) * 0.14 * tip_amt);
	if (paper > 0.0) {
		vec2 q = obj.xy * 60.0 + obj.zx * 37.0;
		c *= 1.0 + (noise2(q * 2.5) - 0.5) * 0.08 * paper + (noise2(q * 0.13) - 0.5) * 0.22 * paper;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	ALBEDO = clamp(c, vec3(0.0), vec3(0.92));
	// 压低夜间自发光天使环，避免暗处发塑料白
	EMISSION = halo_col * ring * ring_amt * glow * 0.42;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float sh = smoothstep(0.32, 0.68, ATTENUATION);
	// 柔和手绘明暗过渡
	float sf = max(soft, 0.18);
	float lit = smoothstep(band - sf, band + sf, ndl) * sh;
	vec3 lc = LIGHT_COLOR / PI;
	vec3 dark = LIGHT_IS_DIRECTIONAL ? shade_tint * shade_floor * 0.56 * lit_k : vec3(0.0);
	dark *= mix(0.68, 1.0, smoothstep(-0.55, 0.25, dot(LIGHT, VIEW)));
	float crown_grad = mix(0.88, 1.04, smoothstep(band, 0.9, ndl));
	DIFFUSE_LIGHT += lc * mix(dark, vec3(lit_k * crown_grad), lit);
	// 逆光透光：发梢与发边在夕阳/背光下透出温暖柔和的发色
	float back = pow(max(dot(-LIGHT, VIEW), 0.0001), 2.8);
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float sss_hair = back * smoothstep(0.28, 0.92, along) * 0.18 + back * smoothstep(0.45, 0.85, fres) * 0.22;
	DIFFUSE_LIGHT += lc * tip_col * sss_hair * lit_k * 1.4;
	// 清晰柔和的逆光发边（克制亮度，不曝金属白边）
	float r = smoothstep(0.56, 0.86, fres) * (0.25 + 0.75 * lit) * rim;
	SPECULAR_LIGHT += lc * mix(rim_col, mix(tip_col, spec_col, 0.55), 0.32) * r * 0.3;
	// 真实光源仅添一缕极克制的丝绸光感
	vec3 H = normalize(LIGHT + VIEW);
	float k = kk(tang, NORMAL, H, ring_shift * 0.45, 42.0);
	SPECULAR_LIGHT += lc * mix(spec_col, tip_col, 0.3) * k * 0.042 * lit;
}
