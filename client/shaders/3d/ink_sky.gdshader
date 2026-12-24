shader_type sky;
// 天（docs/ART_DIRECTION.md 第 5 节）：从天边到头顶三个颜色慢慢过；云是一朵朵摞起来的，顶上接着光、底下发沉，边上毛；高处几丝卷云；
// 太阳、月亮是一张圆纸片，外头一圈淡的光。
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
uniform float town = 0.0;           // 天边一排远楼：城里的图是 1，海边、乡下是 0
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
			if (c.y < 0.0) continue;   // 底在地平线以下的不画，不然露出来的半截被齐齐切断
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

// 天边的远楼。返回 x = 这一格楼多高，y = 这栋楼的随机数。宽窄不一，栋和栋之间留缝
vec2 block(float u, float seed) {
	float id = floor(u);
	float f = fract(u);
	float r = hash2(vec2(id, seed));
	float tall = mix(0.35, 1.0, r * r) * step(0.12 * hash2(vec2(id, seed + 3.0)), f);
	// 楼顶上再冒一截：水箱、楼梯间
	tall += 0.10 * step(0.5, hash2(vec2(id, seed + 5.0))) * step(abs(f - 0.5), 0.16);
	return vec2(tall, r);
}

// 横着看到天的哪一段。正前方是 x / -z；转过三十四度以后接着匀匀地往外走，不然侧着拍（过肩镜头）云会拉成一条条竖道
float across(vec3 d) {
	float yaw = atan(d.x, -d.z);
	float k = clamp(yaw, -0.6, 0.6);
	return tan(k) + (yaw - k) * 1.468;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y / max(sky_height, 0.01);
	float az = across(d);
	vec3 sd = normalize(sun_dir);
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(horizon, mid, step(0.3, h));
	} else {
		float px = dot_px;
		// 三个颜色，刷子横着抹过去的：交界处高低不平
		float brush = noise2(vec2(az * 3.0, d.y * 60.0)) * 0.5 + noise2(vec2(az * 9.0 + 3.0, d.y * 160.0)) * 0.3 - 0.4;
		vec3 c = mix(horizon, mid, smoothstep(0.02, 0.58, h + brush * 0.10));
		c = mix(c, zenith, smoothstep(0.50, 1.35, h + brush * 0.12));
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
		c = mix(c, disc_col, 0.30 * exp(-max(length(q) - disc_r, 0.0) * 9.0) * (1.0 - 0.5 * night_k));
		c = mix(c, disc_col, disc);
		// 卷云：高处几丝，斜着拉长
		{
			vec2 cp = vec2(az * 2.2 + d.y * 5.0 + TIME * 0.002, d.y * 26.0 - az * 1.5);
			float wisp = noise2(cp) * 0.55 + noise2(cp * vec2(2.3, 2.9) + 7.0) * 0.30 + noise2(cp * vec2(6.0, 5.0)) * 0.15;
			float room = noise2(vec2(az * 1.3 + 5.0, d.y * 5.0));
			c = mix(c, mix(cloud_col, mid, 0.25), 0.55 * smoothstep(0.50, 0.85, wisp) * smoothstep(0.35, 0.75, room) * smoothstep(0.25, 0.7, h) * (1.0 - night_k * 0.6));
		}
		// 云：远的一层小、压着天边；近的一层大
		float t = TIME * 0.006;
		if (cloud_amt > 0.02 && h > 0.0) {
			for (int k = 0; k < 2; k++) {
				float far = 1.0 - float(k);
				float sc = mix(3.0, 6.5, far) * 0.2 / max(sky_height, 0.05);
				vec2 p = vec2(az * sc * 0.72 + t * (1.0 + float(k)) + 13.0 * float(k), d.y * sc - mix(0.55, 0.10, far));
				// 边上毛一点：拿噪声把查的位置推一推
				vec2 ragged = vec2(noise2(p * 7.0), noise2(p * 7.0 + 31.0)) - 0.5;
				ragged += (vec2(noise2(p * 19.0), noise2(p * 19.0 + 13.0)) - 0.5) * 0.45;
				vec2 pw = p + ragged * 0.085;
				float edge = puffs(pw, 17.0 * float(k) + 4.0);
				float w = aa * sc;
				float body = smoothstep(-w, w + 0.022, edge);
				// 往光那边（右上）探一步：还在云里就是背光的，越往里越沉；三档颜色，档和档之间软一点
				float inner = puffs(pw + vec2(0.09, 0.10), 17.0 * float(k) + 4.0);
				float dark = smoothstep(-0.02, 0.16, inner) * 0.75 + smoothstep(0.10, 0.30, inner) * 0.25;
				vec3 lit = mix(cloud_col, PAPER, 0.35 * (1.0 - night_k));
				vec3 cc = mix(lit, cloud_shadow, dark * 0.85);
				cc = mix(cc, mix(cloud_shadow, horizon, 0.45), 0.55 * (1.0 - smoothstep(0.0, 0.10, edge)) * step(0.0, inner) * 0.6);
				cc = mix(cc, mid, 0.35 * far);
				c = mix(c, cc, body);
			}
		}
		// 往下看过了天边：越低越沉，不是一整块平的
		c = mix(c, mix(horizon, cloud_shadow, 0.45) * 0.72, 1.0 - smoothstep(-0.9, 0.0, h + brush * 0.1));
		if (town > 0.0 && h < 0.8) {
			for (int k = 0; k < 2; k++) {
				float n = float(k);
				float dense = mix(17.0, 11.0, n);
				vec2 b = block(az * dense + n * 4.3, 21.0 + n * 9.0);
				float top = b.x * mix(0.105, 0.062, n);
				float in_b = 1.0 - smoothstep(top - aa * 0.7, top + aa * 0.7, d.y);
				vec3 wall = mix(horizon, cloud_shadow * 0.62, mix(0.34, 0.62, n)) * mix(1.0, 0.72, night_k);
				wall = mix(wall, horizon, 0.45 * (1.0 - smoothstep(-0.02, 0.05, d.y)) * (1.0 - n));   // 楼脚下有一层薄雾
				// 夜里零星几扇窗
				vec2 w = vec2(fract(az * dense + n * 4.3) * 5.0, d.y * 95.0);
				vec2 wf = abs(fract(w) - 0.5);
				float lit = step(0.80, hash2(floor(w) + b.y * 91.0)) * step(wf.x, 0.26) * step(wf.y, 0.28) * step(-0.05, d.y) * step(d.y, top - 0.006);
				wall = mix(wall, vec3(0.98, 0.78, 0.46), lit * night_k * mix(0.45, 0.75, n) * clamp(0.0016 / aa, 0.0, 1.0));
				c = mix(c, wall, in_b * town);
			}
		}
		COLOR = c;
	}
}
