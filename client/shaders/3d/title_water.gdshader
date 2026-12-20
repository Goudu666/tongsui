shader_type spatial;
// 标题页远处的海河：兼容渲染器没有屏幕空间反射，水面自己算——掠射角映天色（菲涅尔），
// 对着太阳那条拉长的碎金（一道道小浪各自闪），近岸压暗一点；天黑以后对岸的灯在水里拉成竖条（g_night 管）。
render_mode unshaded, cull_disabled;

global uniform float g_night;
uniform vec3 deep : source_color = vec3(0.14, 0.19, 0.22);
uniform vec3 sky_hor : source_color = vec3(0.98, 0.62, 0.42);
uniform vec3 sky_top : source_color = vec3(0.36, 0.38, 0.62);
uniform vec3 sun_col : source_color = vec3(1.0, 0.7, 0.45);
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);   // 指向太阳

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 v = normalize(wpos - cam);
	// 小浪：两层噪声当法线
	vec2 p = wpos.xz;
	float t = TIME;
	float n1 = noise(p * vec2(0.35, 1.2) + vec2(t * 0.25, t * 0.6));
	float n2 = noise(p * vec2(0.9, 3.0) - vec2(t * 0.4, t * 0.9));
	vec3 n = normalize(vec3((n1 - 0.5) * 0.18 + (n2 - 0.5) * 0.1, 1.0, (n2 - 0.5) * 0.35 + (n1 - 0.5) * 0.25));
	vec3 r = reflect(v, n);
	float fres = 0.08 + 0.92 * pow(1.0 - max(dot(-v, n), 0.0), 4.0);
	vec3 sky = mix(sky_hor, sky_top, clamp(r.y * 2.2, 0.0, 1.0));
	vec3 c = mix(deep, sky * 0.92, fres);
	// 太阳的碎金：反射方向贴近太阳就亮，一道道小浪各自闪
	vec3 sd = normalize(sun_dir);
	float s = max(dot(r, sd), 0.0);
	float glint = pow(s, 380.0) * 6.0 + pow(s, 40.0) * 0.35;
	float sparkle = step(0.82, noise(p * vec2(2.0, 7.0) + vec2(0.0, t * 2.5)));
	c += sun_col * glint * (0.35 + sparkle * 1.4) * (1.0 - g_night * 0.8);
	// 夜里对岸的灯在水里拉成竖条
	float lights = step(0.93, hash(floor(vec2(wpos.x * 0.7, 0.0)))) * (1.0 - smoothstep(-125.0, -60.0, wpos.z));
	c += vec3(1.0, 0.72, 0.42) * lights * g_night * 0.6 * (0.5 + 0.5 * noise(vec2(wpos.x * 3.0, wpos.z * 0.6 + t)));
	ALBEDO = c;
}
