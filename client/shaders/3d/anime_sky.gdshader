shader_type sky;
// 实时 3D 的日漫电影级天空：
// 三段通透渐变（天顶钴蓝 → 半空天蓝/粉紫 → 地平线雾光）+ 太阳光晕与日盘
// + 程序化积雨云/棉朵云（受光暖白/桃粉云顶、冷蓝紫云底、亮银金边，随 time_s 缓缓漂移；轻量 3-octave FBM）
// + night_k > 0.35 时清爽星点与柔和月晕（先画星月再叠云，云层自然遮挡）。
// 注意：GLES3 兼容渲染器下所有 smoothstep(a, b, x) 严格保证 a < b，哈希不用 sin。

uniform vec3 zenith : source_color = vec3(0.16, 0.42, 0.86);
uniform vec3 mid : source_color = vec3(0.42, 0.68, 0.95);
uniform vec3 horizon : source_color = vec3(0.84, 0.93, 0.99);
uniform vec3 glow : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 sun_dir = vec3(0.3, 0.5, -0.8);          // 指向太阳（夜晚指向月亮）
uniform float sun_cos = 0.99984;                       // 太阳盘半径余弦
uniform float glow_k = 1.0;
uniform vec3 cloud_col : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shadow : source_color = vec3(0.62, 0.72, 0.90);
uniform float cloud_amt = 0.52;
uniform float night_k = 0.0;
uniform float sky_height = 0.11;

// 不用 sin 的哈希：避免移动端大坐标精度块状伪影
float hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 轻量 3-octave FBM：移动端流畅，层次饱满
float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += a * noise2(p);
		p = rot * p * 2.05 + vec2(1.9, 4.7);
		a *= 0.5;
	}
	return v;
}

float star_layer(vec2 sp, float density, float t) {
	vec2 cell = floor(sp);
	vec2 f = fract(sp) - 0.5;
	float r = hash2(cell);
	vec2 offs = (vec2(hash2(cell + vec2(17.3, 9.1)), hash2(cell + vec2(4.7, 29.3))) - 0.5) * 0.62;
	float dist = length(f - offs);
	float twinkle = 0.72 + 0.28 * sin(t * (1.1 + r * 2.4) + r * 47.0);
	return step(density, r) * (1.0 - smoothstep(0.0, 0.14, dist)) * twinkle;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	// 移轴舞台只露出一小段天，云底与色带跟镜头变高，光源方向仍在世界坐标里。
	float h = d.y * (0.45 / sky_height);
	float time_s = TIME;
	vec3 sd = length(sun_dir) > 0.001 ? normalize(sun_dir) : vec3(0.3, 0.5, -0.8);

	// 1. 三段通透天空渐变
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.22, h));
	c = mix(c, zenith, smoothstep(0.12, 0.47, h));

	// 2. 地平线大气雾带与太阳方位暖光
	float s = max(dot(d, sd), 0.0);
	vec2 dh = length(d.xz) > 1e-4 ? normalize(d.xz) : vec2(0.0, -1.0);
	vec2 sh = length(sd.xz) > 1e-4 ? normalize(sd.xz) : vec2(0.0, -1.0);
	float az = max(dot(dh, sh), 0.0);
	float mist = exp(-abs(h - 0.015) * 18.0);
	c += glow * (0.02 + 0.08 * pow(max(az, 0.0001), 3.0)) * mist * glow_k;

	// 3. 太阳光晕与日盘（白昼 / 晨昏）
	c += glow * (pow(max(s, 0.0001), 6.0) * 0.055 + pow(max(s, 0.0001), 46.0) * 0.12 + pow(max(s, 0.0001), 520.0) * 0.42) * glow_k;
	float sun_disc = smoothstep(sun_cos - 0.000064, sun_cos, s);
	c += vec3(1.0, 0.96, 0.86) * sun_disc * 1.4 * glow_k * smoothstep(-0.02, 0.06, h);

	// 4. 夜晚星点与柔和月晕（仅在 night_k > 0.35 且地平线以上计算，省手机性能）
	if (!AT_CUBEMAP_PASS && night_k > 0.35 && h > 0.02) {
		float clear_sky = 1.0 - smoothstep(0.68, 0.95, cloud_amt);
		float star_k = smoothstep(0.35, 0.85, night_k) * smoothstep(0.03, 0.28, h) * clear_sky;
		vec2 sp = vec2(d.x, d.y) * 2.4;
		float st1 = star_layer(sp * 32.0, 0.945, time_s);
		float st2 = star_layer(sp * 58.0 + vec2(11.3, 7.1), 0.968, time_s * 0.85) * 0.65;
		vec3 st_tint = mix(vec3(0.80, 0.89, 1.0), vec3(1.0, 0.94, 0.84), hash2(floor(sp * 32.0) + vec2(3.1, 13.7)));
		c += st_tint * (st1 + st2) * star_k * 0.95;

		float moon_k = smoothstep(0.35, 0.85, night_k) * smoothstep(0.0, 0.09, h) * (0.25 + 0.75 * clear_sky);
		float moon_halo = pow(max(s, 0.0001), 14.0) * 0.14 + pow(max(s, 0.0001), 150.0) * 0.26;
		float moon_disc = smoothstep(0.99971, 0.99981, s);
		c += vec3(0.68, 0.78, 0.98) * moon_halo * moon_k;
		c += vec3(0.96, 0.95, 0.90) * moon_disc * moon_k * 0.64;
	}

	// 5. 积雨云 / 棉朵云（地平线以上且 cloud_amt > 0.01 时计算）
	if (!AT_CUBEMAP_PASS && h > 0.01 && cloud_amt > 0.01) {
		vec2 cp = vec2(d.x * 8.4, h * 5.6 + 1.8 + d.z * 2.5);
		vec2 wind = vec2(time_s * 0.011, time_s * 0.0035);
		vec2 uv_c = cp * vec2(0.82, 1.05) + wind;
		vec2 sun_step = sh * 0.13;

		float wisps = noise2(uv_c * vec2(3.8, 12.0));
		float n_base = fbm3(uv_c) + (wisps - 0.5) * 0.095;
		float n_sun = fbm3(uv_c + sun_step);

		// 云量阈值：晴朗午后朵朵立体积云，阴雨铺成柔和灰蓝云幕
		float thresh = mix(0.76, 0.20, clamp(cloud_amt, 0.0, 1.0));
		float band = smoothstep(0.015, 0.13, h) * (1.0 - smoothstep(0.58, 0.95, h) * 0.35);
		float c_alpha = smoothstep(thresh, thresh + 0.19, n_base) * band;

		// 朝太阳侧受光面 + 云底冷蓝紫阴影 + 银金透边
		float lit_diff = clamp((n_base - n_sun) * 3.8 + 0.50, 0.0, 1.0);
		float top_lift = smoothstep(0.05, 0.26, h);
		float shade_k = clamp(lit_diff * 0.74 + top_lift * 0.26, 0.0, 1.0);
		vec3 cc = mix(cloud_shadow, cloud_col, shade_k);

		// 迎光薄边：银金 / 桃粉镶边（傍晚最梦幻）
		float thin_edge = smoothstep(0.04, 0.32, c_alpha) * (1.0 - smoothstep(0.36, 0.92, c_alpha));
		float sun_wrap = pow(max(s, 0.0001), 3.2);
		cc = mix(cc, glow * 1.12, sun_wrap * 0.30 * glow_k);
		cc += glow * thin_edge * (0.20 + 0.65 * sun_wrap) * 0.62 * glow_k;

		// 夜晚云层自然压暗并泛一丝月光银边
		float cloud_op = mix(0.76, 0.78, night_k) * smoothstep(0.01, 0.12, h);
		c = mix(c, cc, c_alpha * cloud_op);
	}

	// 6. 地平线以下柔和过渡（楼缝、河岸远景）
	if (h < 0.0) {
		c = mix(c, horizon * 0.54, smoothstep(0.0, 0.32, -h));
	}

	COLOR = c;
}
