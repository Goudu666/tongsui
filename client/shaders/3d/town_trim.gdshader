shader_type spatial;
// 花饰总图上剪下来的一条、一块（town_trim.gd）：彩画、石膏花、铁花、窗棂、货架上的包装。图里自带明暗（光从左上来），这里只管太阳照没照到、远近、夜里亮不亮。
// UV 是图上的位置；COLOR.rgb 乘上去的颜色，COLOR.a = 1 - 夜里自己亮几成（彩色玻璃、灯箱）。透空的地方不画，不走半透明，不用排先后。
render_mode cull_disabled, specular_disabled;
#include "set_shade.gdshaderinc"

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float g_night;
uniform vec3 dye : source_color = vec3(1.0);      // 整片染一个颜色（地铁座椅跟着线路色）
uniform float lamp = 0.0;      // 屋里（地铁站）的灯箱不管几点都亮：给 1

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(sheet, UV);
	// 走远了一格像素里只剩半根铁条：按糊了几层放低门槛，铁花不会一退远就没了
	vec2 w = fwidth(UV) * vec2(2048.0, 4096.0);
	if (t.a < mix(0.5, 0.22, smoothstep(1.0, 5.0, max(w.x, w.y)))) {
		discard;
	}
	t.rgb *= dye;
	vec3 c = t.rgb * COLOR.rgb;
	c = mix(c, HAZE, haze_at(wpos));
	ALBEDO = grouped(c, wpos) * (1.0 - (1.0 - COLOR.a) * lamp);
	EMISSION = t.rgb * COLOR.rgb * (1.0 - COLOR.a) * max(g_night, lamp);
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	bump = NORMAL;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
	puddle = 0.0;
	in_room = 0.0;
}
