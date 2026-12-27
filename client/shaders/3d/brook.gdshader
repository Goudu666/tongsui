shader_type spatial;
// 坡上弯弯的一条河（steppe3d.gd）：一条带子，照的是天。天边、半空、太阳那片光由 vista3d.air 每次换钟点喂进来（和远山、云海一套名字）。
// UV.x 从左岸到右岸 0..1，UV.y 顺着水流的米数。
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

global uniform float g_night;
uniform vec3 haze : source_color = vec3(0.85, 0.93, 0.97);
uniform vec3 haze_up : source_color = vec3(0.45, 0.68, 0.85);
uniform vec3 glow : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 sun_az = vec3(0.0, 0.1, -1.0);
uniform vec3 lit_col : source_color = vec3(1.0);
uniform vec3 dark_col : source_color = vec3(0.5, 0.6, 0.8);
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float thick = 0.008;
uniform float ice = 0.0;

varying vec3 wp;

float h2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = distance(wp, CAMERA_POSITION_WORLD);
	float t = TIME * (1.0 - ice);
	// 近处照半空的蓝，远处照天边的亮
	vec3 c = mix(haze_up, haze, smoothstep(22.0, 85.0, d));
	c = mix(c, c * 0.80, smoothstep(0.30, 0.42, abs(UV.x - 0.5)) * 0.8);          // 贴着岸的一溜深水
	float wave = n2(vec2(wp.x * 0.5, wp.z * 3.2 + t * 0.7)) * 0.6 + n2(vec2(wp.x * 1.3 + t * 0.4, wp.z * 7.0)) * 0.4;
	float fine = 1.0 - smoothstep(35.0, 80.0, d);
	c = mix(c, lit_col, step(0.66, wave) * 0.55 * fine);
	c = mix(c, haze_up * 0.72, step(wave, 0.32) * 0.35 * fine);
	vec3 ray = normalize(wp - CAMERA_POSITION_WORLD);
	float toward = pow(clamp(dot(normalize(vec3(ray.x, 0.0, ray.z)), normalize(vec3(sun_az.x, 0.0, sun_az.z))), 0.0, 1.0), 60.0);
	c = mix(c, glow, toward * (0.35 + 0.65 * step(0.48, wave)));                    // 日月底下那一段是亮的
	// 冬天结了冰：灰白的，几道裂纹似的风吹雪
	vec3 icy = mix(vec3(0.66, 0.78, 0.88), vec3(0.94, 0.96, 0.99), step(0.46, n2(vec2(wp.x * 0.35, wp.z * 0.9)))) * mix(vec3(1.0), haze_up * 1.2, 0.45);
	c = mix(c, icy, ice * 0.8);
	c = mix(c, haze, (1.0 - exp(-max(d - 14.0, 0.0) * thick)) * 0.75);
	ALBEDO = c;
}
