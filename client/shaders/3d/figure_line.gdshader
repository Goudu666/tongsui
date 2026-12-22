shader_type spatial;
// 人的描边：网格往外鼓一圈、只画背面。按屏幕像素定粗细，远近都看得清；背光那边（右下）更粗。
// body = 1 时粗细倍数取 UV2.x；头发、脸给 body = 0，用 scale。
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

#include "res://shaders/3d/ink.gdshaderinc"

uniform vec3 col = vec3(0.078, 0.071, 0.102);
uniform float width = 0.0065;    // 世界里多粗（米）
uniform vec2 px = vec2(1.6, 6.0); // 屏幕上最细、最粗多少像素（1080p）
uniform float body = 0.0;
uniform float scale = 1.0;
uniform vec2 sway = vec2(0.0);

void vertex() {
	float k = body > 0.5 ? UV2.x : scale;
	if (body < 0.5) {
		VERTEX.xz += sway * UV.y * UV.y;
	}
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = normalize(n.xy + vec2(1e-5));
	float grow = length(n.xy);
	float per_m = abs(PROJECTION_MATRIX[1][1]) / clip.w * VIEWPORT_SIZE.y * 0.5 * length(MODEL_MATRIX[0].xyz);
	float unit = VIEWPORT_SIZE.y / 1080.0;
	float w = clamp(width * per_m, px.x * unit, px.y * unit) * k;
	w *= 1.0 + 0.45 * smoothstep(-0.2, 0.8, dot(dir, vec2(0.6, -0.8)));
	clip.xy += dir * grow * w * 2.0 / VIEWPORT_SIZE * clip.w;
	// 往后退一点点，贴着的片不会互相盖出黑块
	clip.z += 0.0 * clip.w;
	POSITION = k > 0.01 ? clip : vec4(0.0, 0.0, -2.0, 1.0);
}

void fragment() {
	ALBEDO = col;
}
