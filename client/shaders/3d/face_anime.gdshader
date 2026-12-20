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
varying vec3 head_x;
varying vec3 head_z;

void vertex() {
	obj = VERTEX / radius;
	head_x = normalize(MODELVIEW_MATRIX[0].xyz);
	head_z = normalize(MODELVIEW_MATRIX[2].xyz);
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

// 上半虹膜压进眼睑的阴影，下缘用两截色带和一笔窗光提亮。
vec3 iris_color(vec2 q, float side, float top, float aa, float fine) {
	vec2 center = vec2(-0.058 + look.x * side * 0.327, 0.119 + look.y * 0.39);
	vec2 u = (q - center) / (vec2(mix(0.429, 0.507, lash), mix(1.065, 0.999, lash)) * iris_size);
	float r = length(u);
	float shade = smoothstep(top - 0.51 - aa, top - 0.425 + aa, q.y);
	vec3 white = mix(vec3(1.052, 1.047, 1.04), vec3(0.739, 0.715, 0.82), shade);
	white *= 1.0 - 0.139 * smoothstep(0.65, 1.0, abs(q.x));
	if (r > 1.0 + aa) {
		return white;
	}
	float t = smoothstep(-0.17, 0.91, -u.y);
	vec3 iris = mix(iris_dark, iris_light, 0.184 + t * 0.759);
	float a = atan(u.x + 0.0001, u.y);
	float striae = 0.095 * sin(23.0 * a + r * 3.0) + 0.056 * cos(33.0 * a - r);
	iris *= 1.0 + striae * smoothstep(0.43, 0.62, r) * t * fine;
	float arc = ink(r - 0.709, 0.11, aa) * smoothstep(0.15, 0.54, -u.y);
	iris += (iris_light + vec3(0.205)) * (0.54 * arc * smoothstep(0.03, 0.21, abs(u.x + 0.14)) + 0.15 * t);
	iris = mix(iris, iris_dark * 0.55, smoothstep(0.81, 0.92, r));
	float pupil = length((u + vec2(0.0, 0.018)) * vec2(1.13, 0.89));
	iris = mix(iris, line_col * 0.39, 1.0 - smoothstep(0.379 - aa, 0.449 + aa, pupil));
	iris = mix(iris, iris_dark * 0.67, shade * 0.66);
	u.x *= side;
	float gleam = stroke(u, vec2(-0.715, 0.056), vec2(-0.413, 0.202), 0.104, aa);
	gleam += stroke(u, vec2(0.56, -0.434), vec2(0.636, -0.293), 0.056, aa);
	iris += vec3(0.25, 0.26, 0.31) * dab(u - vec2(0.58, 0.14), vec2(0.338, 0.12));
	iris = mix(iris, vec3(1.32, 1.28, 1.23), min(gleam, 1.0) * fine);
	return mix(white, iris, 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r));
}

// 眉骨下方折线连接上眼睑，眼尾一段急收。睫毛和眨眼共用曲线。
float lid(float x, float ti) {
	float h = mix(0.704, 0.887, lash) + 0.129 * (1.0 - smoothstep(0.0, 0.1, age));
	float arch = (1.0 - x * x) * (1.0 + 0.20 * x + mix(0.71, 0.34, lash) * x * x);
	return h * arch + ti * x;
}

vec3 eyes(vec3 col, vec2 p, float px, float fine) {
	float ot = eye_t * (1.0 - 0.32 * age);
	float ow = eye_w * (1.0 - 0.07 * age);
	vec2 q = vec2((abs(p.x) - eye_gap) / ow, (p.y - eye_h) / ot);
	float aa = min(px / ot, 0.37);
	float x = clamp(q.x, -1.0, 1.0);
	float x2 = x * x;
	float child = 1.0 - smoothstep(0.0, 0.1, age);
	float ti = tilt - 0.25 * age + 0.072 - 0.115 * smoothstep(0.53, 0.92, age);
	float peak = lid(x, ti);
	float lower = (-0.726 + 0.125 * age + 0.149 * smile) * (1.0 - x2) * (1.0 + 0.54 * x2 - 0.11 * x) + ti * x;
	// 看书时上睑跟着眼珠下落，笑时下眼睑抬起。
	float down = max(0.0, -look.y);
	float shut = smoothstep(0.02, 0.92, max(blink, happy));
	shut = mix(shut, 1.0, 0.285 * down);
	float arch = mix(-0.42, 0.622, happy) * (1.0 - x2) + ti * x - 0.145;
	float top = mix(peak, arch, shut);
	float bot = mix(lower, arch, shut);
	float span = 1.0 - smoothstep(1.0 - aa * 0.48, 1.0 + aa * 0.48, abs(q.x));
	float upper = q.y - top;
	float under = q.y - bot;
	float lashline = mix(0.126, 0.15, lash) * (0.41 + 0.68 * smoothstep(-0.89, 0.46, x));
	float wing = ti - 0.145 * shut + (q.x - 1.0) * mix(0.18, 0.94, lash);
	float ink_y = q.y - mix(top, wing, step(1.0, q.x));
	float sweep = (1.0 - smoothstep(0.86, 1.18 + 0.09 * lash, q.x)) * smoothstep(-1.127, -0.88, q.x);
	float width = max(lashline, 0.8 * aa) * sweep;
	float line = ink(ink_y - width * 0.45, width, aa) * step(0.001, sweep);
	float wash = dab(q - vec2(0.18, 0.61), vec2(1.15, 0.98)) + 0.54 * dab(q - vec2(0.98, 0.0), vec2(0.45, 0.57));
	col = mix(col, lip, wash * (0.128 + 0.131 * lash) * (1.0 - 0.27 * shut));
	float socket = stroke(q, vec2(-0.98, 0.63), vec2(-1.26, -0.66), 0.101, aa);
	col = mix(col, lip * 0.71, socket * 0.27 * fine);
	col = mix(col, lip, dab(vec2(q.x - 0.79, under + 0.18), vec2(0.38, 0.3)) * 0.36 * fine);
	float inside = span * smoothstep(-aa, aa, under) * (1.0 - smoothstep(-aa, aa, upper));
	col = mix(col, iris_color(q, sign(p.x), top, aa, fine), inside * (1.0 - smoothstep(0.72, 1.0, shut)));
	vec3 dark = mix(line_col, vec3(0.4, 0.12, 0.14), smoothstep(0.83, 1.25, q.x) * 0.42);
	float low = ink(under + 0.009, 0.049, aa) * span * (1.0 - shut);
	col = mix(col, dark, low * (0.16 + 0.81 * smoothstep(0.32, 0.91, q.x)));
	col += vec3(0.2, 0.245, 0.26) * ink(under + 0.084, 0.042, aa) * dab(q - vec2(0.24, -0.71), vec2(0.25, 0.28)) * fine;
	// 眼线外端压粗，再向外挑起。
	float flick = stroke(q, vec2(0.72, lid(0.72, ti)), vec2(0.962, 1.066), 0.06, aa);
	flick += stroke(q, vec2(0.874, lid(0.874, ti)), vec2(1.185, 0.795), 0.067, aa);
	flick += stroke(q, vec2(0.531, lid(0.531, ti)), vec2(0.672, 1.232), 0.052, aa);
	flick += stroke(q, vec2(0.841, -0.12), vec2(1.006, -0.351), 0.04, aa);
	flick += stroke(q, vec2(0.736, -0.29), vec2(0.829, -0.518), 0.032, aa);
	col = mix(col, dark, clamp(line + flick * lash * fine * (1.0 - 0.71 * child) * (1.0 - smoothstep(0.0, 0.22, shut)), 0.0, 1.0));
	float fold = ink(q.y - 0.434 - 0.89 * peak, 0.042, aa) * smoothstep(-1.0, -0.58, x) * (1.0 - smoothstep(0.14, 0.81, x));
	col = mix(col, dark, fold * 0.69 * fine * (1.0 - shut));
	float bag = ink(under + 0.306, 0.035, aa) * smoothstep(-0.19, 0.27, x) * (1.0 - smoothstep(0.59, 0.79, x));
	col = mix(col, dark, bag * (0.36 + 0.21 * age) * fine * (1.0 - shut));
	// 眉首落笔重，斜挑至眉峰，再向下收细。
	float bx = (q.x - 0.031) / 1.112;
	float by = mix(1.931, 2.08, lash) + brow_arch * (1.0 - bx * bx) + mix(0.389, 0.278, lash) * bx;
	by -= max(bx - 0.375, 0.0) * 0.87;
	by = mix(by, 2.032 + 0.309 * (1.0 - bx * bx) - 0.066 * bx, child);
	// 侧目时靠近视线一侧稍挑眉，难过时向眉心收拢。
	by += 0.13 * look.x * sign(p.x) + 0.17 * look.y;
	by += 0.134 * max(0.0, smile) - 0.43 * min(0.0, smile) * (1.0 - bx);
	by += smoothstep(0.39, 0.93, age) * (0.35 - 0.36 * bx);
	float bw = brow_w * 0.154 * (1.0 - 0.877 * smoothstep(-0.36, 1.07, bx));
	float taper = smoothstep(-1.037, -0.83, bx) * (1.0 - smoothstep(0.94, 1.09, bx));
	float brow = ink(q.y - by, max(bw, aa * 0.65), aa) * taper;
	col = mix(col, brow_col, brow * 0.969);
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
	float line = mouth_h + (0.0008 + smile * 0.049) * (x2 - 0.26) - 0.0018 * exp(-x2 * 15.0) + 0.0037 * x - 0.0021 * sin(4.71 * x);
	float y = p.y - line;
	float fade = 1.0 - smoothstep(0.88, 1.06, abs(x));
	float roundness = max(0.0, 1.0 - x2);
	float gap = max(0.0, open) * 0.114 * pow(roundness, 0.63);
	float offset = y + gap;
	float paint = 0.212 + 0.527 * lash;
	col = mix(col, lip, paint * 0.67 * dab(vec2(x, y - 0.003), vec2(0.85,0.023)));
	col = mix(col, lip, paint * 0.63 * dab(vec2(x, offset + 0.016), vec2(0.68,0.031)));
	float lip_shadow = ink(offset + 0.069 + 0.008 * x, max(0.0, 0.011 - (0.114 * x * x)), aa);
	col = mix(col, line_col, 0.381 * lip_shadow * (1.0 - smoothstep(0.21, 0.37, abs(x))) * fine);
	float rouge = smoothstep(-0.045 - aa, -0.032 + aa, offset - 0.061 * x2) * (1.0 - smoothstep(0.0, 0.013, offset));
	col = mix(col, lip, rouge * lash * 0.53 * fine);
	col += vec3(0.268,0.32,0.36) * dab(vec2(x + 0.18, offset + 0.024), vec2(0.175,0.007)) * fine;
	// 笑时从唇缝连续张开，避免单独切换嘴形时跳一帧。
	vec3 cavity = mix(lip * 0.41, lip, smoothstep(0.48, 0.94, -y / max(0.001, gap)));
	cavity = mix(cavity, vec3(1.0,0.98,0.96), smoothstep(0.39,0.57,open) * smoothstep(-0.023,-0.015,y));
	float aperture = (1.0 - smoothstep(-aa, aa, y)) * smoothstep(-aa, aa, offset) * smoothstep(0.0, aa, gap);
	col = mix(col, cavity, aperture);
	vec3 seam = mix(lip * 0.64, line_col, 0.73);
	float ribbon = ink(y, max(0.0067 * (1.0 - 0.69 * x2), 0.49 * aa), aa) * fade;
	ribbon = max(ribbon, ink(offset, 0.003, aa) * fade * smoothstep(0.01, 0.044, gap));
	ribbon *= 1.0 - 0.66 * fine * dab(vec2(x + 0.45, y), vec2(0.099, 0.024));
	float corner = dab(vec2(abs(x) - 0.899, y), vec2(0.123,0.007));
	return mix(col, seam, clamp(corner + ribbon * (0.58 + 0.39 * fine), 0.0, 1.0));
}

void fragment() {
	vec2 p = obj.xy;
	float aa = clamp(0.61 * max(fwidth(p.x), fwidth(p.y)), 0.0006, 0.051);
	float fine = 1.0 - smoothstep(0.009, 0.046, aa);
	float occlusion = texture(fringe, p / vec2(2.0,-2.0) + 0.5).r;
	vec3 col = skin * vec3(1.07, 1.066, 1.048);
	float edge = smoothstep(0.38, 0.89, abs(p.x));
	float temple = smoothstep(-0.12, 0.34, p.y);
	float under = 1.0 - smoothstep(-1.08, -0.73, p.y);
	col *= mix(vec3(1.0), vec3(0.97,0.913,0.924), min(1.0, edge + temple + under));
	if (obj.z > 0.39) {
		float bangs = smoothstep(bang_lat - 0.118, bang_lat + 0.043, p.y) * bang_shadow;
		col *= mix(vec3(1.0), vec3(0.932,0.788,0.784), max(bangs, smoothstep(0.08, 0.837, occlusion) * smoothstep(0.38, 0.78, obj.z)));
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
		// 鼻尖用两条不同长度的边。侧过脸时让鼻梁轮廓接过这笔线。
		float nasal_scale = mix(0.72, 1.0, smoothstep(0.0, 0.15, age));
		vec2 n = (p - vec2(0.0, nose_h)) / nasal_scale;
		float turn = dot(VIEW, head_x);
		n.x += 0.026 * turn * smoothstep(-0.018, 0.073, -n.y);
		float wedge = min(n.y + 0.062 - abs(n.x + 0.004) * 0.682, -n.y - 0.018 - n.x * 0.123);
		col = mix(col, lip, dab(n, vec2(0.114, 0.078)) * 0.17);
		col = mix(col, lip * 0.703, smoothstep(-aa, aa, wedge) * 0.48 * fine);
		float nostril = stroke(n, vec2(-0.019,-0.046), vec2(-0.072,-0.014), 0.0065, aa);
		nostril += stroke(n, vec2(0.033,-0.043), vec2(0.053,-0.036), 0.0067, aa);
		col = mix(col, line_col, min(1.0, nostril) * 0.781 * fine);
		col += vec3(0.18,0.217,0.182) * dab(n - vec2(0.017,0.007),vec2(0.024,0.012)) * fine;
		if (age > 0.4) {
			vec2 fold = vec2(abs(p.x),p.y);
			float depth = smoothstep(0.38,0.93,age);
			float hollow = dab(fold - vec2(0.335,eye_h - 0.123),vec2(0.187,0.075));
			float crease = stroke(fold,vec2(0.114,nose_h - 0.067),vec2(0.221,mouth_h - 0.040),0.0047,aa);
			crease += stroke(fold,vec2(mouth_w - 0.004,mouth_h + 0.017),vec2(mouth_w + 0.031,mouth_h - 0.052),0.0042,aa);
			col = mix(col, lip * 0.78, (0.27 * hollow + 0.51 * crease) * fine * depth);
		}
		if (abs(p.y - eye_h) < 0.52) {
			col = eyes(col, p, aa, fine);
		}
		if (abs(p.x) < 0.24 && abs(p.y - mouth_h) < 0.26) {
			col = lips(col, p, aa, fine);
		}
	}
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
	float sh = mix(0.25, 1.0, smoothstep(0.25, 0.75, ATTENUATION));
	float lit = smoothstep(band - soft, band + soft, ndl);
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// 在头部坐标里定义分界线。眼窝内收、颧骨向外、下颌变窄，
		// 暗部轮廓沿这条曲线滑动，不受鼻翼的小三角面法线干扰。
		float across = dot(LIGHT, head_x);
		float depth = dot(LIGHT, head_z);
		float lower = smoothstep(-0.074, 0.339, mouth_h - obj.y);
		float hollow = ink(obj.y - eye_h, 0.085, 0.179);
		float cheek = ink(obj.y - nose_h + 0.013, 0.123, 0.169);
		float edge = obj.x * across + depth * (0.821 - lower * 0.245);
		edge += abs(across) * (0.092 * cheek - 0.021 * hollow);
		edge -= 0.082 * lower + 0.047;
		float mask = smoothstep(0.33, 0.622, obj.z);
		float field = mix(ndl - band, edge, mask);
		float blend = mix(soft, 0.03 + 0.237 * paper, mask);
		lit = smoothstep(-blend, blend, field);
		float front = smoothstep(-0.62, -0.18, dot(LIGHT, VIEW));
		vec3 dark = shade_tint * shade_floor * 0.56 * lit_k * front;
		vec3 bright = vec3(lit_k) * mix(0.857, 1.067, smoothstep(-0.16, 0.79, field));
		vec3 d = mix(dark, bright, lit * sh);
		float term = ink(field, blend * 0.95, blend);
		d += sss_col * term * sss * lit_k * sh;
		DIFFUSE_LIGHT += lc * d;
	} else {
		// 路灯这类点光只照亮面（和身上一样）
		DIFFUSE_LIGHT += lc * vec3(lit_k) * lit * sh;
	}
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	fres *= 1.0 - smoothstep(0.56, 0.775, obj.z);
	SPECULAR_LIGHT += lc * vec3(1.0, 0.92, 0.86) * smoothstep(0.62, 0.85, fres) * lit * sh * rim * 0.21;
}
