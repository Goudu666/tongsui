// 冲印：一卷胶片什么味道，就是这几个数（ui/photo_looks.gd 里一味一行）。颜色全是 sRGB 原值。
uniform float look_k = 0.0;            // 用几成，0 是原样
uniform float look_expo = 0.0;         // 曝光，几档
uniform float look_contrast = 0.0;
uniform float look_sat = 1.0;
uniform float look_warm = 0.0;         // 正的偏暖，负的偏冷
uniform float look_mono = 0.0;
uniform float look_lift = 0.0;         // 黑的地方抬起来多少：旧相纸、过期胶卷
uniform float look_vig = 0.0;
uniform float look_grain = 0.0;
uniform vec4 look_dark = vec4(0.0);    // 暗处染什么颜色，a 是染几成
uniform vec4 look_light = vec4(1.0, 1.0, 1.0, 0.0);

float look_noise(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z) - 0.5;
}

vec3 develop(vec3 raw, vec2 uv, vec2 dot_at) {
	if (look_k <= 0.0) {
		return raw;
	}
	vec3 c = raw * exp2(look_expo);
	c *= vec3(1.0 + 0.16 * look_warm, 1.0 + 0.02 * look_warm, 1.0 - 0.18 * look_warm);
	vec3 over = max(c - 0.75, vec3(0.0));   // 亮处慢慢到白，不一刀切
	c = min(c, vec3(0.75)) + 0.25 * (1.0 - exp(-over * 6.8));
	c = mix(vec3(0.46), c, 1.0 + look_contrast);
	float lum = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(vec3(lum), c, look_sat * (1.0 - look_mono));
	// 染色保住明暗：只换颜色，不换亮度
	vec3 dark = look_dark.rgb * (lum / max(dot(look_dark.rgb, vec3(0.30, 0.59, 0.11)), 0.05));
	vec3 light = look_light.rgb * (lum / max(dot(look_light.rgb, vec3(0.30, 0.59, 0.11)), 0.05));
	c = mix(c, mix(dark, look_dark.rgb, 0.35), look_dark.a * (1.0 - smoothstep(0.05, 0.62, lum)));
	c = mix(c, light, look_light.a * smoothstep(0.35, 0.95, lum));
	c = mix(vec3(look_lift), vec3(1.0), c);
	vec2 v = (uv - 0.5) * vec2(1.25, 1.0);
	c *= 1.0 - look_vig * smoothstep(0.16, 0.62, dot(v, v) * 1.6);
	c += look_noise(dot_at) * look_grain * (1.0 - 0.6 * abs(lum - 0.4));
	return mix(raw, clamp(c, 0.0, 1.0), look_k);
}
