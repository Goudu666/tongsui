shader_type spatial;
// 楼里（building3d）的墙、地、布、木作：一样一块平色，花纹只画几笔。光和别的场景一样，见 set_shade.gdshaderinc。
// 花纹按房间自身的米数排，梅家翻过来、添置家具时长大，花样跟着走。
// 0 白灰，1 墙裙，2 水泥地，3 楼道水磨石，4 印花地板革，5 碎花布，6 格子布，7 木作。
render_mode specular_disabled;
#include "set_shade.gdshaderinc"

uniform int kind = 0;
uniform vec3 dye : source_color = vec3(1.0);
uniform bool hall = false;
uniform bool cross_grain = false;
uniform float rough = 0.9;
global uniform float g_night;

varying vec3 point;
varying vec3 axis;

void vertex() {
	point = VERTEX;
	axis = abs(NORMAL);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float speck(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float wash(vec2 p) {
	vec2 c = floor(p);
	vec2 a = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(speck(c), speck(c + vec2(1, 0)), a.x),
		mix(speck(c + vec2(0, 1)), speck(c + vec2(1, 1)), a.x), a.y);
}

// 一道线：离线 d 米、宽 w 米，细过一个像素就淡掉
float stroke(float d, float w, float aa) {
	return (1.0 - smoothstep(w * 0.5 - aa, w * 0.5 + aa, d)) * clamp(w / (aa * 1.6), 0.0, 1.0);
}

void fragment() {
	vec2 p = axis.y > 0.65 ? point.xz : vec2(axis.z > axis.x ? point.x : point.z, point.y);
	float aa = max(0.0004, 0.6 * max(fwidth(p.x), fwidth(p.y)));
	vec3 c = dye * COLOR.rgb;
	if (kind == 0) {
		// 白灰墙：平的，几块掉了皮露出底子；家里靠顶一道挂镜线
		float flake = wash(p * vec2(0.9, 0.7)) * 0.7 + wash(p * 3.1) * 0.3;
		c = mix(c, c * vec3(0.80, 0.74, 0.72), step(hall ? 0.70 : 0.79, flake) * step(axis.y, 0.65));
		c = mix(c, dye * 0.45, hall ? 0.0 : stroke(abs(point.y - 3.81), 0.05, aa) * step(axis.y, 0.65));
	} else if (kind == 1) {
		// 墙裙：绿漆，磕掉的几块露白灰，上沿一道浅线
		float worn = wash(p * vec2(1.6, 2.4)) * 0.6 + wash(p * 7.0) * 0.4;
		c = mix(c, vec3(0.80, 0.72, 0.58), step(hall ? 0.72 : 0.78, worn));
		c = mix(c, vec3(0.93, 0.84, 0.62), stroke(abs(point.y - (hall ? 1.14 : 1.24)), 0.03, aa));
		c *= 1.0 - 0.30 * step(point.y, 0.12);
	} else if (kind <= 4) {
		// 地：水泥分仓、水磨石、地板革
		float step_m = kind == 2 ? 1.12 : (kind == 3 ? 0.72 : 0.45);
		vec2 q = (p + vec2(0.23, 0.0)) / step_m;
		vec2 e = abs(fract(q + 0.5) - 0.5) * step_m;
		float odd = mod(floor(q.x + 0.5) + floor(q.y + 0.5), 2.0);
		if (kind == 4) {
			c = mix(c, c * 0.62, odd);
			c = mix(c, vec3(0.88, 0.64, 0.38), 1.0 - smoothstep(0.050 - aa, 0.050 + aa, e.x + e.y));
		} else {
			c *= 1.0 - 0.10 * step(0.66, speck(floor(q + 0.5)));
			c *= 1.0 - (kind == 3 ? 0.16 * odd : 0.0);
			c = mix(c, c * 0.52, stroke(min(e.x, e.y), 0.022, aa));
		}
	} else if (kind == 5) {
		// 碎花棉布：花和滚边沿布幅的 UV 走，拢起来的时候跟着褶子收进去
		vec2 uv = UV;
		vec2 q = uv * vec2(3.0, 9.0);
		q.x += floor(q.y) * 0.5;
		vec2 a = abs(fract(q) - 0.5);
		float edge = max(0.015, 0.48 * max(fwidth(q.y), fwidth(uv.x) * 3.0));
		float bud = length(vec2(max(a.x, a.y) - 0.136, min(a.x, a.y))) - 0.11;
		float print = 1.0 - smoothstep(-edge, edge, bud);
		float seam = step(abs(uv.y - 0.065), 0.014) + step(abs(uv.y - 0.931), 0.009);
		c = mix(c, vec3(0.96, 0.92, 0.80), 0.9 * clamp(print + seam, 0.0, 1.0));
	} else if (kind == 6) {
		vec2 bands = step(vec2(0.5), fract(p * 6.8));
		c = mix(c, vec3(0.96, 0.92, 0.82), 0.45 * (bands.x + bands.y));
	} else {
		// 木作：板缝一道线，隔几块深一档，零星两笔木纹
		vec2 v = cross_grain || axis.y > 0.65 ? p.yx : p;
		float id = floor(v.x / 0.16);
		float cut = abs(fract(v.x / 0.16 + 0.5) - 0.5) * 0.16;
		c *= 1.0 - 0.16 * step(0.62, speck(vec2(id, 6.8)));
		float gr = abs(fract(v.x / 0.08 + 0.4 * wash(vec2(v.y * 1.6 + id * 9.0, id))) - 0.5) * 0.08;
		c *= 1.0 - 0.34 * stroke(gr, 0.006, aa) * step(0.5, wash(vec2(v.y * 0.9, id * 3.7)));
		c *= 1.0 - 0.45 * stroke(cut, 0.010, aa);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
	in_room = 1.0;
	puddle = 0.0;
}
