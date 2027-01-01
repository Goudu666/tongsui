shader_type spatial;
// 头发：大片的发束，两块明暗，高光是绕头一圈连着的亮带，下沿顺着每束出尖。
// UV = (横过发束 -1~1, 顺着发束 0 根 ~ 1 梢)，UV2 = (这一束的层次, 离天使环多远，头半径，见 head.py 的 ring)。
render_mode cull_disabled, diffuse_lambert;

#include "res://shaders/3d/set_light.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform float shade_form = 0.5; // 站在影子里还留几成明暗

uniform vec3 base = vec3(0.12, 0.12, 0.17);
uniform vec3 dark = vec3(0.078, 0.071, 0.102);
uniform vec3 shine = vec3(0.36, 0.50, 0.62);
uniform float radius = 0.113;
uniform float ring_w = 0.105;   // 亮带半宽（头半径）
uniform vec2 sway = vec2(0.0);
uniform vec4 thin = vec4(0.0);  // 秃顶那一圈：发根往头皮的颜色里化（rgb 头皮，a 化几成），不然从背后看是一排锯齿
uniform vec3 shift = vec3(0.0); // 辫子的原点离头心多远

varying float halo;
varying flat float tone; // 一束一个数，不能插值：插出来的零头会让下面那几个 fract 来回跳，亮带里闪碎点

void vertex() {
	halo = UV2.y;
	VERTEX.xz += sway * UV.y * UV.y;
	tone = UV2.x;
	// 太阳投影的时候整个人顺着光往后退一截：地上的影子位置不变，自己身上不落碎影（头发、胳膊、领子的影都是画的）
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX -= (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.75, 0.0)).xyz;
	}
}

void fragment() {
	OWN_DEPTH
	float u = abs(UV.x);
	float aa = fwidth(UV.x) + 0.001;
	float near = 1.0 - smoothstep(0.10, 0.35, aa);
	// 每束有自己的层次（tone）：里层压暗，外层亮；离远了只剩两块
	vec3 c = mix(base, dark, 0.50 * step(tone, 0.30));
	c = mix(c, min(base * 1.13 + 0.008, vec3(max(0.86, base.g))), step(0.66, tone));
	// 从发根到发梢慢慢变浅，往高光的颜色里偏一点
	c = mix(c * 0.92, mix(c, shine, 0.17), smoothstep(0.35, 1.0, UV.y));
	// 亮带上下的底色跟着亮起来一层，由深到浅再到深，头发才有绸子的光泽
	float glow = halo / 0.26;
	c = mix(c, shine, 0.20 * exp(-glow * glow) * step(0.24, tone));
	// 亮带底下到耳朵这一段沉下去，脸就从头发里亮出来；再往下（长发）又慢慢回到本色
	float deep = smoothstep(0.24, 0.70, -halo) * (1.0 - smoothstep(1.1, 1.9, -halo));
	c = mix(c, mix(dark, c, 0.45), 0.55 * deep);
	// 束里顺着发丝的一笔：外层的束才有，三束里有两束
	float seed = fract(tone * 23.7);
	float at_x = UV.x - mix(-0.40, 0.30, seed);
	float stroke = 0.055 * sin(clamp((UV.y - 0.25 - 0.2 * seed) / 0.7, 0.0, 1.0) * PI) * step(0.38, tone) * step(0.33, fract(tone * 41.3));
	c = mix(c, mix(base, dark, 0.6), near * step(abs(at_x), stroke));
	// 束的边压一条暗，发根埋进里层
	c = mix(c, dark, smoothstep(0.88 - aa, 0.88 + aa, u) * near * 0.5);
	c = mix(c, dark, 0.45 * (1.0 - step(0.05, UV.y)));
	if (thin.a > 0.0) {
		float root = UV.y + 0.05 * sin(UV.x * 9.0 + tone * 40.0);
		c = mix(c, thin.rgb, thin.a * (1.0 - smoothstep(0.12, 0.52, root)));
	}
	ALBEDO = FRONT_FACING ? c : dark;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	vec3 lc = LIGHT_COLOR / PI;
	float ndl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float sun = mix(shade_form, 1.0, smoothstep(0.42, 0.58, ATTENUATION));
		float lit = ink_step(0.18, ndl);
		DIFFUSE_LIGHT += lc * lit * sun;
		// 天使环：一整圈连着的亮带。上沿缓，下沿在每束中间往下拉一个尖；束和束在边上接住，所以不断
		float u = abs(UV.x - 0.35 * (fract(tone * 3.7) - 0.5));
		float h = ring_w * smoothstep(0.12, 0.62, ndl) * step(0.24, tone);
		float peak = pow(max(0.0, 1.0 - u), 1.35) * (0.75 + 0.9 * fract(tone * 7.9));
		float y = halo + 0.035 * (fract(tone * 5.1) - 0.5);
		float k = step(y, h * (0.42 + 0.30 * (1.0 - u * u))) * step(-h * (0.30 + 1.25 * peak), y);
		// 底下再跟一道细的，半数的束有
		float y2 = y + h * (2.0 + 0.6 * fract(tone * 9.1));
		k = max(k, step(abs(y2), h * 0.20 * max(0.0, 1.0 - 1.7 * u)) * step(0.5, fract(tone * 13.7)));
		k *= step(0.03, h);
		SPECULAR_LIGHT += vec3(dot(lc, vec3(0.4, 0.4, 0.2))) * 1.6 * max(shine - ALBEDO, vec3(0.0)) * k * sun;
	} else {
		vec3 c = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, c * 0.9 * smoothstep(0.196, 0.204, ATTENUATION * smoothstep(-0.12, 0.3, ndl)));
	}
}
