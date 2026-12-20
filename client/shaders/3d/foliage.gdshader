shader_type spatial;
// 树冠：模型树那种海绵团（微缩模型里树就是这么做的）。一团团颜色深浅不一、表面细碎起伏，风一吹整团轻轻晃。
// 季节：leaf 颜色由 stage3d 按春夏秋冬设；冬天整团藏起来只剩枝子。
// 光照自己算（light()）：三阶色带与连续漫反射混合；叶子是透的——背着太阳、被别的叶团挡住太阳的那面也透出一层叶子本色；
// 路灯贴着树冠的时候，灯跟前那几团叶子不照成一团白。

global uniform float g_snow;
global uniform float g_night;
uniform vec3 leaf : source_color = vec3(0.32, 0.45, 0.2);
uniform vec3 leaf2 : source_color = vec3(0.5, 0.58, 0.25);
uniform float sway = 1.0;
uniform bool distant = false;

varying vec3 wpos;
varying vec3 wnrm;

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
	float s = sin(TIME * 1.3 + w.x * 0.7 + w.y * 0.4) * 0.03 + sin(TIME * 3.1 + w.z * 2.0) * 0.008;
	VERTEX.x += s * sway * clamp(VERTEX.y + 0.5, 0.0, 1.5);
	// 表面碎一点：一团团的叶子
	float n = noise(w * 7.0) * 0.7 + noise(w * 19.0) * 0.3;
	VERTEX += NORMAL * (n - 0.5) * 0.16;
	wpos = w;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// 树冠边缘留小块透光空隙。远岸树木按整簇叶片来画，避免细叶在镜头移动时闪烁。
	float n = noise(wpos * (distant ? vec3(2.5, 3.6, 2.5) : vec3(14.0, 21.0, 10.0)));
	if (dot(NORMAL, VIEW) < (distant ? 0.68 : 0.42) * n) {
		discard;
	}
	float n2 = noise(wpos * 3.0);
	// 叶簇留深色的底，在朝上的枝叶画两级浅色斑块。
	// 对岸的树冠缩到几十个像素时只留大块，避免小叶片在远处闪。
	float detail = 1.0 - smoothstep(24.0, 58.0, -VERTEX.z);
	float lightness = n2 * 0.65 + n * 0.35 + wnrm.y * 0.1;
	vec3 c = mix(leaf, leaf2, 0.58 * smoothstep(0.41, 0.5, lightness)
			+ 0.42 * smoothstep(0.59, 0.63, lightness));
	c *= 0.79 + 0.21 * smoothstep(0.44, 0.57, n);
	c = mix(mix(leaf, leaf2, 0.27) * (0.66 + 0.28 * n2), c, detail);
	if (distant) {
		c = mix(leaf, leaf2, 0.39 * smoothstep(0.45, 0.56, lightness));
	}
	// 朝上的面亮一点（叶子顶上受光多）
	c *= 0.85 + 0.25 * clamp(wnrm.y, 0.0, 1.0);
	float snow = g_snow * smoothstep(0.3, 0.8, wnrm.y) * step(0.4, n);
	// 夜里树上的雪跟地上的一样压成月光下的灰蓝（不然冬夜一树白得发亮）
	c = mix(c, mix(vec3(0.92, 0.94, 0.97), vec3(0.34, 0.38, 0.48), g_night * 0.85), snow);
	ALBEDO = c;
	ROUGHNESS = 0.9;  // 自己写了 light()、不出高光，SPECULAR 写了也不起作用
	// 透光的颜色跟着叶子走：夏天黄绿、秋天暖黄（原来写死一个黄绿，秋天的叶子透出来发乌）；积了雪的地方不透
	vec3 lt = mix(leaf, leaf2, 0.5);
	BACKLIGHT = sqrt(lt / max(max(lt.r, lt.g), 0.001)) * 0.20 * (1.0 - snow);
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
		// 树冠分三阶：偏青靛暗部反弹光 → 通透中调 → 向阳暖黄绿/金黄冠顶
		float mid_step = smoothstep(0.32, 0.56, eff_l) * sh;
		float hi_step = smoothstep(0.68, 0.88, eff_l) * sh * smoothstep(-0.1, 0.5, wnrm.y);
		vec3 sh_col = mix(vec3(0.24, 0.35, 0.44), vec3(0.08, 0.11, 0.16), night_conv);
		vec3 mid_col = vec3(0.76, 0.81, 0.76);
		vec3 hi_col = mix(vec3(1.06, 1.04, 0.86), vec3(0.78, 0.84, 0.96), night_conv);
		vec3 ramp = mix(sh_col, mid_col, mid_step);
		ramp = mix(ramp, hi_col, hi_step);
		// 冬季积雪切回中性漫反射，保证雪面自然受月光照亮
		ramp = mix(ramp, vec3(mix(0.24, 0.96, ndl * sh)), clamp(g_snow, 0.0, 1.0));
		DIFFUSE_LIGHT += lc * mix(vec3(0.60 * ndl + 0.25 * smoothstep(0.35, 0.45, ndl)) * att, ramp, 0.48);
		// 柔和逆光透叶与轻盈冠顶轮廓透光（夜晚收敛不发光）
		float ndv = max(dot(NORMAL, VIEW), 0.0);
		float back_dir = smoothstep(-0.2, 0.8, dot(-LIGHT, VIEW));
		float d_approx = mix(ndl, mid_step, 0.5) * sh;
		float tr = mix(0.22 * (1.0 - night_conv), max(1.0 - d_approx, 0.0) * (0.55 + 0.45 * back_dir), att);
		float rim = pow(max(1.0 - ndv, 0.0001), 3.0) * (0.25 + 0.75 * back_dir) * (0.35 + 0.65 * mid_step) * (1.0 - night_conv) * 0.24;
		DIFFUSE_LIGHT += lc * BACKLIGHT * (tr + rim) * (distant ? 0.23 : 1.0);
	} else {
		float ld = smoothstep(0.0, 0.65, ndl) * 0.85 + ndl * 0.15;
		DIFFUSE_LIGHT += lc * ld * att;
		// 路灯只透灯跟前那几团，远一点的背面不透
		float tr = max(1.0 - ndl, 0.0) * att * att * 0.75;
		DIFFUSE_LIGHT += lc * BACKLIGHT * tr;
	}
}
