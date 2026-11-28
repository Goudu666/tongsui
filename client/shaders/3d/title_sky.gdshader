shader_type sky;
// 标题页的天：三段渐变（头顶深蓝 → 半空粉紫 → 天边橙金），太阳那边一大团暖光、贴着地平线一道亮带，
// 太阳本身一个小亮盘（压在对岸的楼顶上）。ProceduralSky 只有两段颜色，傍晚画不出那层粉紫。
// 环境光（AMBIENT_SOURCE_SKY）也从这里取：背光的楼、人的暗面是偏冷的蓝紫，亮面是太阳的暖橙。

uniform vec3 zenith : source_color = vec3(0.12, 0.2, 0.46);
uniform vec3 mid : source_color = vec3(0.55, 0.42, 0.62);
uniform vec3 horizon : source_color = vec3(1.0, 0.62, 0.32);
uniform vec3 glow : source_color = vec3(1.0, 0.72, 0.4);
uniform vec3 sun_dir = vec3(0.28, 0.1, -0.96);   // 指向太阳
uniform float sun_cos = 0.99965;                 // 太阳盘的半径（角度的余弦）
uniform float glow_k = 1.0;

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 sd = normalize(sun_dir);
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.1, h));
	c = mix(c, zenith, smoothstep(0.06, 0.42, h));
	float s = max(dot(d, sd), 0.0);
	// 太阳周围：宽的一团 + 紧的一圈
	c += glow * (pow(s, 6.0) * 0.16 + pow(s, 60.0) * 0.3 + pow(s, 900.0) * 0.5) * glow_k;
	// 贴着地平线、朝太阳那边一道亮带（大气里的雾霭）
	vec2 dh = normalize(d.xz + vec2(1e-5));
	float az = max(dot(dh, normalize(sd.xz)), 0.0);
	c += glow * pow(az, 4.0) * exp(-abs(h - 0.015) * 26.0) * 0.22 * glow_k;
	// 太阳盘
	c += vec3(1.0, 0.9, 0.72) * smoothstep(sun_cos - 0.00008, sun_cos, s) * 1.6 * glow_k;
	// 地平线以下（楼缝里漏出来的那点）：暗一点的天边色
	if (h < 0.0) {
		c = mix(c, horizon * 0.55, smoothstep(0.0, -0.15, h));
	}
	COLOR = c;
}
