shader_type spatial;
// 海河、公园湖、大海的水（river3d、park3d、seaside3d、新家阳台外头）：
// 水照天：一个点看过去，照见的是天上对着的那一块，云和晚霞都在水里（clouds.gdshaderinc，和天用同一张云图）。越往脚底下看，越看见水自己的颜色。
// 上头一层层横着的水纹——亮的一条条、深的一条条、贴着它们的细波，慢慢往右流；日月底下一溜碎光；对岸的影子一截截拖下来。
// 冬天结冰：灰蓝平面，几道裂缝。远处的条子越来越扁、到头只剩平色，不闪。
render_mode unshaded, fog_disabled;
#include "ink.gdshaderinc"
#include "clouds.gdshaderinc"

global uniform float g_night;
global uniform float g_snow;
global uniform float g_wet;

uniform vec3 deep : source_color = vec3(0.07, 0.34, 0.40);   // 近处往下看：深绿褐
uniform vec3 murk : source_color = vec3(0.035, 0.29, 0.31);      // 浑一点的地方
uniform vec3 tone : source_color = vec3(0.07, 0.34, 0.40);  // 这会儿放的歌的水色（mood3d.gd）
uniform float tone_k = 0.0;
uniform vec3 sky_hor : source_color = vec3(0.78, 0.84, 0.9);   // 天边色（stage3d 的天，每帧更新）
uniform vec3 sky_top : source_color = vec3(0.32, 0.52, 0.82);  // 天顶色
uniform vec3 bank_col : source_color = vec3(0.16, 0.17, 0.16); // 对岸楼群、树的倒影
uniform float far_z = -62.0;    // 对岸河堤在哪
uniform float refl = 0.95;      // 天光倒影多亮
// 新增可选参数（默认值保持 river3d.gd 零改动兼容）
uniform vec3 sun_dir = vec3(0.3, 0.5, -0.8);
uniform vec3 glint_col : source_color = vec3(0.965, 0.945, 0.902);
uniform float sparkle_k = 1.0;
uniform float salt = 0.0;       // 1：外海，冬天不结冰
// 天那边倒过来的（sky3d.gd 的 pour），没倒的时候照这几个平常数
uniform vec3 sky_mid : source_color = vec3(0.50, 0.68, 0.86);
uniform vec3 disc_col : source_color = vec3(0.965, 0.945, 0.902);
uniform vec3 cloud_col : source_color = vec3(0.965, 0.945, 0.902);
uniform vec3 cloud_shadow : source_color = vec3(0.45, 0.55, 0.75);
uniform float cloud_amt = 0.36;
uniform float cloud_at = 0.0;
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable, hint_default_transparent;

varying vec3 wpos;

// 不用 sin 的哈希：大坐标在手机 GPU 上精度安全，远处水纹不成块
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

// 天上那一点是什么颜色（和 ink_sky 一个路数，少铺一层云、不画星星）
vec3 sky_at(vec2 at, float t) {
	float h = max(at.y, 0.0) / 0.22;
	vec3 c = mix(sky_hor, sky_mid, smoothstep(0.02, 0.58, h));
	c = mix(c, sky_top, smoothstep(0.50, 1.35, h));
	vec2 sun = sun_dir.xy / max(-sun_dir.z, 0.05);
	float low = (1.0 - smoothstep(0.07, 0.13, sun.y)) * (1.0 - g_night);
	float dull = smoothstep(0.42, 0.70, cloud_amt);
	c = mix(c, disc_col, low * (1.0 - dull) * 0.75 * exp(-length((at - sun) * vec2(0.62, 1.4)) * 3.6));
	float k = clamp(cloud_amt * 2.8, 0.0, 1.0);
	float slip = t * 0.0016 + cloud_at;
	vec4 w = cloud_row(cloud_tex, at, slip + 0.4, 1.45, -0.012, ROW_FAR, sun, low, cloud_col, cloud_shadow, disc_col);
	c = mix(c, w.rgb, w.a * k * 0.8);
	// 大朵的云只照出一半：全照出来，白天一河水都跟着云发白，水就不蓝了
	w = cloud_row(cloud_tex, at, slip * 1.7, 2.0, 0.035, ROW_NEAR, sun, low, cloud_col, cloud_shadow, disc_col);
	return mix(c, w.rgb, w.a * k * 0.5 * (1.0 - dull * 0.5));
}

// 一层横条：cell 一条多长多宽（米），cover 盖住几成
float strips(vec2 p, vec2 cell, float cover, float aa) {
	vec2 q = p / cell;
	float row = floor(q.y);
	q.x += hash(vec2(row, 3.0)) * 7.0;
	float col = floor(q.x);
	float r = hash(vec2(col, row));
	vec2 f = vec2(fract(q.x), fract(q.y)) - 0.5;
	// 两头尖、中间鼓的一条
	float half_w = 0.42 * (0.55 + 0.45 * hash(vec2(col, row + 9.0)));
	float th = 0.34 * (1.0 - pow(clamp(abs(f.x) / half_w, 0.0, 1.0), 2.0));
	float w = aa / cell.y;
	return step(1.0 - cover, r) * (1.0 - smoothstep(th - w, th + w, abs(f.y))) * step(abs(f.x), half_w);
}

void fragment() {
	float t = TIME;
	float dist = length(CAMERA_POSITION_WORLD - wpos);
	float aa = fwidth(wpos.z) * 0.7;
	float thin = clamp(0.34 / max(aa * 2.0, 0.0001), 0.0, 1.0);   // 条子扁过一个像素就收掉
	float night = g_night;
	vec3 under = mix(deep, tone, tone_k);
	// 照见天上哪一块：水面晃，照的地方也跟着上下左右挪一点；远了一个点盖住好多波，只剩一片匀的
	vec3 ray = normalize(wpos - CAMERA_POSITION_WORLD);
	float far_k = 1.0 / (1.0 + dist * 0.035);
	vec2 rip = vec2(noise(vec2(wpos.x * 0.55 + t * 0.22, wpos.z * 2.6 + t * 0.5)), noise(vec2(wpos.x * 1.3 - t * 0.35, wpos.z * 5.6 - t * 0.7))) - 0.5;
	vec2 up = vec2(ray.x, -ray.y) / max(-ray.z, 0.12);
	up += vec2((rip.x + rip.y * 0.6) * 0.05, (rip.x * 0.7 + rip.y) * 0.11) * far_k;
	vec3 mirror = sky_at(vec2(up.x, abs(up.y)), t);
	float fres = clamp(mix(0.30, 0.94, pow(1.0 - clamp(-ray.y, 0.0, 1.0), 4.0)) * mix(0.75, 1.05, clamp(refl, 0.0, 1.0)), 0.0, 0.95);
	vec3 water = mix(under, mix(under, sky_top, 0.35), 0.5);
	water = mix(water, mix(INK, sky_top, 0.45), night * 0.7);
	vec3 base = mix(water, mirror, fres);
	vec3 dark = mix(base, mix(water, INK, 0.45), 0.55);
	vec3 light = mix(base, mix(sky_hor, mirror, 0.4), 0.55);
	vec2 p = wpos.xz + vec2(-t * 0.35, 0.0);
	float wob = (noise(vec2(wpos.x * 0.5, wpos.z * 1.6 + t * 0.4)) - 0.5) * 5.0;
	// 浑的、清的：大团的深浅，跟着水慢慢走
	float body = noise(p * vec2(0.16, 0.34) + 3.0) * 0.65 + noise(p * vec2(0.45, 1.1)) * 0.35;
	base *= mix(0.90, 1.08, smoothstep(0.25, 0.75, body));
	base = mix(base, mix(murk, tone * 0.8, tone_k), 0.18 * (1.0 - smoothstep(6.0, 26.0, dist)) * (1.0 - night));
	vec3 c = base;
	// 水纹成片：一片平的照着天，一片起着纹。满河都是道道，水就成了一张席子
	float calm = mix(0.22, 1.0, smoothstep(0.46, 0.66, noise(vec2(p.x * 0.09 + 7.0, p.y * 0.20))));
	// 细波：一道道窄的，近看才有
	float fine_k = clamp(0.10 / max(aa * 2.0, 0.0001), 0.0, 1.0);
	c = mix(c, mix(base, light, 0.55), strips(p * vec2(1.0, 1.0) + vec2(t * 0.22, 1.3), vec2(1.1, 0.17), 0.30, aa) * fine_k * calm);
	c = mix(c, mix(base, dark, 0.60), strips(p + vec2(t * 0.10, 5.1), vec2(1.7, 0.23), 0.30, aa) * fine_k * calm);
	c = mix(c, dark, strips(p + 3.7, vec2(3.6, 0.62), 0.42, aa) * thin * 0.42 * calm);
	c = mix(c, light, strips(p * vec2(1.0, 1.0) + vec2(-t * 0.18, 0.0), vec2(2.4, 0.46), 0.34, aa) * thin * 0.46 * calm);
	// 对岸的影子
	float bank = step(wpos.z + wob, far_z + 9.0);
	float hang = 0.5 + 0.5 * noise(vec2(wpos.x * 0.35, 2.0));   // 有的楼高、影子拖得长
	float bank2 = (1.0 - smoothstep(far_z + 9.0, far_z + 9.0 + 14.0 * hang, wpos.z + wob * 1.5)) * step(0.45, noise(vec2(wpos.x * 0.8, wpos.z * 2.6 - t * 0.5)));
	c = mix(c, mix(bank_col, INK, 0.45), max(bank * 0.85, bank2 * 0.45));
	// 日月底下那一溜碎光
	vec3 sd = normalize(sun_dir);
	float sx = CAMERA_POSITION_WORLD.x + sd.x / max(-sd.z, 0.05) * (CAMERA_POSITION_WORLD.z - wpos.z);
	float lane = 1.0 - smoothstep(0.0, 1.8 + dist * 0.075, abs(wpos.x - sx));
	float glint = strips(p * vec2(1.0, 1.0) + vec2(t * 0.5, 0.0), vec2(1.5, 0.38), 0.25 + 0.6 * lane, aa) * step(0.04, lane);
	c = mix(c, mix(glint_col, disc_col, 0.7), glint * sparkle_k * (1.0 - g_wet) * mix(thin, 1.0, 0.4));
	// 雨点：一个个小圈
	if (g_wet > 0.0) {
		vec2 rc = floor(wpos.xz * vec2(1.6, 1.1));
		vec2 rf = fract(wpos.xz * vec2(1.6, 1.1)) - 0.5;
		float rt = fract(t * 0.9 + hash(rc));
		float ring = step(abs(length(rf) - rt * 0.42), 0.03) * (1.0 - step(0.8, rt));
		c = mix(c, light, ring * step(dist, 34.0));
	}
	// 冰
	float ice = step(0.3, g_snow) * (1.0 - salt);
	if (ice > 0.0) {
		vec2 ip = wpos.xz * 0.30;
		float crack = min(abs(noise(ip) - 0.5), abs(noise(ip * 2.3 + 7.0) - 0.5) * 1.4);
		vec3 ic = mix(vec3(0.62, 0.71, 0.80), vec3(0.24, 0.27, 0.42), night * 0.9);
		ic = mix(ic, ic * 0.62, step(crack, 0.016));
		ic = mix(ic, mix(vec3(0.93, 0.95, 0.98), vec3(0.36, 0.38, 0.55), night * 0.9), step(0.5, g_snow * noise(wpos.xz * vec2(0.35, 0.9))));
		c = mix(c, ic, ice);
	}
	ALBEDO = c;
}
