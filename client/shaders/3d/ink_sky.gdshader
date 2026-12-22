shader_type sky;
// 天（docs/ART_DIRECTION.md 第 5 节）：三块平色，交界处一条网点；云是剪出来的，一块亮一块影；太阳、月亮是一张圆纸片。
// 颜色全由 stage3d 按时段给，sRGB 原值。辐照度不用天空算（环境光是定死的影色），所以立方体贴图那一遍只画底色。
#include "ink.gdshaderinc"

uniform vec3 zenith : source_color = vec3(0.16, 0.42, 0.86);
uniform vec3 mid : source_color = vec3(0.42, 0.68, 0.95);
uniform vec3 horizon : source_color = vec3(0.84, 0.93, 0.99);
uniform vec3 disc_col : source_color = vec3(0.965, 0.945, 0.902);
uniform vec3 cloud_col : source_color = vec3(0.965, 0.945, 0.902);
uniform vec3 cloud_shadow : source_color = vec3(0.45, 0.55, 0.75);
uniform vec3 sun_dir = vec3(0.3, 0.1, -1.0);
uniform float disc_r = 0.05;       // 日月的半径（弧度上下）
uniform float cloud_amt = 0.45;
uniform float night_k = 0.0;
uniform float dot_px = 5.0;         // 网点一格多少像素，stage3d 按分辨率给
uniform float sky_height = 0.2;    // 画面里能看到多高的天（方向的 y），三块颜色按它铺

float hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
// 一朵朵圆头摞起来的云：格子里撒圆，底下切平。返回离云边多远（正 = 在云里）
float puffs(vec2 p, float seed) {
	float best = -1.0;
	vec2 cell = floor(p);
	for (int y = -1; y <= 0; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			float r = hash2(c + seed);
			if (r > cloud_amt) continue;
			vec2 at = c + vec2(0.5 + 0.3 * (hash2(c + seed + 3.0) - 0.5), 0.12 + 0.3 * hash2(c + seed + 5.0));
			vec2 q = p - at;
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float rr = mix(0.16, 0.34, hash2(c + fk * 1.7 + seed)) * (1.0 - 0.22 * abs(fk - 2.0));
				vec2 o = vec2((fk - 2.0) * 0.30, rr * 0.55);
				float d = rr - length((q - o) * vec2(0.82, 1.0));
				best = max(best, min(d, q.y * 1.4));
			}
		}
	}
	return best;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y / max(sky_height, 0.01);
	float az = d.x / max(-d.z, 0.05);
	vec3 sd = normalize(sun_dir);
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(horizon, mid, step(0.3, h));
	} else {
		float px = dot_px;
		// 三块颜色，交界用网点过渡
		vec3 c = mix(horizon, mid, ink_dots(FRAGCOORD.xy, px, smoothstep(0.14, 0.46, h)));
		c = mix(c, zenith, ink_dots(FRAGCOORD.xy + px * 0.5, px, smoothstep(0.62, 1.05, h)));
		float aa = fwidth(az) * 1.2;
		// 星星：剪出来的四角星，大小、位置都错开，不闪
		if (night_k > 0.4) {
			vec2 sp = vec2(az, d.y) * 15.0;
			vec2 cell = floor(sp);
			float s = mix(0.05, 0.15, pow(hash2(cell + 7.0), 3.0));
			vec2 at = vec2(hash2(cell + 11.0), hash2(cell + 19.0)) * 0.6 + 0.2;
			vec2 f = abs(fract(sp) - at);
			float star = step(sqrt(f.x) + sqrt(f.y), sqrt(s)) * step(0.70, hash2(cell + 2.0)) * step(0.12, h);
			c = mix(c, PAPER, star * mix(0.55, 0.95, smoothstep(0.06, 0.12, s)));
		}
		// 日月：一张圆纸片
		vec2 q = vec2(az - sd.x / max(-sd.z, 0.05), d.y / max(-d.z, 0.05) - sd.y / max(-sd.z, 0.05));
		float disc = 1.0 - smoothstep(disc_r - aa, disc_r + aa, length(q));
		c = mix(c, disc_col, disc);
		// 云：远的一层小、压着天边；近的一层大
		float t = TIME * 0.006;
		if (cloud_amt > 0.02 && h > 0.0) {
			for (int k = 0; k < 2; k++) {
				float far = 1.0 - float(k);
				float sc = mix(3.0, 6.5, far) * 0.2 / max(sky_height, 0.05);
				vec2 p = vec2(az * sc * 0.72 + t * (1.0 + float(k)) + 13.0 * float(k), d.y * sc - mix(0.55, 0.10, far));
				float edge = puffs(p, 17.0 * float(k) + 4.0);
				float w = aa * sc;
				float body = smoothstep(-w, w, edge);
				// 影子那一块：往左下偏一点再剪一刀
				float inner = puffs(p + vec2(0.10, -0.09), 17.0 * float(k) + 4.0);
				float dark = 1.0 - smoothstep(-w, w, inner);
				vec3 cc = mix(cloud_col, cloud_shadow, dark);
				cc = mix(cc, mid, 0.35 * far);
				c = mix(c, cc, body);
			}
		}
		if (h < 0.0) c = horizon;
		COLOR = c;
	}
}
