shader_type canvas_item;
render_mode blend_disabled, unshaded;
// 画画第 3 遍：落到纸上。蜡笔、铅笔、水彩、油画、插图、墙上的漆，各有各的底子和毛病。
// skill 0 是头一回拿笔，1 是一辈子的手：线抖不抖、颜色收不收得住、敢不敢留白，都跟着它走。

uniform sampler2D src_tex : filter_linear, repeat_disable;
uniform int medium = 2;            // 0 蜡笔 1 铅笔 2 水彩 3 油画 4 插图（墨线加两三个颜色） 5 墙画
uniform float skill = 0.5;
uniform float seed = 0.0;
uniform float aspect = 1.6;
uniform vec2 px;
uniform sampler2D raw_tex : filter_linear, repeat_disable;   // 没收笔之前的，勾线用
uniform vec3 paper : source_color = vec3(0.965, 0.945, 0.90);
uniform vec3 ink : source_color = vec3(0.17, 0.165, 0.2);

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 q) {
	return noise(q) * 0.5 + noise(q * 2.03 + 11.0) * 0.3 + noise(q * 4.1 + 37.0) * 0.2;
}

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec2 shake(vec2 uv, float amp, float at) {
	vec2 q = uv * vec2(aspect, 1.0);
	return uv + vec2(noise(q * 7.0 + at) - 0.5, noise(q * 7.0 + at + 19.0) - 0.5) * amp * vec2(1.0 / aspect, 1.0);
}

// 一条边有多清楚：wide 越大勾的线越粗
float edge(sampler2D tex, vec2 uv, float wide) {
	vec2 d = px * wide;
	vec3 a = textureLod(tex, uv + vec2(-d.x, -d.y), 0.0).rgb;
	vec3 b = textureLod(tex, uv + vec2(0.0, -d.y), 0.0).rgb;
	vec3 c = textureLod(tex, uv + vec2(d.x, -d.y), 0.0).rgb;
	vec3 e = textureLod(tex, uv + vec2(-d.x, 0.0), 0.0).rgb;
	vec3 f = textureLod(tex, uv + vec2(d.x, 0.0), 0.0).rgb;
	vec3 g = textureLod(tex, uv + vec2(-d.x, d.y), 0.0).rgb;
	vec3 h = textureLod(tex, uv + vec2(0.0, d.y), 0.0).rgb;
	vec3 i = textureLod(tex, uv + vec2(d.x, d.y), 0.0).rgb;
	vec3 gx = (c + 2.0 * f + i) - (a + 2.0 * e + g);
	vec3 gy = (g + 2.0 * h + i) - (a + 2.0 * b + c);
	return length(sqrt(gx * gx + gy * gy));
}

// 顺着一个角度排的线，线自己有粗细、有断
float hatch(vec2 q, float ang, float gap, float dark) {
	float c = cos(ang);
	float s = sin(ang);
	vec2 r = vec2(c * q.x - s * q.y, s * q.x + c * q.y);
	r.y += (noise(vec2(r.x * 2.2, floor(r.y / gap)) + ang) - 0.5) * gap * 0.9;
	float band = abs(fract(r.y / gap) - 0.5) * 2.0;
	float press = 0.65 + 0.7 * noise(vec2(r.x * 5.0, floor(r.y / gap) * 3.1));
	return (1.0 - smoothstep(dark * 0.75, dark * 0.75 + 0.28, band)) * press * step(0.02, dark);
}

// 蜡笔盒里就这么几支
vec3 crayon(vec3 c) {
	float l = lum(c);
	vec3 v = c - l;
	float sat = max(max(abs(v.r), abs(v.g)), abs(v.b));
	vec3 box[11] = vec3[](vec3(0.86, 0.24, 0.20), vec3(0.95, 0.52, 0.18), vec3(0.98, 0.82, 0.26), vec3(0.36, 0.66, 0.31), vec3(0.17, 0.45, 0.33),
		vec3(0.33, 0.62, 0.86), vec3(0.17, 0.32, 0.66), vec3(0.50, 0.32, 0.62), vec3(0.56, 0.35, 0.21), vec3(0.96, 0.72, 0.62), vec3(0.24, 0.23, 0.27));
	vec3 want = clamp(l + v * (1.0 + 1.3 * smoothstep(0.02, 0.12, sat)) + 0.04, 0.0, 1.0);
	float best = 9.0;
	vec3 got = box[0];
	for (int i = 0; i < 11; i++) {
		vec3 d = want - box[i];
		float far = dot(d, d) + 0.6 * dot(d - lum(d), d - lum(d));
		if (far < best) {
			best = far;
			got = box[i];
		}
	}
	return got;
}

void fragment() {
	vec2 q = UV * vec2(aspect, 1.0);
	float tooth = fbm(q * 210.0);                // 纸面的毛
	float clumsy = 1.0 - skill;
	vec3 base = paper * (0.975 + 0.05 * (tooth - 0.5));
	vec3 col = textureLod(src_tex, UV, 0.0).rgb;
	vec3 res = base;

	if (medium == 0) {
		vec2 uv = shake(UV, 0.014 + 0.03 * clumsy, 3.0);
		vec3 c = textureLod(src_tex, uv, 0.0).rgb;
		float l = lum(c);
		vec3 wax = crayon(c);
		// 一片一片来回涂，每片的方向不一样；手越小，漏的白越多
		float patch_at = floor(noise(q * 3.0 + 5.0) * 4.0);
		float ang = 0.5 + patch_at * 0.45;
		float rows = hatch(q, ang, 0.017, 0.92 - 0.25 * smoothstep(0.55, 0.95, l));
		float cover = clamp(rows * (1.05 - 0.75 * smoothstep(0.80, 0.99, l)), 0.0, 1.0);
		cover *= smoothstep(0.20, 0.50, tooth + 0.22 * (1.0 - l) + 0.10 * skill);
		res = mix(base, wax * (0.92 + 0.16 * tooth), cover * 0.94);
		float line = smoothstep(0.55, 1.1, edge(src_tex, shake(UV, 0.02 + 0.03 * clumsy, 9.0), 2.6));
		line *= smoothstep(0.26, 0.48, tooth + 0.12);
		res = mix(res, vec3(0.20, 0.17, 0.20), line * 0.85);
	} else if (medium == 1) {
		vec2 uv = shake(UV, 0.016 * clumsy, 3.0);
		float l = pow(lum(textureLod(src_tex, uv, 0.0).rgb), 0.85);
		float d = 1.0 - l;
		float g = 0.0;
		float gap = mix(0.0125, 0.0075, skill);
		g += hatch(q, 0.75, gap, smoothstep(0.18, 0.85, d)) * 0.55;
		g += hatch(q, 0.75 + mix(0.5, 1.1, skill), gap * 1.1, smoothstep(0.45, 1.0, d)) * 0.5;
		g += hatch(q, 2.4, gap * 0.9, smoothstep(0.68, 1.05, d)) * 0.5 * skill;
		g += smoothstep(0.5, 1.0, d) * 0.22 * skill;     // 手熟了会拿指头抹一层
		// 起稿的线：手生的描好几道，对不齐
		float n = 0.0;
		for (int i = 0; i < 3; i++) {
			float amp = 0.004 + 0.018 * clumsy * float(i);
			n = max(n, smoothstep(0.42, 1.0, edge(raw_tex, shake(UV, amp, 40.0 + 13.0 * float(i)), 1.5)) * (i == 0 ? 0.9 : 0.5 * clumsy));
		}
		g = clamp(g + n, 0.0, 1.0) * (0.55 + 0.6 * smoothstep(0.25, 0.65, tooth));
		res = mix(base, vec3(0.23, 0.225, 0.25), clamp(g, 0.0, 0.93));
	} else if (medium == 2) {
		// 水往下走：手生的时候颜色淌到隔壁去
		float run = pow(noise(vec2(q.x * 9.0, 2.0)), 2.0) * 0.10 * clumsy * clumsy;
		vec2 uv = shake(UV - vec2(0.0, run), 0.02 * clumsy + 0.006, 3.0);
		vec3 c = textureLod(src_tex, uv, 0.0).rgb;
		float l = lum(c);
		vec3 dye = clamp(l + (c - l) * mix(1.0, 1.55, skill), 0.0, 1.0);
		dye = pow(dye, vec3(mix(0.62, 0.58, skill)));                    // 水多，浅
		float pool = fbm(q * 3.4 + 3.0) - 0.5;
		float grain = tooth - 0.5;
		float rim = smoothstep(0.10, 0.75, edge(src_tex, uv, 2.2));       // 干了以后边上一圈深的
		vec3 wash = dye * (1.0 + pool * 0.26) * (1.0 - rim * 0.26) * (1.0 - grain * 0.20 * (1.0 - l));
		wash = mix(wash, vec3(1.0), smoothstep(mix(0.85, 0.62, skill), 0.95, l) * 0.85);    // 最亮的地方是纸
		res = base * clamp(wash, 0.0, 1.0);
		float n = smoothstep(0.55, 1.35, edge(raw_tex, shake(UV, 0.012 * clumsy + 0.002, 40.0), 1.3)) * smoothstep(0.2, 0.55, tooth + 0.1);
		res = mix(res, vec3(0.28, 0.26, 0.31), n * mix(0.62, 0.42, skill));
		// 四边不涂满
		vec2 m = min(q, vec2(aspect, 1.0) - q);
		float rag = min(m.x, m.y) + (fbm(q * 9.0 + 71.0) - 0.5) * mix(0.07, 0.03, skill);
		res = mix(base, res, smoothstep(0.030, 0.040, rag));
	} else if (medium == 3) {
		vec2 d = px * 1.6;
		float up = lum(textureLod(src_tex, UV - vec2(d.x, d.y), 0.0).rgb);
		float dn = lum(textureLod(src_tex, UV + vec2(d.x, d.y), 0.0).rgb);
		// 每一笔自己的深浅，斜着的光把颜料的厚度照出来
		float bristle = noise(vec2(q.x * 60.0 + q.y * 40.0, (q.y * 60.0 - q.x * 40.0) * 5.0));
		float l = lum(col);
		vec3 oil = clamp(l + (col - l) * 1.28, 0.0, 1.0);
		oil = mix(oil, oil * oil * (3.0 - 2.0 * oil), 0.45);
		oil *= vec3(1.03, 1.0, 0.95);
		float weave = (sin(q.x * 900.0) * sin(q.y * 900.0)) * 0.018;
		res = oil * (0.96 + 0.09 * bristle) + clamp((dn - up) * 0.9, -0.10, 0.12) + weave;
		float n = smoothstep(0.8, 1.7, edge(raw_tex, shake(UV, 0.01 * clumsy, 40.0), 1.8));
		res = mix(res, res * 0.55, n * 0.45);
	} else if (medium == 4) {
		float l = lum(col);
		vec3 v = col - l;
		float step_l = floor(clamp(l * 1.12 + 0.06, 0.0, 0.999) * 4.0) / 3.0;
		vec3 tint = clamp(mix(0.34, 1.0, step_l) + v * 1.9, 0.0, 1.0);
		vec2 miss = vec2(0.0035, -0.0025);                               // 颜色和线错开一点，像印的
		float dots = smoothstep(0.30, 0.42, length(fract(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q * 95.0) - 0.5));
		res = base * mix(tint, vec3(1.0), 0.12);
		res *= 1.0 - (1.0 - dots) * 0.10 * (1.0 - smoothstep(0.35, 0.75, l));
		float n = smoothstep(0.34, 0.80, edge(raw_tex, shake(UV + miss, 0.010 * clumsy + 0.0015, 40.0), 1.6));
		float black = 1.0 - smoothstep(0.10, 0.20, l);
		res = mix(res, ink, clamp(max(n, black) * (0.8 + 0.4 * tooth), 0.0, 1.0));
	} else {
		float l = lum(col);
		vec3 flat_c = clamp(l + (col - l) * 1.55 + 0.05, 0.0, 1.0);
		flat_c = floor(flat_c * 7.0 + 0.5 + (fbm(q * 14.0) - 0.5) * 0.5) / 7.0;
		// 底下是砖，漆盖不住缝
		vec2 b = q * vec2(11.0, 26.0);
		b.x += step(1.0, mod(b.y, 2.0)) * 0.5;
		vec2 f = abs(fract(b) - 0.5);
		float seam = max(smoothstep(0.455, 0.49, f.x), smoothstep(0.40, 0.48, f.y));
		float rough = fbm(q * 90.0);
		vec3 wall = mix(vec3(0.66, 0.60, 0.55), vec3(0.50, 0.46, 0.44), seam);
		float cover = smoothstep(0.17, 0.30, rough + 0.12 * skill + 0.05);
		res = mix(wall, flat_c * (0.90 + 0.18 * rough), cover * mix(0.96, 0.72, seam));
		res *= 1.0 - seam * 0.16;
		float n = smoothstep(0.7, 1.5, edge(raw_tex, shake(UV, 0.012 * clumsy + 0.002, 40.0), 2.4));
		res = mix(res, vec3(0.20, 0.18, 0.21), n * 0.7);
	}
	COLOR = vec4(clamp(res, 0.0, 1.0), 1.0);
}
