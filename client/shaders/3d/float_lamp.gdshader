shader_type spatial;
// 河灯的纸：天黑了里头的火透出来，一明一暗。怎么漂写在 float_lamp.gdshaderinc。
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
#include "float_lamp.gdshaderinc"

void vertex() {
	vec4 k = INSTANCE_CUSTOM;
	VERTEX = (VIEW_MATRIX * vec4(float_at(VERTEX, k, MODEL_MATRIX, TIME), 1.0)).xyz;
	tint = lamp_tint(k.x);
	hot = COLOR.r;
	on = lit * (0.86 + 0.14 * sin(TIME * (5.0 + k.y * 4.0) + k.z * 50.0));
}

void fragment() {
	vec3 paper = tint * mix(0.62, 0.95, hot);
	vec3 fire = mix(tint * vec3(0.95, 0.72, 0.62), vec3(1.0, 0.94, 0.74), hot * hot);
	ALBEDO = mix(paper, fire, clamp(on * 1.3, 0.0, 1.0)) * mix(1.0, 0.75, mirror);
}
