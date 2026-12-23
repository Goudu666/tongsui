shader_type spatial;
// 光柱：窗户、门洞斜进来的一道光（set3d.beam）。叠加在画面上，不写深度；两边虚、越远越淡，里头浮着几点灰尘。
// 只有一片板，朝镜头；UV.y 0 是进光的那头，1 是落地的那头
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 col : source_color = vec3(1.0, 0.85, 0.6);
uniform float on = 0.0;    // 这会儿亮几成
uniform float k = 1.0;     // 这一道本来多浓
uniform float seed = 0.0;
uniform bool round_glow = false;  // 一团光（落日、灯泡外头那一圈）：从当中往外淡，不切成一缕缕

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float side = smoothstep(0.0, 0.22, UV.x) * (1.0 - smoothstep(0.78, 1.0, UV.x));
	float along = (1.0 - UV.y) * (1.0 - UV.y) * 0.75 + 0.25 * (1.0 - UV.y);
	along *= smoothstep(0.0, 0.28, UV.y);   // 起头那边也是虚的，不在天花板上贴一块亮
	// 窗棂、树叶把光切成几缕，慢慢地动
	float ray = 0.72 + 0.28 * sin(UV.x * 17.0 + seed * 20.0 + sin(TIME * 0.13 + seed * 9.0) * 1.5);
	vec2 g = vec2(UV.x * 9.0, UV.y * 14.0 - TIME * 0.05);
	vec2 c = floor(g);
	vec2 at = 0.2 + 0.6 * vec2(hash(c + seed), hash(c + 7.0 + seed));
	float mote = (1.0 - smoothstep(0.02, 0.05, length(fract(g) - at))) * step(0.72, hash(c + 13.0)) * (0.5 + 0.5 * sin(TIME * 0.8 + hash(c) * 20.0));
	float a = side * along * ray + mote * side * 0.5 * (1.0 - UV.y);
	if (round_glow) {
		float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
		a = r * r * (0.55 + 0.9 * r * r);
	}
	ALBEDO = col * a * k * on * 0.55;
}
