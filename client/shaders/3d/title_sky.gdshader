shader_type sky;
// 楼顶和河边共用。地平线往上只有一小截天，色带和云层的高度跟镜头走。
// 太阳与地面照明同方向。玻璃和水也采样这张天，但辐照度图里不画碎云。

uniform vec3 zenith : source_color = vec3(0.12, 0.2, 0.46);
uniform vec3 mid : source_color = vec3(0.55, 0.42, 0.62);
uniform vec3 horizon : source_color = vec3(1.0, 0.62, 0.32);
uniform vec3 glow : source_color = vec3(1.0, 0.72, 0.4);
uniform vec3 sun_dir = vec3(0.28, 0.1, -0.96);
uniform float glow_k = 1.0;
uniform float sky_height = 0.25;
uniform float night = 0.0;
uniform float overcast = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y / sky_height;
	float s = max(dot(d, normalize(sun_dir)), 0.0);
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.49, h));
	c = mix(c, zenith, smoothstep(0.26, 1.05, h));
	float corona = pow(s, 85.0);
	if (!AT_CUBEMAP_PASS && h > 0.0 && h < 1.6) {
		// 远云拉成细丝，近云堆得高些。两层笔触叠在一起，亮边窄、阴影大。
		vec2 p = vec2(d.x * 8.0 + d.z * 2.3, h * 3.3 + 3.7);
		p.y += 0.08 * p.x * p.x;
		float wisps = noise(p * vec2(2.0, 9.0));
		float broad = noise(p);
		float cloud = 0.57 * broad + 0.25 * noise(p * 2.8)
					+ 0.12 * noise(p * 7.0) + 0.06 * noise(p * 18.0);
		float k = cloud + (wisps - 0.5) * 0.12 + overcast * 0.15;
		float light = 1.0 - smoothstep(0.54, 0.66, k);
		float cover = smoothstep(0.53, 0.60, k) * smoothstep(0.04, 0.26, h)
					* (1.0 - smoothstep(0.96, 1.55, h));
		float clear = (1.0 - corona * 0.85) * (1.0 - night * 0.8);
		vec3 shadow = mix(mid, zenith, 0.34) + horizon * 0.10;
		vec3 lit = mix(horizon, glow, 0.3) * (1.05 + 0.14 * wisps);
		c = mix(c, mix(shadow, lit, light), cover * clear * 0.62);
		c += horizon * 0.08 * smoothstep(0.72, 0.90, wisps) * clear;
	}
	c += glow * (pow(s, 10.0) * 0.13 + corona * 0.28 + pow(s, 950.0) * 0.5) * glow_k;
	c += vec3(1.0, 0.99, 0.84) * smoothstep(0.99972, 0.99978, s) * 1.7 * glow_k;
	// 地平线以下保留地面反射，减轻背光屋檐染色。
	COLOR = mix(c, mix(mid, horizon, 0.55) * 0.48, smoothstep(0.0, 0.7, -h));
}
