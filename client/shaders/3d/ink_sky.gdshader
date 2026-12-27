shader_type sky;
// 天（docs/ART_DIRECTION.md 第 5 节）：从天边到头顶三个颜色慢慢过；云是画好的一张贴图铺三层（clouds.gdshaderinc），太阳从哪儿来就从哪儿亮；
// 太阳、月亮是一张圆纸片。太阳低了，天边漫开一大片光，往上散几道。
// 颜色全由 stage3d 按时段给，sRGB 原值。辐照度不用天空算（环境光是定死的影色），所以立方体贴图那一遍只画底色。
#include "ink.gdshaderinc"
#include "clouds.gdshaderinc"

uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable, hint_default_transparent;   // sky3d.gd 挂上
uniform float cloud_at = 0.0;      // 从云图的哪儿铺起：换个地方、换一天，头顶的云不是同一朵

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
uniform float galaxy = 0.0;         // 银河：没有城里灯光的地方（草原）夜里才看得见，0 到 1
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
			vec2 spot = vec2(hash2(cell + 11.0), hash2(cell + 19.0)) * 0.6 + 0.2;
			vec2 f = abs(fract(sp) - spot);
			float star = step(sqrt(f.x) + sqrt(f.y), sqrt(s)) * step(0.70, hash2(cell + 2.0)) * step(0.12, h);
			c = mix(c, PAPER, star * mix(0.55, 0.95, smoothstep(0.06, 0.12, s)));
		}
		if (galaxy > 0.0 && night_k > 0.4) {   // 银河：斜着一道，分三层颜色往里亮，当中一条暗缝，里头的星星密
			vec2 g = vec2(az, d.y) - vec2(-0.06, 0.16);
			float along = g.x * 0.80 + g.y * 0.60;
			float off = g.y * 0.80 - g.x * 0.60 + 0.018 * sin(along * 9.0);
			float body = exp(-off * off / 0.0052) * (0.55 + 0.75 * noise2(vec2(along * 9.0, off * 22.0)));
			body -= 0.55 * exp(-off * off / 0.00022) * smoothstep(0.30, 0.62, noise2(vec2(along * 14.0 + 3.0, off * 30.0)));
			float k = galaxy * smoothstep(0.4, 0.9, night_k) * (1.0 - smoothstep(0.42, 0.60, cloud_amt));
			c = mix(c, vec3(0.36, 0.34, 0.72), k * 0.42 * smoothstep(0.16, 0.30, body));
			c = mix(c, vec3(0.62, 0.50, 0.84), k * 0.40 * smoothstep(0.44, 0.56, body));
			c = mix(c, vec3(0.98, 0.86, 0.90), k * 0.42 * smoothstep(0.74, 0.90, body));
			vec2 mp = vec2(az, d.y) * 62.0;
			vec2 mc = floor(mp);
			float dust = step(length(fract(mp) - 0.2 - 0.6 * vec2(hash2(mc + 31.0), hash2(mc + 47.0))), 0.05 + 0.07 * hash2(mc + 5.0)) * step(1.0 - 0.10 - 0.55 * clamp(body, 0.0, 1.0), hash2(mc + 61.0));
			c = mix(c, PAPER, k * dust * 0.85);
		}
		// 日月：一张圆纸片。太阳低的时候，天边横着漫开一大片，再往上散几道光
		vec2 at = vec2(az, d.y / max(-d.z, 0.35));
		vec2 sun = vec2(sd.x, sd.y) / max(-sd.z, 0.05);
		float low = (1.0 - smoothstep(0.07, 0.13, sun.y)) * (1.0 - night_k);
		float dull = smoothstep(0.42, 0.70, cloud_amt);      // 阴天：看不见太阳，云连成片
		vec2 q = at - sun;
		float far_off = length(q);
		c = mix(c, disc_col, low * (1.0 - dull) * 0.62 * exp(-length(q * vec2(0.62, 1.9)) * 4.2));
		float ray = noise2(vec2(atan(q.x, q.y + 0.03) * 5.5, TIME * 0.02)) * noise2(vec2(atan(q.x, q.y + 0.03) * 13.0 + 7.0, 3.0));
		c = mix(c, disc_col, low * (1.0 - dull) * 0.40 * smoothstep(0.22, 0.55, ray) * exp(-far_off * 2.4) * smoothstep(0.05, 0.16, far_off) * smoothstep(-0.03, 0.03, q.y));
		float disc = 1.0 - smoothstep(disc_r - aa, disc_r + aa, far_off);
		c = mix(c, disc_col, 0.30 * exp(-max(far_off - disc_r, 0.0) * 9.0) * (1.0 - 0.5 * night_k) * (1.0 - dull * 0.7));
		c = mix(c, disc_col, disc * (1.0 - dull * 0.85));
		if (cloud_amt > 0.02 && d.y > -0.02) {
			float t = TIME * 0.0016 + cloud_at;
			float k = clamp(cloud_amt * 2.8, 0.0, 1.0);
			vec4 w = cloud_row(cloud_tex, at, t * 0.6, 2.6, 0.05, ROW_HIGH, sun, low, cloud_col, mix(cloud_shadow, mid, 0.55), disc_col);
			c = mix(c, w.rgb, w.a * k * 0.38 * (1.0 - night_k * 0.5));
			w = cloud_row(cloud_tex, at, t + 0.4, 1.45, -0.012, ROW_FAR, sun, low, cloud_col, cloud_shadow, disc_col);
			c = mix(c, mix(w.rgb, horizon, 0.42 - 0.25 * smoothstep(0.0, 0.10, at.y)), w.a * k * 0.92);
			w = cloud_row(cloud_tex, at, t * 1.7, 2.0, 0.035, ROW_NEAR, sun, low, cloud_col, cloud_shadow, disc_col);
			c = mix(c, w.rgb, w.a * k * (1.0 - dull * 0.5));
			if (dull > 0.0) {   // 阴天：一床压低的云，大团深大团浅
				float sheet = noise2(vec2(az * 1.6 + t * 3.0, d.y * 9.0)) * 0.6 + noise2(vec2(az * 4.0 + t * 5.0, d.y * 24.0 + 5.0)) * 0.4;
				c = mix(c, mix(cloud_shadow, cloud_col, smoothstep(0.30, 0.72, sheet)), dull * 0.72 * smoothstep(-0.05, 0.30, h));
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
