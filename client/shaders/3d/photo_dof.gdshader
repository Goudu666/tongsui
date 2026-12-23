shader_type canvas_item;
// 拍照时的景深，第二遍：照着镜头光圈那么大的圆去收颜色。每个点虚多大在 src 的透明度里（photo_coc.gdshader 写的）。
// 亮的点（灯、星、水面的碎光）收得重，虚出来是一颗颗圆光斑。
#include "photo_look.gdshaderinc"
uniform sampler2D src : filter_linear, repeat_disable;
uniform sampler2D src_near : filter_nearest, repeat_disable;   // 同一张，不插值：两个物体交界的地方，虚多大不能取中间数
uniform float limit = 0.028;
uniform int taps = 40;
uniform float near_k = 0.75;   // 近处的前景虚得比远处轻一点，不然糊一大片挡着人

float coc(vec2 uv) {
	float c = (textureLod(src_near, uv, 0.0).a - 0.5) * 2.0 * limit;
	return abs(c) < limit * 0.012 ? 0.0 : (c < 0.0 ? c * near_k : c);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 size = vec2(textureSize(src, 0));
	float asp = size.y / size.x;
	float one = 1.0 / size.y;
	vec3 base = textureLod(src, UV, 0.0).rgb;
	float c0 = coc(UV);
	// 前景虚的边会漫到清楚的地方上：先在外头探一圈，看有没有虚到我这儿来的
	float reach = abs(c0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.39996;
		float r = sqrt((float(i) + 0.5) / 12.0) * limit * near_k;
		float c = -coc(UV + vec2(cos(a) * asp, sin(a)) * r);
		if (c > r) reach = max(reach, c);
	}
	vec3 col = base;
	if (reach > one * 0.6) {
		vec3 sum = base * 0.7;
		float w = 0.7;
		// 每个点转一个角度再采，盘里的缝化成细颗粒，不是一圈圈的
		float spin = fract(52.9829189 * fract(dot(floor(UV * size), vec2(0.06711056, 0.00583715)))) * 6.2832;
		for (int i = 0; i < taps; i++) {
			float r = sqrt((float(i) + 0.5) / float(taps)) * reach;
			float a = float(i) * 2.39996 + spin;
			vec2 uv = UV + vec2(cos(a) * asp, sin(a)) * r;
			float c = coc(uv);
			// 它的圆够不够得着我。它在我后头，就最多照我自己虚的那么大收：清楚的人边上不沾背景的颜色
			float big = c > c0 ? min(abs(c), abs(c0)) : abs(c);
			float hit = smoothstep(r - one, r + one, big);
			vec3 s = textureLod(src, uv, 0.0).rgb;
			float lum = max(s.r, max(s.g, s.b));
			float k = hit * (1.0 + 6.0 * smoothstep(0.75, 1.0, lum) * step(0.0, c));
			sum += s * k;
			w += k;
		}
		col = sum / w;
	}
	COLOR = vec4(develop(col, UV, floor(UV * size)), 1.0);
}
