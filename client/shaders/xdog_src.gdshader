shader_type canvas_item;
render_mode blend_disabled, unshaded;
// 「显影」第 0 遍：把来源摆正、裁成卡片的比例，只留亮度（后两遍只用得着亮度）。
// 来源是相册里的一张照片（RGB），或者相机的 Y 平面（安卓相机给 Y / CbCr 两张图，亮度就是 Y 那张的红色通道）。
// 这一遍画在一张卡片大小的 SubViewport 里（scripts/ui/develop.gd），输出 rgb = 亮度。

uniform bool y_plane = false;      // 来源是相机的 Y 平面
uniform int quarter = 0;           // 顺时针转几个 90 度（手机竖着拍的、相机传感器装歪的）
uniform bool mirror = false;       // 左右镜像（前置镜头）
uniform float src_aspect = 1.333;  // 转正以后来源的宽 / 高
uniform float card_aspect = 1.333; // 卡片的宽 / 高
uniform vec2 pan = vec2(0.0);      // 裁掉的那一边可以挪：-1 ~ 1

void fragment() {
	vec2 p = UV - 0.5;
	// 盖满卡片：来源比卡片宽就裁左右，比卡片高就裁上下
	vec2 s = src_aspect > card_aspect ? vec2(card_aspect / src_aspect, 1.0) : vec2(1.0, src_aspect / card_aspect);
	p = p * s + pan * (1.0 - s) * 0.5;
	if (mirror) {
		p.x = -p.x;
	}
	for (int i = 0; i < quarter; i++) {
		p = vec2(p.y, -p.x);
	}
	vec3 c = texture(TEXTURE, p + 0.5).rgb;
	float l = y_plane ? c.r : dot(c, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(l), 1.0);
}
