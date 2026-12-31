shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// 睫毛：细弯片，近看是一根根的，远了靠多重采样自己糊成一线。
#include "backlight.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform vec3 col = vec3(0.075, 0.05, 0.05);
void fragment() {
	OWN_DEPTH
	ALBEDO = col * (0.8 + 0.5 * UV.x);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * 0.6 * ATTENUATION * (1.0 - backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz));
}
