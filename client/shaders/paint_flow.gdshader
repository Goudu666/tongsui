shader_type canvas_item;
render_mode blend_disabled, unshaded;
// 画画（scripts/pursuit/paint_art.gd）第 1 遍：每个点上笔该顺着哪个方向走。
// 量的是明暗往哪边变（结构张量，Kyprianidis 2009），抹开一圈，存成 r = xx、g = xy、b = yy。

uniform sampler2D src_tex : filter_linear, repeat_disable;
uniform vec2 px;          // 源图上一个点有多大
uniform float reach = 2.0;

float lum(vec2 uv) {
	return dot(textureLod(src_tex, uv, 0.0).rgb, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec3 sum = vec3(0.0);
	float all = 0.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 at = UV + vec2(float(x), float(y)) * px * reach;
			float w = exp(-float(x * x + y * y) * 0.28);
			float dx = lum(at + vec2(px.x, 0.0) * 1.5) - lum(at - vec2(px.x, 0.0) * 1.5);
			float dy = lum(at + vec2(0.0, px.y) * 1.5) - lum(at - vec2(0.0, px.y) * 1.5);
			sum += vec3(dx * dx, dx * dy, dy * dy) * w;
			all += w;
		}
	}
	sum = sum / all;
	float big = max(max(sum.r, sum.b), 1e-6);   // 只要方向，不要多强，八位才存得下
	float strong = clamp(sqrt(big) * 3.0, 0.0, 1.0);
	COLOR = vec4(sum.r / big, sum.g / big * 0.5 + 0.5, sum.b / big, strong);
}
