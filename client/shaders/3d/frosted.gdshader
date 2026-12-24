shader_type spatial;
// 压花玻璃（双人戏「串供」）：隔壁那个人只看得出一个轮廓、一团衣服颜色，看不清脸。
// 一条一条的竖楞把后头那份画面往两边掰，再往几处多取几下，糊开。
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_always;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 milk : source_color = vec3(0.93, 0.92, 0.86);
uniform float rib = 34.0;             // 一米多少道楞
uniform float bend = 0.010;           // 掰多远（占画面宽）
uniform float haze : hint_range(0.0, 1.0) = 0.24;
uniform float lit : hint_range(0.0, 1.0) = 1.0;   // 隔壁屋灯亮着几成

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = fract(at.x * rib);
	float lean = s * 2.0 - 1.0;
	float pebble = sin(at.y * 61.0 + sin(at.x * 47.0) * 1.7);
	vec2 off = vec2(lean * bend, pebble * bend * 0.35);
	vec3 c = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		float k = float(i) - 2.0;
		c += textureLod(screen, clamp(SCREEN_UV + off + vec2(k * 0.0016, k * 0.0052), vec2(0.001), vec2(0.999)), 0.0).rgb;
	}
	c /= 5.0;
	float edge = smoothstep(0.55, 1.0, abs(lean));
	c = mix(c, milk, haze) * mix(0.45, 1.0, lit);
	ALBEDO = c * (1.0 - 0.10 * edge) + milk * 0.05 * (1.0 - smoothstep(0.0, 0.25, abs(lean + 0.35)));
}
