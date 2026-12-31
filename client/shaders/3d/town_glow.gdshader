shader_type spatial;
// 灯边上散开的光（town_house.gd 的 halo）：一整条街的并成一张网格，每片在顶点里自己转过来冲着镜头。
// VERTEX 四个角都在灯心上，UV 是角（0..1），UV2.x 半径；COLOR.rgb 颜色，COLOR.a 多亮。
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float on = 0.0;      // 灯开了几成

void vertex() {
	vec2 q = (UV * 2.0 - 1.0) * UV2.x;
	vec4 c = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	c.xyz += normalize(-c.xyz) * min(0.35, UV2.x * 0.5);      // 往镜头这边挪一点，不被灯罩、墙切掉半边
	POSITION = PROJECTION_MATRIX * vec4(c.xy + q, c.z, 1.0);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float s = max(1.0 - d, 0.0);
	float a = 0.55 * s * s + 0.13 * smoothstep(0.30, 0.34, s) + 0.24 * smoothstep(0.66, 0.70, s);
	ALBEDO = COLOR.rgb * COLOR.a * a * on;
}
