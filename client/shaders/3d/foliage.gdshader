shader_type spatial;
// 树冠：吉卜力 / 京阿尼三阶手绘日漫树冠。
// 去掉粗糙颗粒海绵球感，改为多尺度柔和叶簇斑块、三段色阶明暗（向阳暖黄绿/金黄冠顶、通透中调、偏青靛暗部反弹光）、
// 柔和逆光透叶与轻盈微风摆动。严格保留夜晚防发光逻辑与冬季积雪压暗逻辑。

global uniform float g_snow;
global uniform float g_night;
uniform vec3 leaf : source_color = vec3(0.32, 0.45, 0.2);
uniform vec3 leaf2 : source_color = vec3(0.5, 0.58, 0.25);
uniform float sway = 1.0;

varying vec3 wpos;
varying vec3 wnrm;
varying float v_lobe;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// 轻盈分层微风摆动：枝叶随风柔和摇曳
	float height_k = clamp(VERTEX.y + 0.5, 0.0, 1.5);
	float gust = sin(TIME * 1.15 + w.x * 0.55 + w.z * 0.35) * 0.036 + sin(TIME * 2.45 + w.x * 1.3 + w.y * 0.9) * 0.011;
	VERTEX.x += gust * sway * height_k;
	VERTEX.z += sin(TIME * 0.92 + w.x * 0.4 + w.z * 0.65) * 0.014 * sway * height_k;
	// 柔和叶簇起伏（不再使用高频碎噪，呈手绘云朵状叶团轮廓）
	float lobe = noise(w * 2.7) * 0.68 + noise(w * 6.0) * 0.32;
	VERTEX += NORMAL * (lobe - 0.5) * 0.14;
	v_lobe = lobe;
	wpos = w;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// 多尺度柔和叶簇斑块：大团块明暗 + 中小手绘叶笔触
	float cluster = noise(wpos * 3.2 + vec3(2.1, 0.8, -1.7));
	float tuft = noise(wpos * 7.2 + vec3(-1.3, 3.9, 2.4));
	float canopy_p = v_lobe * 0.42 + cluster * 0.40 + tuft * 0.18;
	float crown = clamp(wnrm.y * 0.5 + 0.5, 0.0, 1.0);
	float mix_k = smoothstep(0.28, 0.74, canopy_p * 0.72 + crown * 0.38);
	vec3 c = mix(leaf * 0.90, leaf2 * 1.08, mix_k);
	// 柔和团块层次与冠顶受光提亮
	c *= 0.86 + 0.24 * smoothstep(0.22, 0.82, cluster * 0.68 + tuft * 0.32);
	c *= 0.90 + 0.16 * crown;
	// 冬季积雪压暗（夜里与地面雪一样压成月光灰蓝）
	float snow = g_snow * smoothstep(0.28, 0.78, wnrm.y) * smoothstep(0.30, 0.58, cluster * 0.68 + v_lobe * 0.32);
	c = mix(c, mix(vec3(0.90, 0.93, 0.97), vec3(0.34, 0.38, 0.48), g_night * 0.85), snow);
	ALBEDO = c;
	ROUGHNESS = 0.88;
	// 透光色跟着叶片本色走（兼容春樱/夏绿/秋金/花灌木）；积雪处不透光
	vec3 lt = mix(leaf, leaf2, 0.6);
	float maxc = max(max(lt.r, lt.g), max(lt.b, 0.001));
	BACKLIGHT = sqrt(max(lt / maxc, vec3(0.0))) * 0.34 * (1.0 - snow);
}

void light() {
	float raw_ndl = dot(NORMAL, LIGHT);
	float ndl = max(raw_ndl, 0.0);
	float att = ATTENUATION;
	if (!LIGHT_IS_DIRECTIONAL) {
		// 路灯贴着树冠：保持软封顶（PR #104），离灯远的那半边照样暗下去
		att = 0.7 * att / (1.0 + att);
	}
	vec3 lc = LIGHT_COLOR / PI;
	float night_conv = clamp((g_night - 0.3) / 0.7, 0.0, 1.0);
	// 夜里（g_night > 0.3）抑制平行月光对叶团的过度提亮（PR #104）；冬天积雪保留月光照明
	if (LIGHT_IS_DIRECTIONAL && g_snow <= 0.0) {
		lc *= 1.0 - 0.55 * night_conv;
	}
	if (LIGHT_IS_DIRECTIONAL) {
		float sh = smoothstep(0.18, 0.72, att);
		float eff_l = raw_ndl * 0.5 + 0.5;
		// 吉卜力 / 京阿尼三阶色阶：偏青靛暗部反弹光 → 通透中调 → 向阳暖黄绿/金黄冠顶
		float mid_step = smoothstep(0.32, 0.56, eff_l) * sh;
		float hi_step = smoothstep(0.68, 0.88, eff_l) * sh * smoothstep(-0.1, 0.5, wnrm.y);
		vec3 sh_col = mix(vec3(0.24, 0.35, 0.44), vec3(0.08, 0.11, 0.16), night_conv);
		vec3 mid_col = vec3(0.76, 0.81, 0.76);
		vec3 hi_col = mix(vec3(1.06, 1.04, 0.86), vec3(0.78, 0.84, 0.96), night_conv);
		vec3 ramp = mix(sh_col, mid_col, mid_step);
		ramp = mix(ramp, hi_col, hi_step);
		// 冬季积雪切回中性漫反射，保证雪面自然受月光照亮
		ramp = mix(ramp, vec3(mix(0.24, 0.96, ndl * sh)), clamp(g_snow, 0.0, 1.0));
		DIFFUSE_LIGHT += lc * ramp;
		// 柔和逆光透叶与轻盈冠顶轮廓透光（夜晚收敛不发光）
		float ndv = max(dot(NORMAL, VIEW), 0.0);
		float back_dir = smoothstep(-0.2, 0.8, dot(-LIGHT, VIEW));
		float d_approx = mix(ndl, mid_step, 0.5) * sh;
		float tr = mix(0.22 * (1.0 - night_conv), max(1.0 - d_approx, 0.0) * (0.55 + 0.45 * back_dir), att);
		float rim = pow(max(1.0 - ndv, 0.0001), 3.0) * (0.25 + 0.75 * back_dir) * (0.35 + 0.65 * mid_step) * (1.0 - night_conv) * 0.24;
		DIFFUSE_LIGHT += lc * BACKLIGHT * (tr + rim);
	} else {
		float ld = smoothstep(0.0, 0.65, ndl) * 0.85 + ndl * 0.15;
		DIFFUSE_LIGHT += lc * ld * att;
		// 路灯只透灯跟前那几团，远一点的背面不透
		float tr = max(1.0 - ndl, 0.0) * att * att * 0.75;
		DIFFUSE_LIGHT += lc * BACKLIGHT * tr;
	}
}
