shader_type canvas_item;
render_mode blend_disabled, unshaded;
// 「显影」：照片 → 手绘墨线 + 青梅双色孔版套印。第 2 遍（最后一遍）：竖着模糊完，出墨线，再一版一版套色。
//
// XDoG（eXtended Difference of Gaussians, Winnemöller et al. 2012）：
//   S = (1 + p)·G_σ(I) − p·G_kσ(I)
//   T = 1                       , S ≥ ε
//       1 + tanh(φ·(S − ε))     , S < ε
// T 是墨版：暗的地方整片是墨，明暗交界的地方勾出线。
// 专色版按亮度挂网（网点）：左边的人印青，右边的人印梅，两个人挨着的那一条两版都印、叠成深色。
// 三块版各自错开一两个像素，是孔版印刷套不准的那一点。
//
// 三遍：xdog_src（摆正、取亮度）→ xdog_blur（横着模糊）→ 这一遍。见 scripts/ui/develop.gd。
// TEXTURE 是上一遍的结果（rg = G_σ，ba = G_kσ，各 16 位），tone_tex 是第 0 遍的亮度。

uniform sampler2D tone_tex : filter_linear, repeat_disable;
uniform float sigma = 1.3;
uniform float k = 1.6;
uniform float p_sharp = 16.0;
uniform float epsilon : hint_range(0.0, 1.0) = 0.42;
uniform float phi = 9.0;
uniform float lo = 0.0;
uniform float hi = 1.0;
uniform float gamma = 1.0;

uniform vec4 ink : source_color = vec4(0.169, 0.165, 0.2, 1.0);
uniform vec4 qing : source_color = vec4(0.18, 0.545, 0.478, 1.0);
uniform vec4 mei : source_color = vec4(0.851, 0.282, 0.373, 1.0);
uniform vec4 overlap : source_color = vec4(0.29, 0.208, 0.275, 1.0);
uniform vec4 paper : source_color = vec4(0.957, 0.933, 0.882, 1.0);

uniform float split : hint_range(0.0, 1.0) = 0.5;  // 青和梅在哪儿交界（两个人中间）
uniform float blend : hint_range(0.0, 0.5) = 0.16; // 交界那一条两版都印，有多宽
uniform bool swap = false;                         // 左梅右青
uniform float tone_paper = 0.80;  // 比这亮：留纸
uniform float tone_solid = 0.34;  // 比这暗：专色印实
uniform float dot_px = 7.0;       // 网点的间距（卡片像素）

// 一版一版印出来：0 还没印，1 印完。取景的时候三块版都是 1
uniform float plate_qing : hint_range(0.0, 1.0) = 1.0;
uniform float plate_mei : hint_range(0.0, 1.0) = 1.0;
uniform float plate_ink : hint_range(0.0, 1.0) = 1.0;

const int R = 8;

float tone(float l) {
	return pow(clamp((l - lo) / max(0.001, hi - lo), 0.0, 1.0), gamma);
}

float unpack(vec2 v) {
	return (floor(v.x * 255.0 + 0.5) * 256.0 + floor(v.y * 255.0 + 0.5)) / 65535.0;
}

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 挂网：转过一个角度的圆点。返回这一点在网里的门槛（0 ~ 1），比它暗才落墨
float screen(vec2 px, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	vec2 q = vec2(c * px.x - s * px.y, s * px.x + c * px.y) * (PI / dot_px);
	return 0.5 - 0.5 * cos(q.x) * cos(q.y);
}

// 这块版在 at 这个位置印多少专色（at 是错开以后的位置）
float spot(vec2 at, vec2 px, float angle) {
	float l = tone(texture(tone_tex, at).r);
	float d = clamp((tone_paper - l) / (tone_paper - tone_solid), 0.0, 1.0);
	float th = screen(px, angle);
	return smoothstep(th - 0.12, th + 0.12, d * 1.16 - 0.08);
}

// 滚筒从左到右压过去：progress 到哪儿印到哪儿，边上不齐
float sweep(float progress, vec2 uv, float seed) {
	float edge = progress * 1.3 - 0.15 + (noise(vec2(uv.y * 9.0, seed)) - 0.5) * 0.06;
	return smoothstep(edge + 0.02, edge - 0.10, uv.x);
}

void fragment() {
	vec2 tp = TEXTURE_PIXEL_SIZE;
	vec2 px = UV / tp;

	// 墨版
	float g1 = 0.0;
	float g2 = 0.0;
	float w1 = 0.0;
	float w2 = 0.0;
	float s2 = sigma * k;
	for (int i = -R; i <= R; i++) {
		float d = float(i);
		vec4 t = texture(TEXTURE, UV + vec2(0.0, d * tp.y));
		float a = exp(-d * d / (2.0 * sigma * sigma));
		float b = exp(-d * d / (2.0 * s2 * s2));
		g1 += unpack(t.rg) * a;
		w1 += a;
		g2 += unpack(t.ba) * b;
		w2 += b;
	}
	g1 /= w1;
	g2 /= w2;
	float sharp = (1.0 + p_sharp) * g1 - p_sharp * g2;
	float line = sharp >= epsilon ? 1.0 : 1.0 + tanh(phi * (sharp - epsilon));
	float k_ink = 1.0 - clamp(line, 0.0, 1.0);

	// 专色版：青在左，梅在右，中间那一条两版都有
	float x = swap ? 1.0 - UV.x : UV.x;
	float cover_q = 1.0 - smoothstep(split, split + blend, x);
	float cover_m = smoothstep(split - blend, split, x);
	float q = spot(UV + vec2(2.0, -1.5) * tp, px + vec2(2.0, -1.5), 0.26) * cover_q;
	float m = spot(UV + vec2(-1.5, 2.0) * tp, px + vec2(-1.5, 2.0), 1.31) * cover_m;

	// 纸：一点颗粒
	float grain = noise(px * 0.9) * 0.6 + hash(px) * 0.4;
	vec3 c = paper.rgb * (0.97 + 0.03 * grain);

	// 油墨吃不匀：实地里漏几个白点
	float starve = smoothstep(0.08, 0.2, noise(px * 0.45 + 17.0) * 0.7 + hash(px + 3.0) * 0.3);
	q *= sweep(plate_qing, UV, 1.0) * mix(0.82, 1.0, starve);
	m *= sweep(plate_mei, UV, 2.0) * mix(0.82, 1.0, starve);
	k_ink *= sweep(plate_ink, UV, 3.0) * mix(0.86, 1.0, smoothstep(0.05, 0.16, noise(px * 0.6 + 41.0)));

	float both = min(q, m);
	c = mix(c, qing.rgb, (q - both) * 0.92);
	c = mix(c, mei.rgb, (m - both) * 0.92);
	c = mix(c, overlap.rgb, both * 0.94);
	c = mix(c, ink.rgb, k_ink);
	COLOR = vec4(c, 1.0);
}
