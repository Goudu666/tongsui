shader_type spatial;
// 一树花（blossom3d.gd 的花堤）：和 foliage 同一套网格（set3d._crown），叶片那张方片上画的是一簇五瓣花。
// 只有两块颜色：朝光的浅、背光的深；花心一点红，边是花瓣剪出来的。twig > 0.5 是冬天的梅：一片一朵，直接长在枝子上。
render_mode cull_disabled, specular_disabled;
#include "set_light.gdshaderinc"

global uniform float g_snow;
uniform vec3 lit_col : source_color = vec3(1.0, 0.89, 0.91);
uniform vec3 dark_col : source_color = vec3(0.89, 0.56, 0.66);
uniform vec3 eye : source_color = vec3(0.80, 0.22, 0.36);
uniform float twig = 0.0;

varying vec3 wpos;
varying vec3 wnrm;
varying float dot_px;
varying flat float card;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	card = step(1.5, UV.x);
	float s = sin(TIME * 1.1 + w.x * 0.7 + w.y * 0.4) * 0.030 + sin(TIME * 2.4 + w.z * 2.0 + COLOR.r * 6.0 * card) * 0.012;
	VERTEX.x += s * clamp(VERTEX.y - 1.5, 0.0, 1.5);
	wpos = w;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// 一朵五瓣花，q 以花心为原点、花瓣尖在 1。x：1 有花，y：从心到边
vec2 flower(vec2 q, float turn) {
	float a = atan(q.y, q.x) + turn;
	float r = length(q);
	float k = abs(fract(a / 6.2832 * 5.0) - 0.5) * 2.0;     // 0 在瓣尖，1 在两瓣之间
	float rim = mix(1.0, 0.56, k * k) - 0.10 * (1.0 - smoothstep(0.0, 0.16, k));   // 瓣尖有个小豁口
	return vec2(step(r, rim), r / rim);
}

void fragment() {
	float rnd = floor(COLOR.r * 255.0 + 0.5) / 255.0;   // 取整：插值差一丝，散列就一个像素一个样
	vec2 hit = vec2(0.0);
	float each = 0.5;
	if (card > 0.5) {
		vec2 q = UV - vec2(2.5, 0.5);
		if (twig > 0.5) {
			hit = flower(q * 2.1, rnd * 6.2832);
			each = rnd;
		} else {
			for (int i = 0; i < 7; i++) {
				float fi = float(i);
				vec2 c = vec2(hash(vec3(fi, rnd * 57.0, 1.0)), hash(vec3(fi, rnd * 57.0, 5.0))) - 0.5;
				vec2 h = flower((q - c * 0.62) / (0.15 + 0.045 * hash(vec3(fi, rnd * 31.0, 9.0))), fi * 1.3 + rnd * 6.0);
				if (h.x > 0.5) {
					hit = h;
					each = hash(vec3(fi, rnd * 91.0, 2.0));
				}
			}
		}
		if (hit.x < 0.5) {
			discard;
		}
	} else if (dot(NORMAL, VIEW) < 0.36 * noise(wpos * vec3(9.0, 13.0, 9.0))) {
		discard;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(wnrm, 0.0)).xyz);
	float up = wnrm.y * 0.7 + (each - 0.5) * 0.7 + (noise(wpos * 1.1) - 0.5) * 0.7;
	vec3 c = mix(dark_col, lit_col, smoothstep(0.02, 0.10, up));
	if (card < 0.5) {
		// 芯：里层暗，外头再铺一层花，盖不满的地方才不空
		vec3 an = abs(wnrm);
		vec2 q = an.y > max(an.x, an.z) ? wpos.xz : (an.x > an.z ? wpos.zy : wpos.xy);
		c = dark_col * 0.80;
		for (int k = 0; k < 2; k++) {
			vec2 g = q / (k == 0 ? 0.15 : 0.19) + float(k) * vec2(0.37, 0.61);
			vec2 id = floor(g);
			float h = hash(vec3(id, float(k) + 2.0));
			vec2 s = flower((fract(g) - 0.5) * 2.0, h * 6.2832);
			if (s.x > 0.5) {
				c = mix(dark_col * (k == 0 ? 0.90 : 1.0), lit_col, step(0.52, h + up * 0.5) * (k == 0 ? 0.3 : 0.75));
				c = mix(c, eye, (1.0 - step(0.24, s.y)) * 0.55);
			}
		}
	} else {
		c *= mix(1.03, 0.93, smoothstep(0.25, 1.0, 1.0 - hit.y));
		c = mix(c, eye, 1.0 - step(0.22, hit.y));
	}
	c *= mix(0.90, 1.05, noise(wpos * 0.8 + 4.0));
	c = mix(c, vec3(0.93, 0.95, 0.98), step(0.52, g_snow * (wnrm.y * 0.5 + rnd * 0.5)) * step(0.3, g_snow) * (1.0 - twig));
	ALBEDO = mix(c, HAZE, haze_at(wpos));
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
