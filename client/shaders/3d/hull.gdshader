shader_type spatial;
// 物件的描边：把盒子、管子胀大一圈、只画背面（set3d._hull_*），一张图一批一次画完。不读屏幕，手机上也便宜。
// 线分轻重：人这一层的物件是浓墨，越往后墨越淡，屋子最里头只剩一点。不然背景和人勾得一样重，人就埋进去了。
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_always;
#include "ink.gdshaderinc"

uniform float near_z = -0.3;    // 从这儿往后开始淡（米，0 是人走的那条线）
uniform float far_z = -2.2;     // 到这儿淡到底
uniform float faint = 0.22;     // 淡到底还剩几成墨

global uniform vec3 g_me;      // 见 set_light.gdshaderinc
global uniform vec3 g_look;

varying float thick;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	thick = mix(faint, 1.0, smoothstep(far_z, near_z, w.z));
	if (g_look.y > 0.5) thick = 1.0 - 0.9 * smoothstep(5.0, 26.0, length(w.xz - g_me.xz));      // 四面走：离主角越远越淡
}

void fragment() {
	ALBEDO = INK;
	ALPHA = thick;
}
