shader_type canvas_item;
// 转场：几片斜切的色从屏幕一头劈到另一头，前头两道细的是青和梅，后头一大片盖满，边是锯齿咬过的。
// progress：0 全盖住 ~ 1 全露出（从左往右撤走）；cover 为真时反过来，从左往右盖上来（fx.gd：长大、新的一章）。
// 每片的边都比上一片慢半拍，所以看着是一刀一刀劈的，不是一条直线推过去。

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float cell = 30.0;      // 长度单位（屏幕像素）：网点和锯齿多大跟着它走，手机电脑看着一样
uniform bool cover = false;
uniform vec4 ink : source_color = vec4(0.078, 0.071, 0.102, 1.0);
uniform vec4 qing : source_color = vec4(0.059, 0.647, 0.580, 1.0);
uniform vec4 mei : source_color = vec4(0.898, 0.149, 0.290, 1.0);
uniform vec4 white : source_color = vec4(1.0, 0.992, 0.973, 1.0);

float saw(float v, float seed) {
	// 长短不齐的豁口
	float i = floor(v);
	float h = fract(sin(i * 91.7 + seed) * 4375.5);
	return abs(fract(v) - 0.5) * 2.0 * (0.4 + h);
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = SCREEN_UV * vec2(aspect, 1.0);
	float x = p.x + (p.y - 0.5) * 0.42;             // 斜着量：上头往右
	float lo = -0.32;
	float hi = aspect + 0.32;
	float e = cover ? 1.0 - progress : progress;     // 0 → 1 边从左走到右
	float at = mix(lo - 0.42, hi + 0.10, e);
	float teeth = saw(p.y * 9.0, 1.0) * 0.045;
	float d = x - at - teeth;                        // < 0：边已经过去了
	vec4 c = vec4(0.0);
	if (cover) {
		// 边走过的地方盖上：最前头梅，再青，再白，最后是整片
		if (d < 0.36) c = mei;
		if (d < 0.27) c = qing;
		if (d < 0.17) c = white;
		if (d < 0.13) c = ink;
	} else {
		// 边走过的地方露出来：整片先撤，后头拖着白、青、梅
		if (d > 0.0) c = mei;
		if (d > 0.09) c = qing;
		if (d > 0.18) c = white;
		if (d > 0.22) c = ink;
	}
	if (progress > 0.999) c.a = 0.0;
	if (progress < 0.001) c = ink;
	// 整片上一点点斜排的网点，大块的墨不死板
	if (c.a > 0.5 && c.rgb == ink.rgb) {
		vec2 g = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * (FRAGCOORD.xy / (cell * 0.8));
		float big = clamp(1.0 - SCREEN_UV.y * 1.5, 0.0, 1.0) * 0.36;
		float dotv = 1.0 - smoothstep(big - 0.05, big + 0.05, length(fract(g) - 0.5));
		float lum = dot(ink.rgb, vec3(0.33));
		c.rgb = mix(c.rgb, c.rgb + (lum < 0.5 ? vec3(0.045, 0.04, 0.06) : vec3(-0.06)), dotv * step(0.02, big));
	}
	COLOR = c;
}
