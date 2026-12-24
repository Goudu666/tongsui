shader_type spatial;
// 云海：一张铺在山谷里的网，顶点照噪声鼓成一团团，慢慢翻。碰到山的地方按深度化开，不切一道硬边。
// 颜色跟着天（vista3d.gd 喂）：向光的鼓包亮，背光的沟发紫，太阳底下那一片透亮。
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D nz : repeat_enable, filter_linear_mipmap;    // 云的高低（vista3d.gd 现做的无缝噪声）
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 lit_col : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 dark_col : source_color = vec3(0.6, 0.62, 0.8);
uniform vec3 haze : source_color = vec3(0.85, 0.93, 0.97);
uniform vec3 glow : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 to_sun = vec3(-0.4, 0.5, 0.6);
uniform vec3 sun_az = vec3(0.0, 0.1, -1.0);
uniform float puff = 3.6;       // 鼓多高（米）
uniform float cell = 0.0115;     // 一团多大（一米走几分之几张图）
uniform float full = 0.74;      // 盖住几成
uniform float drift = 0.0016;
uniform float thick = 0.010;

varying vec3 wp;
varying float hh;

float dome(vec2 uv) {
	float d = textureLod(nz, uv, 0.0).r;
	float k = clamp(1.0 - d * d * 2.3, 0.0, 1.0);   // 离团心多远 → 圆顶
	return k * (1.6 - 0.6 * k);
}

float billow(vec2 p) {
	float t = TIME * drift;
	float a = dome(p * cell + vec2(t, t * 0.4));
	float b = dome(p * cell * 2.3 - vec2(t * 1.6, t * 0.5) + 0.37);
	float c = dome(p * cell * 0.27 + 0.71);   // 大起伏：有的地方堆得高
	return a * 0.50 + b * 0.26 + c * 0.24;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hh = billow(w.xz);
	VERTEX.y += (hh - 0.5) * puff * 2.0;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = distance(wp, CAMERA_POSITION_WORLD);
	// 法线照高低现算；近处再加一层碎的
	float e = 1.6;
	float close = 1.0 - smoothstep(30.0, 120.0, d);
	vec2 q = wp.xz * cell * 5.6 + TIME * drift * 2.0;
	float o = 0.9 * cell * 5.6;
	float bit = dome(q);
	vec2 fine = vec2(dome(q + vec2(o, 0.0)) - dome(q - vec2(o, 0.0)), dome(q + vec2(0.0, o)) - dome(q - vec2(0.0, o)));
	float hx = billow(wp.xz + vec2(e, 0.0)) - billow(wp.xz - vec2(e, 0.0));
	float hz = billow(wp.xz + vec2(0.0, e)) - billow(wp.xz - vec2(0.0, e));
	vec3 n = normalize(vec3(-hx * puff * 1.5 - fine.x * close * 1.3, e, -hz * puff * 1.5 - fine.y * close * 1.3));
	float lit = smoothstep(-0.05, 0.60, dot(n, to_sun));
	lit *= 0.40 + 0.60 * smoothstep(0.35, 0.75, hh + (bit - 0.6) * 0.3 * close);   // 沟里照不着
	vec3 c = mix(dark_col, lit_col, lit);
	c = mix(c, lit_col, smoothstep(0.72, 0.95, hh) * 0.4);
	vec3 ray = normalize(wp - CAMERA_POSITION_WORLD);
	float toward = pow(clamp(dot(normalize(vec3(ray.x, 0.0, ray.z)), normalize(vec3(sun_az.x, 0.0, sun_az.z))), 0.0, 1.0), 22.0);
	c = mix(c, glow, toward * (0.30 + 0.45 * smoothstep(30.0, 150.0, d)));
	c = mix(c, haze, 1.0 - exp(-max(d - 25.0, 0.0) * thick));
	float a = smoothstep(1.0 - full - 0.16, 1.0 - full + 0.16, hh + (bit - 0.6) * 0.2);
	// 离后头的东西还有多深：浅的地方淡，山从云里慢慢露出来
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, textureLod(depth_tex, SCREEN_UV, 0.0).r) * 2.0 - 1.0, 1.0);
	float behind = -v.z / v.w - (-VERTEX.z);
	a *= smoothstep(0.0, 5.5, behind);
	a *= smoothstep(2.0, 9.0, d);
	ALBEDO = c;
	ALPHA = a * 0.97;
}
