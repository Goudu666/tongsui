shader_type sky;
// 两台手机拼成的一片夜空（docs/SIDE.md）。两台机器各画各的，拼起来得是一张：所以天不按像素、按「桌面」上的位置画。
// 桌面的一格（u）约一毫米，x 从两块屏中间的缝往右数，y 从两块屏共同的下沿往上数，两边算出来的是同一个数。
// 会动的只认 clock（两台对过的钟），不用 TIME：两台机器的 TIME 不是一回事。
#include "ink.gdshaderinc"

const vec3 LAMP = vec3(0.961, 0.714, 0.180);   // #F5B62E

uniform float reach = 265.0;        // 眼睛离这张桌面多少格（side_set.gd 的镜头用同一个数）
uniform float horizon_y = 22.0;     // 地平线在第几格高
uniform float clock = 0.0;
uniform vec3 left_col : source_color = vec3(0.06, 0.65, 0.58);
uniform vec3 right_col : source_color = vec3(0.90, 0.15, 0.29);
uniform vec2 open_at = vec2(0.0, 33.0);  // 指尖碰上的那一点
uniform float open_r = -20.0;       // 天从那一点漫开，漫到多远了
uniform float party = 0.0;          // 连成了、来回接得多了，整条河亮一口
uniform float px_u = 0.08;          // 一个像素是多少格

float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vn(p);
		p = mat2(vec2(1.62, 1.18), vec2(-1.18, 1.62)) * p + 17.3;
		a *= 0.5;
	}
	return v;
}
// 一层星：格子里撒点。大的是剪出来的四角星，小的是点；每颗自己眨
vec3 stars(vec2 u, float cell, float seed, float keep, float big) {
	vec2 g = floor(u / cell);
	vec2 f = fract(u / cell);
	float r = h21(g + seed);
	if (r > keep) return vec3(0.0);
	vec2 at = vec2(h21(g + seed + 3.1), h21(g + seed + 7.7)) * 0.84 + 0.08;
	vec2 q = (f - at) * cell;
	float k = h21(g + seed + 11.0);
	float s = mix(0.10, 0.30, k * k * k) * big;
	s = max(s, px_u * 0.75);
	float blink = 0.78 + 0.22 * sin(clock * mix(0.8, 2.6, h21(g + seed + 5.0)) + k * 40.0);
	float dot_ = 1.0 - smoothstep(s * 0.5, s * 1.1, length(q));
	if (big > 1.5) {
		vec2 a = abs(q);
		float cross_ = 1.0 - smoothstep(0.72, 1.0, (sqrt(a.x) + sqrt(a.y)) / sqrt(s * 4.6));
		dot_ = max(dot_, cross_);
		dot_ += 0.16 * exp(-length(q) / s * 0.9);
	}
	float warm = h21(g + seed + 13.0);
	vec3 c = mix(vec3(0.72, 0.86, 1.0), vec3(1.0, 0.90, 0.72), smoothstep(0.35, 0.75, warm));
	return c * dot_ * blink * mix(0.45, 1.0, k);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	if (AT_CUBEMAP_PASS || d.z > -0.05) {
		COLOR = vec3(0.10, 0.13, 0.30);
	} else {
		vec2 u = vec2(d.x, d.y) / -d.z * reach + vec2(0.0, horizon_y);
		float h = u.y - horizon_y;
		// 底色：天顶是墨蓝，往下透一点城里的灯
		vec3 c = mix(vec3(0.115, 0.165, 0.40), vec3(0.030, 0.050, 0.165), smoothstep(2.0, 40.0, h));
		c = mix(c, vec3(0.42, 0.25, 0.36), 0.62 * exp(-max(h, 0.0) / 5.5));
		// 漫开的边：毛一点，不是圆规画的
		float rough = (vn(u * 0.11) - 0.5) * 6.0 + (vn(u * 0.42) - 0.5) * 2.4;
		float r = length(u - open_at) + rough;
		float on = 1.0 - smoothstep(open_r - 16.0, open_r, r);
		float side = smoothstep(-46.0, 46.0, u.x + (vn(u * 0.06 + 9.0) - 0.5) * 34.0);
		vec3 tint = mix(left_col, right_col, side);
		float seam = exp(-u.x * u.x / 900.0);     // 两边的颜色在缝上兑到一块儿，兑出灯黄
		tint = mix(tint, LAMP, seam * 0.62);
		tint = mix(tint, vec3(0.50, 0.55, 0.92), 0.30);
		// 银河：斜着从左下流到右上，穿过缝。自己这边没碰上之前只有淡淡一道影子
		float drift = clock * 0.10;
		vec2 w = u + vec2(fbm(u * 0.035 + 3.0), fbm(u * 0.035 + 21.0)) * 17.0 - 8.5;
		float axis = 43.0 + w.x * 0.115 + sin(w.x * 0.021) * 3.4;
		float n = w.y - axis;
		float wide = 10.0 + 3.5 * exp(-u.x * u.x / 2600.0);
		float body = exp(-n * n / (wide * wide));
		float cl = fbm(vec2(w.x * 0.055 - drift * 0.05, w.y * 0.085));
		float fine = fbm(vec2(w.x * 0.16 - drift * 0.12, w.y * 0.22) + 40.0);
		float dens = body * smoothstep(0.24, 0.72, cl * 0.72 + fine * 0.36);
		// 当中那道暗缝
		float rift = smoothstep(0.50, 0.66, fbm(vec2(w.x * 0.042, n * 0.16) + 71.0)) * exp(-pow((n + 1.5) / 7.0, 2.0));
		dens *= 1.0 - 0.86 * rift;
		// 分三档的明暗，档和档之间软一点（孔版印的）
		float lay = 0.40 * smoothstep(0.10, 0.20, dens) + 0.34 * smoothstep(0.30, 0.40, dens) + 0.26 * smoothstep(0.54, 0.64, dens);
		float milk = mix(dens, lay, 0.55);
		float glow = body * 0.34 + exp(-n * n / 900.0) * 0.12;
		float dust = fbm(u * 0.62 + 5.0);           // 细碎的一层：星太密，糊成了沙
		milk *= 0.62 + 0.76 * dust;
		vec3 river = tint * (glow * 0.42 + milk * 0.44) + mix(tint, PAPER, 0.66) * milk * milk * 0.66;
		river *= (0.84 + 0.10 * smoothstep(-120.0, 40.0, u.x)) * (1.0 + 0.55 * party);
		c += river * mix(0.10, 1.0, on);
		// 星：河里密，河外稀
		float room = smoothstep(1.0, 9.0, h);
		vec3 st = stars(u, 1.55, 1.0, 0.08 + 0.62 * body, 0.60) * 0.95;
		st += stars(u, 3.1, 20.0, 0.22 + 0.45 * body, 0.95);
		st += stars(u, 8.3, 50.0, 0.40, 1.9);
		vec3 few = stars(u, 8.3, 50.0, 0.40, 1.9) * 0.75 + stars(u, 3.1, 20.0, 0.10, 1.0) * 0.6;
		c += mix(few, st * (1.0 + 0.5 * party), on) * room;
		// 漫开的那道光边
		float inside = open_r - r;               // 前沿一道细亮线，后头拖一层淡下去的光
		float edge = smoothstep(-0.7, 0.3, inside) * (0.62 * exp(-max(inside, 0.0) / 1.1) + 0.30 * exp(-max(inside, 0.0) / 9.0));
		c += mix(LAMP, tint, 0.45) * edge * (1.0 - smoothstep(90.0, 230.0, open_r));
		COLOR = c;
	}
}
