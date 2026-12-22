shader_type spatial;
// 东西挨着地的那一圈暗（set3d._commit_touch）：UV.x 0 贴着东西、1 淡没了，UV.y 多深。
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform float g_snow;

void fragment() {
	float k = 1.0 - clamp(UV.x, 0.0, 1.0);
	ALBEDO = mix(vec3(0.085, 0.065, 0.125), vec3(0.30, 0.34, 0.50), g_snow);
	ALPHA = k * k * 0.62 * UV.y * mix(1.0, 0.7, g_snow);
}
