shader_type spatial;
// 物件的描边：把盒子、管子胀大一圈、只画背面（set3d._hull_*），一张图一批一次画完。不读屏幕，手机上也便宜。
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
#include "ink.gdshaderinc"

void fragment() {
	ALBEDO = INK;
}
