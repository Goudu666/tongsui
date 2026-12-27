shader_type spatial;
// 岸边的浪花：贴着岸线的一圈浅水（build_vista.gd 的 _surf 烘的），顶点颜色 r 是那儿多深。
// 岸根底下一道实的白边，一涨一落；外头两三道细的顺着岸线的形状一圈圈往岸上推，推到跟前碎掉。只画白的那些点，别处不盖海水。
render_mode unshaded, shadows_disabled, cull_disabled;

global uniform float g_night;
uniform vec3 key : source_color = vec3(1.0, 0.96, 0.9);      // 太阳底下的白（beacon3d.gd 的 air）
uniform vec3 shade : source_color = vec3(0.5, 0.55, 0.7);
uniform float rough = 1.0;      // 风浪多大：下雨、下雪的天大一点

uniform float swash = 0.06;     // 白边一涨一落走多远（沙滩上缓，跑得远；崖根底下短）
uniform vec4 fill : source_color = vec4(0.0);   // 沙滩：没有白沫的地方填一层浅水（a 是 1 才填），不然露出底下的沙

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
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = COLOR.r;
	float t = TIME;
	float big = n2(wp.xz * 0.38 + vec2(t * 0.10, 0.0));
	float fine = n2(wp.xz * vec2(1.7, 2.6) + vec2(-t * 0.25, t * 0.18));
	float edge = (0.16 + swash * sin(t * 0.9 + wp.x * 0.25)) * rough + 0.13 * (big - 0.4) + 0.05 * (fine - 0.5);
	float band = fract(d * 2.6 + t * 0.16 + big * 0.7);
	float wide = 0.17 * (1.0 - d) * rough;
	float line = step(band, wide) * step(0.36, fine + (1.0 - d) * 0.25) * step(d, 0.86);
	float on = max(step(d, edge), line);
	float film = fill.a * step(edge * 0.4, d) * step(d, 0.80 + 0.16 * (big - 0.5) + 0.12 * (fine - 0.5));      // 外沿跟着浪弯，接到海里
	if (on + film < 0.5) {
		discard;
	}
	vec3 c = mix(shade * vec3(1.18, 1.22, 1.25), key, step(d, edge * 0.72) * 0.75 + 0.25 * step(0.55, fine));
	if (on < 0.5) {
		c = mix(fill.rgb * mix(vec3(1.25, 1.12, 1.0), vec3(1.0), smoothstep(0.1, 0.5, d)), fill.rgb * 1.22, step(0.62, fine)) * mix(shade, key, 0.8);
	}
	ALBEDO = min(c, vec3(1.0)) * 0.96;
}
