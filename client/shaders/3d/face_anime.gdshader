shader_type spatial;
// 日漫手办的脸：画在头上（物体空间里头心在原点、脸朝 +Z，按经纬度算位置，放多近都不糊）。
// 皮肤：暖的桃色，明暗是一大片柔的渐变（像手涂的 PVC 手办），明暗交界上一道暖红（皮肤透光），暗面偏玫瑰、
//       环境光那一点偏冷；脸颊一团淡红，脸边、下巴底下暖一点暗一点（脸是圆的，不是一张白纸）。
// 眼睛（最要紧）：上眼线粗、眼尾带一小笔翘；梅多几根睫毛；下眼线淡、只画外半截；眼白偏冷、上面一道眼皮的影；
//       眼珠大，上深下亮，瞳孔、下半一圈透亮、两三颗高光；双眼皮一道细线，眼皮上一层淡淡的暖影。眉毛细，跟头发颜色。
// 鼻子只点一下（一小块影 + 一点高光）；嘴小，下唇一点淡红，张嘴是个圆角的小口子。
// blink 眨眼 / smile 嘴角 / open 张嘴 / happy 笑眯眼（眼睛弯成 ∩）/ look 眼珠往哪瞟（动画设）。
// bang_lat / bang_shadow：刘海在额头上投的影（头发那边设）。
render_mode cull_back, diffuse_lambert;

uniform vec3 skin : source_color = vec3(1.0, 0.86, 0.77);
uniform vec3 shade_tint : source_color = vec3(0.92, 0.66, 0.66);  // 暗面 = 皮肤 × 这个（玫瑰色）
uniform vec3 sss_col : source_color = vec3(1.0, 0.42, 0.32);      // 明暗交界那道透光的暖红
uniform float sss = 0.3;
uniform float band = -0.1;
uniform float soft = 0.3;
uniform float shade_floor = 1.0;
uniform float lit_k = 0.36;      // 亮面多亮（和身上 toon 一样，压一点，别比街上亮）
uniform float rim = 0.3;
uniform vec3 line_col : source_color = vec3(0.16, 0.08, 0.07);
uniform vec3 iris_dark : source_color = vec3(0.16, 0.09, 0.07);
uniform vec3 iris_light : source_color = vec3(0.62, 0.38, 0.22);
uniform vec3 brow_col : source_color = vec3(0.25, 0.16, 0.13);
uniform vec3 lip : source_color = vec3(0.86, 0.42, 0.42);
uniform vec3 blush_col : source_color = vec3(1.0, 0.5, 0.48);
uniform float eye_gap = 0.36;  // 眼睛中心离正中多远（经度，弧度）
uniform float eye_h = -0.15;   // 眼睛中心的纬度
uniform float eye_w = 0.19;    // 半宽
uniform float eye_t = 0.21;    // 半高
uniform float tilt = 0.0;      // 眼尾往上（+）还是往下（-）
uniform float lash = 0.0;      // 0 男孩（眼线粗、不画睫毛）… 1 女孩（眼尾几根睫毛、眼线带翘）
uniform float iris_size = 1.0;
uniform float blush = 0.5;
uniform float age = 0.0;       // 0 小孩 … 1 老人
uniform float brow_arch = 0.2; // 眉毛弯多少（女孩弯、男孩平）
uniform float brow_w = 1.0;    // 眉毛粗细
uniform float nose_h = -0.5;   // 鼻尖的纬度
uniform float mouth_h = -0.68; // 嘴的纬度
uniform float mouth_w = 0.07;  // 嘴半宽（经度）
uniform float blink = 0.0;
uniform float happy = 0.0;
uniform float smile = 0.6;
uniform float open = 0.0;
uniform vec2 look = vec2(0.0);
uniform float paper = 0.0;
uniform float bang_lat = 0.6;   // 刘海梢在哪（纬度）：往上是刘海投在额头上的影
uniform float bang_shadow = 0.0;
uniform float crease = 1.0;     // 双眼皮
uniform float sat = 1.0;

varying vec3 obj;

void vertex() {
	obj = VERTEX;
}

float band_line(float d, float w, float aa) {
	return 1.0 - smoothstep(w, w + aa, abs(d));
}

float blob(vec2 d, float lo) {
	return 1.0 - smoothstep(lo, 1.0, length(d));
}

// 鼻子的小鼓包（高度，按头的半径算）：配合真实 3D 小鼻梁，只做极轻的鼻尖法线提亮。
float nose_bump(vec2 p) {
	float ramp = (1.0 - smoothstep(nose_h + 0.015, nose_h + 0.28, p.y)) * smoothstep(nose_h - 0.045, nose_h + 0.005, p.y);
	float w = mix(0.05, 0.035, smoothstep(nose_h, nose_h + 0.2, p.y));
	return 0.014 * ramp * exp(-(p.x * p.x) / (w * w));
}

void fragment() {
	vec3 n = normalize(obj);
	vec2 p = vec2(atan(n.x, n.z), asin(clamp(n.y, -1.0, 1.0)));
	float aa = max(fwidth(p.x), fwidth(p.y)) * 1.15 + 1e-4;
	float far = smoothstep(0.006, 0.032, aa);
	vec3 sk = skin;
	vec3 col = sk;
	vec3 shade = sk * shade_tint;
	// 鼻子：配合网格 C2 连续小鼻梁做轻微法线润色（不叠加出双鼻影）
	{
		vec3 east = normalize(vec3(n.z, 0.0, -n.x) + vec3(1e-5, 0.0, 0.0));
		vec3 north = cross(n, east);
		float e = 0.004;
		float gx = (nose_bump(p + vec2(e, 0.0)) - nose_bump(p - vec2(e, 0.0))) / (2.0 * e);
		float gy = (nose_bump(p + vec2(0.0, e)) - nose_bump(p - vec2(0.0, e))) / (2.0 * e);
		vec3 ev = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(east, 0.0))).xyz);
		vec3 nv = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(north, 0.0))).xyz);
		NORMAL = normalize(NORMAL - (gx * ev + gy * nv) * 0.72);
	}
	// 手办柔雾上色：额头与脸中略明亮，脸边晕一层蜜桃玫瑰暖暗，往下巴微微收暗
	float fr = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	col = mix(col, sk * vec3(0.95, 0.84, 0.83), smoothstep(0.28, 0.88, fr) * 0.52);
	col *= 1.0 + 0.045 * (1.0 - smoothstep(0.0, 0.58, length(p - vec2(0.0, 0.16))));
	col *= mix(1.0, 0.935, 1.0 - smoothstep(-1.0, -0.35, p.y));
	// 刘海在额头上投的影：柔和锯齿透影，带一点暖紫空气感
	float jag = 0.032 * abs(sin(p.x * 16.0 + 0.5)) + 0.018 * sin(p.x * 6.5);
	float bs = smoothstep(bang_lat - 0.16 + jag, bang_lat - 0.01 + jag, p.y) * (1.0 - smoothstep(0.98, 1.32, abs(p.x)));
	col = mix(col, mix(col, shade, 0.7) * vec3(0.97, 0.94, 1.0), bs * bang_shadow * 0.52);
	// 柔雾腮红：眼下偏外双层晕染，近看淡带几缕可爱细斜纹，远看自动收柔
	for (int s = -1; s <= 1; s += 2) {
		float fs = float(s);
		vec2 bc = vec2(fs * (eye_gap + eye_w * 0.18), eye_h - eye_t * 1.48);
		float b_outer = blob((p - bc) / vec2(eye_w * 1.42, eye_t * 0.78), 0.0);
		float b_inner = blob((p - bc) / vec2(eye_w * 0.88, eye_t * 0.48), 0.0);
		float bmist = b_outer * b_outer * 0.58 + b_inner * b_inner * 0.42;
		vec3 bl_target = mix(col * blush_col * 1.06, mix(sk, blush_col, 0.55), 0.28);
		col = mix(col, bl_target, clamp(bmist * blush * 0.46, 0.0, 0.55));
		if (blush > 0.48) {
			for (int k = 0; k < 3; k++) {
				vec2 q = p - (bc + vec2(fs * (float(k) - 1.0) * eye_w * 0.28, 0.0));
				float l = band_line(q.x - fs * q.y * 0.52, 0.0028, aa * 1.2) * step(abs(q.y), eye_t * 0.16);
				col = mix(col, col * blush_col * 0.94, l * (blush - 0.48) * 0.58 * (1.0 - far));
			}
		}
	}
	float ow = eye_w * (1.0 - age * 0.08);
	float ot = eye_t * (1.0 - age * 0.26);
	float open_k = (1.0 - smoothstep(0.15, 0.5, blink)) * (1.0 - happy);
	float shut_on = step(0.5, max(blink, happy));
	for (int s = -1; s <= 1; s += 2) {
		float fs = float(s);
		vec2 c = vec2(fs * eye_gap, eye_h);
		// 眼睛自己的坐标：x 往外为正（-1 内眼角 … 1 外眼角），y 往上为正（-1…1）
		vec2 q = vec2((p.x - c.x) * fs / ow, (p.y - c.y) / ot);
		float qaa = aa / ot;
		float x2 = q.x * q.x;
		// 上眼皮：柔和饱满的弧线，内眼角轻起，外眼角按 tilt 微微挑或垂；老了眼尾柔和
		float top_peak = 0.82;
		float ti = tilt - age * 0.12;
		float top = top_peak - (0.64 - 0.12 * ti) * (0.58 * x2 + 0.42 * x2 * x2) + (0.07 + 0.13 * ti) * q.x;
		float bot = -0.84 + (0.9 + 0.1 * ti) * (0.38 * x2 + 0.62 * x2 * x2) + (0.05 + 0.1 * ti) * q.x;
		bot += smoothstep(0.4, 1.0, age) * 0.26 * (1.0 - x2);
		float top_o = top;
		top = mix(bot + 0.02, top, open_k);
		float inside = step(abs(q.x), 1.0) * smoothstep(bot - qaa, bot + qaa, q.y) * (1.0 - smoothstep(top - qaa, top + qaa, q.y));
		// 眼窝淡暖影：像手绘眼皮上的蜜桃晕染
		float lid = (1.0 - smoothstep(0.55, 1.55, q.y - top_o)) * step(0.0, q.y - top_o) * (1.0 - smoothstep(0.68, 1.38, abs(q.x)));
		col = mix(col, col * mix(shade_tint, vec3(0.92, 0.66, 0.66), 0.5), lid * 0.28 * (1.0 - shut_on * 0.45));
		// 内眼角极淡的一点粉润
		float corner_bl = blob((q - vec2(-0.92, -0.18)) / vec2(0.32, 0.42), 0.0);
		col = mix(col, mix(col, blush_col, 0.25), corner_bl * 0.22 * open_k * (1.0 - far));
		// 眼白：微暖珠白，上沿被上眼皮投下柔和的半透明紫灰投影
		vec3 white = vec3(0.985, 0.975, 0.98);
		float lid_sh = smoothstep(top - 0.68, top - 0.04, q.y);
		white = mix(white, vec3(0.75, 0.74, 0.87), lid_sh * 0.88);
		white = mix(white, vec3(0.89, 0.87, 0.93), smoothstep(0.58, 1.0, abs(q.x)) * 0.52);
		vec3 e = white;
		// 虹膜：饱满微大（去掉瞪眼感），上沿安静地藏在上眼皮投影下
		vec2 ic = vec2(look.x * fs * 0.26, -0.02 + look.y * 0.12);
		vec2 iq = (q - ic) / vec2(0.60 * iris_size, 0.96 * iris_size);
		float ir = length(iq);
		float irm = 1.0 - smoothstep(1.0 - max(qaa * 2.4, 0.04), 1.0 + qaa * 0.4, ir);
		// 多层透亮虹膜渐变：深邃上缘 -> 宝石中调 -> 澄澈下弧
		float g = 1.0 - smoothstep(-0.88, 0.78, iq.y);
		float gs = g * g * (3.0 - 2.0 * g);
		vec3 iris_mid = mix(iris_dark, iris_light, 0.56);
		vec3 icol = mix(iris_dark * 0.82, iris_mid, smoothstep(0.0, 0.52, gs));
		icol = mix(icol, iris_light * 1.06, smoothstep(0.38, 1.0, gs));
		// 细腻放射虹膜纹理（双频柔纹）
		float ang = atan(iq.x, iq.y);
		float fiber = 0.075 * sin(ang * 17.0 + 0.8) + 0.04 * sin(ang * 9.0 - 0.4);
		icol *= 1.0 + fiber * smoothstep(0.34, 0.68, ir) * (1.0 - smoothstep(0.78, 0.96, ir)) * (1.0 - far * 0.65);
		// 下半一弯透亮宝石月牙反光
		float cres = smoothstep(0.28, 0.68, ir) * (1.0 - smoothstep(0.76, 0.94, ir)) * (1.0 - smoothstep(-0.68, -0.08, iq.y));
		vec3 glow_tint = mix(iris_light * 1.36 + vec3(0.08), vec3(1.0, 0.97, 0.94), 0.22);
		icol = mix(icol, glow_tint, cres * 0.68);
		// 外圈柔化深色虹膜环
		icol = mix(icol, iris_dark * 0.46, smoothstep(0.78, 0.99, ir));
		// 瞳孔：柔和深色竖椭圆 + 下方一点微亮内环
		vec2 pq = (iq - vec2(0.0, 0.06)) / vec2(0.31, 0.42);
		float pr = length(pq);
		float pup_halo = smoothstep(0.8, 1.05, pr) * (1.0 - smoothstep(1.05, 1.35, pr)) * (1.0 - smoothstep(-0.4, 0.25, iq.y));
		icol = mix(icol, glow_tint, pup_halo * 0.34);
		float pup = 1.0 - smoothstep(0.74, 1.04, pr);
		icol = mix(icol, iris_dark * 0.26, pup * 0.9);
		// 上眼皮半透明柔影压过虹膜上半部（柔和深宝蓝色相，不发脏）
		float iris_lid = smoothstep(top - 0.8, top - 0.06, q.y);
		icol = mix(icol, icol * vec3(0.46, 0.44, 0.56), iris_lid * 0.72);
		// 远距离轻轻收稳对比，不糊成死黑瞪眼珠
		icol = mix(icol, mix(iris_dark, iris_mid, 0.45), smoothstep(0.06, 0.22, qaa) * 0.35);
		e = mix(e, icol, irm);
		// 星月感三高光：左上/右上主珠光高光 + 对侧下弯柔月牙点 + 极细小星点
		vec2 hq = q - ic;
		float h1 = blob((hq - vec2(-0.22 * fs, 0.31)) / vec2(0.21, 0.24), 0.55);
		float h2 = blob((hq - vec2(0.22 * fs, -0.44)) / vec2(0.11, 0.08), 0.45);
		vec2 sq = (hq - vec2(0.16 * fs, 0.4)) / vec2(0.085, 0.085);
		float star = max(1.0 - smoothstep(0.2, 0.95, length(sq * vec2(1.0, 2.2))), 1.0 - smoothstep(0.2, 0.95, length(sq * vec2(2.2, 1.0)))) * (1.0 - far * 0.7);
		float spec_mask = clamp(h1 * 0.98 + h2 * 0.72 + star * 0.85, 0.0, 1.0) * irm;
		e = mix(e, vec3(1.0, 0.99, 0.98), spec_mask);
		col = mix(col, e, inside * step(0.05, open_k));
		// 上睫毛线：纤细灵动、中段轻盈饱满、外眼角自然收尖（去掉僵硬粗框）
		float lw_base = (0.078 + lash * 0.028) * (0.42 + 0.78 * smoothstep(-0.92, 0.86, q.x));
		float lw = max(lw_base, min(qaa * 0.78, 0.135));
		float top_line = band_line(q.y - top - lw * 0.48, lw, qaa * 0.95) * smoothstep(-1.05, -0.92, q.x) * step(q.x, 1.0);
		float wx = q.x - 1.0;
		float top1 = top_peak - (0.64 - 0.12 * ti) + (0.07 + 0.13 * ti);
		float wing_len = 0.28 + lash * 0.12;
		float wing_y = mix(bot, top1, open_k) + 0.025 - wx * (0.42 - lash * 0.36);
		float wing_w = lw * (1.0 - smoothstep(0.0, wing_len, wx)) * 0.92;
		float wing = band_line(q.y - wing_y - wing_w * 0.28, wing_w, qaa * 0.95) * step(0.0, wx) * step(wx, wing_len);
		// 下眼线：轻柔淡细，仅外侧轻点收尾
		float bot_line = band_line(q.y - bot + 0.026, 0.026 + 0.014 * smoothstep(0.45, 1.0, q.x), qaa) * smoothstep(-0.02, 0.48, q.x) * step(q.x, 1.0);
		vec3 lc_soft = mix(line_col, sk * vec3(0.74, 0.49, 0.46), 0.52);
		// 上睫毛中段微微透一丝暖棕（日漫柔和笔触）
		vec3 lash_col = mix(line_col, brow_col * 0.82, 0.22 * smoothstep(-0.2, 0.5, q.x) * (1.0 - far));
		float lines = max(top_line, wing * open_k);
		// 闭眼 / 笑眯眼：纤柔弯曲弧线
		float arc_y = happy > 0.5 ? -0.10 + 0.48 * (1.0 - x2) : -0.28 - 0.22 * (1.0 - x2);
		float shut = band_line(q.y - arc_y, max(0.064 * (0.58 + 0.48 * smoothstep(-0.82, 0.9, q.x)), min(qaa * 0.65, 0.1)), qaa) * step(abs(q.x), 1.02);
		lines = mix(lines, shut, shut_on);
		col = mix(col, lc_soft, bot_line * open_k * 0.72 * (1.0 - 0.4 * far));
		col = mix(col, lash_col, lines);
		// 双眼皮：贴近上眼线的极细柔痕
		float cr_y = top_o + 0.26 + 0.07 * (1.0 - x2) + age * 0.07;
		float cr = band_line(q.y - cr_y, 0.022, qaa) * smoothstep(-0.48, 0.04, q.x) * (1.0 - smoothstep(0.88, 1.02, q.x)) * open_k;
		col = mix(col, mix(sk, lc_soft, 0.42), cr * crease * (1.0 - 0.65 * far));
		// 女孩外眼尾轻盈睫毛簇
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float x0 = 0.58 + fk * 0.19;
			float lx = q.x - x0;
			float base_y = top_peak - (0.64 - 0.12 * ti) * (0.58 * x0 * x0 + 0.42 * x0 * x0 * x0 * x0) + (0.07 + 0.13 * ti) * x0 + lw * 0.75;
			float len = 0.20 + fk * 0.045;
			float ly = q.y - (base_y + lx * (0.85 + fk * 0.42));
			float tuft = band_line(ly, 0.036 * (1.0 - clamp(lx / len, 0.0, 1.0)), qaa) * step(0.0, lx) * step(lx, len);
			col = mix(col, lash_col, tuft * smoothstep(0.3, 0.9, lash) * open_k * (1.0 - 0.5 * far));
		}
		// 眉毛：柔和纤细，内实外淡收尖
		float bx = q.x;
		float by = top_peak + 0.92 + brow_arch * (1.0 - bx * bx) - 0.08 * bx - age * 0.05;
		float bw = max(0.064 * brow_w * (1.0 - smoothstep(-0.62, 1.18, bx) * 0.58), min(qaa * 0.55, 0.1));
		float brow = band_line(q.y - by, bw, qaa) * smoothstep(-1.0, -0.84, bx) * (1.0 - smoothstep(1.02, 1.2, bx));
		col = mix(col, brow_col, brow * 0.85);
		// 中老年：极淡柔和的卧蚕与笑纹
		float und = band_line(q.y - (bot - 0.31 - 0.05 * (1.0 - x2)), 0.022, qaa) * smoothstep(-0.3, 0.2, q.x) * (1.0 - smoothstep(0.6, 0.95, q.x));
		col = mix(col, col * shade_tint, und * smoothstep(0.3, 0.6, age) * 0.48 * (1.0 - 0.5 * far));
		if (age > 0.5) {
			for (int k = 0; k < 3; k++) {
				float fk = float(k) - 1.0;
				float wy = q.y - (0.04 + fk * 0.26) - (q.x - 1.2) * fk * 0.28;
				float wr = band_line(wy, 0.024, qaa) * smoothstep(1.12, 1.22, q.x) * (1.0 - smoothstep(1.38, 1.54 - abs(fk) * 0.08, q.x));
				col = mix(col, col * shade_tint * 0.9, wr * (age - 0.5) * 1.8 * (1.0 - 0.4 * far));
			}
		}
	}
	// 鼻子：配合 3D 鼻梁只在鼻尖下方轻点暖影，鼻尖轻扫一点高光
	vec2 nc = vec2(0.0, nose_h);
	float nd = blob((p - nc - vec2(0.012, -0.012)) / vec2(0.018, 0.009), 0.18);
	col = mix(col, col * shade_tint * 0.94, nd * 0.58 * (1.0 - far));
	float nh = blob((p - nc - vec2(-0.004, 0.014)) / vec2(0.01, 0.014), 0.25);
	col = mix(col, col * 1.05 + vec3(0.025), nh * 0.42 * (1.0 - 0.5 * far));
	// 嘴：灵巧柔和弧线，淡淡唇珠色晕，远看轻盈清爽
	float mx = p.x / mouth_w;
	float my = mouth_h + smile * 0.02 * (mx * mx - 0.4);
	float lip_area = blob((p - vec2(0.0, mouth_h - 0.018)) / vec2(mouth_w * 0.72, 0.02), 0.0);
	col = mix(col, mix(col, col * lip * 1.12, 0.65), lip_area * 0.34 * (1.0 - 0.5 * far));
	float under = blob((p - vec2(0.0, mouth_h - 0.048)) / vec2(mouth_w * 0.42, 0.011), 0.2);
	col = mix(col, col * shade_tint, under * 0.34 * (1.0 - step(0.05, open)) * (1.0 - far));
	float mline = band_line(p.y - my, max(0.0058 * (1.0 - 0.58 * mx * mx), aa * 0.48), aa) * step(abs(mx), 1.0);
	vec3 mcol = mix(line_col, lip * 0.58, 0.5);
	col = mix(col, mix(mcol, col * lip * 0.86, far), mline * (1.0 - step(0.05, open)) * (1.0 - 0.42 * far));
	// 张嘴：圆润 D 字笑口
	float oh = 0.056 * open + 0.002;
	float xo = p.x / (mouth_w * (0.9 + 0.35 * smile));
	float dep = oh * pow(max(1.0 - pow(max(abs(xo), 0.0001), 2.4), 0.0001), 0.55);
	float yy = my - p.y;
	float on = step(0.05, open) * step(abs(xo), 1.0);
	float om = smoothstep(-aa * 0.5, aa * 0.5, yy) * (1.0 - smoothstep(dep - aa, dep, yy)) * on;
	float v = yy / max(dep, 1e-4);
	vec3 mouth_in = mix(lip * 0.38, lip * 0.94, smoothstep(0.48, 0.95, v));
	mouth_in = mix(mouth_in, vec3(0.97, 0.95, 0.93), (1.0 - smoothstep(0.14, 0.24, v)) * step(0.45, open));
	col = mix(col, mouth_in, om);
	float orim = (1.0 - smoothstep(aa * 0.4, aa * 1.4, abs(yy - dep))) * step(0.0, yy) * on;
	col = mix(col, mcol, max(orim * 0.56, band_line(yy, max(0.0038, aa * 0.48), aa) * on));
	// 下巴底下蜜桃暖暗晕染
	col = mix(col, shade, (1.0 - smoothstep(-1.15, -0.75, p.y)) * 0.42);
	if (paper > 0.0) {
		col *= 1.0 + (fract(sin(dot(floor(p * 400.0), vec2(12.9, 78.2))) * 43758.5) - 0.5) * 0.04 * paper;
	}
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(l), col, mix(1.0, sat, 0.5));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float sh = mix(0.28, 1.0, smoothstep(0.25, 0.75, ATTENUATION));
	float lit = smoothstep(band - soft, band + soft, ndl);
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// 蜜桃玫瑰暗面 + 柔和渐变亮面
		float front = smoothstep(-0.6, -0.2, dot(LIGHT, VIEW));
		vec3 dark = shade_tint * shade_floor * 0.56 * lit_k * front;
		vec3 bright = vec3(lit_k) * mix(0.84, 1.03, smoothstep(0.04, 0.94, ndl));
		vec3 d = mix(dark, bright, lit * sh);
		// 次表面暖红交界带（用 t * t，避免 GLES3 pow 负数未定义）
		float tt = (ndl - band) / (soft * 0.92 + 0.06);
		float term = exp(-tt * tt);
		d += sss_col * term * sss * 1.08 * lit_k * mix(0.45, 1.0, sh);
		DIFFUSE_LIGHT += lc * d;
	} else {
		DIFFUSE_LIGHT += lc * vec3(lit_k) * lit * sh;
	}
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	SPECULAR_LIGHT += lc * vec3(1.0, 0.93, 0.88) * smoothstep(0.6, 0.88, fres) * lit * sh * rim * 0.34;
	// 哑光手绘皮肤极轻微的柔润高光（去掉塑料油亮感）
	vec3 hv = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += lc * vec3(1.0, 0.95, 0.9) * pow(max(dot(NORMAL, hv), 0.0001), 14.0) * 0.018 * lit * sh * lit_k / 0.36;
}
