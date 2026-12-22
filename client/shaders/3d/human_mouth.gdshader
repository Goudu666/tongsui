shader_type spatial;
render_mode cull_back, unshaded, shadows_disabled;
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
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = tone * mix(1.0 - deep, 1.0, face * face);
	if (teeth) {
		float seam = abs(fract(UV2.x + 0.5) - 0.5);     // 离最近的牙缝多远（一颗牙宽 1）
		ALBEDO *= mix(vec3(0.91, 0.86, 0.84), vec3(1.0), smoothstep(0.0, 0.09, seam))  /* 牙缝只留一点意思，太清楚了像钢琴键 */;
		ALBEDO *= mix(vec3(0.84, 0.72, 0.68), vec3(1.0), 1.0 - smoothstep(0.55, 1.0, UV2.y));
		// 门牙亮，过了犬齿就没进嘴里的黑里去
		ALBEDO *= mix(1.0, 0.12, smoothstep(1.4, 3.8, abs(UV2.x)));
	}
}
