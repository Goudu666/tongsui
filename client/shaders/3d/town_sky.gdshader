shader_type sky;
// 四面都能看的天（横版那张 ink_sky 正面朝北，转到身后有一道接缝，太阳也只能画在前头）。
// 颜色、云、星星的画法和 ink_sky 一套；换了三样：横着一圈接得上、日月在真的方向上、天边的城每一面不一样。
#include "ink.gdshaderinc"
#include "clouds.gdshaderinc"

uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable, hint_default_transparent;
uniform float cloud_at = 0.0;
uniform vec3 zenith : source_color = vec3(0.16, 0.42, 0.86);
uniform vec3 mid : source_color = vec3(0.42, 0.68, 0.95);
uniform vec3 horizon : source_color = vec3(0.84, 0.93, 0.99);
uniform vec3 disc_col : source_color = vec3(0.965, 0.945, 0.902);
uniform vec3 cloud_col : source_color = vec3(0.965, 0.945, 0.902);
uniform vec3 cloud_shadow : source_color = vec3(0.45, 0.55, 0.75);
uniform vec3 sun_dir = vec3(0.3, 0.1, -1.0);     // 朝太阳（月亮）
uniform float disc_r = 0.05;
uniform float cloud_amt = 0.45;
uniform float night_k = 0.0;
uniform float dot_px = 5.0;
uniform float sky_height = 0.55;   // 三个颜色铺到多高：跟在人后头的镜头抬得起来，天看得比横版高
uniform float low = 0.0;           // 太阳多低（1 贴着天边）

float hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
// 横着一圈 n 格，接得上
float ring_noise(vec2 p, float n) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, n);
	float x1 = mod(i.x + 1.0, n);
	return mix(mix(hash2(vec2(x0, i.y)), hash2(vec2(x1, i.y)), f.x), mix(hash2(vec2(x0, i.y + 1.0)), hash2(vec2(x1, i.y + 1.0)), f.x), f.y);
}
vec2 block(float u, float n, float seed) {
	float id = mod(floor(u), n);
	float f = fract(u);
	float r = hash2(vec2(id, seed));
	float tall = mix(0.35, 1.0, r * r) * step(0.12 * hash2(vec2(id, seed + 3.0)), f);
	tall += 0.10 * step(0.5, hash2(vec2(id, seed + 5.0))) * step(abs(f - 0.5), 0.16);
	return vec2(tall, r);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y / max(sky_height, 0.01);
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(horizon, mid, step(0.3, h));
	} else {
		float turn = atan(d.x, -d.z) / 6.2831853 + 0.5;      // 0..1 一圈，正北是 0.5，接缝在正南
		float brush = ring_noise(vec2(turn * 18.0, d.y * 40.0), 18.0) * 0.5 + ring_noise(vec2(turn * 56.0, d.y * 110.0), 56.0) * 0.3 - 0.4;
		vec3 c = mix(horizon, mid, smoothstep(0.02, 0.52, h + brush * 0.10));
		c = mix(c, zenith, smoothstep(0.42, 1.25, h + brush * 0.12));
		vec3 sd = normalize(sun_dir);
		float off = acos(clamp(dot(d, sd), -1.0, 1.0));      // 离日月多远（弧度）
		float dull = smoothstep(0.42, 0.70, cloud_amt);
		if (night_k > 0.4) {
			vec2 sp = vec2(turn * 96.0, d.y * 15.0);
			vec2 cell = floor(sp);
			float s = mix(0.05, 0.15, pow(hash2(cell + 7.0), 3.0));
			vec2 spot = vec2(hash2(cell + 11.0), hash2(cell + 19.0)) * 0.6 + 0.2;
			vec2 f = abs(fract(sp) - spot);
			float star = step(sqrt(f.x) + sqrt(f.y), sqrt(s)) * step(0.66, hash2(cell + 2.0)) * step(0.10, h) * step(d.y, 0.86);
			c = mix(c, PAPER, star * mix(0.55, 0.95, smoothstep(0.06, 0.12, s)) * (1.0 - dull));
		}
		// 太阳低的时候那一头整片漫开，往上散几道
		float side = max(dot(normalize(d.xz + vec2(1e-4)), normalize(sd.xz + vec2(1e-4))), 0.0);
		float day_low = low * (1.0 - night_k) * (1.0 - dull);
		c = mix(c, disc_col, day_low * 0.66 * pow(side, 2.2) * exp(-abs(d.y - sd.y * 0.6) * 5.0));
		vec3 rt = normalize(cross(sd, vec3(0.0, 1.0, 0.0)));
		vec3 ut = cross(rt, sd);
		vec2 q = vec2(dot(d, rt), dot(d, ut));
		float ang = atan(q.x, q.y + 0.02) / 6.2831853 + 0.5;
		float ray = ring_noise(vec2(ang * 34.0, TIME * 0.02), 34.0) * ring_noise(vec2(ang * 82.0, 3.0), 82.0);
		c = mix(c, disc_col, day_low * 0.34 * smoothstep(0.22, 0.55, ray) * exp(-off * 2.6) * smoothstep(0.05, 0.16, off) * smoothstep(-0.03, 0.05, q.y));
		c = mix(c, disc_col, 0.34 * exp(-max(off - disc_r, 0.0) * 7.0) * (1.0 - 0.45 * night_k) * (1.0 - dull * 0.7));
		float aa = 0.0025;
		c = mix(c, disc_col, (1.0 - smoothstep(disc_r - aa, disc_r + aa, off)) * (1.0 - dull * 0.85));
		if (cloud_amt > 0.02 && d.y > -0.02) {
			// 云贴在一个很大的圆筒上：横着一圈正好铺几张贴图
			vec2 at = vec2(turn * 6.2831853, d.y / max(length(d.xz), 0.30));
			float yaw_s = atan(sd.x, -sd.z) + 3.14159265;
			vec2 sun = vec2(yaw_s, sd.y / max(length(sd.xz), 0.30));
			sun.x += 6.2831853 * step(3.1416, at.x - sun.x) - 6.2831853 * step(3.1416, sun.x - at.x);
			float t = TIME * 0.0016 + cloud_at;
			float k = clamp(cloud_amt * 2.8, 0.0, 1.0);
			vec4 w = cloud_row(cloud_tex, at, t * 0.6, 6.2831853 / 2.0, 0.16, ROW_HIGH, sun, low, cloud_col, mix(cloud_shadow, mid, 0.55), disc_col);
			c = mix(c, w.rgb, w.a * k * 0.34 * (1.0 - night_k * 0.5));
			w = cloud_row(cloud_tex, at, t + 0.4, 6.2831853 / 4.0, 0.02, ROW_FAR, sun, low, cloud_col, cloud_shadow, disc_col);
			c = mix(c, mix(w.rgb, horizon, 0.42 - 0.25 * smoothstep(0.0, 0.14, at.y)), w.a * k * 0.92);
			w = cloud_row(cloud_tex, at, t * 1.7, 6.2831853 / 2.0, 0.10, ROW_NEAR, sun, low, cloud_col, cloud_shadow, disc_col);
			c = mix(c, w.rgb, w.a * k * (1.0 - dull * 0.5));
			if (dull > 0.0) {
				float sheet = ring_noise(vec2(turn * 10.0, d.y * 6.0 + t * 3.0), 10.0) * 0.6 + ring_noise(vec2(turn * 26.0, d.y * 15.0 + 5.0), 26.0) * 0.4;
				c = mix(c, mix(cloud_shadow, cloud_col, smoothstep(0.30, 0.72, sheet)), dull * 0.72 * smoothstep(-0.05, 0.30, h));
			}
		}
		c = mix(c, mix(horizon, cloud_shadow, 0.45) * 0.72, 1.0 - smoothstep(-0.9, 0.0, h + brush * 0.1));
		// 天边的城：北边厂房矮、东边高楼多、南边洋房尖顶。两层，远的淡
		if (d.y < 0.16) {
			for (int k = 0; k < 2; k++) {
				float n = float(k);
				float count = mix(104.0, 70.0, n);
				float u = turn * count + n * 0.3;
				vec2 b = block(u, count, 21.0 + n * 9.0);
				float sway = 0.62 + 0.38 * sin(turn * 6.2831853 * 3.0 + 1.0 + n * 2.0);
				float top = b.x * mix(0.088, 0.050, n) * sway;
				float in_b = 1.0 - smoothstep(top - 0.0012, top + 0.0012, d.y);
				vec3 wall = mix(horizon, cloud_shadow * 0.62, mix(0.30, 0.52, n)) * mix(1.0, 0.72, night_k);
				wall = mix(wall, horizon, 0.45 * (1.0 - smoothstep(-0.02, 0.05, d.y)) * (1.0 - n));
				vec2 w = vec2(fract(u) * 5.0, d.y * 95.0);
				vec2 wf = abs(fract(w) - 0.5);
				float lit = step(0.80, hash2(floor(w) + b.y * 91.0)) * step(wf.x, 0.26) * step(wf.y, 0.28) * step(-0.05, d.y) * step(d.y, top - 0.006);
				c = mix(c, mix(wall, vec3(0.98, 0.78, 0.46), lit * night_k * mix(0.45, 0.75, n)), in_b);
			}
		}
		COLOR = c;
	}
}
