shader_type canvas_item;
// 亮处往外透的那一圈光：四分之一的糊图里挑出够亮的，缩到十六分之一、糊开一大片。post3d 再叠回去。
// 小图上算（1080p 是 120×68），手机上不值几个钱
uniform sampler2D src : filter_linear;
uniform vec2 px = vec2(0.0083, 0.0148);   // 这张小图一格多大
uniform float from = 0.60;                // 多亮才透光

vec3 bright(vec2 uv) {
	vec3 c = texture(src, uv).rgb;
	float l = max(c.r, max(c.g, c.b));
	// 白墙、白衬衫是亮，不是光：颜色浓的（灯、晚霞、灯笼）多透一点
	float hue = l - min(c.r, min(c.g, c.b));
	return c * smoothstep(from, from + 0.40, l + hue * 0.18 - 0.06);
}

void fragment() {
	vec3 c = vec3(0.0);
	float w = 0.0;
	for (int y = -4; y <= 4; y++) {
		for (int x = -4; x <= 4; x++) {
			vec2 o = vec2(float(x), float(y));
			float k = exp(-dot(o, o) * 0.11);
			c += bright(UV + o * px) * k;
			w += k;
		}
	}
	COLOR = vec4(c / w, 1.0);
}
