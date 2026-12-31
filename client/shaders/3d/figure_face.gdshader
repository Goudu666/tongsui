shader_type spatial;
// 脸：五官直接画在头的正面。UV = 头里的 (x, y)，UV2 = (z, 是不是耳朵)，单位是头半径，原点在头心。
// 画法：上眼线重、眼尾收尖，下眼线只有外侧一截；鼻子一笔，嘴一笔；影子是一整块。
render_mode cull_back, diffuse_lambert;

#include "res://shaders/3d/set_light.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

global uniform float g_night;

uniform float shade_form = 0.6; // 站在影子里还留几成明暗

uniform float own = 0.18;       // 皮肤自带几成光

uniform vec3 skin = vec3(0.98, 0.85, 0.76);
uniform vec3 shade = vec3(0.80, 0.58, 0.56);     // 皮肤的暗面往这里偏（乘在环境光前）
uniform vec3 line_col = vec3(0.10, 0.07, 0.10);
uniform vec3 brow_col = vec3(0.12, 0.10, 0.14);
uniform vec3 iris_dark = vec3(0.05, 0.16, 0.18);
uniform vec3 iris_light = vec3(0.10, 0.62, 0.58);
uniform vec3 lip = vec3(0.72, 0.36, 0.36);
uniform sampler2D fringe : hint_default_black, filter_linear, repeat_disable; // 刘海落在脸上的影
uniform vec3 head_x = vec3(1.0, 0.0, 0.0);
uniform vec3 head_z = vec3(0.0, 0.0, 1.0);

uniform float eye_w = 0.205;
uniform float eye_h = -0.14;
uniform float eye_gap = 0.37;
uniform float lid_up = 0.52;
uniform float lid_low = 0.34;
uniform float tilt = 0.14;       // 外眼角比内眼角高多少
uniform float lash = 0.0;        // 0 男 1 女
uniform float iris_size = 1.0;
uniform float brow_y = 1.12;
uniform float brow_w = 0.15;
uniform float brow_slope = 0.28;
uniform float nose_h = -0.42;
uniform float mouth_h = -0.645;
uniform float mouth_w = 0.15;
uniform float age = 0.0;
uniform float blush = 0.0;
uniform float mole = 0.0;
uniform float plain = 0.0;       // 街坊：眼睛画简单一点

uniform float blink = 0.0;
uniform float happy = 0.0;
uniform float smile = 0.3;
uniform float open = 0.0;
uniform vec2 look = vec2(0.0);
// 表情的零件（0 到 1，由 motion3d 按名字喂；全是 0 就是平常的脸）
uniform float brow_up = 0.0;     // 两道眉一起抬
uniform float brow_knit = 0.0;   // 眉头往中间挤、往下压
uniform float wide = 0.0;        // 上眼皮再睁开
uniform float squint = 0.0;      // 下眼皮顶上来
uniform float round = 0.0;       // 嘴收成小圆口
uniform float flush = 0.0;       // 临时脸红，加在 blush 上
uniform float tear = 0.0;        // 眼角一滴泪

varying vec3 at;
varying float ear;
varying float dim;
varying vec3 eye_dir;               // 从脸往镜头看，头自己的坐标

void vertex() {
	at = vec3(UV, UV2.x);
	ear = UV2.y;
	eye_dir = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz - VERTEX;
	// 太阳投影的时候整个人顺着光往后退一截：地上的影子位置不变，自己身上不落碎影（头发、胳膊、领子的影都是画的）
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX -= (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.75, 0.0)).xyz;
	}
}

float ink(float d, float half_w, float aa) {
	return 1.0 - smoothstep(half_w - aa, half_w + aa, abs(d));
}

float fill(float d, float aa) {
	return smoothstep(-aa, aa, d);
}

// 一笔：a 到 b，中间粗两头尖
float dash(vec2 p, vec2 a, vec2 b, float w, float aa) {
	vec2 v = b - a;
	float t = clamp(dot(p - a, v) / dot(v, v), 0.0, 1.0);
	float k = sin(clamp(t * 0.92 + 0.05, 0.0, 1.0) * PI);
	return ink(length(p - a - v * t), max(w * k, 0.0), aa) * step(0.02, k);
}

vec3 eyes(vec3 c, vec2 p, float px) {
	float sd = sign(p.x);
	vec2 q = vec2(abs(p.x) - eye_gap, p.y - eye_h) / eye_w;
	float aa = px / eye_w * 0.8;
	float x = clamp(q.x, -1.0, 1.0);
	float arc = 1.0 - x * x;
	float old = smoothstep(0.5, 1.0, age);
	float chord = mix(-0.08, tilt, (x + 1.0) * 0.5) - 0.14 * old * smoothstep(0.0, 1.0, x);
	float up = chord + (lid_up - 0.12 * old) * arc * (1.0 - 0.16 * x + 0.18 * x * x);
	float lo = chord - lid_low * arc * (1.0 + 0.30 * x);
	// 眼皮跟着眼珠走：往下看上眼皮落一截，往上看抬一截
	up += (0.16 * wide + 0.20 * clamp(look.y, -1.0, 1.0)) * arc;
	lo += (0.62 * squint - 0.05 * wide) * lid_low * arc;
	up = max(up, lo + 0.10 * arc);
	float shut = clamp(max(blink, happy), 0.0, 1.0);
	float rest = mix(chord - lid_low * 0.55 * arc, chord + 0.42 * arc - 0.12, happy);
	up = mix(up, rest, shut);
	lo = mix(lo, rest, shut);
	float inx = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, abs(q.x));
	float inside = inx * fill(up - q.y, aa) * fill(q.y - lo, aa) * (1.0 - step(0.9, shut));
	if (inside > 0.0) {
		vec3 e = vec3(0.965, 0.955, 0.95);
		vec2 m = q - vec2(-0.05 + look.x * sd * 0.34, 0.03 + look.y * 0.24);
		// 凹眼：虹膜比眼白深一截，侧着看的时候往镜头这边偏，不会贴在脸上被压扁
		vec3 v = normalize(eye_dir);
		m -= clamp(v.xy / max(v.z, 0.35), vec2(-0.9), vec2(0.9)) * vec2(sd, 1.0) * vec2(0.10, 0.05);
		vec2 r = vec2(0.52, 0.66) * iris_size * (1.0 - 0.06 * wide);
		float d = 1.0 - length(m / r);
		float ia = aa / r.x;
		// 虹膜四层：外圈墨、上半暗、下半亮、最底下一弯最亮的；瞳孔里再压一圈
		vec3 deep = iris_dark * 0.75;
		vec3 iris = mix(iris_light, iris_dark, fill(m.y - 0.08 + 0.16 * abs(m.x), aa));
		iris = mix(iris, deep, fill(m.y - 0.27 + 0.10 * abs(m.x), aa));
		vec2 bow = m / r - vec2(0.0, 0.10);
		float glow = fill(0.90 - length(bow), aa * 2.0) * fill(length(bow / vec2(0.92, 0.72)) - 0.90, aa * 2.0) * fill(-m.y - 0.02, aa);
		iris = mix(iris, min(iris_light * 1.55 + 0.16, vec3(1.0)), glow);
		iris = mix(line_col, iris, fill(d - 0.11, ia));
		vec2 pu = m / (r * vec2(0.36, 0.43));
		iris = mix(iris, deep, fill(1.22 - length(pu), ia * 2.0));
		iris = mix(iris, line_col, fill(1.0 - length(pu), ia * 2.0));
		// 高光：左上一大片，右下一小点，都是硬边
		vec2 g = vec2(m.x * sd, m.y);
		iris = mix(iris, vec3(1.0), fill(1.0 - length((g - vec2(-0.16, 0.20)) / vec2(0.155, 0.175)), aa * 6.0));
		iris = mix(iris, vec3(1.0), fill(1.0 - length((g - vec2(0.17, -0.20)) / vec2(0.075, 0.085)), aa * 10.0));
		e = mix(e, iris, fill(d, ia));
		// 上眼睑压在眼白上的影
		e *= mix(vec3(1.0), vec3(0.66, 0.62, 0.76), fill(q.y - up + 0.20 + 0.06 * x, aa));
		c = mix(c, e, inside);
	}
	// 上眼线：内细外粗，出了眼角再挑一笔
	float tail = mix(1.24, 1.46, lash);
	float cx = clamp(q.x, -1.06, tail);
	float yy = q.x > 1.0 ? mix(up, chord, 1.0) + (q.x - 1.0) * mix(0.34, 0.62, lash) * (1.0 - 1.4 * shut) : up;
	float th = mix(0.08, mix(0.22, 0.27, lash), smoothstep(-0.9, 0.75, q.x)) * (1.0 - 0.35 * shut) * mix(1.0, 0.8, plain);
	th *= smoothstep(-1.10, -0.80, q.x) * (1.0 - smoothstep(0.92, tail, q.x));
	th = max(th, aa * 0.9 * step(-1.0, q.x) * step(q.x, 1.0));
	float line = ink(q.y - yy - th * 0.35, th * 0.62, aa) * step(-1.10, q.x) * step(q.x, tail);
	// 下眼线：外侧一截
	float un = ink(q.y - lo, 0.045, aa) * smoothstep(-0.25, 0.45, q.x) * inx * (1.0 - shut);
	// 双眼皮
	float fold = ink(q.y - up - 0.29 - 0.05 * x, 0.017, aa) * smoothstep(-0.45, -0.3, q.x) * (1.0 - smoothstep(0.75, 1.05, q.x)) * (1.0 - shut) * (1.0 - plain);
	float lashes = 0.0;
	if (lash > 0.5) {
		lashes = dash(q, vec2(0.80, up + 0.05), vec2(1.20, up + 0.42), 0.055, aa) + dash(q, vec2(0.52, up + 0.05), vec2(0.80, up + 0.40), 0.045, aa);
		lashes *= 1.0 - shut;
	}
	c = mix(c, line_col, clamp(line + lashes, 0.0, 1.0));
	c = mix(c, line_col, 0.75 * un);
	c = mix(c, mix(skin, line_col, 0.55), fold * 0.6);
	// 眉毛：一笔斜的，难过时眉头往上
	float bx = (q.x + 0.95 + 0.16 * brow_knit) / 2.15;
	float worry = max(0.0, -smile);
	float by = brow_y + brow_slope * bx - 0.24 * smoothstep(0.45, 1.05, bx) + 0.05 * smile + worry * 0.30 * (1.0 - bx) - worry * 0.10 * bx - 0.10 * shut * (1.0 - happy) + 0.10 * happy;
	by += 0.34 * brow_up - brow_knit * (0.30 * (1.0 - bx) - 0.06 * bx);
	float bt = brow_w * (1.0 - 0.75 * smoothstep(0.35, 1.0, bx)) * smoothstep(-0.03, 0.05, bx) * (1.0 - smoothstep(0.96, 1.02, bx));
	c = mix(c, brow_col, ink(q.y - by, bt * 0.5, aa) * step(-0.03, bx) * step(bx, 1.02));
	if (brow_knit > 0.01) {
		// 眉心一道竖纹
		c = mix(c, mix(skin * shade, line_col, 0.35), brow_knit * dash(vec2(abs(p.x), p.y), vec2(0.055, eye_h + eye_w * (brow_y - 0.35)), vec2(0.045, eye_h + eye_w * (brow_y + 0.15)), 0.009, px));
	}
	if (tear > 0.01) {
		vec2 d = vec2(q.x - 0.62, q.y + lid_low + 0.12 + 0.55 * tear);
		float tr = 0.13 * (1.0 - smoothstep(-0.05, 0.30, d.y)) + 0.012;
		float drop = fill(tr - length(vec2(d.x, min(d.y, 0.0))), aa) * step(d.y, 0.30) * step(-0.2, d.y);
		drop *= smoothstep(0.0, 0.25, tear);
		c = mix(c, vec3(0.62, 0.82, 0.92), drop);
		c = mix(c, vec3(1.0), drop * fill(0.045 - length(d - vec2(-0.04, 0.02)), aa));
	}
	if (age > 0.4) {
		// 眼袋、眼尾的纹
		float w = smoothstep(0.4, 1.0, age);
		vec3 crease = mix(skin * 0.72, line_col, 0.25);
		float k = dash(q, vec2(-0.55, lo - 0.30), vec2(0.70, lo - 0.34), 0.030, aa);
		k += old * (dash(q, vec2(1.18, 0.10), vec2(1.62, 0.28), 0.030, aa) + dash(q, vec2(1.18, -0.06), vec2(1.66, -0.06), 0.030, aa) + dash(q, vec2(1.12, -0.24), vec2(1.52, -0.42), 0.026, aa));
		c = mix(c, crease, clamp(k, 0.0, 1.0) * w);
	}
	return c;
}

vec3 mouth(vec3 c, vec2 p, float px) {
	float x = p.x / (mouth_w * (1.0 - 0.55 * round));
	float y = p.y - mouth_h - (smile + 0.12) * (1.0 - round) * 0.046 * (x * x - 0.35) - 0.007 * x * (1.0 - round);
	y -= 0.035 * round * sqrt(max(0.0, 1.0 - x * x));
	float ends = 1.0 - smoothstep(0.94, 1.02, abs(x));
	float gap = max(open * 0.13, 0.075 * round) * sqrt(max(0.0, 1.0 - x * x));
	if (gap > 0.002) {
		float hole = fill(-y, px) * fill(y + gap, px) * ends;
		vec3 in_ = mix(vec3(0.30, 0.09, 0.12), vec3(0.80, 0.36, 0.38), fill(-y - gap * 0.55, px));
		in_ = mix(in_, vec3(0.97), fill(y + 0.022, px) * (1.0 - round));
		c = mix(c, in_, hole);
		c = mix(c, line_col, ink(y + gap, 0.006, px) * ends);
	}
	float th = 0.0055 + 0.0065 * smoothstep(0.55, 0.95, abs(x));
	c = mix(c, line_col, ink(y, max(th, px * 0.7), px) * ends);
	if (lash > 0.5) {
		c = mix(c, lip, 0.55 * fill(-y - gap, px) * fill(y + gap + 0.034 * (1.0 - x * x), px) * step(abs(x), 0.8));
	}
	c = mix(c, skin * shade, 0.9 * dash(vec2(p.x, y + gap), vec2(-0.045, -0.085), vec2(0.045, -0.085), 0.010, px));
	return c;
}

void fragment() {
	OWN_DEPTH
	vec2 p = at.xy;
	float px = max(length(vec2(dFdx(p.x), dFdy(p.x))), length(vec2(dFdx(p.y), dFdy(p.y)))) * 0.75 + 0.0004;
	vec3 c = skin;
	dim = 0.0;
	if (ear > 0.5) {
		c = mix(skin, skin * shade, 0.35);
	}
	if (at.z > 0.02 && ear < 0.5) {
		// 刘海的影
		dim = smoothstep(0.42, 0.58, texture(fringe, vec2(p.x, -p.y) * 0.5 + 0.5).r);
	}
	if (at.z > 0.25 && ear < 0.5) {
		float red = clamp(blush + flush, 0.0, 1.2);
		if (red > 0.0) {
			vec2 b = vec2(abs(p.x) - 0.50, p.y + 0.37);
			c = mix(c, vec3(0.96, 0.55, 0.52), red * 0.55 * (1.0 - smoothstep(0.8, 1.0, length(b / vec2(0.17, 0.085)))));
			for (int i = -1; i < 2; i++) {
				vec2 o = vec2(float(i) * 0.075, 0.0);
				c = mix(c, vec3(0.80, 0.30, 0.32), red * dash(b, o + vec2(-0.02, -0.045), o + vec2(0.02, 0.045), 0.010, px));
			}
		}
		if (age > 0.4) {
			vec3 crease = mix(skin * 0.72, line_col, 0.25);
			vec2 m = vec2(abs(p.x), p.y);
			float w = smoothstep(0.4, 1.0, age);
			float k = dash(m, vec2(0.13, nose_h - 0.02), vec2(0.27, mouth_h + 0.02), 0.012, px);
			k += dash(m, vec2(mouth_w + 0.03, mouth_h - 0.01), vec2(mouth_w + 0.05, mouth_h - 0.11), 0.009, px) * w;
			k += (dash(p, vec2(-0.24, 0.36), vec2(0.26, 0.38), 0.009, px) + dash(p, vec2(-0.18, 0.46), vec2(0.20, 0.47), 0.008, px)) * step(0.8, age);
			c = mix(c, crease, clamp(k, 0.0, 1.0) * w);
		}
		if (mole > 0.5) {
			c = mix(c, line_col, 1.0 - smoothstep(0.013 - px, 0.013 + px, length(p - vec2(0.50, eye_h - 0.15))));
		}
		// 鼻子：鼻底一笔，鼻尖一点亮
		c = mix(c, mix(skin * shade, line_col, 0.45), dash(p, vec2(-0.050, nose_h - 0.040), vec2(0.050, nose_h - 0.034), 0.010, px));
		if (abs(p.y - eye_h) < 0.62) {
			c = eyes(c, p, px);
		}
		if (abs(p.x) < 0.30 && abs(p.y - mouth_h) < 0.26) {
			c = mouth(c, p, px);
		}
	}
	// 人自己带一点光：天再黑脸也看得清（亮处总量不变，不会过曝）
	c = skin_night(c, g_night);
	ALBEDO = c * (1.0 - own);
	EMISSION = own_glow(c * own);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		float sun = mix(shade_form, 1.0, smoothstep(0.42, 0.58, ATTENUATION));
		vec3 hx = normalize((VIEW_MATRIX * vec4(head_x, 0.0)).xyz);
		vec3 hz = normalize((VIEW_MATRIX * vec4(head_z, 0.0)).xyz);
		float across = dot(LIGHT, hx);
		// 脸有自己的光：正面至少吃到三成五，光从脑后来也不会整张脸闷在影里
		float ahead = max(dot(LIGHT, hz), 0.35);
		// 分界线自己画：颧骨往外鼓，眼窝往里收，到下巴收窄
		float bulge = 0.10 * exp(-pow((at.y + 0.30) * 4.0, 2.0)) - 0.07 * exp(-pow((at.y - eye_h) * 6.0, 2.0)) - 0.16 * (1.0 - smoothstep(-0.95, -0.55, at.y));
		float field = at.x * across * 1.05 + ahead * 0.80 + bulge * abs(across) - 0.02;
		// 鼻梁挡住的那一小块三角
		float s = -sign(across);
		vec2 n = vec2(at.x * s, at.y - nose_h);
		float tri = step(0.0, n.x) * step(n.x, 0.085 * (1.0 - clamp((n.y + 0.02) / 0.13, 0.0, 1.0))) * step(-0.035, n.y) * step(0.16, abs(across));
		float front = smoothstep(0.20, 0.42, at.z) * step(ear, 0.5);
		// 正面和侧面两种算法先并成一个场再切，分界线只有一条，不会并出第三块颜色
		float cut = mix((dot(NORMAL, LIGHT) - 0.12) * 0.9, field, front);
		// 边只留一两个像素的抗锯齿，场变得慢的地方（脸侧）也是硬边
		float soft = clamp(fwidth(cut) * 0.8, 0.001, 0.03);
		float lit = smoothstep(-soft, soft, cut) * (1.0 - tri * front);
		lit *= 1.0 - dim;
		DIFFUSE_LIGHT += lc * mix(SKIN_SHADE, vec3(1.0), lit) * sun;
	} else {
		// 脸上不用网点，边也只切一刀
		float v = ATTENUATION * smoothstep(-0.5, 0.1, dot(NORMAL, LIGHT));
		vec3 c = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, c * 0.9 * smoothstep(0.196, 0.204, v) * (1.0 - 0.45 * dim));
	}
}
