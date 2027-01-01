shader_type spatial;
// 隧道壁：黑的，一段一段的灯、几根管线。车开起来的时候墙往后跑（run 是跑过了多少米，metro3d.gd 每帧给），快了灯就拉成长条。
render_mode unshaded, shadows_disabled;

uniform float run = 0.0;
uniform float speed = 0.0;       // 米每秒
uniform vec3 dark : source_color = vec3(0.085, 0.080, 0.110);
uniform vec3 rib : source_color = vec3(0.150, 0.145, 0.185);
uniform vec3 lamp : source_color = vec3(1.0, 0.86, 0.62);

varying vec3 w;

void vertex() {
	w = VERTEX;      // 按自己的坐标算花纹：站往后退的时候隧道跟着退
}

void fragment() {
	float x = w.x + run;
	float blur = abs(speed) * 0.022;
	float ring = abs(fract(x / 1.5) - 0.5) * 1.5;      // 管片一圈一圈的接缝
	float k = smoothstep(0.66 - blur, 0.72 + blur, ring) * (1.0 - smoothstep(0.1, 0.5, blur) * 0.8);
	vec3 col = mix(dark, rib, k);
	for (int i = 0; i < 3; i++) {
		float y = 1.02 + 0.14 * float(i);
		col = mix(col, rib * 1.35, 1.0 - smoothstep(0.022, 0.034, abs(w.y - y)));
	}
	float c = abs(fract(x / 4.5) - 0.5) * 4.5;         // 四米半一盏灯，正好在车窗当中一闪一闪过去
	float near = 1.0 - smoothstep(0.26 + blur, 0.34 + blur * 2.2, c);
	float tube_ = near * (1.0 - smoothstep(0.05, 0.08, abs(w.y - 1.98)));
	float pool = (1.0 - smoothstep(0.3, 2.4 + blur, c)) * exp(-abs(w.y - 1.9) * 1.3);
	col += lamp * 0.42 * pool;
	col = mix(col, lamp, tube_ / (1.0 + blur * 0.7));
	ALBEDO = col;
}
