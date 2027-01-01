shader_type spatial;
// 绳上晾的布（town_kit.gd 的 cloth）：一整块地的床单、衬衫并成一张网格，风在顶点里算，画一次就都动。
// UV.x 横着几米，UV.y 离绳子几成（0 夹在绳上 1 下摆）；UV2.x 花样，UV2.y 布多长；COLOR.rgb 底色，COLOR.a 一件一个随机数。
// 布薄：太阳照在哪面，两面都亮，背着光看是透亮的一块，这是大晴天院子里最好看的东西。
render_mode cull_disabled, specular_disabled;
#include "set_light.gdshaderinc"

varying vec3 wpos;
varying vec3 wnrm;
varying float fold;
varying float dot_px;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 out_dir = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float t = TIME * 1.5 + COLOR.a * 17.0;
	float gust = 0.55 + 0.45 * sin(TIME * 0.45 + w.x * 0.12 + w.z * 0.09) * sin(TIME * 0.31 + 1.3);
	float wave = sin(t * 1.9 - UV.x * 3.4 + UV.y * 2.2) * 0.6 + sin(t * 3.1 + UV.x * 5.3 - UV.y * 3.0) * 0.28;
	float bulge = (0.13 + 0.12 * wave) * gust * min(UV2.y, 1.6);
	VERTEX += out_dir * bulge * pow(UV.y, 1.2);
	VERTEX.y += bulge * UV.y * UV.y * 0.30;
	// 褶子：顺着布往下的几道，离绳子越近越密
	fold = wave * 0.7 + sin(UV.x * 9.0 + COLOR.a * 20.0) * 0.5 * (1.0 - 0.5 * UV.y);
	wpos = w;
	wnrm = normalize(out_dir + cross(out_dir, vec3(0.0, 1.0, 0.0)) * 0.35 * cos(UV.x * 9.0 + COLOR.a * 20.0));
}

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

void fragment() {
	// 镜头从底下钻过去：离镜头一米到两米四的地方一点一点漏空，不糊一脸
	if (length(VERTEX) < mix(1.0, 2.4, fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))))) {
		discard;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(wnrm, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 c = COLOR.rgb;
	vec2 m = vec2(UV.x, UV.y * UV2.y);
	int kind = int(UV2.x + 0.5);
	if (kind == 1) {
		c = mix(c, vec3(0.94, 0.92, 0.87), step(0.5, fract(m.y * 5.5)) * step(0.12, UV.y));
	} else if (kind == 2) {
		c = mix(c, vec3(0.93, 0.91, 0.86), step(0.62, fract(m.x * 6.0)));
	} else if (kind == 3) {
		vec2 p = m * 3.0;
		vec2 id = floor(p);
		vec2 f = fract(p) - 0.5 + (vec2(hash(id), hash(id + 3.1)) - 0.5) * 0.35;
		float d = length(f);
		float petal = 1.0 - smoothstep(0.25, 0.30, d + 0.06 * sin(atan(f.y, f.x) * 5.0));
		float leaf = (1.0 - smoothstep(0.06, 0.10, abs(d - 0.36))) * step(0.5, hash(id + 7.0));
		c = mix(c, vec3(0.30, 0.52, 0.40), leaf * 0.9);
		c = mix(c, vec3(0.97, 0.80, 0.76), petal);
		c = mix(c, vec3(0.96, 0.82, 0.42), (1.0 - smoothstep(0.03, 0.08, d)) * petal);
	}
	c *= 0.95 + 0.05 * fold;
	c = mix(c, HAZE, haze_at(wpos));
	ALBEDO = grouped(c, wpos);
	ROUGHNESS = 1.0;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.03, 0.10, abs(ndl)) * shadow_edge(ATTENUATION, FRAGCOORD.xy, dot_px);
		lit *= mix(0.72, 1.0, ink_step(-0.30, fold));
		DIFFUSE_LIGHT += lc * lit * (ndl < 0.0 ? 0.86 : 1.0) * cloud_cover(wpos, mat3(INV_VIEW_MATRIX) * LIGHT);
	} else {
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, lamp_lit(lc, abs(ndl), ATTENUATION, FRAGCOORD.xy, dot_px, 0.5));
	}
}
