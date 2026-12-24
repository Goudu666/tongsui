shader_type spatial;
// 河灯照在水上的那一小圈光：贴着水面的一张圆片，跟着灯一起漂。
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
#include "float_lamp.gdshaderinc"

void vertex() {
	vec4 k = INSTANCE_CUSTOM;
	VERTEX = (VIEW_MATRIX * vec4(float_at(VERTEX, k, MODEL_MATRIX, TIME), 1.0)).xyz;
	tint = lamp_tint(k.x);
	on = lit * (0.86 + 0.14 * sin(TIME * (5.0 + k.y * 4.0) + k.z * 50.0));
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - r, 0.0, 1.0), 2.2);
	ALBEDO = tint * a * on * 0.85;
}
