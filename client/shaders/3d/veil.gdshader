shader_type spatial;
// 人背后的一层薄气（空气透视、图底分离）：只罩人身后的东西，不罩人。黑头发、深色校服站在深色的墙跟前也认得出边。
// 一片朝镜头的板，立在人后头半米（stage3d._veil），往外化没，不写深度；前头的东西照样挡得住它。
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 col : source_color = vec3(0.8);
uniform float on = 0.0;

void fragment() {
	float side = 1.0 - smoothstep(0.35, 1.0, abs(UV.x - 0.5) * 2.0);
	float up = smoothstep(0.0, 0.45, UV.y) * (1.0 - smoothstep(0.80, 0.97, UV.y));   // 往上化没；脚边先收掉，别在地上印一道
	ALBEDO = col;
	ALPHA = on * side * up;
}
