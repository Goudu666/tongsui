shader_type spatial;
// 发片带两组坐标。COLOR 是顺发方向和离根的距离，UV 是发片编号、横过发片的位置。
// 先铺深色和透光的发梢，再画随发流断开的两层亮色。街景远镜头收掉细笔触。
render_mode cull_disabled, diffuse_lambert;

uniform vec3 base : source_color = vec3(0.3, 0.2, 0.18);
uniform vec3 tip_col : source_color = vec3(0.5, 0.35, 0.28);
uniform vec3 spec_col : source_color = vec3(0.9, 0.8, 0.75);
uniform vec3 shade_tint : source_color = vec3(0.72, 0.62, 0.72);
uniform float height_scale = 8.33;
uniform float ring_amt = 0.6;
uniform float band = 0.0;
uniform float soft = 0.05;
uniform float shade_floor = 1.0;
uniform float lit_k = 0.36;
uniform float rim = 0.3;
uniform float sat = 1.0;
uniform float paper = 0.0;

varying vec3 tang;
varying float along;
varying vec3 obj;

float hash1(float x) {
	x = fract(x * 0.1031);
	x *= x + 33.33;
	return fract(x * (x + x));
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f));
}

#include "res://shaders/3d/lock_sway.gdshaderinc"

void vertex() {
	VERTEX = swept_position(VERTEX);
	obj = VERTEX * height_scale;
	vec3 t = COLOR.rgb * 2.0 - 1.0;
	tang = normalize((MODELVIEW_MATRIX * vec4(t + vec3(0.0, 1e-4, 0.0), 0.0)).xyz);
	along = COLOR.a;
	// 冠顶相邻发片共用大体积的光，发梢与尾辫保留自己的受光方向。
	vec3 dome = normalize(vec3(obj.x * 1.18, obj.y * 0.90, obj.z + 1e-4));
	float dome_k = smoothstep(-0.64, 0.65, obj.y) * smoothstep(0.08, 0.59, dot(NORMAL, dome));
	NORMAL = normalize(mix(NORMAL, dome, dome_k * 0.96));
}

void fragment() {
	// UV.x 大于 2 时从手绘分组取明暗，街坊和后发取柔和的中间色。
	float hero = step(1.99, UV.x);
	float tone = mix(0.45 + 0.108 * UV.x, UV.x - 2.0, hero);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float height = obj.y;
	float u = UV.y;
	float seed = fract(tone * 12.68);
	float aa = min(0.15, fwidth(height)) + 0.004;
	float near_k = 1.0 - smoothstep(0.08, 0.25, fwidth(u));

	// 两层受光。上层从发旋向两鬓渐亮，发梢弧内留下轻薄的暗面。
	float broad = smoothstep(-0.41, 0.94, height);
	float edge = u * (0.38 + 0.62 * seed) + 0.24 * along;
	float occlusion = smoothstep(0.63, 0.71, edge + 0.12 * (1.0 - facing));
	float shadow = max(0.74 * occlusion * near_k, 1.0 - smoothstep(0.22, 0.50, tone));
	vec3 c = mix(base * 0.83, spec_col, broad * 0.14 + 0.062 * tone);
	c = mix(c, tip_col, 0.19 * smoothstep(0.55, 1.0, along) + 0.43 * smoothstep(0.64, 3.0, -height));
	c *= 0.92 + 0.15 * tone;
	c *= mix(vec3(1.0), shade_tint * 0.82, shadow * 0.56);
	c *= 0.84 + 0.16 * smoothstep(0.01, 0.40, along);
	// 发根交叠处并成一块暗面，分缝附近逐渐恢复各自的明暗。
	c = mix(c, base * 0.91, 0.73 * smoothstep(0.83, 1.14, height));

	// 主色带跟着头顶曲面走，沿发流稍作错动。碎光只留在亮带两端。
	float slope = dot(tang, VIEW);
	float offset = 0.11 * slope - 0.08 * obj.x + 0.055 * (seed - 0.5);
	float axis = height - 0.57 + offset;
	float width = mix(0.024, 0.083, seed) * (1.0 - 0.74 * abs(u));
	width += 0.031 * (1.0 - smoothstep(0.03, 0.18, abs(u - seed + 0.42)));
	float flow = axis + 0.032 * u - 0.018 * u * u;
	float broad_light = 1.0 - smoothstep(0.0, 0.45, abs(axis));
	float patch = 1.0 - smoothstep(width - aa, width + aa + 0.028, abs(flow));
	float fleck = (1.0 - smoothstep(0.002, 0.023 + aa, abs(flow - width - 0.044))) * near_k;
	fleck *= (1.0 - smoothstep(0.13, 0.41, abs(u - 0.39 + seed * 0.84)));
	float gate = smoothstep(0.03, 0.45, facing) * smoothstep(0.15, 0.44, along);
	float soft_light = 0.22 * broad_light + (patch * (0.50 + 0.53 * seed) + fleck * 0.64) * smoothstep(0.40, 0.78, tone);
	soft_light *= 1.0 - 0.84 * shadow;
	vec3 glint = mix(spec_col, vec3(0.76, 0.87, 1.0), 0.17 + 0.21 * fleck);
	c = mix(c, glint, soft_light * gate * ring_amt);
	// 耳边和后颈的反光在发束上错开，给大片披发留出一层冷色折面。
	float rear = 1.0 - smoothstep(-0.66, 0.59, obj.z);
	float bounce = abs(height + 0.96 + 0.24 * seed - 0.12 * obj.x);
	float lower = abs(height + 0.22 + 0.07 * u + 0.19 * seed - 0.23 * obj.z);
	float sheen = (1.0 - smoothstep(0.0, 0.63, bounce)) * 0.22;
	sheen += rear * (1.0 - smoothstep(0.0, 0.23 + 0.16 * seed, lower)) * 0.19;
	sheen *= 1.0 - 0.64 * shadow;
	c = mix(c, mix(spec_col, vec3(0.53, 0.69, 1.0), rear * 0.43), gate * sheen);
	if (!FRONT_FACING) {
		c *= 0.66;
	}
	if (paper > 0.0) {
		c *= 1.0 + (noise1(31.0 * along + u * 5.5) - 0.5) * 0.12 * paper * near_k;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = clamp(mix(vec3(l), c, sat), vec3(0.0), vec3(0.96));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float sh = smoothstep(0.32, 0.68, ATTENUATION);
	float sf = max(soft, 0.10);
	float lit = smoothstep(band - sf, band + sf, ndl) * sh;
	vec3 lc = LIGHT_COLOR / PI;
	vec3 dark = LIGHT_IS_DIRECTIONAL ? shade_tint * shade_floor * 0.54 * lit_k : vec3(0.0);
	dark *= mix(0.62, 1.0, smoothstep(-0.55, 0.25, dot(LIGHT, VIEW)));
	float crown = mix(0.86, 1.05, smoothstep(band, 0.9, ndl));
	DIFFUSE_LIGHT += lc * mix(dark, vec3(lit_k * crown), lit);
	// 逆光只勾边，不在发片正面留下金属反光。
	float back = smoothstep(-0.32, 0.86, dot(-LIGHT, VIEW));
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float outline = smoothstep(0.78, 0.96, fres) * (0.25 + 0.75 * lit);
	outline *= smoothstep(0.13, 0.32, along) * (1.0 - 0.76 * smoothstep(0.69, 1.10, obj.y));
	float rear = 1.0 - smoothstep(-0.61, 0.54, obj.z);
	vec3 edge_col = mix(spec_col, vec3(1.0, 0.93, 0.86), back);
	edge_col = mix(edge_col, vec3(0.47, 0.71, 1.0), rear * 0.62);
	outline += rear * 0.22 * smoothstep(0.58, 0.90, fres) * smoothstep(0.22, 0.53, along);
	SPECULAR_LIGHT += lc * edge_col * outline * rim * (0.41 + 0.19 * rear);
	DIFFUSE_LIGHT += lc * tip_col * back * smoothstep(0.55, 0.98, along) * lit_k * 0.22;
}
