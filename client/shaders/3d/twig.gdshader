shader_type spatial;
// 冬天的细枝（twig3d.gd）：一片片尖三角，越到梢上越淡，远看是一层雾，不是一把棍子。
// 顶点色：r = 多细（0 粗枝 1 梢头）、g = 一枝一个随机数、b = 1 的是枝子上压的一条雪，没下雪的时候收没。
render_mode cull_disabled, specular_disabled;
#include "set_light.gdshaderinc"

global uniform float g_snow;
global uniform float g_night;
uniform vec3 bark : source_color = vec3(0.32, 0.255, 0.235);
uniform vec3 tip : source_color = vec3(0.54, 0.44, 0.43);   // 梢头带一点酒红：腊月的嫩枝就是这个色

varying vec3 wpos;
varying vec3 wnrm;
varying float dot_px;
varying float white;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	white = COLOR.b;
	if (white > 0.5 && g_snow < 0.3) VERTEX = vec3(0.0);
	VERTEX.x += (sin(TIME * 1.1 + w.x * 0.7 + w.y * 0.4) * 0.018 + sin(TIME * 2.3 + COLOR.g * 6.0) * 0.010) * COLOR.r;
	wpos = w;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(wnrm, 0.0)).xyz);
	vec3 c = mix(bark, tip, COLOR.r) * mix(0.92, 1.08, COLOR.g);
	c = mix(c, vec3(0.86, 0.89, 0.95) * mix(vec3(1.0), vec3(0.74, 0.78, 0.90), g_night), step(0.5, white));
	// 人身后的细枝往天色里收：远看是一层淡淡的雾，不跟人抢
	float back = roam() ? smoothstep(10.0, 40.0, -stage_of(wpos).z) : smoothstep(1.5, 5.0, -wpos.z);
	float soft = mix(0.12, 0.55, back) * smoothstep(0.0, 0.5, COLOR.r) + 0.24 * back + 0.30 * back * white;
	ALBEDO = mix(c, mix(HAZE, HAZE * vec3(0.46, 0.44, 0.62), g_night), min(haze_at(wpos) + soft, 0.88));
	ROUGHNESS = 1.0;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += lc * ink_step(0.02, ndl) * cloud_cover(wpos, mat3(INV_VIEW_MATRIX) * LIGHT);
	} else {
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, lamp_lit(lc, ndl, ATTENUATION, FRAGCOORD.xy, dot_px, 0.0) * 0.8);
	}
}
