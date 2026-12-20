shader_type spatial;
// 描边：同一个网格往外鼓一点、只画背面，露出来的那圈就是线（日漫的勾线）。
// 线色是那块颜色压暗、偏一点暖，不是死黑；width 0 就不画。
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform vec3 col : source_color = vec3(0.2, 0.15, 0.15);
uniform float width = 0.005;
// 远处街坊的低模（figure3d 的 set_lite）：部件并成一张网格，线色按顶点里的底色（UV、UV2.x）配，配法同 figure3d._outline
uniform float vcol = 0.0;
uniform float line_k = 0.42;

varying vec3 vline;

#include "res://shaders/3d/lock_sway.gdshaderinc"

void vertex() {
	VERTEX = swept_position(VERTEX);
	VERTEX += normalize(NORMAL) * width;
	vline = vec3(UV.x * line_k + 0.07, UV.y * line_k * 0.9 + 0.035, UV2.x * line_k * 0.84 + 0.03);
}

void fragment() {
	ALBEDO = vcol > 0.5 ? vline : col;
}
