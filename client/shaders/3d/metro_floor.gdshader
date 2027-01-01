shader_type spatial;
// 地铁站的地：打过蜡的水磨石（docs/METRO3D.md「地上的倒影」）。
// 倒影不是照出来的，是算的：顶上的灯带在哪几条线上、柱子在哪一排，站里就那几样，顺着视线往上翻一下就知道照见什么。
// 一点不多画，手机上和普通的地一样重。
render_mode specular_disabled;

#include "set_shade.gdshaderinc"
#include "grain.gdshaderinc"

uniform vec3 col_a : source_color = vec3(0.66, 0.63, 0.61);
uniform vec3 col_b : source_color = vec3(0.60, 0.57, 0.55);      // 缝
uniform vec3 col_c : source_color = vec3(0.46, 0.44, 0.47);      // 走道两边镶的深边
uniform float upright = 0.0;              // 1：立着的瓷砖墙
uniform float cell = 1.2;                 // 一块多大
uniform float roof = 5.0;                 // 灯离地多高
uniform vec3 tube : source_color = vec3(1.0, 0.97, 0.90);
uniform int strips = 0;
uniform vec4 strip[6];                    // [x 当中, z 当中, 半长, 半宽]，顺着 x 走；半长写负的就是顺着 z 走
uniform vec4 posts = vec4(0.0);           // 柱子：头一根的 x、隔多远、离中线多远（两排）、多粗。隔多远写 0 就没有
uniform vec4 border = vec4(0.0);          // 镶边：|z| 从几米到几米

varying vec3 own;       // 站自己的坐标：坐车的时候整座站往后退，花纹得跟着退

float bar(vec2 q, vec4 s, float soft) {
	vec2 h = s.z < 0.0 ? vec2(s.w, -s.z) : s.zw;
	vec2 d = abs(q - s.xy) - h;
	vec2 aa = max(fwidth(q), vec2(0.002)) + soft;
	vec2 k = 1.0 - smoothstep(-aa, aa, d);
	return k.x * k.y;
}

// GL Compatibility 会把 EMISSION 当 sRGB 再解一遍，先编回去（同 ink.gdshaderinc 的 own_glow）
vec3 own_lamp(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0031)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = VERTEX;
}

void fragment() {
	vec2 uv = upright > 0.5 ? vec2(own.x, own.y * 2.0) : own.xz;
	float aa = max(0.0004, 0.6 * max(fwidth(uv.x), fwidth(uv.y)));
	float far = length(wpos - CAMERA_POSITION_WORLD);
	vec2 id = floor(uv / cell);
	vec2 f = fract(uv / cell);
	vec2 e = min(f, 1.0 - f) * cell;
	vec4 dirt = grain_at(uv, vec2(5.1), G_DIRT);
	vec4 g = grain_at(uv, vec2(0.9), G_STONE);
	vec3 col = col_a * (0.975 + 0.05 * hash(id + 3.0)) * mix(0.96, 1.03, dirt.r);
	// 石子：走近了才看得出来
	vec2 chip = floor(uv / 0.022 + 0.7 * vec2(hash(floor(uv / 0.07)), hash(floor(uv / 0.07) + 9.0)));
	float speck = step(0.90, hash(chip)) * (1.0 - smoothstep(2.0, 5.5, far));
	col = mix(col, mix(col_c, vec3(0.90, 0.86, 0.78), step(0.5, hash(chip + 7.0))), speck * 0.30 * (1.0 - upright));
	col *= 1.0 + (g.b - 0.5) * 0.25;
	if (border.y > 0.0) {
		float z = abs(uv.y);
		col = mix(col, col_c, smoothstep(border.x - aa, border.x + aa, z) * (1.0 - smoothstep(border.y - aa, border.y + aa, z)));
	}
	float gap = 1.0 - smoothstep(0.006 - aa, 0.006 + aa, min(e.x, e.y));
	col = mix(col, col_b, gap * clamp(0.012 / aa, 0.0, 1.0) * 0.7);

	vec3 v = wpos - CAMERA_POSITION_WORLD;
	float down = max(-v.y, 0.02);
	float wax = pow(1.0 - clamp(down / max(length(v), 0.01), 0.0, 1.0), 2.2);      // 越贴着地看越亮
	float shine = 0.0;
	vec2 q = own.xz + v.xz * (roof / down);
	float soft = 0.03 + 0.05 * dirt.g;
	for (int i = 0; i < 6; i++) {
		if (i >= strips) break;
		shine = max(shine, bar(q, strip[i], soft));
	}
	float shade = 0.0;
	if (posts.y > 0.0 && abs(v.z) > 0.01) {
		for (int s = 0; s < 2; s++) {
			float zc = s == 0 ? posts.z : -posts.z;
			float t = (zc - uv.y) / v.z;
			if (t <= 0.0 || down * t > roof * 1.1) continue;
			float x = uv.x + v.x * t;
			float d = abs(mod(x - posts.x + posts.y * 0.5, posts.y) - posts.y * 0.5) * abs(v.z) / max(length(v.xz), 0.01);
			shade = max(shade, (1.0 - smoothstep(posts.w - 0.03, posts.w + 0.03, d)) * (1.0 - smoothstep(1.2, 3.2, down * t)));
		}
	}
	col *= 1.0 - 0.42 * shade * wax;
	shine *= (1.0 - shade) * mix(0.14, 0.80, wax) * mix(0.86, 1.0, step(0.38, dirt.b));
	if (upright > 0.5) { shine = 0.0; shade = 0.0; }
	ALBEDO = mix(col, vec3(0.0), shine);
	EMISSION = own_lamp(tube * shine);
	ROUGHNESS = 1.0;
	in_room = 1.0;
	puddle = 0.0;
	bump = NORMAL;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}
