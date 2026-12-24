shader_type spatial;
// 一团火：一片朝着镜头的方片，下宽上尖，往上窜；三层平涂的颜色，边是硬的。at 是哪一团，各烧各的。
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float at = 0.0;
uniform float speed = 1.0;
uniform vec3 deep : source_color = vec3(0.90, 0.22, 0.08);
uniform vec3 body : source_color = vec3(1.0, 0.55, 0.14);
uniform vec3 heart : source_color = vec3(1.0, 0.92, 0.62);

float h2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	// 只绕竖轴转过来朝着镜头
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - c;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x));
	vec3 w = c + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float y = 1.0 - UV.y;
	float t = TIME * speed + at * 7.0;
	float x = (UV.x - 0.5) * 2.0;
	x += (n2(vec2(y * 2.6 - t * 1.9, at * 9.0)) - 0.5) * 1.1 * y;
	float wide = 0.72 * pow(1.0 - y, 0.75) * (0.35 + 0.65 * smoothstep(0.0, 0.22, y + 0.06));
	float tongue = n2(vec2(x * 3.2 + at * 5.0, y * 2.4 - t * 2.6)) * 0.62 + n2(vec2(x * 6.5, y * 5.0 - t * 4.0)) * 0.38;
	float k = wide - abs(x) + (tongue - 0.52) * 0.85 * (0.25 + y);
	if (k < 0.0) {
		discard;
	}
	vec3 c = mix(deep, body, step(0.13, k));
	c = mix(c, heart, step(0.34, k + (0.22 - y) * 0.35));
	ALBEDO = c;
}
