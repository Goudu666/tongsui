shader_type spatial;
// 楼里（building3d）的墙、地、布、木作。光和别的场景一样（set_shade.gdshaderinc），细纹取同一张贴图（grain.gdshaderinc）。
// 花纹按房间自身的米数排，梅家翻过来、添置家具时长大，花样跟着走。
// 0 白灰，1 墙裙，2 水泥地，3 楼道水磨石，4 印花地板革，5 碎花布，6 格子布，7 木作。
render_mode specular_disabled;
#include "set_shade.gdshaderinc"
#include "grain.gdshaderinc"

uniform int kind = 0;
uniform vec3 dye : source_color = vec3(1.0);
uniform bool hall = false;
uniform bool cross_grain = false;
uniform float rough = 0.9;
global uniform float g_night;

varying vec3 point;
varying vec3 axis;
varying vec3 wnrm;

void vertex() {
	if (IN_SHADOW_PASS && COLOR.a < 0.75) VERTEX = vec3(0.0, -50.0, 0.0);   // 细条不落影（kit3d.gd 的 THIN）
	point = VERTEX;
	axis = abs(NORMAL);
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float speck(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

// 一道线：离线 d 米、宽 w 米，细过一个像素就淡掉
float stroke(float d, float w, float aa) {
	return (1.0 - smoothstep(w * 0.5 - aa, w * 0.5 + aa, d)) * clamp(w / (aa * 1.6), 0.0, 1.0);
}

void fragment() {
	bool flat_face = axis.y > 0.65;
	vec2 p = flat_face ? point.xz * vec2(1.0, -1.0) : vec2(axis.z > axis.x ? point.x : point.z, point.y);
	float aa = max(0.0004, 0.6 * max(fwidth(p.x), fwidth(p.y)));
	vec3 c = dye * COLOR.rgb;
	vec4 dirt = grain_at(p, vec2(3.7), G_DIRT);
	vec4 broad = grain_at(p + 2.3, vec2(13.0), G_DIRT);
	vec4 g = vec4(0.5);
	vec2 nn = vec2(0.0);
	if (kind == 0) {
		// 白灰墙：抹痕、细裂纹、年头久了发黄发灰的大片；掉了皮的几块露出底子，边上翘着一道亮；家里靠顶一道挂镜线
		g = grain_at(p, vec2(2.2), G_PLASTER);
		// 家里的墙是住着人的墙：干净，只有抹痕和一点发黄；楼道没人管，才掉皮、挂水印
		float old = hall ? 1.0 : 0.35;
		c *= 1.0 + (g.b - 0.5) * mix(0.9, 1.7, old);
		c *= mix(mix(vec3(0.97, 0.955, 0.93), vec3(0.90, 0.88, 0.85), old), vec3(1.03), broad.r * 0.7 + dirt.g * 0.3);
		float flake = dirt.r * 0.85 + dirt.g * 0.15;
		float at = hall ? 0.86 : 0.972;
		float off = smoothstep(at, at + 0.010, flake) * step(axis.y, 0.65);
		float lip = smoothstep(at - 0.018, at, flake) * (1.0 - off) * step(axis.y, 0.65);
		c = mix(c, c * vec3(0.82, 0.77, 0.74), off);
		c *= 1.0 + 0.08 * lip;
		c *= 1.0 - 0.12 * old * old * smoothstep(0.80, 0.98, dirt.a) * step(axis.y, 0.65);
		c = mix(c, dye * 0.45, hall ? 0.0 : stroke(abs(point.y - 3.81), 0.05, aa) * step(axis.y, 0.65));
		nn = (g.rg * 2.0 - 1.0) * mix(0.45, 0.8, old);
	} else if (kind == 1) {
		// 墙裙：绿漆刷了几遍，刷痕看得见；磕掉的几块露白灰；上沿一道浅线，底下踢脚蹭得发黑
		g = grain_at(p, vec2(1.4), G_ENAMEL);
		c *= 1.0 + (g.b - 0.5) * 1.8;
		c *= mix(0.90, 1.07, dirt.r) * mix(0.94, 1.0, smoothstep(0.1, 0.9, point.y));
		float worn = dirt.g * 0.6 + dirt.b * 0.4;
		float at = hall ? 0.84 : 0.92;
		c = mix(c, c * 1.18 + 0.03, smoothstep(at - 0.03, at, worn));
		c = mix(c, vec3(0.74, 0.68, 0.57), smoothstep(at, at + 0.015, worn));
		c = mix(c, vec3(0.93, 0.84, 0.62), stroke(abs(point.y - (hall ? 1.14 : 1.24)), 0.03, aa));
		c *= 1.0 - 0.30 * step(point.y, 0.12);
		c *= 1.0 - 0.18 * (1.0 - smoothstep(0.12, 0.40 + 0.3 * dirt.r, point.y));
		nn = (g.rg * 2.0 - 1.0) * 0.7;
	} else if (kind <= 4) {
		// 地：水泥分仓、水磨石、地板革。人常走的地方磨得亮一点
		float step_m = kind == 2 ? 1.12 : (kind == 3 ? 0.72 : 0.45);
		vec2 q = (p * vec2(1.0, -1.0) + vec2(0.23, 0.0)) / step_m;
		vec2 e = abs(fract(q + 0.5) - 0.5) * step_m;
		float odd = mod(floor(q.x + 0.5) + floor(q.y + 0.5), 2.0);
		g = grain_at(p, vec2(kind == 4 ? 1.6 : 1.1), kind == 4 ? G_ENAMEL : G_STONE);
		float show = mix(0.25, 0.9, smoothstep(0.54, 0.74, broad.b * 0.6 + dirt.r * 0.4));   // 大片的地静着，几处才看得出一格一格（同 surface.gdshader 的方砖）
		c *= 1.0 + (g.b - 0.5) * 2.0 * mix(0.5, 1.0, show);
		if (kind == 4) {
			c = mix(c, c * 0.62, odd);
			c = mix(c, vec3(0.88, 0.64, 0.38), 1.0 - smoothstep(0.050 - aa, 0.050 + aa, e.x + e.y));
			c = mix(c, vec3(0.52, 0.42, 0.34), 0.45 * smoothstep(0.70, 0.95, dirt.r));  // 花纹踩没了的一片
		} else {
			if (kind == 3) {
				// 水磨石：掺进去的碎石子，一粒粒深的浅的
				vec2 t = p * 46.0;
				float r = speck(floor(t));
				float dot_k = (1.0 - smoothstep(0.24, 0.40, length(fract(t) - 0.5 - 0.2 * (vec2(r, speck(floor(t) + 9.0)) - 0.5)))) * clamp(0.011 / aa, 0.0, 1.0);
				c = mix(c, r > 0.62 ? c * 1.35 + 0.05 : c * 0.62, dot_k * step(0.35, r) * 0.8);
			}
			c *= 1.0 + 0.16 * (speck(floor(q + 0.5)) - 0.6);
			c *= 1.0 - (kind == 3 ? 0.16 * odd : 0.0);
			c = mix(c, c * 0.50, stroke(min(e.x, e.y), 0.016, aa) * show);
		}
		c *= mix(0.88, 1.08, broad.g * 0.6 + dirt.r * 0.4);
		nn = (g.rg * 2.0 - 1.0) * 0.6;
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
		g = grain_at(p, vec2(0.55), G_CANVAS);
		c *= 1.0 + (g.b - 0.5) * 1.8;
		nn = (g.rg * 2.0 - 1.0) * 0.8;
	} else if (kind == 6) {
		vec2 bands = step(vec2(0.5), fract(p * 6.8));
		c = mix(c, vec3(0.96, 0.92, 0.82), 0.45 * (bands.x + bands.y));
		g = grain_at(p, vec2(0.6), G_CANVAS);
		c *= 1.0 + (g.b - 0.5) * 1.8;
		c *= mix(0.92, 1.05, dirt.g);
		nn = (g.rg * 2.0 - 1.0) * 0.9;
	} else {
		// 木作：板缝一道线，一块板一段木纹，漆面磨得发亮的地方浅一点
		bool lie = cross_grain || flat_face;
		vec2 v = lie ? p.yx : p;
		float id = floor(v.x / 0.16);
		float r = speck(vec2(id, 6.8));
		g = grain_at(vec2(v.x + r * 5.0, v.y + r * 9.0), vec2(0.45, 1.8), G_WOOD);
		float gap = abs(fract(v.x / 0.16 + 0.5) - 0.5) * 0.16;
		c *= 1.0 + 0.20 * (r - 0.6);
		c *= 1.0 + (g.b - 0.5) * 2.6;
		c *= 1.0 - 0.34 * g.a;
		c *= 1.0 - 0.50 * stroke(gap, 0.007, aa);
		c = mix(c, c * 1.22 + 0.02, smoothstep(0.55, 0.95, dirt.r) * 0.5);
		nn = (g.rg * 2.0 - 1.0) * 0.9;
		if (lie) nn = nn.yx;
	}
	float still = hush(wpos) * (kind <= 4 || kind == 7 ? 1.0 : 0.4);
	c = mix(c, dye * COLOR.rgb * mix(0.92, 1.04, broad.r), still);
	nn *= 1.0 - still;
	vec3 bn = wnrm;
	// 盒子的边角磨亮（kit3d.box_into 写的 UV）：家具、门框、桌沿
	if (kind == 7 && UV.x > 3.5) {
		vec2 sz;
		vec3 ds;
		vec3 dt;
		vec2 e = rim_dist(UV, wpos, sz, ds, dt);
		float small = min(sz.x, sz.y);
		float w = clamp(small * 0.10, 0.004, 0.010);
		vec2 k = (1.0 - smoothstep(vec2(w * 0.4), vec2(w * 1.6), e)) * clamp(w * 1.5 / aa, 0.0, 1.0) * step(0.03, small);
		bn += (ds * k.x + dt * k.y) * 0.75;
		c = mix(c, c * 1.30 + 0.05, max(k.x, k.y) * smoothstep(0.3, 0.7, dirt.b) * 0.8);
		if (!flat_face && small > 0.12) c *= mix(0.86, 1.03, smoothstep(0.0, 0.7, UV.y - 4.0));
	}
	vec3 tu = flat_face || axis.z > axis.x ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 tv = flat_face ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 1.0, 0.0);
	bn = normalize(bn + mat3(MODEL_MATRIX) * (tu * nn.x + tv * nn.y));
	c *= 1.0 + 0.40 * clamp(bn.y - wnrm.y, -0.6, 0.6);
	bump = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
	ALBEDO = grouped(c, wpos);
	ROUGHNESS = rough;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
	in_room = 1.0;
	puddle = 0.0;
}
