shader_type canvas_item;
render_mode blend_disabled, unshaded;
// 写的字落到纸上（scripts/ui/ink_art.gd）。src_tex 红是墨，绿是这个字蘸的墨剩多少（越绿越干），蓝是印章；back_tex 是纸、扇子、门板、石头地。
// 手生：笔画歪、墨洇开一圈；手熟：边收得住，笔快墨少的地方一丝一丝露白（飞白）。

uniform sampler2D src_tex : filter_linear, repeat_disable;
uniform sampler2D back_tex : filter_linear, repeat_disable;
uniform int medium = 0;            // 0 墨写在纸上 1 金粉写在匾上 2 水写在石头上
uniform float skill = 0.5;
uniform float seed = 0.0;
uniform float aspect = 1.0;
uniform float big = 0.3;            // 一个字有多高（占整张的几成）：手抖多少、洇多宽跟着字走，小字不至于糊成一团
uniform vec2 px;
uniform vec3 seal : source_color = vec3(0.74, 0.12, 0.10);

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float clumsy = 1.0 - skill;
	vec2 q = UV * vec2(aspect, 1.0);
	vec3 back = textureLod(back_tex, UV, 0.0).rgb;
	// 手抖：慢的弯加快的颤
	float k = clamp(big * 3.0, 0.26, 1.3);
	vec2 shake = (vec2(noise(q * 7.0 / k), noise(q * 7.0 / k + 40.0)) - 0.5) * 0.054 * k * clumsy
			+ (vec2(noise(q * 30.0 / k + 9.0), noise(q * 30.0 / k + 71.0)) - 0.5) * mix(0.0022, 0.0125, clumsy) * k;
	vec2 uv = UV + shake / vec2(aspect, 1.0);

	// 洇：往四下看一圈
	float reach = medium == 2 ? 4.0 : mix(1.1, 4.8 * clamp(k, 0.35, 1.0), clumsy);
	vec3 sum = textureLod(src_tex, uv, 0.0).rgb * 2.0;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.399963;
		sum += textureLod(src_tex, uv + vec2(cos(a), sin(a)) * px * reach * sqrt(float(i) + 0.6) * 0.75, 0.0).rgb;
	}
	sum /= 14.0;
	float dry = clamp(sum.g / max(sum.r, 0.02), 0.0, 1.0);

	// 这一笔往哪边走：四个方向里，墨连得最长的那个
	float best = -1.0;
	vec2 dir = vec2(1.0, 0.0);
	for (int d = 0; d < 6; d++) {
		float a = float(d) * 0.5236;
		vec2 v = vec2(cos(a), sin(a));
		float run = 0.0;
		for (int i = 1; i <= 3; i++) {
			vec2 o = v * px * float(i) * 11.0;
			run += textureLod(src_tex, uv + o, 0.0).r + textureLod(src_tex, uv - o, 0.0).r;
		}
		if (run > best) {
			best = run;
			dir = v;
		}
	}
	vec2 along = vec2(dot(q, dir), dot(q, vec2(-dir.y, dir.x)));
	float hair = noise(vec2(along.x * 7.0, along.y * 230.0)) * 0.62 + noise(vec2(along.x * 21.0, along.y * 430.0) + 17.0) * 0.38;
	float load = noise(q * 3.1 + 5.0) * 0.5 + noise(q * 11.0 + 23.0) * 0.5;

	float fibre = noise(q * 260.0) * 0.55 + noise(q * 110.0 + 13.0) * 0.45;
	float body = smoothstep(0.34, 0.56, sum.r + (fibre - 0.5) * mix(0.10, 0.34, clumsy));
	float bare = smoothstep(0.42, 0.72, hair + dry * 0.55 + (load - 0.5) * 0.7 - 0.30);
	body *= 1.0 - bare * mix(0.10, 0.94, clamp(dry * 1.25, 0.0, 1.0)) * smoothstep(0.15, 0.6, skill + dry * 0.3);

	vec3 res;
	if (medium == 2) {             // 水：石头湿了颜色就深，干的从边上往里收
		float wet = smoothstep(0.30, 0.52, sum.r + (fibre - 0.5) * 0.2 - dry * (0.35 + 0.5 * load));
		vec3 damp = back * back * vec3(0.62, 0.66, 0.72) + vec3(0.010, 0.014, 0.020);
		float glint = smoothstep(0.66, 0.86, noise(vec2(q.x * 15.0, q.y * 46.0) + 3.0)) * 0.10;
		res = mix(back, damp + glint * vec3(0.75, 0.86, 1.0), wet * 0.92);
	} else if (medium == 1) {      // 金字：刻进去半分，左上亮右下暗
		float up = textureLod(src_tex, uv - px * vec2(2.4, 2.4), 0.0).r;
		float down = textureLod(src_tex, uv + px * vec2(2.4, 2.4), 0.0).r;
		vec3 gold = mix(vec3(0.62, 0.43, 0.15), vec3(0.93, 0.75, 0.38), clamp(0.35 + load * 0.55 + (fibre - 0.5) * 0.25, 0.0, 1.0));
		gold *= 1.0 + (down - up) * 0.42;
		float solid = smoothstep(0.36, 0.56, sum.r) * (1.0 - smoothstep(0.80, 0.97, fibre * 0.6 + load * 0.55) * 0.55);
		float under = smoothstep(0.3, 0.6, textureLod(src_tex, uv - px * vec2(3.5, 4.5), 0.0).r);
		res = mix(back * (1.0 - under * 0.45), gold, solid);
	} else {
		// 墨：蘸饱的地方发亮发黑，收笔的地方淡；洇出去的一圈是灰的
		float halo = smoothstep(0.04, 0.42, sum.r) * clumsy * 0.32 * (0.6 + 0.8 * fibre);
		float rim = 1.0 - smoothstep(0.55, 0.95, sum.r);
		float deep = mix(0.86, 0.97, load) + rim * 0.04 - dry * 0.10;
		vec3 ink = mix(vec3(0.105, 0.095, 0.10), vec3(0.035, 0.034, 0.045), load);
		res = mix(back, back * vec3(0.50, 0.48, 0.50), halo);
		res = mix(res, ink, body * deep);
	}
	// 印章：印泥有厚有薄
	float mark = smoothstep(0.35, 0.65, textureLod(src_tex, UV, 0.0).b + (fibre - 0.5) * 0.45);
	res = mix(res, seal * (0.92 + 0.16 * fibre), mark * (0.80 + 0.18 * load));
	COLOR = vec4(clamp(res, 0.0, 1.0), 1.0);
}
