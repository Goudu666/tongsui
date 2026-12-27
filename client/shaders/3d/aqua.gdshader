shader_type spatial;
// 水族馆玻璃后头的一切（aquarium3d.gd）：礁石、沙底、鱼、鲸鲨、企鹅，还有最后头那面水。不吃场景的灯：
// 光从水面往下照，朝上的面亮、朝下的暗，切成两块；水面的波纹在朝上的面上爬；离玻璃越远越化进水里。
// swim 开了是一群鱼：每条自己绕着圈游，INSTANCE_CUSTOM = (从哪儿起步 0..1, 圈多大, 多高, 快慢)，一群只画一次。
render_mode unshaded, shadows_disabled, cull_disabled;

uniform vec3 top_col : source_color = vec3(0.30, 0.86, 0.95);    // 水面底下
uniform vec3 mid_col : source_color = vec3(0.05, 0.45, 0.78);
uniform vec3 deep_col : source_color = vec3(0.02, 0.13, 0.38);   // 水底
uniform vec2 span = vec2(0.0, 5.2);      // 水从多低到多高
uniform float glass_z = -3.6;
uniform float thick = 0.10;              // 水多浑
uniform float water = 0.0;               // 1：这一片就是水（最后头那面）：光柱在里头慢慢走
uniform float swim = 0.0;
uniform vec3 ring = vec3(0.0);           // 圈心
uniform vec2 oval = vec2(3.0, 1.2);      // 圈的半长、半宽
uniform float pace = 0.3;
uniform float wag = 0.06;                // 尾巴甩多宽
uniform float flap = 0.0;                // 翅膀扇多高（鳐鱼、海龟）
uniform float dots = 0.0;                // 背上的白点（鲸鲨）
uniform float body = 0.3;                // 半个身子多长

varying vec3 wp;
varying vec3 wn;
varying vec3 own;
varying vec3 own_col;

float h2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
// 水波聚出来的亮网：两层走得不一样快的格子，取最细的那条缝
float web(vec2 p, float t) {
	float best = 1.0;
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (1.0 + 0.37 * float(k)) + vec2(t * 0.13, -t * 0.09) * (float(k) * 2.0 - 1.0);
		q += vec2(n2(q * 0.9 + t * 0.2), n2(q * 0.9 + 7.0 - t * 0.17)) * 0.9;
		vec2 f = abs(fract(q) - 0.5);
		best = min(best, min(f.x, f.y));
	}
	return 1.0 - smoothstep(0.03, 0.10, best);
}
vec3 sea(float y) {
	float u = clamp((y - span.x) / (span.y - span.x), 0.0, 1.0);
	return mix(mix(deep_col, mid_col, smoothstep(0.0, 0.55, u)), top_col, smoothstep(0.50, 1.05, u));
}

void vertex() {
	own = VERTEX;
	own_col = COLOR.rgb;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	if (swim > 0.5) {
		vec4 me = INSTANCE_CUSTOM;
		float t = TIME * pace * me.w;
		float a = (me.x * 6.2832) + t;
		v.z += sin(TIME * 7.0 * me.w - v.x / body * 2.2 + me.x * 40.0) * wag * (0.15 + pow(clamp(0.5 - v.x / body * 0.5, 0.0, 1.0), 2.0));
		v.y += flap * abs(v.z) * sin(TIME * 1.7 + me.x * 9.0 - abs(v.z) * 1.2);
		vec3 to = normalize(vec3(-sin(a) * oval.x, 0.0, cos(a) * oval.y));       // 头朝前：+X 是头
		vec3 side = vec3(-to.z, 0.0, to.x);
		vec3 at = ring + vec3(cos(a) * oval.x * me.y, me.z + 0.16 * sin(t * 2.3 + me.x * 30.0), sin(a) * oval.y * me.y);
		v = at + to * v.x + vec3(0.0, v.y, 0.0) + side * v.z;
		n = to * n.x + vec3(0.0, n.y, 0.0) + side * n.z;
	}
	VERTEX = v;
	wp = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * n);
}

void fragment() {
	vec3 c;
	float t = TIME;
	if (water > 0.5) {
		c = sea(wp.y);
		// 光柱：从水面斜着下来，一根宽一根窄，慢慢挪；越往下越散
		float u = clamp((wp.y - span.x) / (span.y - span.x), 0.0, 1.0);
		float x = wp.x + (1.0 - u) * 2.6 * (0.6 + 0.4 * sin(wp.x * 0.13));
		float ray = smoothstep(0.52, 0.62, n2(vec2(x * 0.75 + t * 0.10, t * 0.07))) * 0.6 + smoothstep(0.56, 0.62, n2(vec2(x * 2.1 - t * 0.16, 5.0 + t * 0.05))) * 0.4;
		c = mix(c, top_col * 1.12, ray * smoothstep(0.05, 0.95, u) * 0.50);
	} else {
		vec3 n = normalize(wn);
		float lit = smoothstep(-0.02, 0.10, n.y + 0.25 * n.x + 0.30 * n.z);
		vec3 base = own_col;
		if (dots > 0.0) {      // 鲸鲨：一格一个白点，横着几道浅杠
			vec2 g = vec2(own.x * 3.2, own.z * 4.0 + own.y * 2.0);
			vec2 f = fract(g) - 0.5;
			float spot = 1.0 - smoothstep(0.16, 0.22, length(f + (vec2(h2(floor(g)), h2(floor(g) + 9.0)) - 0.5) * 0.3));
			base = mix(base, vec3(0.88, 0.95, 0.97), spot * dots * step(0.0, own.y + 0.05));
		}
		c = base * mix(vec3(0.42, 0.58, 0.78), vec3(1.05, 1.10, 1.08), lit);
		c += top_col * web(wp.xz * 0.9 + wp.y * 0.25, t) * smoothstep(0.35, 0.8, n.y) * 0.28;
		float far = 1.0 - exp(-max(glass_z - wp.z, 0.0) * thick);
		c = mix(c, sea(wp.y), far);
	}
	ALBEDO = min(c, vec3(1.0));
}
