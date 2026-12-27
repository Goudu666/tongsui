shader_type canvas_item;
render_mode blend_disabled, unshaded;
// 画画第 2 遍：把细碎的收成一笔一笔的颜色（各向异性 Kuwahara）。
// 一个点往八个方向各看一片，哪片颜色最匀就照哪片涂；那一圈顺着笔的方向拉长，边就像拿笔拖出来的。

uniform sampler2D src_tex : filter_linear, repeat_disable;
uniform sampler2D flow_tex : filter_linear, repeat_disable;
uniform vec2 px;
uniform int radius = 6;
uniform float stretch = 1.0;     // 笔拉多长
uniform float wobble = 0.0;      // 手有多不稳（占画面高几成）
uniform float seed = 0.0;
uniform float aspect = 1.6;

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 q = UV * vec2(aspect, 1.0);
	vec2 off = vec2(noise(q * 5.0) - 0.5, noise(q * 5.0 + 31.0) - 0.5) + 0.35 * vec2(noise(q * 17.0 + 7.0) - 0.5, noise(q * 17.0 + 53.0) - 0.5);
	vec2 uv = clamp(UV + off * wobble * vec2(1.0 / aspect, 1.0), px, 1.0 - px);

	vec4 t = textureLod(flow_tex, uv, 0.0);
	float e = t.r;
	float g = t.b;
	float f = t.g * 2.0 - 1.0;
	float root = sqrt(max((e - g) * (e - g) + 4.0 * f * f, 0.0));
	float big = 0.5 * (e + g + root);
	float small = 0.5 * (e + g - root);
	vec2 dir = vec2(f, small - e);          // 顺着边走，不是横着切过去
	dir = dot(dir, dir) > 1e-8 ? normalize(dir) : vec2(0.8, 0.6);
	float a = (big + small) > 0.0 ? (big - small) / (big + small) : 0.0;
	a *= stretch;
	float longer = 1.0 + a;

	vec4 m[8];
	vec3 s[8];
	for (int i = 0; i < 8; i++) {
		m[i] = vec4(0.0);
		s[i] = vec3(0.0);
	}
	float r = float(radius);
	for (int y = -radius; y <= radius; y++) {
		for (int x = -radius; x <= radius; x++) {
			vec2 v = vec2(float(x), float(y)) / r;
			float d = dot(v, v);
			if (d > 1.0) {
				continue;
			}
			vec2 o = dir * v.x * longer * r + vec2(-dir.y, dir.x) * v.y / longer * r;
			vec3 c = textureLod(src_tex, uv + o * px, 0.0).rgb;
			float ang = atan(v.y, v.x) / TAU * 8.0 + 8.0;
			float fall = exp(-2.0 * d);
			for (int k = 0; k < 8; k++) {
				float away = abs(mod(ang - float(k) + 4.0, 8.0) - 4.0);
				float w = max(0.0, 1.0 - away * 0.8) * fall;
				if (d < 0.001) {
					w = 0.125;
				}
				m[k] += vec4(c * w, w);
				s[k] += c * c * w;
			}
		}
	}
	vec4 sum = vec4(0.0);
	for (int k = 0; k < 8; k++) {
		vec3 mean = m[k].rgb / max(m[k].a, 1e-4);
		vec3 vary = abs(s[k] / max(m[k].a, 1e-4) - mean * mean);
		float w = 1.0 / (1.0 + pow(1000.0 * (vary.r + vary.g + vary.b), 4.0));
		sum += vec4(mean * w, w);
	}
	COLOR = vec4(sum.rgb / max(sum.a, 1e-6), 1.0);
}
