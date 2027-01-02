// 人的描边：网格往外鼓一圈、只画背面。按屏幕像素定粗细，远近都看得清；背光那边（右下）更粗。
// body = 1 时粗细倍数取 UV2.x；头发、脸给 body = 0，用 scale。
#include "res://shaders/3d/ink.gdshaderinc"
#include "res://shaders/3d/hem.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform vec3 col = vec3(0.078, 0.071, 0.102);
uniform float width = 0.0065;    // 世界里多粗（米）
uniform vec2 px = vec2(1.6, 6.0); // 屏幕上最细、最粗多少像素（1080p）
uniform float body = 0.0;
uniform float scale = 1.0;
uniform vec2 sway = vec2(0.0);
uniform float hem = 0.0;         // 1 是会晃的布（COLOR 的写法见 cloth.gdshader）
uniform float face = 0.0;        // 1 是脸：正对镜头时鼻子周围不描（鼻子只画一笔，见 figure_face）
uniform float cut = 0.0;         // 1 是日漫脸：UV2.y 是不描的地方（下巴和脖子的夹角，线会从皮肤里戳出来）
// 剪纸白边（只给两位主角）：墨线外头再套一圈纸色，整个推到人身后 back 米，暗处也不会糊进背景
uniform float rim = 0.0;         // 纸边多宽（1080p 像素），0 是普通墨线
uniform float back = 0.35;
uniform float sink = 0.0;        // 墨线往后让几米：脖子接缝那种两块皮挨着的地方，线不会从前面那块里戳出一串黑点

void vertex() {
	float k = body > 0.5 ? UV2.x : scale;
	if (body < 0.5) {
		VERTEX.xz += sway * UV.y * UV.y;
	}
	if (hem > 0.5) {
		VERTEX += hem_off(int(COLOR.r * 16.0), COLOR.b, VERTEX, NORMAL);
		leg_push(int(COLOR.r * 16.0), COLOR.b, VERTEX);
		lap_drape(int(COLOR.r * 16.0), COLOR.b, VERTEX, NORMAL);
		lap_ground(int(COLOR.r * 16.0), COLOR.b, VERTEX);
		k *= COLOR.a; // 扣子细一半，贴在布上的袋盖、鞋带不描
	}
	float front = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz).z;
	k *= 1.0 - face * smoothstep(0.79, 0.84, UV2.x) * smoothstep(0.45, 0.70, front);
	k *= 1.0 - cut * UV2.y;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = normalize(n.xy + vec2(1e-5));
	float grow = length(n.xy);
	float per_m = abs(PROJECTION_MATRIX[1][1]) / clip.w * VIEWPORT_SIZE.y * 0.5 * length(MODEL_MATRIX[0].xyz);
	float unit = VIEWPORT_SIZE.y / 1080.0;
	float w = clamp(width * per_m, px.x * unit, px.y * unit) * k;
	w *= 1.0 + 0.45 * smoothstep(-0.2, 0.8, dot(dir, vec2(0.6, -0.8)));
	if (rim > 0.0) {
		k = max(k, 0.5);
		w = clamp(width * per_m, px.x * unit, px.y * unit) + rim * unit;
		grow = 1.0;
		vec4 far = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) - vec4(0.0, 0.0, back, 0.0));
		clip.z = far.z / far.w * clip.w;
	}
	// 布也往后让一点：翻起来看得见里子的地方（抬手的袖窿、掀起的下摆），墨线那层和布一样深，会整片盖成黑的
	// 坐着、蹲着，裙褶一层压一层搭在腿上，要让得更多
	float deep = max(sink, hem > 0.5 ? (int(COLOR.r * 16.0) == 3 ? mix(0.010, 0.045, max(lap.x, lap.y)) : 0.010) : 0.0);
	if (deep > 0.0 && rim <= 0.0) {
		vec4 far = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) - vec4(0.0, 0.0, deep, 0.0));
		clip.z = far.z / far.w * clip.w;
	}
	clip.xy += dir * grow * w * 2.0 / VIEWPORT_SIZE * clip.w;
	// 描边不进影子图，不然人身上会多一层碎影
	if (IN_SHADOW_PASS) {
		VERTEX = vec3(0.0);
	}
	// 不描的点扔到画面外；脸上只有鼻子那几个点不描，扔出去会把相邻的三角朝画面中间扯成一团黑，所以留在原地、粗细为零
	bool gone = IN_SHADOW_PASS || (k <= 0.01 && face < 0.5 && cut < 0.5);
	POSITION = gone ? vec4(0.0, 0.0, -2.0, 1.0) : clip;
}

void fragment() {
	OWN_DEPTH
	if (cut > 0.5 && rim <= 0.0 && UV2.y > 0.9) {
		discard; // 粗细收到零，这层壳还在，从领口斜着看进去是一片深色
	}
	ALBEDO = col;
#ifdef LATE
	ALPHA = 1.0;
#endif
}
