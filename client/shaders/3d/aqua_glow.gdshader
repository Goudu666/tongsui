shader_type spatial;
// 水族馆里发光的薄东西，叠加在画面上：kind 0 水母（伞一收一放，往上蹿一截再慢慢落）；kind 1 大水槽投在地上的水波光。
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform int kind = 0;
uniform vec3 col_a : source_color = vec3(0.35, 0.75, 1.0);
uniform vec3 col_b : source_color = vec3(1.0, 0.45, 0.80);
uniform float turn = 0.0;        // 两种颜色几秒换一回（0 不换）
uniform float power = 1.0;
uniform vec2 rise = vec2(0.6, 2.8);   // 在多低和多高当中漂

varying float seed;
varying vec3 own;
varying vec3 wp;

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

void vertex() {
	own = VERTEX;
	seed = INSTANCE_CUSTOM.x;
	if (kind == 0) {
		float t = TIME * (0.55 + 0.25 * seed) + seed * 20.0;
		float beat = pow(0.5 + 0.5 * sin(t * 2.4), 2.0);        // 收一下、放很久
		float low = clamp(-VERTEX.y, 0.0, 2.0);                 // 伞往下的都是须子
		float wide = mix(1.0, 0.74, beat * smoothstep(-0.05, 0.9, 1.0 - VERTEX.y));
		VERTEX.xz *= wide;
		VERTEX.x += sin(t * 1.3 - low * 3.4 + VERTEX.z * 6.0) * 0.16 * low;
		VERTEX.z += cos(t * 1.1 - low * 2.9 + VERTEX.x * 5.0) * 0.12 * low;
		float up = fract(seed * 7.3 + TIME * 0.018 * (0.6 + seed));
		vec3 at = vec3(sin(t * 0.23) * 0.10, mix(rise.x, rise.y, abs(up * 2.0 - 1.0)) + beat * 0.05, 0.0);
		VERTEX = VERTEX * INSTANCE_CUSTOM.y + at;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (kind == 0) {
		float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		vec3 c = mix(col_a, col_b, turn > 0.0 ? 0.5 + 0.5 * sin(TIME * 6.2832 / turn + wp.x * 0.35) : step(0.5, seed));
		float bell = step(-0.02, own.y);
		float four = smoothstep(0.42, 0.50, 0.5 + 0.5 * cos(atan(own.z, own.x) * 4.0)) * step(0.55, own.y) * step(own.y, 0.93);     // 顶上四瓣
		float k = bell * (0.16 + 0.62 * smoothstep(0.45, 0.95, rim) + 0.35 * four) + (1.0 - bell) * 0.30 * (1.0 - smoothstep(0.2, 1.9, -own.y));
		ALBEDO = c * k * power;
	} else {
		// 地上的水光：一张慢慢变形的亮网，离玻璃越远越淡
		vec2 q = wp.xz * vec2(0.95, 1.5);
		q += vec2(n2(q * 0.8 + TIME * 0.22), n2(q * 0.8 + 9.0 - TIME * 0.18)) * 1.3;
		vec2 f = abs(fract(q) - 0.5);
		float net = 1.0 - smoothstep(0.02, 0.13, min(f.x, f.y));
		float fade = pow(1.0 - UV.y, 1.5) * smoothstep(0.0, 0.10, UV.x) * smoothstep(0.0, 0.10, 1.0 - UV.x);
		ALBEDO = col_a * (0.16 + 0.42 * net) * fade * power;
	}
}
