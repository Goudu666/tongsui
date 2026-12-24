shader_type spatial;
// 夜里的光：一片片朝着镜头的板，加在画面上（world3d/glow3d.gd 搭，一批画一次）。
// UV2.x 说是哪一种：0 灯边上散开的一团，1 镜头虚掉的一个圆光斑，2 从上往下、越走越淡的一束，
// 3 一整块自己亮的板（灯箱、橱窗：上头亮、底下暗一点），
// 4 躺在湿地上的一道倒影：横着断成一条一条，越近越淡。
// 5 墙上洇开的一大片：没有档，慢慢暗下去（灯照在墙上，不是灯自己）。
// 画风里光是有边的：光斑是平的一块、边上一圈亮；散开的那团只有三档，不是一片雾。
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform float g_night;
uniform float day = 0.0;     // 白天留几成
uniform float gain = 1.0;
uniform vec2 keep_x = vec2(-1e5, 1e5);   // 只画这一段里头的（会走的光点，走出墙就没了）

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a;
	if (UV2.x < 0.5) {
		float s = max(1.0 - d, 0.0);
		a = 0.55 * s * s + 0.16 * smoothstep(0.30, 0.34, s) + 0.24 * smoothstep(0.62, 0.66, s);
	} else if (UV2.x < 1.5) {
		a = (1.0 - smoothstep(0.92, 0.98, d)) * mix(0.62, 1.0, smoothstep(0.70, 0.92, d));
	} else if (UV2.x > 4.5) {
		float s = max(1.0 - d, 0.0);
		a = s * s * (3.0 - 2.0 * s);
	} else if (UV2.x > 3.5) {
		float side = 1.0 - smoothstep(0.35, 1.0, abs(p.x));
		float row = floor(wpos.z * 13.0);
		float cut = fract(sin(row * 12.9898) * 43758.5453);
		float slip = fract(sin(row * 78.233) * 9631.17) * 0.9 - 0.45;
		float strip = smoothstep(0.30, 0.36, cut) * (1.0 - smoothstep(0.55, 0.92, abs(p.x + slip)));
		a = side * (0.30 + 0.70 * strip) * (1.0 - UV.y);
	} else if (UV2.x > 2.5) {
		a = mix(1.0, 0.72, UV.y);
	} else {
		float across = 1.0 - smoothstep(0.55, 1.0, abs(p.x));
		a = across * (1.0 - UV.y) * (1.0 - UV.y);
	}
	ALBEDO = COLOR.rgb * COLOR.a * a * gain * mix(day, 1.0, smoothstep(0.25, 0.85, g_night)) * step(keep_x.x, wpos.x) * step(wpos.x, keep_x.y);
}
