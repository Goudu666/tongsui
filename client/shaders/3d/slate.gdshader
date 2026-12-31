shader_type spatial;
// 黑板的板面（gear3d.gd 的 own_slate）：左边一幅图，当中几行字跟着粉笔一个一个长出来（study3d.gd 喂 rows），擦的时候从左往右抹掉（wipe），
// 擦过的地方留一层灰。neat 是手上的功夫：生手字歪、行往下出溜。subject 0 几何、函数，1 一首诗；page 换一页字
#include "ink.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"
uniform float rows = 0.0;
uniform float wipe = 0.0;
uniform float page = 0.0;
uniform float neat = 0.5;
uniform int subject = 0;
uniform vec4 lines = vec4(0.32, 0.62, 0.18, 0.15);      // 写字的那几行：左边、右边、头一行多高、一行往下多少（UV）
const vec2 SIZE = vec2(1.714, 1.0);                      // 板子宽高比：算距离用同一把尺
const vec3 BOARD = vec3(0.176, 0.306, 0.267);
const vec3 CHALK = vec3(0.930, 0.925, 0.880);
const vec3 YELLOW = vec3(0.960, 0.800, 0.430);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

float mark(float d, float w, float aa) {
	return 1.0 - smoothstep(w, w + aa, d);
}

// 一个字：格子里四五笔，横多竖少，像字又不是哪个字。p 从 0 到 1
float word(vec2 p, vec2 id) {
	float d = 9.0;
	float r = hash(id);
	d = min(d, seg(p, vec2(0.12, 0.22 + 0.10 * r), vec2(0.88, 0.18 + 0.10 * r)));
	d = min(d, seg(p, vec2(0.50 + 0.22 * (hash(id + 3.1) - 0.5), 0.08), vec2(0.48, 0.92)));
	if (hash(id + 5.7) > 0.35) {
		d = min(d, seg(p, vec2(0.18, 0.55), vec2(0.84, 0.52)));
	}
	if (hash(id + 7.3) > 0.45) {
		d = min(d, seg(p, vec2(0.46, 0.50), vec2(0.12, 0.90)));
		d = min(d, seg(p, vec2(0.52, 0.50), vec2(0.90, 0.90)));
	} else {
		d = min(d, seg(p, vec2(0.14, 0.90), vec2(0.88, 0.88)));
	}
	return d;
}

// 算式里的一个：数字、字母、等号、加号
float sign_(vec2 p, vec2 id) {
	float k = hash(id);
	if (k < 0.16) {
		return min(seg(p, vec2(0.15, 0.42), vec2(0.85, 0.42)), seg(p, vec2(0.15, 0.64), vec2(0.85, 0.64)));
	} else if (k < 0.30) {
		return min(seg(p, vec2(0.18, 0.54), vec2(0.82, 0.54)), seg(p, vec2(0.5, 0.24), vec2(0.5, 0.84)));
	} else if (k < 0.46) {
		return min(seg(p, vec2(0.18, 0.32), vec2(0.80, 0.90)), seg(p, vec2(0.80, 0.32), vec2(0.18, 0.90)));
	} else if (k < 0.60) {
		return min(seg(p, vec2(0.25, 0.14), vec2(0.72, 0.14)), min(seg(p, vec2(0.72, 0.14), vec2(0.40, 0.90)), seg(p, vec2(0.36, 0.52), vec2(0.70, 0.52))));
	} else if (k < 0.78) {
		return abs(length((p - vec2(0.5, 0.52)) * vec2(1.25, 0.95)) - 0.32);
	}
	return min(abs(length((p - vec2(0.46, 0.34)) * vec2(1.1, 1.1)) - 0.20) + step(0.46, p.y) * step(p.x, 0.5), seg(p, vec2(0.66, 0.40), vec2(0.30, 0.90)));
}

void fragment() {
	OWN_DEPTH
	vec2 q = (UV - 0.5) * SIZE;
	float aa = max(fwidth(q.y) * 1.2, 0.0015);
	vec3 c = BOARD * (0.92 + 0.14 * noise(UV * vec2(5.0, 3.0)));
	// 擦过多少回的灰，横着一道一道
	float dust = noise(UV * vec2(3.0, 26.0) + page) * 0.55 + noise(UV * vec2(9.0, 7.0)) * 0.45;
	c = mix(c, CHALK, 0.10 * smoothstep(0.35, 0.85, dust));
	float grain = smoothstep(0.16, 0.42, noise(UV * vec2(420.0, 245.0)));      // 粉笔划在板子上是一粒一粒的
	float ink = 0.0;
	float gold = 0.0;
	float w = 0.0055;
	// 左边那幅图：上一步画好的
	vec2 g = q - vec2((lines.x * 0.5 - 0.5) * SIZE.x - 0.01, 0.0);
	if (subject == 0) {
		vec2 a = vec2(-0.02, -0.27);
		vec2 b = vec2(-0.19, 0.09);
		vec2 d = vec2(0.20, 0.09);
		ink = max(ink, mark(min(seg(g, a, b), min(seg(g, b, d), seg(g, d, a))), w, aa));
		gold = max(gold, mark(seg(g, a, vec2(-0.02, 0.09)), w * 0.8, aa) * step(0.4, fract(g.y * 26.0)));
		gold = max(gold, mark(min(seg(g, vec2(-0.02, 0.055), vec2(0.015, 0.055)), seg(g, vec2(0.015, 0.055), vec2(0.015, 0.09))), w * 0.7, aa));
		vec2 o = g - vec2(-0.02, 0.36);
		ink = max(ink, mark(min(seg(o, vec2(-0.19, 0.0), vec2(0.20, 0.0)), seg(o, vec2(0.0, 0.10), vec2(0.0, -0.18))), w * 0.8, aa));
		float curve = abs(o.y + 0.15 - 5.2 * o.x * o.x) / sqrt(1.0 + 108.0 * o.x * o.x);
		gold = max(gold, mark(curve, w * 0.7, aa) * step(abs(o.x), 0.20) * step(o.y, 0.06));
	} else {
		// 田字格里一个大字
		for (int i = 0; i < 2; i++) {
			vec2 o = g - vec2(0.0, -0.20 + 0.38 * float(i));
			float box = max(abs(o.x), abs(o.y)) - 0.150;
			gold = max(gold, mark(abs(box), w * 0.6, aa));
			gold = max(gold, mark(min(abs(o.x), abs(o.y)), w * 0.4, aa) * step(box, 0.0) * step(0.5, fract((o.x + o.y) * 24.0)));
			ink = max(ink, mark(word(o / 0.24 + 0.5, vec2(3.0 + float(i) * 4.0, page)) * 0.24, w * 1.5, aa) * step(box, -0.01));
		}
	}
	// 当中几行字：写到哪长到哪
	float x = (UV.x - lines.x) / (lines.y - lines.x);
	float slope = (1.0 - neat) * 0.10 * x;
	float y = (UV.y - lines.z) / lines.w + 0.36 - slope;
	float r = floor(y);
	if (x > 0.0 && x < 1.0 && r >= 0.0 && r < 5.0) {
		float many = subject == 0 ? 8.0 : 5.0;
		float cell = floor(x * many);
		float full = subject == 0 ? floor(many * (0.68 + 0.32 * hash(vec2(r, page + 2.0)))) : many;
		vec2 p = vec2(fract(x * many), fract(y) * 1.55);
		p = (p - 0.5) * (1.12 + 0.22 * (hash(vec2(cell, r) + page) - 0.5) * (1.0 - neat)) + 0.5;
		p.y += (hash(vec2(cell + 9.0, r)) - 0.5) * 0.22 * (1.0 - neat);
		float tall = lines.w / 1.55;
		vec2 id = vec2(cell + r * 11.0, page);
		float d = (subject == 0 ? sign_(p, id) : word(p, id)) * tall * 0.86;
		float there = step(r + x, rows) * step(cell, full - 0.5) * step(p.y, 1.05);
		float gone = smoothstep(wipe - 0.04, wipe + 0.02, x);
		if (wipe <= 0.0) {
			gone = 1.0;
		}
		ink = max(ink, mark(d, w * 1.05, aa) * there * gone);
		c = mix(c, CHALK, 0.16 * (1.0 - gone) * (0.4 + 0.6 * dust));
	}
	c = mix(c, YELLOW, gold * mix(0.45, 0.95, grain));
	c = mix(c, CHALK, ink * mix(0.50, 1.0, grain));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += lc * mix(0.45, 1.0, ink_step(0.05, dot(NORMAL, LIGHT))) * mix(0.35, 1.0, smoothstep(0.42, 0.58, ATTENUATION));
	} else {
		vec3 k = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, k * 0.9 * smoothstep(0.15, 0.25, ATTENUATION));
	}
}
