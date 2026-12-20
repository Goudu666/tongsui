shader_type spatial;
// 面部彩绘使用与头部网格相同的局部坐标。+Z 向前，长度单位是头半径。
// 主角按发片投影取额头阴影，街坊沿用发际线近似。
render_mode cull_back, diffuse_lambert;

uniform float radius = 0.12;
uniform bool mole = false;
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
uniform float eye_gap = 0.36;  // 眼睛中心离正中多远
uniform float eye_h = -0.15;   // 眼睛中心的高度
uniform float eye_w = 0.19;    // 半宽
uniform float eye_t = 0.21;    // 半高
uniform float tilt = 0.0;      // 眼尾往上（+）还是往下（-）
uniform float lash = 0.0;      // 0 男孩（眼线粗、不画睫毛）… 1 女孩（眼尾几根睫毛、眼线带翘）
uniform float iris_size = 1.0;
uniform float blush = 0.5;
uniform float age = 0.0;       // 0 小孩 … 1 老人
uniform float brow_arch = 0.2; // 眉毛弯多少（女孩弯、男孩平）
uniform float brow_w = 1.0;    // 眉毛粗细
uniform float nose_h = -0.5;   // 鼻尖的高度
uniform float mouth_h = -0.68; // 嘴的高度
uniform float mouth_w = 0.07;  // 嘴半宽
uniform float blink = 0.0;
uniform float happy = 0.0;
uniform float smile = 0.6;
uniform float open = 0.0;
uniform vec2 look = vec2(0.0);
uniform float paper = 0.0;
uniform float bang_lat = 0.6;   // 刘海梢在哪：往上是刘海投在额头上的影
uniform float bang_shadow = 0.0;
uniform sampler2D fringe : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float sat = 1.0;

varying vec3 obj;

void vertex() {
	obj = VERTEX / radius;
}

// 眉眼共享一套局部坐标。内眦为 -1、外眦为 1、瞳孔往鼻梁一侧微收。
// 眼线跟随上睑轨迹闭合，外眦的笔锋独立于弧线终点的切线。
float ink(float dist, float halfwidth, float aa) {
	return 1.0 - smoothstep(halfwidth - aa, halfwidth + aa, abs(dist));
}

float dab(vec2 at, vec2 size) {
	vec2 d = at / size;
	return exp(-dot(d, d));
}

float stroke(vec2 p, vec2 a, vec2 b, float width, float aa) {
	vec2 v = b - a;
	float t = clamp(dot(p - a, v) / dot(v, v), 0.0, 1.0);
	return ink(length(p - a - t * v), width * (1.0 - t * t), aa);
}

vec3 jewel(vec2 q, float side, float top, float aa, float fine) {
	vec2 center = vec2(-0.073 + look.x * side * 0.295, 0.112 + look.y * 0.38);
	vec2 u = (q - center) / (vec2(mix(0.468, 0.567, lash), mix(1.194, 1.09, lash)) * iris_size);
	float r = length(u);
	float shade = smoothstep(top - 0.61, top - 0.16, q.y);
	vec3 white = mix(vec3(1.0, 0.995, 1.0), vec3(0.72, 0.69, 0.79), shade);
	white *= 1.0 - 0.165 * smoothstep(0.63, 1.0, abs(q.x));
	// 透亮的下缘、深色内环和辐射状的细丝。远景用渐变代替细丝。
	float t = smoothstep(-0.42, 0.93, -u.y);
	vec3 iris = mix(iris_dark, iris_light, t);
	float a = atan(u.x + 0.0001, u.y);
	float striae = 0.08 * sin(23.0 * a + r * 3.0) + 0.055 * cos(36.0 * a - r);
	iris *= 1.0 + (striae * fine + 0.14) * smoothstep(0.30, 0.8, r) * t;
	iris += (iris_light + vec3(0.16)) * (0.22 * ink(r - 0.60, 0.13, 0.05) * t + 0.34 * ink(r - 0.77, 0.038, 0.035) * t * fine);
	iris = mix(iris, iris_dark * 0.62, smoothstep(0.801, 0.954, r));
	float pupil = length((u - vec2(0.0, 0.056)) * vec2(1.19, 0.94));
	iris = mix(iris, iris_dark * 0.43, 1.0 - smoothstep(0.375, 0.49, pupil));
	iris = mix(iris, iris_dark * 0.72, shade * 0.74);
	// 窗的倒影总在同一侧，顶光被眼睑遮住一部分。
	u.x *= side;
	iris += vec3(0.23, 0.225, 0.26) * dab(u - vec2(0.38, 0.25), vec2(0.37, 0.14));
	float glint = ink(length(u + vec2(0.44, -0.263)), 0.143, aa * 1.23);
	glint += ink(length(u - vec2(0.546,-0.379)), 0.074, aa);
	glint += ink(length(u - vec2(-0.197,0.412)), 0.046, aa);
	iris = mix(iris, vec3(1.34,1.3,1.27), clamp(glint, 0.0, 1.0) * fine);
	iris += vec3(0.64,0.57,0.48) * dab(u - vec2(0.193,-0.627), vec2(0.13,0.04)) * fine;
	return mix(white, iris, 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r));
}


vec3 eyes(vec3 col, vec2 p, float px, float fine) {
	float ot = eye_t * (1.0 - 0.32 * age);
	float ow = eye_w * (1.0 - 0.07 * age);
	vec2 q = vec2((abs(p.x) - eye_gap) / ow, (p.y - eye_h) / ot);
	float aa = min(px / ot, 0.37);
	float x = clamp(q.x, -1.0, 1.0);
	float x2 = x * x;
	float ti = tilt - age * 0.22 + 0.102 - 0.153 * smoothstep(0.53,0.92,age);
	float peak = (0.826 + 0.055 * lash) * (1.0 - x2) * (1.0 + 0.21 * x + 0.25 * x2) + ti * x;
	float lower = (-0.735 + 0.14 * age + 0.05 * smile) * (1.0 - x2) * (1.0 + 0.64 * x2 - 0.055 * x) + ti * x;
	float shut = smoothstep(0.02, 0.92, max(blink, happy));
	float arch = mix(-0.42, 0.622, happy) * (1.0 - x2) + ti * x - 0.145;
	float top = mix(peak, arch, shut);
	float bot = mix(lower, arch, shut);
	float side = sign(p.x);
	float span = 1.0 - smoothstep(1.0 - aa * 0.48, 1.0 + aa * 0.48, abs(q.x));
	float upper = q.y - top;
	float under = q.y - bot;
	float lashline = mix(0.103, 0.135, lash) * (0.25 + 0.88 * smoothstep(-1.0, 0.52, x));
	float wing = ti - 0.145 * shut + (q.x - 1.0) * mix(0.5, 1.12, lash);
	float ink_y = q.y - mix(top, wing, step(1.0, q.x));
	float sweep = (1.0 - smoothstep(0.95, 1.17 + 0.115 * lash, q.x)) * smoothstep(-1.104, -0.81, q.x);
	float width = max(lashline, 0.8 * aa) * sweep;
	float line = ink(ink_y - width * 0.56, width, aa) * step(0.001, sweep);
	// 眼窝、下眼睑和眼尾的暖色，与额头和鼻梁留出的亮面相接。
	float wash = dab(q - vec2(0.16,0.55), vec2(1.11, 0.95)) + 0.58 * dab(q - vec2(0.98,0.0), vec2(0.45, 0.57));
	col = mix(col, lip, wash * (0.24 + 0.103 * lash) * (1.0 - 0.27 * shut));
	col = mix(col, lip, dab(vec2(q.x - 0.74, under + 0.18), vec2(0.46, 0.32)) * 0.33 * fine);
	float inside = span * smoothstep(-aa, aa, under) * (1.0 - smoothstep(-aa, aa, upper));
	col = mix(col, jewel(q, side, top, aa, fine), inside * (1.0 - smoothstep(0.72, 1.0, shut)));
	vec3 dark = mix(line_col, vec3(0.5, 0.18, 0.25), smoothstep(0.71, 1.3, q.x) * 0.45);
	float low = ink(under + 0.023, 0.033, aa) * span * (1.0 - shut);
	col = mix(col, dark, low * (0.22 + 0.62 * smoothstep(0.29, 0.88, q.x)));
	col += vec3(0.19, 0.22, 0.26) * ink(under + 0.084, 0.042, aa) * dab(q - vec2(0.23, -0.71), vec2(0.26, 0.28)) * fine;
	// 睫毛沿着扇面铺开，梢部收笔。
	float flick = stroke(q, vec2(0.72, mix(0.72, 0.42, shut)), vec2(1.08, 0.89 - 0.37 * shut), 0.071, aa);
	flick += stroke(q, vec2(0.86, 0.53 - 0.22 * shut), vec2(1.19, 0.73 - 0.32 * shut), 0.084, aa);
	flick += stroke(q, vec2(0.57, 0.87), vec2(0.74, 1.17), 0.04, aa) * (1.0 - shut);
	flick += stroke(q, vec2(0.841,-0.12), vec2(0.981,-0.31), 0.033, aa) * (1.0 - shut);
	flick += stroke(q, vec2(0.736,-0.29), vec2(0.81,-0.481), 0.022, aa) * (1.0 - shut);
	col = mix(col, dark, clamp(line + flick * lash * fine * (1.0 - shut), 0.0, 1.0));
	float fold = ink(q.y - 0.415 - 0.85 * peak, 0.034, aa) * smoothstep(-0.85, -0.1, x) * (1.0 - smoothstep(0.54, 1.0, x));
	col = mix(col, dark, fold * 0.56 * fine * (1.0 - shut));
	float bag = ink(under + 0.36, 0.032, aa) * smoothstep(-0.37, 0.04, x) * (1.0 - smoothstep(0.58, 0.86, x));
	col = mix(col, dark, bag * (0.22 + 0.35 * age) * fine * (1.0 - shut));
	// 眉头散，眉尾细，难过时内侧随表情抬高。
	float bx = (q.x - 0.046) / 1.07;
	float by = 2.20 + brow_arch * (1.0 - bx * bx) + mix(0.35, 0.143, lash) * (0.54 + 0.46 * smoothstep(0.0, 0.18, age)) * bx - 0.52 * pow(max(0.0, bx - 0.3), 2.0);
	by -= 0.43 * min(0.0, smile) * (1.0 - bx);
	by += smoothstep(0.39, 0.93, age) * (0.35 - 0.36 * bx);
	float bw = brow_w * 0.124 * (1.0 - 0.77 * smoothstep(-0.44, 1.07, bx));
	float taper = smoothstep(-1.06, -0.8, bx) * (1.0 - smoothstep(0.88, 1.1, bx));
	float brow = ink(q.y - by, max(bw, aa * 0.65), aa) * taper;
	col = mix(col, brow_col, brow * (0.9 - 0.10 * lash));
	if (age > 0.5) {
		float crease = stroke(q, vec2(1.09,0.08), vec2(1.47,-0.14), 0.041, aa);
		crease += stroke(q, vec2(1.11,-0.15), vec2(1.34,-0.41), 0.036, aa);
		crease += stroke(q, vec2(-0.11,-1.22),vec2(0.63,-1.16),0.037,aa);
		col = mix(col, lip * 0.74, crease * 0.69 * age * fine);
	}
	return col;
}

vec3 lips(vec3 col, vec2 p, float aa, float fine) {
	float x = p.x / mouth_w;
	float x2 = x * x;
	float line = mouth_h + (0.004 + smile * 0.051) * (x2 - 0.26) - 0.0018 * exp(-x2 * 15.0) + 0.003 * x;
	float y = p.y - line;
	float fade = 1.0 - smoothstep(0.88, 1.06, abs(x));
	float roundness = max(0.0, 1.0 - x2);
	float gap = max(0.0, open) * 0.114 * pow(roundness, 0.63);
	float offset = y + gap;
	float paint = 0.185 + 0.51 * lash;
	col = mix(col, lip, paint * 0.67 * dab(vec2(x, y - 0.003), vec2(0.81,0.027)));
	col = mix(col, lip, paint * 0.63 * dab(vec2(x, offset + 0.016), vec2(0.70,0.024)));
	col = mix(col, lip * 0.7, 0.31 * dab(vec2(x, offset + 0.064), vec2(0.45,0.012)) * fine);
	col += vec3(0.09,0.126,0.14) * dab(vec2(x + 0.18, offset + 0.024), vec2(0.21,0.006)) * fine;
	// 笑时从唇缝连续张开，避免单独切换嘴形时跳一帧。
	vec3 cavity = mix(lip * 0.41, lip, smoothstep(0.48, 0.94, -y / max(0.001, gap)));
	cavity = mix(cavity, vec3(1.0,0.98,0.96), smoothstep(0.39,0.57,open) * smoothstep(-0.023,-0.015,y));
	float aperture = (1.0 - smoothstep(-aa, aa, y)) * smoothstep(-aa, aa, offset) * smoothstep(0.0, aa, gap);
	col = mix(col, cavity, aperture);
	vec3 seam = mix(lip * 0.64, line_col, 0.48);
	float ribbon = ink(y, max(0.0052 * (1.0 - 0.46 * x2), 0.49 * aa), aa) * fade;
	ribbon = max(ribbon, ink(offset, 0.003, aa) * fade * smoothstep(0.01, 0.044, gap));
	float corner = dab(vec2(abs(x) - 0.899, y), vec2(0.123,0.007));
	return mix(col, seam, clamp(corner + ribbon * (0.58 + 0.39 * fine), 0.0, 1.0));
}

void fragment() {
	vec2 p = obj.xy;
	float aa = clamp(0.61 * max(fwidth(p.x), fwidth(p.y)), 0.0006, 0.051);
	float fine = 1.0 - smoothstep(0.009, 0.046, aa);
	float occlusion = texture(fringe, p / vec2(2.0,-2.0) + 0.5).r;
	vec3 col = skin * vec3(1.035, 1.025, 1.027);
	float edge = smoothstep(0.38, 0.89, abs(p.x));
	float temple = smoothstep(-0.12, 0.34, p.y);
	float under = 1.0 - smoothstep(-1.08, -0.73, p.y);
	col *= mix(vec3(1.0), vec3(0.95,0.853,0.87), min(1.0, edge + temple + under));
	if (obj.z > 0.39) {
		float bangs = smoothstep(bang_lat - 0.118, bang_lat + 0.043, p.y) * bang_shadow;
		col *= mix(vec3(1.0), vec3(0.925,0.816,0.848), max(bangs, occlusion * smoothstep(0.38, 0.78, obj.z)));
		// 颧骨处暖，鼻梁与颊心保留亮色。两侧轻微错开，避免镜面花纹。
		vec2 d = vec2(abs(p.x) - eye_gap - 0.105, p.y - eye_h + 0.183 + 0.013 * p.x);
		float cheek = dab(d, vec2(0.255,0.117));
		col = mix(col, blush_col, cheek * blush * 0.69);
		col += vec3(0.07,0.054,0.038) * dab(d + vec2(0.148,0.064), vec2(0.148,0.116));
		for (int i = -1; i < 2; i++) {
			float k = float(i) * 0.043 + 0.011 * p.x;
			float tick = stroke(d, vec2(k, -0.019), vec2(k + 0.022, 0.021), 0.0036, aa);
			col = mix(col, lip, tick * blush * 0.52 * fine);
		}
		if (mole) {
			col = mix(col, line_col, ink(length(p - vec2(0.522,eye_h - 0.13)),0.0097,aa) * 0.91 * fine);
		}
		// 鼻尖下方的三角暖色和窄小反光，轮廓由网格提供。
		vec2 n = p - vec2(0.0,nose_h);
		col = mix(col, lip, dab(n, vec2(0.124,0.086)) * 0.157);
		col = mix(col, lip * 0.8, stroke(n,vec2(-0.026,-0.045),vec2(0.026,-0.057),0.009,aa) * 0.51 * fine);
		col += vec3(0.19,0.22,0.22) * dab(n - vec2(0.011,0.008),vec2(0.019,0.013)) * fine;
		if (age > 0.4) {
			vec2 fold = vec2(abs(p.x),p.y);
			float depth = smoothstep(0.38,0.93,age);
			float hollow = dab(fold - vec2(0.335,eye_h - 0.123),vec2(0.187,0.075));
			float crease = stroke(fold,vec2(0.114,nose_h - 0.067),vec2(0.221,mouth_h - 0.040),0.0047,aa);
			crease += stroke(fold,vec2(mouth_w - 0.004,mouth_h + 0.017),vec2(mouth_w + 0.031,mouth_h - 0.052),0.0042,aa);
			col = mix(col, lip * 0.78, (0.27 * hollow + 0.51 * crease) * fine * depth);
		}
		if (abs(p.y - eye_h) < 0.49) {
			col = eyes(col, p, aa, fine);
		}
		if (abs(p.x) < 0.24 && abs(p.y - mouth_h) < 0.26) {
			col = lips(col, p, aa, fine);
		}
	}
	if (paper > 0.0) {
		col *= 1.0 + (fract(sin(dot(floor(p * 400.0), vec2(12.9, 78.2))) * 43758.5) - 0.5) * 0.04 * paper;
	}
	// 保留剪影和真实的鼻唇高度；正面用大色块，避免灯光把鼻翼和眼窝切碎。
	vec3 plane = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(obj.x * 0.85, obj.y * 0.6, 0.78));
	NORMAL = normalize(mix(NORMAL, plane, smoothstep(0.36, 0.79, obj.z) * 0.64));
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(l), col, mix(1.0, sat, 0.5));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float sh = mix(0.25, 1.0, smoothstep(0.25, 0.75, ATTENUATION));
	float lit = smoothstep(band - soft, band + soft, ndl);
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// 暗面：玫瑰色的一层（不是灰）；亮面：本身也有一点由暗到亮的渐变（像手涂的）
		// 从背后打来的光（只照人的轮廓光）不给暗面垫底：不然夜里月光弱，脸被它垫得又红又亮
		float front = smoothstep(-0.6, -0.2, dot(LIGHT, VIEW));
		vec3 dark = shade_tint * shade_floor * 0.55 * lit_k * front;
		vec3 bright = vec3(lit_k) * mix(0.8, 1.03, smoothstep(0.05, 0.95, ndl));
		vec3 d = mix(dark, bright, lit * sh);
		// 明暗交界那一道透出来的暖红（皮肤的 subsurface）
		float term = exp(-pow(abs(ndl - band) / (soft * 0.9 + 0.05), 2.0));
		d += sss_col * term * sss * lit_k * mix(0.5, 1.0, sh);
		DIFFUSE_LIGHT += lc * d;
	} else {
		// 路灯这类点光只照亮面（和身上一样）
		DIFFUSE_LIGHT += lc * vec3(lit_k) * lit * sh;
	}
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	SPECULAR_LIGHT += lc * vec3(1.0, 0.92, 0.86) * smoothstep(0.62, 0.85, fres) * lit * sh * rim * 0.21;
}
