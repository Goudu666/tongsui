shader_type canvas_item;
// 转场：翻过一页纸。一张大纸从屏幕一头直着推到另一头，纸边是撕过的毛边，边上带着青、梅两线，底下压一道影子。
// progress：0 全盖住 ~ 1 全露出（从左往右撤走）；cover 为真时反过来，从左往右盖上来（fx.gd：长大、新的一章）。

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float cell = 30.0;      // 长度单位（屏幕像素）：毛边多大跟着它走，手机电脑看着一样
uniform bool cover = false;
uniform vec4 ink : source_color = vec4(0.965, 0.945, 0.902, 1.0);   // 纸的颜色（fx.gd 传进来）
uniform vec4 qing : source_color = vec4(0.059, 0.647, 0.580, 1.0);
uniform vec4 mei : source_color = vec4(0.898, 0.149, 0.290, 1.0);

float bump(float v) {
	float i = floor(v);
	float f = fract(v);
	float a = fract(sin(i * 91.7) * 4375.5);
	float b = fract(sin((i + 1.0) * 91.7) * 4375.5);
	return mix(a, b, f * f * (3.0 - 2.0 * f)) - 0.5;
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = SCREEN_UV * vec2(aspect, 1.0);
	float x = p.x + (p.y - 0.5) * 0.05;
	float e = cover ? 1.0 - progress : progress;     // 0 → 1 边从左走到右
	float at = mix(-0.16, aspect + 0.16, e);
	float torn = (bump(FRAGCOORD.y / (cell * 0.9)) + bump(FRAGCOORD.y / (cell * 0.31)) * 0.4) * 0.010;
	float d = (x - at) * (cover ? -1.0 : 1.0) - torn; // > 0：纸里头
	vec4 c = vec4(0.0);
	c = vec4(0.05, 0.05, 0.07, 0.30 * smoothstep(-0.07, 0.0, d));
	if (d > 0.0) c = mei;
	if (d > 0.014) c = qing;
	if (d > 0.028) {
		c = ink;
		c.rgb *= 1.0 - 0.10 * (1.0 - smoothstep(0.028, 0.16, d));
	}
	if (progress > 0.999) c.a = 0.0;
	if (progress < 0.001) c = ink;
	COLOR = c;
}
