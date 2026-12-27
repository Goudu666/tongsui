shader_type spatial;
// 静水，照得出东西（lantern3d.gd 的河湾）：水面底下真摆着一份倒过来的岸，这里只管把屏幕上那份揉皱、压暗、往水色里化。
// 没东西的地方照的是天：天边到天顶一截渐变，月亮底下一溜碎光。
#include "ink.gdshaderinc"
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_always;

global uniform float g_night;
global uniform float g_snow;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 deep : source_color = vec3(0.05, 0.17, 0.24);
uniform float murk = 0.0;     // 水自己的颜色压过倒影几成（沙漠里那弯泉：照着一山黄沙，水还得是青的）
uniform vec3 sky_hor : source_color = vec3(0.78, 0.84, 0.9);
uniform vec3 sky_top : source_color = vec3(0.32, 0.52, 0.82);
uniform vec3 glint : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 sun_dir = vec3(0.3, 0.3, -0.9);

varying vec3 wpos;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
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
	float d = distance(wpos, CAMERA_POSITION_WORLD);
	float ice = smoothstep(0.35, 0.8, g_snow);
	// 横着的细波：往左右挪一点点，往下拖得长，灯影才是一条条的
	vec2 q = vec2(wpos.x * 0.55, wpos.z * 2.6);
	float a = noise(q + vec2(TIME * 0.22, TIME * 0.5)) - 0.5;
	float b = noise(q * vec2(2.3, 2.1) - vec2(TIME * 0.35, TIME * 0.7)) - 0.5;
	float calm = mix(1.0, 0.25, ice);
	float near = 1.0 / (1.0 + d * 0.045);
	vec2 off = vec2((a + b * 0.6) * 0.010, (a * 0.6 + b) * 0.030) * calm * near;
	vec2 uv = clamp(SCREEN_UV + off, vec2(0.001), vec2(0.999));
	vec3 img = textureLod(screen, uv, 0.0).rgb;
	float z = textureLod(depth_tex, uv, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(uv, z) * 2.0 - 1.0, 1.0);
	float far = -v.z / v.w;
	// 挪过去正好取到水面上头的东西（岸、人的腿）：不要，用原位的
	if (far < -VERTEX.z - 0.02) {
		uv = SCREEN_UV;
		img = textureLod(screen, uv, 0.0).rgb;
		v = INV_PROJECTION_MATRIX * vec4(vec3(uv, textureLod(depth_tex, uv, 0.0).r) * 2.0 - 1.0, 1.0);
		far = -v.z / v.w;
	}
	vec3 ray = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 up = vec3(ray.x, abs(ray.y) + (a + b) * 0.05, ray.z);
	vec3 sky = mix(sky_hor, sky_top, smoothstep(0.02, 0.42, up.y));
	float hit = 1.0 - smoothstep(150.0, 200.0, far);
	vec3 c = mix(sky, img, hit);
	// 越往脚底下看越看见水自己的颜色
	float fres = mix(0.42, 0.93, pow(1.0 - clamp(-ray.y, 0.0, 1.0), 3.0));
	c = mix(deep * mix(1.0, 0.75, g_night), c, fres * (1.0 - murk));
	// 亮的一丝丝
	float line = smoothstep(0.30, 0.46, noise(vec2(wpos.x * 0.9 - TIME * 0.25, wpos.z * 5.5)) * noise(vec2(wpos.x * 0.21, wpos.z * 1.1 + TIME * 0.1)));
	c = mix(c, mix(c, sky_hor, 0.5), line * 0.45 * (1.0 - ice) * near);
	// 日月底下那一溜碎光
	vec2 sd = normalize(sun_dir.xz);
	float toward = pow(max(dot(normalize(ray.xz), sd), 0.0), 220.0);
	float bits = step(0.60, noise(vec2(wpos.x * 2.4 + TIME * 0.4, wpos.z * 5.0)) * 0.6 + b + 0.35);
	c = mix(c, glint, toward * bits * 0.85 * step(0.0, sun_dir.y) * (1.0 - ice));
	// 结了冰：发灰发白，盖一层薄雪
	vec3 icy = mix(vec3(0.62, 0.72, 0.80), vec3(0.90, 0.93, 0.97), smoothstep(0.42, 0.62, noise(wpos.xz * vec2(0.4, 0.9)))) * mix(vec3(1.0), mix(sky_hor, sky_top, 0.5) * 1.15, 0.55);
	c = mix(c, icy, ice * 0.55);
	ALBEDO = c;
}
