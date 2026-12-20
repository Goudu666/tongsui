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
}

void fragment() {
	float seed = UV.x * 79.0;
	float lock = noise1(seed);
	float u = UV.y;
	float x = u + (0.5 - lock) * along * 0.22;
	float near_k = 1.0 - smoothstep(0.05, 0.24, fwidth(x));
	float grain = mix(0.5, noise1(seed + x * 4.7), near_k);
	float brush = mix(0.5, noise1(seed + x * 12.5 + along * 0.28), near_k);
	float detail = 0.54 * grain + 0.46 * brush;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float height = obj.y;
	// 发根与里侧压暗。冠顶偏天光，脸边和发梢染上暖的环境色。
	float crown = smoothstep(-0.22, 0.85, height);
	float end = smoothstep(0.68, 1.0, along);
	float edge = smoothstep(0.72, 1.0, abs(u));
	float ink = smoothstep(0.93, 1.0, abs(u));
	vec3 c = base;
	c *= mix(0.73, 1.11, smoothstep(0.0, 0.44, along));
	c = mix(c, spec_col, crown * 0.17);
	c = mix(c, tip_col, 0.30 * end + 0.29 * (1.0 - smoothstep(-2.7, -0.45, height)));
	c *= 0.90 + 0.19 * lock + 0.30 * (detail - 0.5);
	c *= 1.0 - (0.23 * edge + 0.27 * ink) * near_k;
	c *= 0.75 + 0.25 * smoothstep(0.13, 0.55, facing);

	// 弧光位置随发旋和视角偏移。把亮带切成一绺一绺，向两边收细。
	float gate = smoothstep(0.02, 0.44, facing) * smoothstep(0.09, 0.35, along);
	float slope = dot(tang, VIEW);
	float y = height + 0.12 * slope - 0.035 * obj.x + 0.104 * (lock - 0.5);
	float aa = min(0.15, fwidth(y)) + 0.005;
	float width = 0.023 + 0.072 * grain;
	float gap = abs(y - 0.45 + 0.068 * (detail - 0.5) + 0.022 * u);
	float broad = (1.0 - smoothstep(0.0, 0.42, gap)) * gate;
	float core = 1.0 - smoothstep(width - aa, width + aa, gap);
	float skip = smoothstep(0.26, 0.65, detail) * (1.0 - edge);
	float glint = smoothstep(0.61, 0.8, brush) * near_k;
	float band_k = (core * (0.16 + 0.58 * skip + 0.44 * glint) * gate + 0.22 * broad) * ring_amt;
	// 一道窄而长的反色光穿过暗面，细丝顺着发束延伸。
	float second = 1.0 - smoothstep(0.009, 0.021 + aa, abs(gap - width - 0.048));
	float streak = smoothstep(0.77, 0.98, brush) * smoothstep(0.62, 0.95, abs(u));
	float silk = smoothstep(0.51, 0.77, detail) * (1.0 - smoothstep(0.024, 0.23, abs(y + 0.51 - 0.16 * grain)));
	float sky = (1.0 - smoothstep(0.01, 0.23, abs(y - 0.73))) * 0.15 * glint;
	band_k += gate * (0.21 * second * glint + sky);
	c = mix(c, spec_col, min(band_k + 0.29 * streak + silk * 0.23, 0.85));
	if (!FRONT_FACING) {
		c *= 0.64;
	}
	if (paper > 0.0) {
		c *= 1.0 + (brush - 0.5) * paper * 0.23;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = clamp(mix(vec3(l), c, sat), vec3(0.0), vec3(0.96));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float sh = smoothstep(0.32, 0.68, ATTENUATION);
	float sf = max(soft, 0.12);
	float lit = smoothstep(band - sf, band + sf, ndl) * sh;
	vec3 lc = LIGHT_COLOR / PI;
	vec3 dark = LIGHT_IS_DIRECTIONAL ? shade_tint * shade_floor * 0.54 * lit_k : vec3(0.0);
	dark *= mix(0.62, 1.0, smoothstep(-0.55, 0.25, dot(LIGHT, VIEW)));
	float crown = mix(0.86, 1.05, smoothstep(band, 0.9, ndl));
	DIFFUSE_LIGHT += lc * mix(dark, vec3(lit_k * crown), lit);
	// 逆光只勾边，不在发片正面留下金属反光。
	float back = smoothstep(-0.32, 0.86, dot(-LIGHT, VIEW));
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float outline = smoothstep(0.49, 0.85, fres) * (0.25 + 0.75 * lit);
	outline *= smoothstep(0.07, 0.27, along);
	SPECULAR_LIGHT += lc * mix(spec_col, vec3(1.0, 0.93, 0.86), back) * outline * rim * 0.65;
	DIFFUSE_LIGHT += lc * tip_col * back * smoothstep(0.55, 0.98, along) * lit_k * 0.22;
}
