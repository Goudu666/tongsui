shader_type canvas_item;
// 合影的背景（ui/day_snap.gd）：前头站着人，后头的街虚一层、压暗一点，人才从画里出来（浅景深）

uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float radius = 0.007;   // 虚多开，占画面宽的几成
uniform vec3 tone : source_color = vec3(0.80, 0.77, 0.80);

void fragment() {
	vec3 sum = vec3(0.0);
	float all = 0.0;
	for (int i = 0; i < 24; i++) {   // 向日葵那样一圈圈撒开，一次画完
		float r = sqrt((float(i) + 0.5) / 24.0);
		float a = float(i) * 2.39996;
		vec2 d = vec2(cos(a), sin(a) * 16.0 / 9.0) * r * radius;
		float w = 1.0 - 0.5 * r;
		sum += textureLod(scr, SCREEN_UV + d, 0.0).rgb * w;
		all += w;
	}
	COLOR = vec4(sum / all * tone, 1.0);
}
