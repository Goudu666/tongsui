shader_type spatial;
// 场景的料：红砖、灰砖、抹灰墙、方砖、柏油、木板、波纹铁皮、玻璃、雨棚、油毡、瓦。
// 画法（docs/ART_DIRECTION.md）：一种料一块平色，花纹只画几笔——砖墙不是每块砖都描，东一片西一片露几道缝；
// 光只有照到和没照到两档，边上一条窄网点（set_light.gdshaderinc）。没有颗粒、没有渐变、没有高低起伏。
// 不用贴图：按世界坐标现算。全局参数：g_wet 地湿、g_snow 朝上的面积雪、g_night 夜里亮窗。
// 屋里（楼里各家、教室、铺面里头、车棚底下）不下雪也不淋雨：set3d._dry 登记几个盒子，落在盒子里的面不湿不积雪。
render_mode specular_disabled;

#include "set_shade.gdshaderinc"

global uniform float g_wet;
global uniform float g_snow;
global uniform float g_night;

uniform int pattern = 0;          // 0 实色 1 砖 2 方砖 3 柏油 4 竖木板 5 波纹铁皮 6 抹灰 7 条纹帆布 8 玻璃窗 9 油毡 10 横木板 11 瓦 12 书包帆布
uniform vec3 col_a : source_color = vec3(0.6);
uniform vec3 col_b : source_color = vec3(0.4);  // 砖缝 / 方砖缝 / 条纹第二色
uniform vec2 cell = vec2(0.24, 0.065);           // 一块砖（米）
uniform float rough = 0.85;
uniform float relief = 1.0;       // 法线起伏多明显
uniform float grime = 0.5;        // 墙根发黑、雨水往下流的印子
uniform float vary = 0.18;        // 一块一块颜色差多少
uniform float metal = 0.0;
uniform float lit_chance = 0.55;  // 玻璃窗：夜里亮灯的几成
uniform vec3 lit_col : source_color = vec3(1.0, 0.66, 0.36);
uniform float emit = 0.0;         // 自己发光（灯罩、招牌灯）乘 g_night
uniform vec3 emit_col : source_color = vec3(1.0, 0.8, 0.5);
uniform float ground_y = 0.0;     // 墙根在哪个高度
uniform int dry_n = 0;            // 屋里的盒子有几个（最多 8）
uniform vec3 dry_lo[8];           // 每个盒子的最小角（世界坐标，米）
uniform vec3 dry_hi[8];           // 最大角

uniform vec3 sky_tint : source_color = vec3(0.42, 0.62, 0.72);  // 玻璃上那两刀天光，stage3d 按时段给

varying vec3 wnrm;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) { s += a * noise(p); p *= 2.03; a *= 0.5; }
	return s;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// 1 = 屋外（会湿、会积雪），0 = 在哪个屋里的盒子里
float outdoor(vec3 p) {
	for (int i = 0; i < 8; i++) {
		if (i >= dry_n) break;
		if (all(greaterThanEqual(p, dry_lo[i])) && all(lessThanEqual(p, dry_hi[i]))) return 0.0;
	}
	return 1.0;
}

// 一道线：离线 d 米、线宽 w 米，远了细过一个像素就淡掉，不闪
float stroke(float d, float w, float aa) {
	return (1.0 - smoothstep(w * 0.5 - aa, w * 0.5 + aa, d)) * clamp(w / (aa * 1.6), 0.0, 1.0);
}

void fragment() {
	vec3 an = abs(wnrm);
	// 按朝向取平面坐标：地面 xz，朝前后的墙 xy，朝左右的墙 zy
	vec2 uv;
	bool floor_face = an.y > 0.6;
	if (floor_face) uv = wpos.xz * vec2(1.0, -1.0);
	else if (an.x > an.z) uv = vec2(wpos.z, wpos.y);
	else uv = vec2(wpos.x, wpos.y);
	float aa = max(0.0004, 0.6 * max(fwidth(uv.x), fwidth(uv.y)));
	vec3 col = col_a;
	vec3 emission = vec3(0.0);
	float gloss = 0.0;
	if (pattern == 1) {
		// 砖：整面一块平色。一片片地露砖缝，零星几块深、几块浅，像用刀刻的
		float row = floor(uv.y / cell.y);
		float off = mod(row, 2.0) * 0.5;
		float bx = floor(uv.x / cell.x + off);
		vec2 f = vec2(fract(uv.x / cell.x + off), fract(uv.y / cell.y));
		float rnd = hash(vec2(bx, row) + 3.0);
		float area = noise(vec2(uv.x * 0.55, uv.y * 0.9) + 11.0);
		float shown = step(0.56, area + (rnd - 0.5) * 0.34);
		vec2 e = min(f, 1.0 - f) * cell;
		float gap = stroke(min(e.x, e.y), 0.014, aa);
		col *= 1.0 - 0.10 * step(0.5, noise(uv * vec2(0.35, 0.22) + 5.0));
		col = mix(col, col * 0.74, step(1.0 - vary * 0.55, rnd));
		col = mix(col, mix(col, col_b, 0.30), step(rnd, vary * 0.28));
		col = mix(col, col * 0.52, gap * shown);
	} else if (pattern == 2) {
		// 方砖：缝是一道深线，隔几块换一档颜色
		vec2 g = uv / cell;
		vec2 f = fract(g);
		vec2 e = min(f, 1.0 - f) * cell;
		float rnd = hash(floor(g) + 1.7);
		col *= 1.0 - vary * 0.9 * step(0.72, rnd);
		col = mix(col, mix(col_b, col_b * 0.7, 0.5), stroke(min(e.x, e.y), 0.018, aa));
	} else if (pattern == 3) {
		// 柏油：平的，几块补丁边上一道线
		float patch = fbm(uv * 0.35);
		col *= 1.0 - 0.16 * step(0.55, patch);
		col *= 1.0 - 0.35 * stroke(abs(patch - 0.55) * 2.4, 0.03, aa * 2.0);
	} else if (pattern == 4 || pattern == 10) {
		// 木板：竖的（门、板墙）或横的（雨搭、地板），板缝一道线，几块板深一档，偶尔两笔木纹
		vec2 q = pattern == 4 ? uv : uv.yx;
		float b = floor(q.x / cell.x);
		float f = fract(q.x / cell.x);
		float rnd = hash(vec2(b, 3.0));
		col *= 1.0 - (0.06 + vary) * step(0.6, rnd);
		float gr = abs(fract(q.x / cell.x * 2.0 + 0.35 * noise(vec2(q.y * 1.6 + rnd * 40.0, b))) - 0.5) * cell.x * 0.5;
		col = mix(col, col_b, 0.55 * stroke(gr, 0.006, aa) * step(0.45, noise(vec2(q.y * 0.9, b * 3.7))));
		col = mix(col, col_b, stroke(min(f, 1.0 - f) * cell.x, 0.014, aa));
	} else if (pattern == 5) {
		// 波纹铁皮：一道亮一道暗，锈一块块的硬边
		float w = fract(uv.x / cell.x);
		col *= 1.0 - 0.28 * step(0.5, w) * clamp(cell.x / (aa * 5.0), 0.0, 1.0);
		float rust = step(0.66, fbm(uv * vec2(3.0, 1.2)) + grime * 0.12);
		col = mix(col, vec3(0.42, 0.22, 0.15), rust * 0.85);
	} else if (pattern == 6) {
		// 抹灰墙：平色，几块掉了皮的、几块补过的，硬边
		float blot = fbm(uv * vec2(0.7, 0.55) + 2.0);
		col *= 1.0 - 0.24 * grime * step(0.40, grime) * step(0.66, blot);
	} else if (pattern == 7) {
		// 条纹帆布（雨棚）
		float x = fract(uv.x / cell.x);
		col = mix(col_a, col_b, smoothstep(0.5 - aa / cell.x, 0.5 + aa / cell.x, x) * (1.0 - smoothstep(1.0 - 2.0 * aa / cell.x, 1.0, x)));
	} else if (pattern == 8) {
		// 玻璃：白天一块深的，斜着两刀天光；夜里有的窗亮灯，窗帘是剪影
		// 一扇窗一个随机数：搭的时候写在顶点色里（COLOR.r 亮不亮、COLOR.g 窗帘），没写就按格子算
		vec2 id = floor(uv / cell) + COLOR.gb * 37.0;
		float rnd = COLOR.r < 0.999 ? COLOR.r : hash(id + vec2(7.0, 3.0));
		float on = step(1.0 - lit_chance, rnd);
		vec2 f = fract(uv / cell);
		// 整面的玻璃幕墙（没写顶点色）：天光是一大片斜的，跨着格子走；一格一格各斜各的，远了就是一片花
		float sheet = step(0.999, COLOR.r);
		float ray = fract(mix(uv.x * 0.42 - uv.y * 0.55 + rnd * 0.6, uv.x * 0.060 - uv.y * 0.046, sheet));
		float k = aa * mix(0.8, 0.12, sheet);
		float sheen = smoothstep(0.52 - k, 0.52 + k, ray) - smoothstep(0.72 - k, 0.72 + k, ray)
					+ smoothstep(0.78 - k, 0.78 + k, ray) - smoothstep(0.82 - k, 0.82 + k, ray);
		// 天光那两刀跟着影色走，傍晚发紫、中午发蓝
		vec3 pane = mix(INK, col_a, 0.75);
		emission = pane * 0.9 + sky_tint * sheen;
		float drape = max(step(f.x, 0.16 + 0.2 * hash(id + 2.0)), step(1.0 - 0.3 * hash(id + 5.0), f.x)) * step(0.35, hash(id + 9.0));
		vec3 glow = lit_col * mix(1.0, 0.62, drape);
		glow *= mix(vec3(1.0), vec3(0.80, 0.70, 0.86), step(0.7, hash(id + vec2(1.0, 9.0))));
		emission = mix(emission, glow, on * smoothstep(0.35, 0.6, g_night));
		col = vec3(0.0);
	} else if (pattern == 9) {
		// 油毡屋顶：一卷卷搭着，搭头一道深线
		float row = fract(uv.y / cell.y);
		col *= 1.0 - 0.14 * step(0.6, hash(vec2(floor(uv.y / cell.y), floor(uv.x / 2.7))));
		col = mix(col, INK, 0.7 * stroke(min(row, 1.0 - row) * cell.y, 0.03, aa));
	} else if (pattern == 11) {
		// 瓦：一道道瓦垄，半边亮半边暗
		float w = fract(uv.x / cell.x);
		float row = fract(uv.y / cell.y);
		col *= 1.0 - 0.32 * step(0.55, w) * clamp(cell.x / (aa * 5.0), 0.0, 1.0);
		col = mix(col, INK, 0.45 * stroke(min(row, 1.0 - row) * cell.y, 0.03, aa) * step(0.3, hash(floor(uv / cell))));
	} else if (pattern == 12) {
		// 书包帆布：磨白的几块
		col *= 0.92;
		col += vec3(0.09, 0.08, 0.06) * step(0.62, noise(uv * 20.0));
	} else {
		col *= COLOR.rgb;
		// 镀铬、不锈钢、漆面：斜着一刀亮
		gloss = step(rough, 0.36);
		float ray2 = fract((uv.x + uv.y * 0.6) * 0.9 + wpos.z * 0.3);
		col = mix(col, mix(col, PAPER, 0.55), gloss * (step(0.62, ray2) - step(0.78, ray2)) * 0.8);
	}
	float out_k = dry_n > 0 ? outdoor(wpos) : 1.0;
	in_room = 1.0 - out_k;
	// 墙根、窗台下的水印：硬边的深一档，只在脏的料上
	if (!floor_face && grime > 0.05 && pattern != 8) {
		float edge = 0.10 + 0.34 * noise(vec2(uv.x * 1.7, 4.0)) * grime;
		col *= 1.0 - 0.26 * step(wpos.y - ground_y, edge) * step(-0.05, wpos.y - ground_y);
		float streak = step(0.80, noise(vec2(uv.x * 5.0, floor(uv.y * 0.32) * 7.0))) * step(fract(uv.y * 0.32), 0.75);
		col *= 1.0 - 0.13 * grime * streak * (1.0 - in_room);
	}
	// 屋里不淋雨也不积雪
	float up = step(0.7, wnrm.y);
	// 下雨：地面压到墨，水洼一块块映着天
	float wet = g_wet * out_k;
	col *= 1.0 - wet * (0.10 + 0.18 * up);
	float pool_n = fbm(wpos.xz * vec2(0.45, 1.3) + 9.0);
	float pool = step(0.97, wnrm.y) * step(-20.0, wpos.z) * step(0.5, pool_n);  // 远山、斜坡上不积水
	puddle = wet * step(0.97, wnrm.y) * mix(0.35, 1.0, pool);  // 只有平地映得出灯，斜的瓦顶不映
	if (wet * pool > 0.0) {
		// 水洼：剪出来的一片天，边上一道亮，里头横着几条淡的水光，雨点打出一圈圈
		vec2 rp = wpos.xz * vec2(2.2, 2.6);
		vec2 rc = floor(rp);
		float life = fract(TIME * 1.1 + hash(rc) * 7.0);
		float rd = length(fract(rp) - 0.5 - (vec2(hash(rc + 3.0), hash(rc + 5.0)) - 0.5) * 0.3);
		float ring = step(abs(rd - life * 0.32), 0.02) * step(life, 0.8);
		float band = step(0.62, noise(vec2(wpos.x * 0.7, wpos.z * 9.0)));
		vec3 sky_c = sky_tint * mix(0.86, 0.60, g_night);
		sky_c = mix(sky_c, sky_tint, band * 0.45);
		sky_c = mix(sky_c, PAPER, max(ring * 0.55, step(pool_n, 0.508) * 0.25) * (1.0 - g_night * 0.6));
		col = mix(col, vec3(0.0), 0.72 * wet);
		emission = mix(emission, sky_c, 0.72 * wet);
	}
	// 积雪：朝上的面盖成纸白，边缘是剪出来的
	float snow = g_snow * out_k * step(0.6, wnrm.y) * step(0.62 - g_snow * 0.55, noise(wpos.xz * 2.2));
	vec3 snow_col = vec3(0.93, 0.95, 0.98);
	if (wpos.z < -29.0) {
		// 远山的雪：碎斑放到远处像脏点子，改成山脚一道道露出来的山色，雪也灰蓝一档，和地面、和天都分得开
		float bare = noise(vec2(wpos.x * 0.22 + wpos.z * 0.05, wpos.y * 1.5)) + 0.30 * (1.0 - smoothstep(0.0, 5.0, wpos.y));
		snow = g_snow * out_k * step(0.35, wnrm.y) * step(bare, 0.74);
		snow_col = vec3(0.74, 0.80, 0.88);
	}
	col = mix(col, snow_col, snow);
	emission *= 1.0 - snow;
	ALBEDO = col * (1.0 - step(0.5, emit) * step(0.4, g_night));
	ROUGHNESS = 1.0;
	EMISSION = emission + emit_col * min(emit, 1.0) * smoothstep(0.25, 0.55, g_night);
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}
