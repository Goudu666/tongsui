shader_type spatial;
// 日漫风的人：赛璐璐明暗（亮面、暗面两块颜色，交界软一点或硬一点看风格），暗面偏暖偏紫（不是变灰），
// 亮面边上一道轮廓光；头发多一圈「天使环」高光。布：可选横条纹、细织纹；纸感（水彩那一版）。
// 风格参数（soft、shade_tint、rim、paper……）由 figure3d.gd 按选的那一版统一设。
// 布料按衣片局部坐标上色。发夹和衣扣单独走金属反光，皮肤和道具保留纯色。
render_mode cull_disabled, diffuse_lambert;

uniform vec3 base : source_color = vec3(0.9);
uniform vec3 shade_tint : source_color = vec3(0.72, 0.62, 0.72); // 暗面 = 底色 × 这个
uniform float band = 0.05;        // 明暗交界在哪（N·L）
uniform float soft = 0.05;        // 交界多软
uniform float shade_floor = 1.0;  // 暗面亮度（乘在 shade_tint 上）
uniform float lit_k = 0.36;      // 亮面多亮（赛璐璐整块亮，比朗伯平均亮，压一点）
uniform float rim = 0.35;         // 轮廓光
uniform vec3 rim_col : source_color = vec3(1.0, 0.96, 0.9);
uniform float stripes = 0.0;
uniform vec3 stripe_col : source_color = vec3(0.2, 0.5, 0.45);
uniform float stripe_pitch = 0.045;
uniform float weave = 0.0;
uniform float ribbing = 0.0;     // 针织罗纹，外套仅作用于内搭
uniform vec2 skirt_trim = vec2(0.0); // 梅的裙褶数和绣边明暗
uniform float metal_trim = 0.0;
uniform vec2 cut_size = vec2(0.18, 0.55); // 肩半宽，躯干长度
uniform float paper = 0.0;        // 水彩：纸纹、颜色晕开一点
uniform float hair = 0.0;         // 1 = 头发：天使环
uniform vec3 head_c = vec3(0.0);  // 头发：头心（物体空间）
uniform float ring_lat = 0.78;    // 天使环在头顶往下多少（纬度，弧度）
uniform float ring_w = 0.09;
uniform float ring_amt = 0.22;
uniform float sat = 1.0;
uniform vec2 zip = vec2(0.0);  // 校服拉链顶端和领口高度
uniform float panel = 0.0;        // 敞开的外套：前襟中间露出里面那件（panel_col），襟边一道线
uniform vec3 panel_col : source_color = vec3(0.95);
uniform float panel_w = 0.04;
uniform vec2 yoke = vec2(0.0);
uniform vec3 piping : source_color = vec3(0.0);
uniform float side = 0.0;         // 运动服：袖子、裤腿两侧的竖条
uniform vec3 side_col : source_color = vec3(0.95);
uniform float skin_k = 0.0;       // 皮肤：交界一道暖红（透光），暗面暖
uniform float sheen = 0.0;
uniform float crease = 0.7;       // 网格顶点色压暗多少（关节、领口、裙褶的窝）
uniform float grad = 0.2;         // 亮面里头也有一点渐变（正对光最亮，往交界慢慢暗）：手办上色的感觉
uniform float hem = 0.0;          // 下摆 / 袖口一道深一点的边（物体空间 y 低于 hem_y）
uniform float hem_y = -10.0;
uniform float vcol = 0.0;         // 远处街坊的低模（figure3d 的 set_lite）：各部件并成一张蒙皮网格，底色在 UV、UV2.x，下摆压暗在 UV2.y

varying vec3 obj;
varying float trim;
varying vec3 vbase;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	obj = VERTEX;
	vbase = vec3(UV, UV2.x) * UV2.y;
	// 搭配衣片的扣子、金属线和翻领同批次，按顶点透明度作区分。远处街坊的蒙皮无此标记。
	trim = vcol > 0.5 ? (weave > 0.0 ? 1.0 - COLOR.a : 0.0) : metal_trim;
}

// 衣片沿斜纹交替换向。每组纹样按屏幕占比各自淡出，避免走动和转身时出现摩尔纹。
float fabric_grain(vec3 p, float rib) {
	vec2 uv = vec2(p.x + 0.42 * p.z, p.y);
	vec2 fiber = uv * vec2(83.0, 51.0);
	float grain = (noise(fiber) - 0.5) * (1.0 - smoothstep(0.55, 1.45, length(fwidth(fiber))));
	float chevron = abs(fract(uv.x * 36.0) - 0.5) / 36.0;
	float twill = (uv.y + 0.72 * chevron) * 1780.0 + 1.6 * grain;
	float visible = 1.0 - smoothstep(1.1, 3.0, fwidth(twill));
	float cloth = cos(twill) * visible * 0.56 + 0.78 * grain;
	if (ribbing > 0.0) {
		// 领口和袖口一整圈，内搭从襟里露出的部分用竖向线。
		float angle = atan(p.x, p.z + 0.00001);
		float row = (panel > 0.5 ? p.x * 1020.0 : angle * 43.0) + 0.12 * grain;
		float fade = 1.0 - smoothstep(1.2, 3.1, fwidth(row));
		float cable = cos(row) * 1.3 + 0.44 * cos(2.0 * row + 1.1);
		cloth = mix(cloth, cable * fade + 0.65 * grain, rib);
	}
	return cloth;
}

// 一道从袖窿或腰侧斜拉出的暗褶，靠外宽，向里收尖，折角上留亮笔。
float fold(float x, float d, float width) {
	float k = smoothstep(0.0, 1.0, x);
	float t = d / max(0.003, k * width);
	float edge = smoothstep(0.0, 0.28, t) * (1.0 - smoothstep(0.28, 1.1, t));
	float shadow = smoothstep(-1.3, -0.18, t) * (1.0 - smoothstep(-0.18, 0.15, t));
	return k * (0.11 * edge - 0.18 * shadow);
}

// 梅的裙摆。经向沿 Kit.skirt 原始布片绕一周，走动时刺绣跟着裙褶走。
vec3 skirt(vec3 c, vec2 uv, float height) {
	float pleats = uv.x * skirt_trim.x;
	float u = fract(pleats + 0.5) - 0.5;
	float valley = 1.0 - smoothstep(0.0, 0.28, abs(u));
	float edge = 1.0 - smoothstep(0.0, 0.16, abs(u - 0.25));
	float fold_shade = (0.13 * edge - 0.30 * valley) * (1.0 - smoothstep(0.65, 0.98, uv.y));
	float belt = smoothstep(0.87, 1.0, uv.y);
	// 每两褶绣一朵金线梅花，间一粒菱形花钿。远处只见两行收边。
	float x = abs(fract(pleats * 0.5 + 0.25) - 0.5) * 0.13;
	float aa = clamp(max(fwidth(height), fwidth(uv.x) * 1.3), 0.0002, 0.012);
	float fine = 1.0 - smoothstep(0.0025, 0.008, aa);
	vec2 p = vec2(x, height - 0.033);
	float radius = 0.009 + 0.0028 * cos(5.0 * atan(x, p.y + 0.00001));
	float petal = 1.0 - smoothstep(radius - aa, radius + aa, length(p));
	float diamond = 1.0 - smoothstep(0.005 - aa, 0.005 + aa, abs(x - 0.065) + 0.60 * abs(p.y));
	float curl = abs(height - 0.02 - 0.006 * cos(x * 97.0));
	float line = 1.0 - smoothstep(0.00055, 0.00095 + aa, curl);
	float hemline = 1.0 - smoothstep(0.001, 0.002 + aa, abs(height + 0.008));
	float thread_k = (0.75 * petal + 0.65 * diamond + 0.56 * line) * fine + 0.67 * hemline;
	vec3 silk = skirt_trim.x < 18.0 ? vec3(0.99, 0.92, 0.79) : vec3(0.94, 0.73, 0.43);
	c = mix(c, silk, min(thread_k, 1.0) * skirt_trim.y);
	return c * (1.0 - 0.34 * belt + fold_shade * skirt_trim.y);
}

void fragment() {
	vec3 c = vcol > 0.5 ? vbase : base;
	float rib = vcol > 0.5 ? 0.0 : ribbing;
	if (stripes > 0.5) {
		float y = obj.y / stripe_pitch;
		float aa = max(0.001, fwidth(y) * 0.8);
		float b = smoothstep(0.5 - aa, 0.5 + aa, abs(fract(y) - 0.5) * 2.0);
		c = mix(c, stripe_col, 1.0 - b);
	}
	// 校服的肩片从后背绕到前胸，两条压线跟着同一道弧，不让领子和衣片穿插。
	if (yoke.x > 0.0) {
		float seam = obj.y - yoke.x - yoke.x * 0.30 * pow(min(abs(obj.x) / yoke.y, 1.0), 1.46);
		float aa = max(fwidth(seam), 0.0004);
		c = mix(c, side_col, smoothstep(-aa, aa, seam));
		c = mix(c, piping, 1.0 - smoothstep(0.006 - aa, 0.006 + aa, abs(seam)));
		c *= 1.0 - 0.24 * (1.0 - smoothstep(0.0006, 0.0006 + aa, abs(seam - 0.012)));
	}
	if (panel > 0.5) {
		float wv = panel_w * (1.0 + 0.25 * (1.0 - smoothstep(-0.1, 0.1, obj.y)));
		if (zip.y > 0.0) {
			wv += 0.049 * smoothstep(zip.x, zip.y, obj.y);
		}
		float front = step(0.0, obj.z);
		float dist = abs(obj.x) - wv;
		float aa2 = max(fwidth(dist) * 0.8, 0.0002);
		float inner = (1.0 - smoothstep(-aa2, aa2, dist)) * front;
		float edge = 1.0 - smoothstep(0.0006, 0.0015 + aa2, abs(dist));
		c = mix(c, panel_col, inner);
		rib *= inner;
		// 内搭靠近翻领时压暗，襟边走一条亮线。校服是拉链，下面那段有金属齿。
		c *= 1.0 - 0.16 * inner * smoothstep(-0.024, 0.0, dist) - 0.36 * edge * front;
		c *= 1.0 + 0.19 * (1.0 - smoothstep(0.0003, 0.001 + aa2, abs(dist - 0.004))) * front;
		if (zip.y > 0.0) {
			float teeth = obj.y * 990.0 + sign(obj.x) * 1.98;
			float detail = 1.0 - smoothstep(1.3, 3.0, fwidth(teeth));
			c *= 1.0 - inner * step(obj.y, zip.x) * (0.34 + 0.24 * cos(teeth) * detail);
		}
		vec2 q = obj.xy / cut_size;
		float u = abs(q.x);
		float waist = q.y + 0.05 * q.x - 0.14 * u;
		float arm = q.y - 0.37 + 0.16 * (0.75 - u);
		float drape = fold((u - 0.28) * 2.45, waist, 0.035);
		drape += fold((u - 0.43) * 2.3, arm, 0.048);
		float collar = smoothstep(0.59, 0.74, q.y - u * u * 0.44);
		float contact = smoothstep(0.60, 0.88, u) * (1.0 - smoothstep(0.38, 0.63, q.y));
		// 翻领的投影顺着领口展开，随外套开口宽度收拢。校服领片更短。
		float turn = zip.y > 0.0 ? zip.x / cut_size.y : 0.25;
		float spread = smoothstep(turn, 0.63, q.y);
		float facing = mix(panel_w / cut_size.x, zip.y > 0.0 ? 0.55 : 0.67, spread);
		float lapel = (1.0 - smoothstep(0.0, 0.15, u - facing)) * smoothstep(-0.16, 0.0, u - wv / cut_size.x);
		float shade = 0.12 * collar + 0.21 * contact + 0.18 * front * lapel * spread;
		c *= vec3(1.0 + drape) - vec3(0.97, 1.04, 0.84) * shade;
	}
	if (side > 0.5) {
		float a = abs(abs(atan(obj.x, obj.z)) - 1.5708);
		float aa3 = max(0.001, fwidth(a) * 1.2);
		c = mix(c, side_col, 1.0 - smoothstep(0.16 - aa3, 0.16 + aa3, a));
	}
	if (yoke.x < 0.0) {
		float edge = max(fwidth(obj.y), 0.0005);
		c = mix(c, side_col, smoothstep(yoke.x - edge, yoke.x + edge, obj.y));
		c = mix(c, piping, 1.0 - smoothstep(0.006 - edge, 0.006 + edge, abs(obj.y - yoke.x)));
		c *= 1.0 - 0.24 * (1.0 - smoothstep(0.0006, 0.0006 + edge, abs(obj.y - yoke.x - 0.012)));
	}
	if (hem > 0.5) {
		float aa4 = max(0.0002, fwidth(obj.y));
		float hb = 1.0 - smoothstep(hem_y - aa4, hem_y + aa4, obj.y);
		c = mix(c, c * 0.84, hb);
		// 下摆上沿的一道滚边，针脚在近景才出现。
		float row = obj.y - hem_y;
		float line = 1.0 - smoothstep(0.0, 0.001 + aa4, abs(row - 0.006));
		float phase = (obj.x + obj.z) * 980.0;
		float stitch = cos(phase) * (1.0 - smoothstep(1.3, 3.0, fwidth(phase)));
		c *= 1.0 - line * (0.16 + 0.12 * stitch);
	}
	if (skirt_trim.x > 0.0) {
		c = skirt(c, UV, obj.y - hem_y);
	}
	if (weave > 0.0) {
		c *= 1.0 + weave * fabric_grain(obj, rib) * (1.0 - trim);
	}
	// 顶点色是「窝」：关节、领口底下、裙褶里压暗一点（没有 SSAO，手办上色时这些地方都会扫一层暗）
	if (hair < 0.5) {
		float occlusion = (1.0 - COLOR.r) * crease;
		c *= vec3(1.0) - occlusion * mix(vec3(1.0, 1.08, 0.84), vec3(0.65, 1.05, 1.2), skin_k);
	}
	if (paper > 0.0) {
		vec2 q = obj.xy * 60.0 + obj.zx * 37.0;
		c *= 1.0 + (noise(q * 2.5) - 0.5) * 0.08 * paper + (noise(q * 0.13) - 0.5) * 0.22 * paper;
	}
	if (hair > 0.5) {
		// 头发：根上深、梢上浅一点（发丝透光），发束里头那面暗（有厚度）
		vec3 d = normalize(obj - head_c);
		float lat = acos(clamp(d.y, -1.0, 1.0));
		c *= mix(0.86, 1.2, smoothstep(0.8, 2.3, lat));
		if (!FRONT_FACING) {
			c *= 0.5;
		}
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float sh = smoothstep(0.3, 0.7, ATTENUATION);
	// 明暗按两大块组织，布料在过渡处留窄窄一阶中间色，皮肤晕开。
	float blur = max(soft, 0.001) + 0.14 * skin_k;
	float lit = smoothstep(band - blur, band + blur, ndl);
	float middle = smoothstep(band - 0.22 - blur, band + 0.15 + blur, ndl);
	lit = mix(lit, middle, 0.36) * sh;
	vec3 lc = LIGHT_COLOR / PI;
	// 背光只描形，不再给整件衣服叠一层泛白的底光。
	float front = smoothstep(-0.7, -0.16, dot(LIGHT, VIEW));
	vec3 dark = LIGHT_IS_DIRECTIONAL ? shade_tint * shade_floor * 0.54 * front : vec3(0.0);
	float g = 1.0 + grad * (smoothstep(band, 0.91, ndl) - 0.59);
	DIFFUSE_LIGHT += lc * lit_k * mix(dark, vec3(g), lit);
	if (skin_k > 0.0) {
		float sss = 1.0 - smoothstep(0.0, blur + 0.22, abs(ndl - band));
		DIFFUSE_LIGHT += lc * vec3(0.27, 0.095, 0.07) * sss * lit_k * sh * skin_k;
	}
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = 1.0 - nv;
	if (sheen > 0.0) {
		// 布边柔光染上布色，仅在迎着光的那一侧提亮。
		DIFFUSE_LIGHT += lc * rim_col * fres * fres * lit * sheen * lit_k * (1.0 - trim);
		float bounce = smoothstep(0.63, 0.90, ndl) * (1.0 - smoothstep(0.20, 0.72, ALBEDO.r));
		SPECULAR_LIGHT += lc * vec3(0.60, 0.75, 0.96) * sheen * bounce * sh * 0.11 * (1.0 - trim);
	}
	float r = smoothstep(0.55, 0.81, fres) * lit * rim;
	SPECULAR_LIGHT += lc * rim_col * r * mix(0.42, 0.085, front);
	if (trim > 0.0) {
		// 金属扣和发夹随镜头转动，亮带两侧留暗边。
		float refl = dot(reflect(-LIGHT, NORMAL), VIEW);
		float glint = 0.31 * smoothstep(0.31, 0.43, refl) + 0.65 * smoothstep(0.86, 0.95, refl);
		SPECULAR_LIGHT += lc * trim * sh * mix(ALBEDO, rim_col, 0.75) * glint;
	}
	if (hair > 0.5) {
		// 天使环：柔和分段发带
		vec3 d = normalize(obj - head_c + vec3(0.0, 1e-5, 0.0));
		float lat = acos(clamp(d.y, -1.0, 1.0));
		float u = atan(d.x, d.z);
		float zig = sin(u * 16.0) * 0.025 + sin(u * 5.0) * 0.02;
		float ring = 1.0 - smoothstep(ring_w * 0.4, ring_w, abs(lat - ring_lat - zig));
		ring *= 0.55 + 0.45 * smoothstep(-0.3, 0.5, sin(u * 11.0 + 1.3));
		float face = smoothstep(-0.2, 0.5, dot(NORMAL, VIEW));
		SPECULAR_LIGHT += lc * mix(base * 1.65, vec3(0.95), 0.25) * ring * ring_amt * 0.7 * face * (0.35 + 0.65 * lit);
	}
}
