shader_type spatial;
// 一垄一垄的花（blossom3d.gd）：一株一张竖着的方片，一个 MultiMesh 画完。kind：0 郁金香，1 向日葵，2 格桑花，3 一丛野草（steppe3d.gd，c0..c3 是草尖的颜色），4 芦苇（dunes3d.gd，c3 是芦花）。
// INSTANCE_CUSTOM：r 第几垄（每垄一个颜色），g、b、a 随机。颜色四样 c0..c3 按垄轮着来。
render_mode cull_disabled, specular_disabled, shadows_disabled;
#include "set_light.gdshaderinc"

uniform int kind = 0;
uniform float tall = 0.5;      // 一株多高（米）
uniform vec3 c0 : source_color = vec3(0.90, 0.22, 0.26);
uniform vec3 c1 : source_color = vec3(1.0, 0.82, 0.26);
uniform vec3 c2 : source_color = vec3(1.0, 0.96, 0.92);
uniform vec3 c3 : source_color = vec3(0.94, 0.52, 0.66);
uniform vec3 stem : source_color = vec3(0.32, 0.52, 0.28);

varying flat vec4 id;
varying vec3 wpos;
varying float dot_px;
varying float gust;

void vertex() {
	id = INSTANCE_CUSTOM;
	VERTEX *= tall;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	gust = kind >= 3 ? smoothstep(0.35, 0.95, sin(w.x * 0.42 + w.z * 0.55 - TIME * 1.15 + 0.8 * sin(w.z * 0.3))) : 0.0;
	VERTEX.x -= gust * 0.16 * UV2.x * UV2.x;   // 一阵风过去，草一片一片往一边倒
	VERTEX.x += (sin(TIME * 1.2 + w.x * 0.9 + w.z * 0.7) * 0.06 + sin(TIME * 2.6 + id.g * 6.28) * 0.02) * UV2.x;
	NORMAL = normalize(vec3(0.0, 0.8, 0.6));
	wpos = w;
}

float ell(vec2 q, vec2 c, vec2 r) {
	vec2 d = (q - c) / r;
	return dot(d, d);
}

void fragment() {
	vec2 q = vec2(UV.x - 0.5, 1.0 - UV.y);     // 根在下，头在上，高 1 宽 1
	float roll = id.r;
	vec3 pet = roll < 0.25 ? c0 : (roll < 0.5 ? c1 : (roll < 0.75 ? c2 : c3));
	pet *= 0.90 + 0.18 * id.g;
	vec3 col = vec3(0.0);
	float on = 0.0;
	float bend = (id.b - 0.5) * 0.16 * q.y * q.y;
	if (kind < 3 && abs(q.x - bend) < 0.018 && q.y < 0.84) {
		col = stem * 0.85;
		on = 1.0;
	}
	if (kind >= 3) {
		on = 0.0;
		for (int i = 0; i < 7; i++) {
			float fi = float(i);
			float r1 = fract(id.g * 7.31 + fi * 0.618);
			float top = 0.55 + 0.45 * fract(id.b * 5.17 + fi * 0.381);
			float mid_x = (fi - 3.0) * 0.105 + (r1 - 0.5) * 0.08 + (r1 - 0.5) * 0.55 * q.y * q.y;
			float u = q.y / top;
			if (u < 1.0 && abs(q.x - mid_x) < 0.030 * (1.0 - u * u)) {
				col = mix(stem, pet, smoothstep(0.10, 0.85, u)) * (0.90 + 0.18 * r1);
				on = 1.0;
			}
			// 芦花：梢头一穗毛茸茸的，往风那边歪
			vec2 tip = vec2(q.x - mid_x + (u - 0.8) * 0.10, u - 0.88);
			if (kind == 4 && i % 2 == 0 && dot(tip / vec2(0.040, 0.13), tip / vec2(0.040, 0.13)) < 0.75 + 0.35 * sin(q.y * 90.0 + fi)) {
				col = c3 * (0.92 + 0.14 * r1);
				on = 1.0;
			}
		}
		col *= 1.0 + 0.16 * gust;
	}
	// 叶子：左右各一两片，长在下半截
	for (int i = 0; i < (kind >= 3 ? 0 : 3); i++) {
		float s = i == 1 ? -1.0 : 1.0;
		vec2 d = q - vec2(bend * 0.4, 0.02 + float(i) * 0.13);
		float a = kind == 0 ? 0.28 : 0.95;
		d = vec2(d.x * s, d.y);
		vec2 l = vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
		float ln = kind == 0 ? 0.50 : (kind == 1 ? 0.36 : 0.26);
		float u = l.y / ln;
		float wide = (kind == 2 ? 0.022 : 0.060) * sin(3.1416 * pow(clamp(u, 0.0, 1.0), 0.7));
		if (u > 0.0 && u < 1.0 && abs(l.x) < wide) {
			col = stem * mix(0.72, 1.12, u);
			on = 1.0;
		}
	}
	vec2 c = vec2(bend, kind == 0 ? 0.80 : 0.82);
	vec2 h = q - c;
	if (kind == 0) {        // 郁金香：一只杯子，杯口三个尖
		float mouth = 0.115 + 0.035 * abs(fract(h.x / 0.075 + 0.5) - 0.5) * 2.0;
		if (ell(q, c, vec2(0.105, 0.145)) < 1.0 && h.y < mouth) {
			col = pet * (abs(h.x) < 0.040 ? 1.06 : 0.86);
			on = 1.0;
		}
	} else if (kind < 3) {
		float a = atan(h.y, h.x) + id.a * 6.28;
		float r = length(h);
		float n = kind == 1 ? 15.0 : 8.0;
		float k = abs(fract(a / 6.2832 * n) - 0.5) * 2.0;
		float rim = (kind == 1 ? 0.165 : 0.120) * (1.0 - (kind == 1 ? 0.30 : 0.24) * k * k);
		if (r < rim) {
			float core = kind == 1 ? 0.075 : 0.030;
			col = r < core ? (kind == 1 ? mix(vec3(0.30, 0.17, 0.09), vec3(0.46, 0.27, 0.12), step(core * 0.55, r)) : vec3(0.98, 0.78, 0.24)) : pet * mix(0.82, 1.06, smoothstep(core, rim, r)) * (k > 0.8 ? 0.88 : 1.0);
			on = 1.0;
		}
	}
	if (on < 0.5) {
		discard;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.8, 0.6, 0.0)).xyz);
	col *= mix(0.62, 1.0, smoothstep(0.0, 0.55, q.y));   // 根底下暗
	ALBEDO = mix(col, HAZE, haze_at(wpos));
	ROUGHNESS = 1.0;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}

void light() {
	vec3 lc = LIGHT_COLOR / PI;
	float ndl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += lc * ink_step(0.02, ndl + 0.15) * cloud_cover(wpos, mat3(INV_VIEW_MATRIX) * LIGHT);
	} else {
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, lamp_lit(lc, ndl, ATTENUATION, FRAGCOORD.xy, dot_px, 0.0) * 0.8);
	}
}
