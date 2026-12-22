shader_type canvas_item;
// 实时 3D 的成片：只做三件事——人身后老远的地方稍稍虚一点、四角压一点墨、纸的一丝颗粒。
// 不调色、不发光：颜色是场景里写进去的那几个，纸要是纸，墨要是墨（docs/ART_DIRECTION.md 第 5 节）。
// sharp 原画，soft 四分之一大小糊过的那张；focus_y 人站的那条线在屏幕上的高度（0 顶 1 底）
#include "../3d/ink.gdshaderinc"
uniform sampler2D sharp : filter_linear;
uniform sampler2D soft : filter_linear;
uniform vec2 soft_px = vec2(0.0021, 0.0037);
uniform float focus_y = 0.6;
uniform float focus_band = 0.34;   // 清楚的那条有多宽（半宽）
uniform float tilt = 0.0;          // 移轴强弱（0 关）
uniform float corner = 0.0;        // 四角的墨（网点），平时关着，要紧的镜头再开
uniform float halo = 0.0;          // 夜里灯边上的一圈光
uniform float grain = 0.010;
uniform float fade = 0.0;          // 换图时压黑一下
uniform float dot_px = 5.0;

float hash_fast(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec3 c = texture(sharp, uv).rgb;
	if (tilt > 0.0 || halo > 0.0) {
		vec3 b = texture(soft, uv).rgb;
		float d = uv.y - focus_y;
		c = mix(c, b, smoothstep(focus_band, focus_band + 0.35, abs(d)) * tilt);
		vec3 hi = max(b - vec3(0.62), vec3(0.0));
		c = max(c, c + hi * halo * vec3(1.0, 0.78, 0.42));
	}
	vec2 v = abs(uv - 0.5) * 2.0;
	float t = smoothstep(1.28, 1.95, v.x + v.y) * corner;
	c = mix(c, INK, ink_dots(FRAGCOORD.xy, dot_px * 1.4, t) * 0.9);
	c += (hash_fast(floor(FRAGCOORD.xy) + 0.5) - 0.5) * grain;
	COLOR = vec4(clamp(c, 0.0, 1.0) * (1.0 - fade), 1.0);
}
