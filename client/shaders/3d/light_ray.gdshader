shader_type spatial;
// 灯塔的光柱（beacon3d.gd）：一根长圆锥，叠加在画面上。UV.y 0 是灯那头，1 是远处；侧面虚、当中实，越远越淡。天一黑才亮。
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

global uniform float g_night;
uniform vec3 col : source_color = vec3(1.0, 0.90, 0.66);
uniform float k = 1.0;      // 雾天、雨天看得更清楚

void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float along = pow(1.0 - UV.y, 1.6);
	ALBEDO = col * smoothstep(0.05, 0.85, rim) * along * k * 0.30 * smoothstep(0.35, 0.85, g_night);
}
