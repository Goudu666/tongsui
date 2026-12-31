shader_type spatial;
render_mode cull_back, unshaded, shadows_disabled;
#include "res://shaders/3d/own_depth.gdshaderinc"
// 嘴里：腔子和牙。光照不进来，越往里越黑，所以不打光，只按「朝不朝外」压暗。
// push：整块沿视线往后让几毫米——嘴角那点腔壁本来会从脸颊里戳出来，还会挡住侧面的牙。

uniform vec3 tone = vec3(0.36, 0.13, 0.14);
uniform float push = 0.0;
uniform float deep : hint_range(0.0, 1.0) = 0.6;   // 侧着的面压暗多少
uniform bool teeth = false;                        // 牙：UV2 = (第几颗，正中是 0，往两边数；0 牙尖 ~ 1 牙根)，整数处是牙缝

void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v += normalize(v) * push;
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}

void fragment() {
	OWN_DEPTH
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = tone * mix(1.0 - deep, 1.0, face * face);
	if (teeth) {
		float seam = abs(fract(UV2.x + 0.5) - 0.5);     // 离最近的牙缝多远（一颗牙宽 1）
		// 牙缝不是一道黑线：牙挨着牙，只有靠牙尖那一小截张开个小口才暗，往上就是两颗牙各自圆过去的一点影
		float gap = mix(0.84, 0.96, smoothstep(0.05, 0.40, UV2.y));
		ALBEDO *= mix(vec3(gap, gap * 0.94, gap * 0.90), vec3(1.0), smoothstep(0.0, 0.10, seam));
		ALBEDO *= 0.95 + 0.05 * smoothstep(0.0, 0.40, seam);
		ALBEDO *= mix(vec3(0.90, 0.80, 0.74), vec3(1.0), 1.0 - smoothstep(0.55, 1.0, UV2.y));
		// 门牙亮，过了犬齿就没进嘴里的暗红里去（不是发灰）
		ALBEDO = mix(ALBEDO, vec3(0.16, 0.06, 0.06), 0.92 * smoothstep(1.6, 4.4, abs(UV2.x)));
	}
}
