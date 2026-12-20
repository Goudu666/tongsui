shader_type spatial;
// 只给楼里干燥的面用。按房间自身的米数排花，梅家翻过来、添置家具时长大，花样跟着走。
// 0 白灰，1 墙裙，2 水泥地，3 楼道水磨石，4 印花地板革，5 碎花布，6 格子布，7 木作。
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

// 全景时细线只余一道色，避免走动中闪烁。
float inside(float d, float width) {
	return 1.0 - smoothstep(-width, width, d);
}

void fragment() {
	vec2 p = axis.y > 0.65 ? point.xz : vec2(axis.z > axis.x ? point.x : point.z, point.y);
	float aa = max(0.0005, 0.55 * max(fwidth(p.x), fwidth(p.y)));
	vec3 c = dye * COLOR.rgb;
	float r = rough;
	if (kind < 2) {
		// 粉墙的旧底子、石灰刷印。旧漆最容易从挂镜线、开关盒附近掉。
		float plaster = wash(p * 1.7) * 0.66 + wash(p * 7.7) * 0.34;
		float brush = wash(p * vec2(23.0, 3.0));
		c *= 0.91 + 0.11 * plaster + 0.07 * brush;
		float rim = hall ? min(point.x - 12.1, 19.9 - point.x) : min(point.x, 11.9 - point.x);
		float corner = axis.x > 0.65 ? point.z + 2.6 : rim;
		if (axis.y > 0.65) {
			c *= 0.77;
		} else {
			float fade = smoothstep(0.0, 0.64, corner) * smoothstep(0.0, 0.7, 4.4 - point.y);
			c *= mix(vec3(0.64, 0.62, 0.65), vec3(1.0), fade);
			if (kind == 0) {
				float tide = smoothstep(0.57, 0.91, plaster + 0.08 * brush);
				c = mix(c, c * vec3(0.89, 0.84, 0.77), tide * (hall ? 0.76 : 0.42));
				c *= 1.0 - 0.13 * inside(abs(point.y - 3.81) - 0.034, 0.065) * (hall ? 0.0 : 1.0);
			} else {
				float worn = smoothstep(0.7, 0.92, 0.7 * plaster + 0.42 * wash(p * 24.0));
				c = mix(c, vec3(0.76, 0.68, 0.55), worn * (hall ? 0.57 : 0.34));
				c *= 0.6 + 0.4 * smoothstep(0.0, 0.44, point.y);
				float trim = abs(point.y - (hall ? 1.14 : 1.24)) - 0.012;
				c = mix(c, vec3(0.96, 0.83, 0.61), 0.53 * inside(trim, aa));
			}
		}
	} else if (kind <= 4) {
		// 楼道石子露出断面，家里抹水泥分仓。宽窄到前沿仍是一道完整的边。
		float step_m = kind == 2 ? 1.12 : (kind == 3 ? 0.72 : 0.45);
		vec2 q = (p + vec2(0.23, 0.0)) / step_m;
		vec2 e = abs(fract(q + 0.5) - 0.5) * step_m;
		float joint = inside(min(e.x, e.y) - 0.011, aa);
		float stone = wash(p * 4.0) - 0.5;
		float grit = speck(floor(p * 34.0 + stone * 2.2)) - 0.5;
		c *= 1.0 + stone * 0.14 + (speck(floor(q)) - 0.5) * 0.09;
		c *= 1.0 + grit * (kind == 3 ? 0.28 : 0.1) * (1.0 - smoothstep(0.01, 0.036, aa));
		c *= 1.0 - joint * (kind == 2 ? 0.18 : 0.26);
		if (kind == 4) {
			float diamond = e.x + e.y;
			c = mix(c, vec3(0.38, 0.19, 0.12), inside(diamond - 0.096, aa));
			c = mix(c, vec3(0.81, 0.58, 0.35), inside(diamond - 0.047, aa));
		}
		float border = abs(point.z - 0.71);
		c *= 1.0 - 0.33 * inside(border - 0.07, aa) + 0.14 * inside(border - 0.018, aa);
		c *= 0.6 + 0.4 * smoothstep(-2.6, -1.26, point.z);
		c *= 1.0 - smoothstep(0.8, 1.1, point.z) * 0.24;
	} else if (kind == 5) {
		// 碎花棉布。花和滚边沿布幅的 UV 走，拢起来的时候跟着褶子收进去。
		vec2 uv = UV;
		vec2 q = uv * vec2(3.0, 9.0);
		q.x += floor(q.y) * 0.5;
		vec2 f = fract(q) - 0.5;
		float edge = max(0.015, 0.48 * max(fwidth(q.y), fwidth(uv.x) * 3.0));
		vec2 a = abs(f);
		float bud = length(vec2(max(a.x, a.y) - 0.136, min(a.x, a.y))) - 0.11;
		float print = 0.72 * inside(bud, edge) - 0.32 * inside(length(a) - 0.08, edge);
		float seam = inside(abs(uv.y - 0.065) - 0.014, edge / 9.0)
			+ inside(abs(uv.y - 0.931) - 0.009, edge / 9.0);
		c = mix(c, vec3(0.98, 0.89, 0.67) * max(COLOR.r, COLOR.g) * 1.35, 0.83 * max(print, seam));
		c *= 0.93 + 0.07 * wash(uv * vec2(42.0, 7.0));
		EMISSION = c * (1.0 - g_night) * 0.07;
	} else if (kind == 6) {
		vec2 stripe = 0.5 + 0.5 * cos(43.0 * p);
		vec2 bands = smoothstep(vec2(0.35), vec2(0.65), stripe);
		c = mix(c, vec3(0.99, 0.92, 0.74), 0.38 * (bands.x + bands.y));
	} else {
		// 柚木板。沿板走的长纹被节子撑开，两片木板的纹路不接起来。
		vec2 v = cross_grain || axis.y > 0.65 ? p.yx : p;
		float id = floor(v.x / 0.16);
		float cut = abs(fract(v.x / 0.16 + 0.5) - 0.5);
		float grain = wash(v * vec2(8.0, 2.0) + id);
		float ring = sin(v.x * 185.0 + grain * 8.0);
		c *= 0.82 + 0.25 * grain + 0.12 * speck(vec2(id, 6.8));
		c *= 1.0 + ring * 0.086 * (1.0 - smoothstep(0.004, 0.018, aa));
		c *= 1.0 - 0.33 * inside(cut * 0.16 - 0.004, aa);
		r += 0.17 * (grain - 0.5);
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = 0.32;
}
