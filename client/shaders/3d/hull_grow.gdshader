shader_type spatial;
// 不走批次的小东西的描边（set3d.harden）：沿法线胀一圈、只画背面。盒子、管子在 set3d 里直接胀好，用 hull.gdshader。
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
#include "ink.gdshaderinc"

uniform float width = 0.010;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = INK;
}
