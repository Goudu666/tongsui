shader_type spatial;
// 半写实的布：褶是布料模拟落出来再烘成法线的（tools/art/figures/drape.py、bake.py），这里只管受光和料子。
// baked：RG 切线空间法线，B AO，A 凹凸。UV2 是布面上的米数，拿来铺纹路。COLOR.b 是离吊着它的那条边多远（米），下摆和裤脚要晃就用它。COLOR.r 是颜色格（和 figure.gdshader 的 pal 一样）。
// 明暗交界是一段软过渡，不是一刀硬边；背光的边上有一圈绒光（fuzz），呢子和毛衣重，牛仔轻。
render_mode cull_disabled, diffuse_lambert;

uniform sampler2D baked : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 pal[16];
uniform int weave[16]; // 0 平布 1 呢子 2 牛仔 3 皮 4 灯芯绒 5 格子 6 暗花 7 毛衣 9 印花布 10 细条布 11 粗花呢 12 缎子 13 补丁走针 14 洗旧的斜纹布 15 大花布 16 接过一截的裙子 17 毛皮 18 织金缎，次序见 figure3d.gd 的 WEAVES

#include "hem.gdshaderinc"
#include "backlight.gdshaderinc"
#include "back_folds.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"
varying flat int slot;
varying vec3 back_p; // 在后心的坐标里（back_folds）
varying float drop; // 离吊着它的那条边多远（COLOR.b）
varying float sewn; // 这一件的凹凸那格里记着明线（COLOR.g）
varying vec3 fuzz;
varying vec3 form; // 没加褶子的那个法线：逆光的亮边照身子的形走，照褶子走会碎成一片白点子
varying float open_to; // 这一处朝外敞着几成，褶子沟里没有亮边
varying float gloss;
varying vec3 sleek; // 缎子：反光是宽宽的一片，带着布自己的颜色；不是缎子就是 0
varying float laid; // 裙子前片搭在腿上的那一块：褶子挤到一起会翻面，翻过来的也当正面画

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 暗花缎子上的一朵梅花：五个圆瓣、中间一点蕊。p 是离花心多少米，big 花有多大（瓣心离花心），返回 x 花瓣、y 花蕊和瓣缝
vec2 plum(vec2 p, float big, float soft) {
	float a = atan(p.y, p.x);
	a = mod(a + 0.6283, 1.2566) - 0.6283;
	float r = length(p);
	float d = length(r * vec2(cos(a), sin(a)) - vec2(big, 0.0)) - big * 0.74;
	float petal = 1.0 - smoothstep(-soft, soft, d);
	float line = 1.0 - smoothstep(big * 0.06, big * 0.06 + soft * 2.0, abs(d + big * 0.16));
	float eye = 1.0 - smoothstep(big * 0.20 - soft, big * 0.20 + soft, r);
	return vec2(petal, max(line * 0.6, eye) * petal);
}

// 一格一朵，隔行错开，大小、朝向各不相同
vec2 plum_field(vec2 m, float soft) {
	vec2 q = m / vec2(0.056, 0.050);
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 id = floor(q);
	float turn = hash(id) * 6.2832;
	float small = step(0.55, hash(id + 7.0)); // 一半是小朵
	vec2 p = (fract(q) - 0.5 - (vec2(hash(id + 3.0), hash(id + 5.0)) - 0.5) * 0.30) * vec2(0.056, 0.050);
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	return plum(p, mix(0.0082, 0.0048, small), soft);
}

// 织金缎上的团花：一圈细边、一圈如意头、当中一朵八瓣的花，隔行错开，空当里点四粒小籽。返回这一点有几成金线
float medal_field(vec2 m, float soft) {
	vec2 cell = vec2(0.088, 0.076);
	vec2 q = m / cell;
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 p = (fract(q) - 0.5) * cell;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ring = 1.0 - smoothstep(0.0009, 0.0009 + soft, abs(r - 0.0275));
	float head = 1.0 - smoothstep(0.0011, 0.0011 + soft, abs(r - 0.0205 - 0.0032 * abs(sin(a * 4.0))));
	float petal = 1.0 - smoothstep(-soft, soft, r - 0.0060 - 0.0072 * abs(cos(a * 4.0)));
	float vein = 1.0 - smoothstep(0.0005, 0.0005 + soft, abs(r * sin(mod(a + 0.3927, 0.7854) - 0.3927)));
	float seed = 1.0 - smoothstep(0.0016, 0.0016 + soft, length(abs(vec2(abs(p.x) - cell.x * 0.5, p.y)) - 0.0050));
	return clamp(ring + head + petal * (1.0 - 0.7 * vein * step(0.004, r)) + seed, 0.0, 1.0);
}

void vertex() {
	slot = int(COLOR.r * 16.0);
	sewn = COLOR.g;
	drop = COLOR.b;
	VERTEX += hem_off(slot, COLOR.b, VERTEX, NORMAL);
	leg_push(slot, COLOR.b, VERTEX);
	laid = lap_drape(slot, COLOR.b, VERTEX, NORMAL);
	lap_ground(slot, COLOR.b, VERTEX);
	back_p = back_pull.w > 0.0 ? (back_at * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : vec3(1.0);
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX -= (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.75, 0.0)).xyz;
	}
}

// 料子的高低：毛衣是一条条竖罗纹加 V 形的针脚，牛仔是斜纹，呢子是起了毛的
float cloth_height(int kind, vec2 m, float fine) {
	if (kind == 7) {
		float x = m.x * 170.0;
		float rib = abs(fract(x) - 0.5) * 2.0;
		float v = fract(m.y * 230.0 + rib * 0.9);
		return (1.0 - rib * rib) * 0.8 + 0.35 * smoothstep(0.0, 0.5, v) * (1.0 - smoothstep(0.5, 1.0, v)) * fine;
	}
	if (kind == 2) {
		// 右斜纹：一道道细棱，一毫米一道（量过四块真牛仔的照片：0.6 到 1.1 毫米，粗了像灯芯绒）；竖着的纱有粗有细（竹节），不能拉成长条，长条看着像毛
		float w = abs(fract((m.x + m.y * 0.75) * 760.0) - 0.5) * 2.0;
		return mix(0.5, smoothstep(0.15, 0.85, w), 0.25 + 0.75 * fine) * 0.75 + noise(m * vec2(1000.0, 700.0)) * 0.25 * fine;
	}
	if (kind == 4) { // 灯芯绒：一条条竖着的绒棱
		float w = abs(fract(m.x * 430.0) - 0.5) * 2.0;
		return (1.0 - w * w) * 0.9 + noise(m * vec2(1400.0, 420.0)) * 0.25 * fine;
	}
	if (kind == 5) { // 格子呢：细斜纹
		return (0.5 + 0.5 * sin((m.x + m.y) * 3600.0)) * fine * 0.4 + noise(m * 700.0) * 0.5;
	}
	if (kind == 11) { // 粗花呢：粗纱绕成的小疙瘩，横竖交着
		return noise(m * vec2(260.0, 420.0)) * 0.7 + noise(m * vec2(620.0, 300.0)) * 0.6 * fine;
	}
	if (kind == 17) {
		return noise(m * vec2(800.0, 80.0)) * 1.2;
	}
	if (kind == 12 || kind == 18) {
		return 0.3;
	}
	if (kind == 14) { // 洗旧的斜纹布：斜纹浅，起了一点毛
		return abs(fract((m.x + m.y * 0.75) * 700.0) - 0.5) * 0.7 * fine + noise(m * 600.0) * 0.25;
	}
	if (kind == 1) {
		return noise(m * 520.0) * 0.6 + noise(m * 1300.0) * 0.5 * fine;
	}
	return noise(m * 900.0) * 0.35;
}

void fragment() {
	OWN_DEPTH
	vec4 b = texture(baked, UV);
	int kind = weave[slot];
	vec3 c = pal[slot];
	float joint = 1.0;
	if (kind == 16) { // 长个子以后接过一截的裙子：下摆那五分之一是上衣剩下的布
		joint = smoothstep(0.0012, 0.0030, abs(drop - lap_len * 0.80));
		bool below = drop > lap_len * 0.80;
		c = below ? pal[1] : c;
		kind = below ? weave[1] : 14;
	}
	vec3 N = normalize(NORMAL);
	form = N;
	// 看见里子时引擎已经把法线翻过来了，别再翻一遍：翻两遍里子永远是背光的，抬胳膊时袖子里层顶出来一点就是一块黑斑
	// 切线从屏幕上的变化率算：兼容渲染器里蒙皮以后的 TANGENT 全朝一个方向，不能用
	vec3 px1 = dFdx(VERTEX);
	vec3 px2 = dFdy(VERTEX);
	vec2 uv1 = dFdx(UV);
	vec2 uv2 = dFdy(UV);
	vec3 T = (px1 * uv2.y - px2 * uv1.y) * sign(uv1.x * uv2.y - uv2.x * uv1.y);
	T = normalize(T - N * dot(T, N) + vec3(1e-7, 0.0, 0.0));
	vec3 B = cross(N, T);
	vec2 t = (b.rg * 2.0 - 1.0) * 1.25;
	// 近看才有的针脚、斜纹：高低差求导数当法线
	float px = max(fwidth(UV2.x), fwidth(UV2.y));
	float fine = 1.0 - smoothstep(0.0004, 0.0012, px);
	float near = 1.0 - smoothstep(0.0012, 0.0040, px);
	float h = cloth_height(kind, UV2, fine);
	float e = 0.0006;
	vec2 g = vec2(cloth_height(kind, UV2 + vec2(e, 0.0), fine), cloth_height(kind, UV2 + vec2(0.0, e), fine)) - h;
	t -= g * near * (kind == 7 ? 0.55 : kind == 4 ? 0.50 : 0.30);
	N = normalize(T * t.x + B * t.y + N * sqrt(max(0.05, 1.0 - min(0.95, dot(t, t)))));
	float pulled = 0.0;
	if (back_p.z < 0.0 && abs(back_p.y) < 0.14 && abs(back_p.x) < 0.11) { // 后背拉出来的褶：高低差照屏幕上的变化率折进法线（Mikkelsen 的凹凸法）
		pulled = back_height(back_p);
		vec3 r1 = cross(px2, N);
		vec3 r2 = cross(N, px1);
		float det = dot(px1, r1);
		vec3 up = sign(det) * (dFdx(pulled) * r1 + dFdy(pulled) * r2) * 0.011;
		N = normalize(abs(det) * N - up);
	}
	NORMAL = N;
	float thread = sewn * smoothstep(0.90, 0.97, b.a); // 明线：凹凸那一格最亮的一档
	float cav = min(b.a, mix(1.0, 0.88, sewn)) * 2.0 - 1.0;
	if (kind == 5) { // 苏格兰格：宽的暗带压着底色，边上一细道浅的、一细道红的，横竖一样
		vec2 q = abs(fract(UV2 / 0.082) - 0.5) * 2.0;
		vec2 band = smoothstep(vec2(0.50), vec2(0.53), q);
		c *= 1.0 - 0.30 * (band.x + band.y);
		vec2 red = 1.0 - smoothstep(vec2(0.05), vec2(0.07), abs(q - 0.80));
		vec2 thin = 1.0 - smoothstep(vec2(0.03), vec2(0.045), abs(q - 0.26));
		c = mix(c, pal[14], 0.42 * (thin.x + thin.y - thin.x * thin.y));
		c = mix(c, pal[15], 0.50 * (red.x + red.y - red.x * red.y));
	}
	float silk = 0.0;
	if (kind == 6) { // 暗花：同一个颜色，花瓣亮一档，斜着看反一点光
		vec2 f = plum_field(UV2, max(px * 0.7, 0.00012));
		silk = f.x;
		c = mix(c, c * 1.30 + 0.075, 0.60 * f.x);
		c = mix(c, c * 0.62, 0.75 * f.y);
	}
	if (kind == 9) { // 印花布：浅底上撒小花，花是第 15 格的颜色，蕊和瓣缝用第 14 格的，像叶子压在底下
		vec2 f = plum_field(UV2 * 1.7, max(px * 1.1, 0.00016));
		c = mix(c, pal[15], 0.92 * f.x);
		c = mix(c, pal[14], 0.80 * f.y);
	}
	if (kind == 10) { // 细条布：竖着一道道，远了融成一个颜色
		float d = abs(fract(UV2.x / 0.0095) - 0.5) * 0.0095;
		c = mix(c, pal[15], mix(0.18, 0.62 * (1.0 - smoothstep(0.0007, 0.0007 + max(px, 0.0002), d)), 1.0 - smoothstep(0.0020, 0.0045, px)));
	}
	c *= mix(0.62, 1.0, joint);
	if (kind == 17) { // 毛皮：一根根顺着往下的毛，尖上亮、根上深
		float hair = noise(UV2 * vec2(900.0, 90.0)) * 0.6 + noise(UV2 * vec2(330.0, 45.0)) * 0.4;
		c = mix(c * 0.74, c * 1.10 + 0.03, mix(hair, 0.55, smoothstep(0.0020, 0.0060, px)));
	}
	if (kind == 11) { // 粗花呢：底色里织进两种杂色的纱，每隔两指一道金线
		float a = hash(floor(UV2 * vec2(340.0, 520.0)));
		float far = smoothstep(0.0016, 0.0045, px);
		c = mix(c, pal[14], mix(step(0.70, a), 0.30, far) * 0.75);
		c = mix(c, pal[15], mix(step(0.92, a), 0.08, far) * 0.75);
		vec2 q = abs(fract(UV2 / 0.019) - 0.5) * 0.019;
		vec2 w = 1.0 - smoothstep(vec2(0.0007), vec2(0.0007 + max(px, 0.0003)), q);
		c = mix(c, pal[15], 0.30 * max(w.x, w.y) * (1.0 - 0.7 * far));
	}
	if (kind == 13) { // 补丁：一行行平针，线是浅的，行和行错开半针
		float row = UV2.y / 0.0085;
		float d = abs(fract(row) - 0.5) * 0.0085;
		float dash = abs(fract(UV2.x / 0.0090 + 0.5 * floor(row)) - 0.5);
		float w = (1.0 - smoothstep(0.0009, 0.0009 + max(px, 0.0003), d)) * (1.0 - smoothstep(0.26, 0.32, dash));
		c = mix(c, c * 0.45 + 0.52, w * 0.85 * (1.0 - 0.75 * smoothstep(0.0020, 0.0050, px)));
	}
	if (kind == 14) { // 洗旧了：一块深一块浅，折过的地方更白
		c *= 0.94 + 0.12 * noise(UV2 * vec2(16.0, 7.0));
		c = mix(c, c * 1.20 + 0.06, smoothstep(0.05, 0.6, cav) * 0.7);
	}
	if (kind == 15) { // 大花布：巴掌大的牡丹，粉瓣绿叶子，铺得满
		float soft = max(px * 0.5, 0.0002);
		vec2 leaf = plum_field(UV2 * 0.62 + vec2(0.031, 0.027), soft);
		vec2 big = plum_field(UV2 * 0.50, soft);
		vec2 core = plum_field(UV2 * 1.25 + 0.013, soft);
		c = mix(c, pal[14], 0.90 * leaf.x);
		c = mix(c, pal[15], big.x);
		c = mix(c, mix(pal[1], pal[15], 0.45), 0.85 * big.y);
		c = mix(c, mix(pal[15], vec3(0.96, 0.80, 0.36), 0.7), core.y * (1.0 - big.x) * (1.0 - leaf.x) * 0.8);
	}
	float woven = 0.0;
	if (kind == 18) { // 织金缎：团花是第 15 格的颜色，金线比缎面亮；裙子下摆织出一道边，跟第 10 格的滚边一个颜色
		woven = medal_field(UV2, max(px, 0.0003)) * mix(1.0, 0.55, smoothstep(0.0020, 0.0070, px));
		c = mix(c, pal[15], 0.72 * woven);
		if (slot == 3) {
			float edge = drop / lap_len;
			float band = smoothstep(0.950, 0.953, edge) * (1.0 - smoothstep(0.980, 0.983, edge));
			c = mix(c, pal[10], band);
			woven *= 1.0 - band;
		}
	}
	// 牛仔：棱上磨白，沟里留深；别的料子只轻轻压一点
	float worn = kind == 2 ? 0.34 : 0.10;
	c *= 1.0 + worn * cav;
	if (kind == 2) {
		c = mix(c, c * 1.25 + 0.05, 0.6 * noise(UV2 * vec2(14.0, 5.0)) * smoothstep(-0.2, 0.6, cav + 0.2));
		c *= 0.97 + 0.06 * noise(UV2 * vec2(420.0, 9.0)) * near;
		c = mix(c, c * 1.18 + 0.06, near * h * 0.55); // 棱上露出白纬纱
	}
	c *= mix(1.0, 0.80 + 0.34 * h, near * (kind == 7 ? 0.9 : kind == 4 ? 0.8 : 0.45));
	// 线的颜色：牛仔是橘黄的粗线，别的料子比布浅一点
	c = mix(c, kind == 2 ? vec3(0.80, 0.52, 0.24) : c * 1.35 + 0.07, thread * 0.85);
	c *= 1.0 + (pulled < 0.0 ? 0.34 : 0.10) * pulled;
	float ao = pow(b.b, 1.35);
	// 抬起胳膊，胳肢窝的布被扯平了，顶点上的法线还侧着，会亮出一整块白：拿三角面自己的朝向再把一道关
	float facing = abs(dot(normalize(cross(px1, px2)), VIEW));
	open_to = smoothstep(0.35, 0.75, b.b) * (1.0 - smoothstep(0.45, 0.72, facing));
	// 还有扯长了的：UV2 是裁的时候的米数，和现在的长短一比就知道。扯到一倍半的布是胳肢窝里拉开的一片，亮边照它走就碎成白渣
	vec2 m1 = dFdx(UV2);
	vec2 m2 = dFdy(UV2);
	float cell = max(abs(m1.x * m2.y - m2.x * m1.y), 1e-12) * length(MODEL_MATRIX[1].xyz);
	float grown = max(length(px1 * m2.y - px2 * m1.y), length(px2 * m1.x - px1 * m2.x)) / cell;
	open_to *= 1.0 - smoothstep(1.34, 1.64, grown);
	// AO 不是抹黑：沟里的光是布和布之间来回弹过的，偏暖、更浓
	// 浅布的暗处偏青紫、要压得住：白衬衫的褶只深一成，隔两步就看不见
	vec3 deep = c * mix(vec3(0.50, 0.47, 0.60), c, 0.45);
	ALBEDO = mix(deep, c, clamp(ao * 1.08, 0.0, 1.0));
	if (!FRONT_FACING && slot == 3 && laid < 0.5) { // 裙子里面、裤腿里面照不进光：坐下来从两膝中间看得见
		ALBEDO *= 0.35;
	} else if (!FRONT_FACING) { // 袖口、领口里头：不吃那道亮边，不然背着手的时候袖口里一圈白渣
		ALBEDO *= 0.72;
		open_to = 0.0;
	}
	fuzz = mix(vec3(1.0), c, 0.55) * (kind == 17 ? 0.55 : kind == 1 || kind == 11 ? 0.30 : kind == 7 ? 0.26 : 0.10) * ao;
	gloss = kind == 3 ? 0.35 : kind == 6 ? 0.06 + 0.16 * silk : kind == 0 ? 0.05 : 0.0;
	sleek = kind == 12 || kind == 18 ? c * (0.85 + 0.35 * woven) + 0.05 : vec3(0.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float rim = pow(1.0 - max(0.0, dot(N, VIEW)), 3.0);
	EMISSION = fuzz * rim * 0.35 * c;
}

void light() {
	float back = backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz);
	SPECULAR_LIGHT += edge_glow(LIGHT_COLOR / PI, normalize(form), VIEW, LIGHT, ATTENUATION, back, 0.10) * open_to * mix(0.35, 1.0, ATTENUATION); // 胳肢窝里自己挡着自己的地方别亮
	vec3 lc = LIGHT_COLOR / PI * (1.0 - back);
	if (!LIGHT_IS_DIRECTIONAL) {
		lc = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
	}
	float ndl = dot(NORMAL, LIGHT);
	// 三档明暗：交界收紧一截，脸是一刀明暗，布太软会像两个画风；褶子里的过渡还留着
	float lit = mix(smoothstep(-0.18, 0.92, ndl), 0.55 * smoothstep(-0.02, 0.10, ndl) + 0.45 * smoothstep(0.42, 0.62, ndl), 0.78);
	DIFFUSE_LIGHT += lc * lit * ATTENUATION;
	// 站在楼的影子里，天光还是从上头来的：朝上的面亮一档，朝下的还是原来那么暗，不然一身衣服是一整块平的
	if (LIGHT_IS_DIRECTIONAL) {
		float sky = dot(NORMAL, normalize(VIEW_MATRIX[1].xyz * 0.8 + LIGHT * 0.9));
		DIFFUSE_LIGHT += lc * (1.0 - ATTENUATION) * 0.13 * (0.6 * smoothstep(0.30, 0.42, sky) + 0.4 * smoothstep(0.0, 0.9, sky));
	}
	// 明暗交界往红里偏一点（脸上的 seep 也是这个意思），影子边上不发灰
	float edge = smoothstep(-0.16, 0.02, ndl) * (1.0 - smoothstep(0.04, 0.24, ndl));
	DIFFUSE_LIGHT += lc * edge * ATTENUATION * vec3(0.05, -0.02, -0.01);
	float rim = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 2.5);
	vec3 H = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += lc * ATTENUATION * (fuzz * rim * smoothstep(-0.3, 0.6, ndl) + gloss * pow(max(0.0, dot(NORMAL, H)), 40.0) + sleek * smoothstep(-0.1, 0.5, ndl) * (0.45 * pow(max(0.0, dot(NORMAL, H)), 14.0) + 0.35 * pow(max(0.0, dot(NORMAL, H)), 70.0)));
}
