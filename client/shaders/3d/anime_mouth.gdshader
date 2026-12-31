shader_type spatial;
render_mode cull_disabled;
// 嘴里头：牙、舌、腔，按底模贴图坐标的分区直接给颜色（左上是牙，右上是舌，下半是腔）。
#include "ink.gdshaderinc"
#include "backlight.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

void vertex() {
	// 顺着视线往里让几毫米（画面上的位置不动，只改远近）：张大嘴时腔从下唇底下戳出来，像嘴角挂着血；腔让得最多，也不压住牙
	vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	eye.xyz += normalize(eye.xyz) * (UV.y > 0.5 ? 0.010 : (UV.x > 0.5 ? 0.007 : 0.005));
	POSITION = PROJECTION_MATRIX * eye;
}

void fragment() {
	OWN_DEPTH
	// 下牙不画：张嘴大笑时只剩两头的尖，从嘴角戳出来像獠牙。日漫的嘴本来也只画一排上牙
	if (UV.x < 0.5 && UV.y > 0.25 && UV.y < 0.5) {
		discard;
	}
	vec3 c = mix(vec3(0.42, 0.13, 0.15), vec3(0.62, 0.22, 0.24), smoothstep(0.55, 0.95, UV.y));
	if (UV.y < 0.5) {
		c = UV.x < 0.5 ? vec3(0.97, 0.95, 0.93) : mix(vec3(0.70, 0.28, 0.30), vec3(0.93, 0.50, 0.50), smoothstep(0.50, 0.75, UV.x) * (1.0 - smoothstep(0.75, 0.95, UV.x)));
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float back = backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz);
	DIFFUSE_LIGHT += (LIGHT_IS_DIRECTIONAL ? LIGHT_COLOR / PI * (1.0 - back) : skin_lamp(LIGHT_COLOR / PI) * ATTENUATION) * 0.7;
}
