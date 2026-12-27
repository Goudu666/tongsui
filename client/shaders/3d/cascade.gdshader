shader_type spatial;
// 假山上跌下来的一道水、底下那一汪（zoo3d.gd）。UV.y 顺着水流的米数，UV.x 横着 0..1。
// still = 1 是池子：慢慢晃的几道亮纹；0 是跌水：一缕缕往下掉，落到底一圈白沫。
render_mode cull_disabled, specular_disabled;
#include "set_light.gdshaderinc"

global uniform float g_snow;
uniform float still = 0.0;
uniform float ln = 3.0;                                       // 这道水多长（米）
uniform vec3 deep : source_color = vec3(0.20, 0.55, 0.64);
uniform vec3 pale : source_color = vec3(0.56, 0.84, 0.86);
uniform vec3 foam : source_color = vec3(0.95, 0.99, 1.0);

varying vec3 wpos;
varying float dot_px;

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
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ice = step(0.3, g_snow);
	float t = TIME * (1.0 - ice);
	vec3 c;
	if (still > 0.5) {
		float w = n2(vec2(wpos.x * 1.1 + t * 0.12, wpos.z * 3.4 - t * 0.22)) * 0.65 + n2(vec2(wpos.x * 2.7 - t * 0.2, wpos.z * 7.0)) * 0.35;
		c = mix(deep, pale, step(0.50, w) * 0.65);
		c = mix(c, foam, step(0.70, w) * 0.75);
		c = mix(c, mix(vec3(0.72, 0.82, 0.90), vec3(0.95, 0.97, 1.0), step(0.45, w)), ice);
	} else {
		float s = n2(vec2(UV.x * 8.0, UV.y * 0.9 - t * 1.9)) * 0.6 + n2(vec2(UV.x * 17.0, UV.y * 1.6 - t * 2.8)) * 0.4;
		float side = abs(UV.x - 0.5) * 2.0;
		if (side > 0.72 + 0.28 * n2(vec2(UV.y * 3.0 - t * 1.5, step(0.5, UV.x) * 7.0))) discard;     // 边是毛的
		c = mix(pale * 0.94, foam, step(0.56, s) * 0.9);
		c = mix(c, deep, step(s, 0.40) * 0.55);
		c = mix(c, foam, step(ln - 0.35, UV.y + 0.5 * s));
	}
	ALBEDO = mix(c, HAZE, haze_at(wpos) * 0.6);
	ROUGHNESS = 1.0;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}

void light() {
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += lc * mix(0.35, 1.0, step(0.5, ATTENUATION)) * cloud_cover(wpos, mat3(INV_VIEW_MATRIX) * LIGHT);
	} else {
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, lamp_lit(lc, max(dot(NORMAL, LIGHT), 0.4), ATTENUATION, FRAGCOORD.xy, dot_px, 0.0));
	}
}
