shader_type spatial;
// 拍照时的景深，头一遍：贴在镜头上的一片板，最后才画。拿深度算每个点虚多大，写进画面的透明度里，颜色一点不动（相乘混合，乘 1）。
// 虚化本身在 photo_dof.gdshader 里做：眼珠、睫毛、热气都是半透明的，在这儿直接改颜色的话它们还没画上去，人会没有眼珠。
// 0.5 是正清楚，往上是对焦面后头，往下是前头。
render_mode unshaded, blend_mul, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float focus = 6.0;     // 对在多远（米，顺着镜头的方向）
uniform float power = 0.02;    // 无穷远处虚多大：弥散圆半径占画面高的几分之几
uniform float limit = 0.028;   // 最大虚到多大，和 photo_dof 里的一样

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, textureLod(depth_tex, SCREEN_UV, 0.0).r) * 2.0 - 1.0, 1.0);
	float d = clamp(-v.z / v.w, 0.05, 1000.0);
	float c = clamp(power * (d - focus) / d / limit, -1.0, 1.0);
	ALBEDO = vec3(1.0);
	ALPHA = clamp(0.5 + c * 0.498, 0.002, 0.998);
}
