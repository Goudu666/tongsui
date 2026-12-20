shader_type canvas_item;
// 实时 3D 的成片：移轴（只有人站的那一条清楚，上头的楼顶电线、下头的马路渐渐虚掉——微缩模型照片的味道）、
// 柔和暖桃金色胶片光晕（halation）、暗部轻微通透提亮、调色、暗角、细腻克制的颗粒。
// sharp 原画，soft 四分之一大小糊过的那张；focus_y 人站的那条线在屏幕上的高度（0 顶 1 底）
uniform sampler2D sharp : filter_linear;
uniform sampler2D soft : filter_linear;
uniform vec2 soft_px = vec2(0.0021, 0.0037);
uniform float focus_y = 0.6;
uniform float focus_band = 0.17;   // 清楚的那条有多宽（半宽）
uniform float tilt = 0.36;          // 移轴强弱（0 关）
uniform float bloom = 0.35;
uniform float bloom_cut = 0.72;
uniform vec3 lift : source_color = vec3(0.0);
uniform vec3 gain : source_color = vec3(1.0);
uniform float saturation = 1.0;
uniform float vignette = 0.16;
uniform float grain = 0.014;
uniform float fade = 0.0;          // 换图时压黑一下

// 不用 sin 的哈希，避免手机 GPU 上颗粒成条纹
float hash_fast(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec3 s = texture(sharp, uv).rgb;
	// 一次中心和四次斜向双线性采样，复用到移轴和光晕，避免全屏再读四遍贴图。
	vec3 center = texture(soft, uv).rgb;
	vec2 d1 = soft_px * vec2(1.24, 0.87);
	vec2 d2 = vec2(-d1.x, d1.y);
	vec3 corners = (texture(soft, uv + d1).rgb + texture(soft, uv - d1).rgb
		+ texture(soft, uv + d2).rgb + texture(soft, uv - d2).rgb) * 0.25;
	vec3 b = mix(center, corners, 0.38);
	// 离清楚那条越远越虚；上头（远处的楼顶）虚得慢一点，下头（贴着镜头的马路）虚得快
	float d = uv.y - focus_y;
	float k = smoothstep(focus_band, focus_band + (d < 0.0 ? 0.4 : 0.3), abs(d)) * tilt;
	vec3 c = mix(s, b, k);
	// 暖色光晕更重视外围光线，用软肩收敛高光。
	vec3 bw = mix(center, corners, 0.75);
	vec3 hi_raw = max(bw - vec3(bloom_cut), vec3(0.0));
	float hi_l = dot(hi_raw, vec3(0.299, 0.587, 0.114));
	vec3 halation_tint = vec3(1.06, 0.89, 0.74);
	vec3 hi = mix(hi_raw, vec3(hi_l) * halation_tint, 0.52) * halation_tint;
	c += hi * bloom * 1.95 / (1.0 + hi * 0.45);
	// 调色与暗部轻微通透提亮
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	float sh_open = 1.0 - smoothstep(0.0, 0.36, l);
	c = c * gain + lift * (1.0 - c) + vec3(0.006, 0.006, 0.012) * sh_open;
	// 柔和暗角
	vec2 v = (uv - 0.5) * vec2(1.2, 1.0);
	c *= 1.0 - vignette * 0.88 * smoothstep(0.35, 0.95, length(v));
	// 细腻克制的胶片颗粒：每帧换
	float g = hash_fast(uv * vec2(1931.0, 1087.0) + fract(TIME * 7.13) * 113.0) - 0.5;
	c += g * grain * 0.72 * (1.0 - clamp(l, 0.0, 1.0) * 0.65);
	c = max(c, vec3(0.0)) * (1.0 - fade);
	COLOR = vec4(c, 1.0);
}
