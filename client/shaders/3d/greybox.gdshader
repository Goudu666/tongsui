shader_type spatial;
// 灰盒子的料（scripts/walk/）：一块颜色，地上、墙上每米一条细线，走起来才觉得出快慢远近。
// 光的约定和 set_shade 一样：AMBIENT 是影色，太阳 = 主光色 - 影色，照到和没照到两块、硬边。
// 离镜头远了往天边化（haze）。
render_mode specular_disabled;

uniform float grid = 0.10;                 // 线有多深
uniform float cell = 1.0;                  // 几米一条
uniform vec3 haze_col : source_color = vec3(0.85, 0.90, 0.92);
uniform float haze = 0.5;                  // 最远处化掉几成
uniform float glow = 0.0;                  // 自己亮（夜里的窗、高处的灯）：只有顶点色 alpha 是 1 的地方
uniform vec3 glow_col : source_color = vec3(0.0);   // 亮起来什么颜色；黑的就照原来的颜色亮
varying vec3 at;
varying vec3 nrm;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float line(float v, float px) {
	float d = abs(fract(v / cell + 0.5) - 0.5) * cell;
	return (1.0 - smoothstep(0.012, 0.012 + px, d)) * clamp(0.03 / px, 0.0, 1.0);
}

void fragment() {
	vec3 n = abs(nrm);
	vec2 q = n.y > 0.6 ? at.xz : (n.x > n.z ? at.zy : at.xy);
	vec2 px = max(fwidth(q), vec2(0.0005)) * 1.2;
	float g = max(line(q.x, px.x), line(q.y, px.y));
	vec3 col = COLOR.rgb * (1.0 - grid * g);
	float far = length(VERTEX);
	float h = haze * smoothstep(18.0, 130.0, far);
	ALBEDO = col * (1.0 - h);
	EMISSION = haze_col * h + (dot(glow_col, vec3(1.0)) > 0.0 ? glow_col : col) * glow * COLOR.a;
}

void light() {
	float on = smoothstep(0.02, 0.06, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * on * ATTENUATION;
}
