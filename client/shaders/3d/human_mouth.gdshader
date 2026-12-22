shader_type spatial;
render_mode cull_back, unshaded, shadows_disabled;
// 嘴里：腔子和牙。光照不进来，越往里越黑，所以不打光，只按「朝不朝外」压暗。
// push：整块沿视线往后让几毫米——嘴角那点腔壁本来会从脸颊里戳出来，还会挡住侧面的牙。

uniform vec3 tone = vec3(0.36, 0.13, 0.14);
uniform float push = 0.0;
uniform float deep : hint_range(0.0, 1.0) = 0.6;   // 侧着的面压暗多少

void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v += normalize(v) * push;
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = tone * mix(1.0 - deep, 1.0, face * face);
}
