shader_type spatial;
render_mode cull_back;
// 眼球。UV 是从球心看出去的方向（正前是 0,0），NORMAL 是眼轴、TANGENT 是眼的右向，所以转眼珠时虹膜跟着走。
// 虹膜在角膜后头三毫米：视线进角膜要折一下（折射率 1.376），侧看时虹膜会往里沉。
#include "ink.gdshaderinc"
#include "backlight.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform vec3 iris_a = vec3(0.10, 0.05, 0.03);  // 外圈
uniform vec3 iris_b = vec3(0.42, 0.24, 0.13);  // 瞳孔边
uniform float iris_r = 0.445;
uniform float pupil : hint_range(0.2, 0.8) = 0.34;
uniform float tear : hint_range(0.0, 1.0) = 0.0;
uniform float lid = 0.0;                        // 上睑盖下来多少，影子跟着往下
global uniform float g_night;

varying vec3 ax;
varying vec3 rt;
varying vec3 nn;
varying float wet;

float h1(float n) { return fract(sin(n * 91.7) * 4375.5); }
float vn(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h1(i), h1(i + 1.0), f); }

void vertex() {
	ax = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	rt = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
}

void fragment() {
	OWN_DEPTH
	vec3 F = normalize(ax), X = normalize(rt - F * dot(rt, F)), Y = cross(F, X);
	vec2 d = UV;
	float u = 0.445 / iris_r;                    // 眼球越大，同样的毫米数在 UV 里越小
	vec2 e = d * u;
	float z = sqrt(max(0.0, 1.0 - dot(d, d)));
	vec3 N = normalize(X * d.x + Y * d.y + F * z);
	// 角膜的面比眼白鼓
	float r = length(d);
	float cor = 1.0 - smoothstep(iris_r * 0.85, iris_r * 1.15, r);
	vec3 Nc = normalize(X * e.x * 1.2 + Y * e.y * 1.2 + F * max(z, 0.2));
	nn = normalize(mix(N, Nc, cor));
	NORMAL = nn;
	// 折射到虹膜平面
	vec3 R = refract(-VIEW, nn, 1.0 / 1.376);
	float depth = 0.13 / u * cor * (1.0 - smoothstep(0.0, iris_r, r) * 0.6);
	float rz = max(0.35, -dot(R, F));
	vec2 q = d + vec2(dot(R, X), dot(R, Y)) / rz * depth;
	float ir = length(q) / iris_r;
	float an = atan(q.y, q.x);
	float px = fwidth(ir) + 0.012;
	// 眼白：不是纯白，往两头偏粉，上头压着睑影
	vec3 white = mix(vec3(0.86, 0.83, 0.82), vec3(0.86, 0.68, 0.63), smoothstep(0.55, 0.98, abs(e.x)));
	// 虹膜：放射纤维、瞳孔领、角膜缘的深环
	float fib = vn(an * 14.0 + 40.0) * 0.5 + vn(an * 31.0 + 90.0 + ir * 2.0) * 0.5;
	vec3 iris = mix(iris_b, iris_a, smoothstep(pupil, 0.98, ir + (fib - 0.5) * 0.22));
	iris *= 0.78 + 0.5 * fib;
	iris += iris_b * 0.35 * (1.0 - smoothstep(0.02, 0.10, abs(ir - pupil - 0.12)));
	// 焦散：光从上左来，对面那半亮
	iris *= 1.0 + 1.25 * smoothstep(-0.1, 0.9, dot(normalize(q + 1e-4), normalize(vec2(0.45, -0.9)))) * smoothstep(pupil, 0.8, ir);
	iris *= mix(1.0, 0.25, smoothstep(0.78, 1.0, ir));
	iris = mix(vec3(0.012, 0.010, 0.012), iris, smoothstep(pupil - px, pupil + px, ir));
	vec3 col = mix(iris, white, smoothstep(1.0 - px * 2.0, 1.0 + px * 2.0 + 0.05, ir));
	// 上睑和睫毛投下来的影
	float sh = smoothstep(0.02 - lid, 0.42 - lid, e.y);
	col *= mix(vec3(1.0), vec3(0.50, 0.42, 0.44), sh * 0.85);
	col *= mix(vec3(1.0), vec3(0.72, 0.60, 0.58), (1.0 - smoothstep(-0.50, -0.30, e.y)) * 0.6);
	ALBEDO = skin_night(col, g_night * 0.5);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	wet = cor;
	// 湿面反出来的天光和一扇窗：上左一块大的，下右一点小的
	vec3 rf = reflect(-VIEW, nn);
	vec2 k = rf.xy;
	// 眼神光：真按反射算，头一偏就没了，人立刻像死鱼眼。影棚里是跟着脸挪灯，这里让那扇窗始终挂在黑眼珠的左上角
	vec3 off = X * d.x + Y * d.y;
	vec2 c = off.xy / iris_r;
	float win = (1.0 - smoothstep(0.14, 0.19, pow(pow(abs(c.x + 0.30), 3.0) + pow(abs(c.y - 0.34) * 0.85, 3.0), 0.3333))) * cor;
	float dot2 = (1.0 - smoothstep(0.05, 0.09, length(k - vec2(0.26, -0.30)))) * cor;
	float fr = pow(1.0 - clamp(dot(nn, VIEW), 0.0, 1.0), 4.0);
	// 站远了那扇窗会把整只黑眼珠糊成灰的：越远收得越小，黑眼珠也再压深一点，隔着街也看得出在看哪儿
	float away = smoothstep(0.02, 0.12, max(fwidth(UV.x), fwidth(UV.y)));
	ALBEDO *= mix(1.0, mix(0.35, 1.25, smoothstep(0.9, 1.1, ir)), away);
	EMISSION = own_glow(vec3(1.0, 0.98, 0.95) * (win * 0.85 + dot2 * 0.22) * (1.0 - 0.8 * away) * (1.0 - 0.45 * g_night) + vec3(0.30, 0.33, 0.38) * fr * 0.5 + col * 0.05);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float back = backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz);
	vec3 key = LIGHT_IS_DIRECTIONAL ? LIGHT_COLOR / PI * (1.0 - back) : skin_lamp(LIGHT_COLOR / PI);
	DIFFUSE_LIGHT += key * smoothstep(-0.35, 0.85, nl) * mix(0.55, 1.0, ATTENUATION);
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	SPECULAR_LIGHT += key * (smoothstep(0.9965, 0.9985, nh) * 1.2 + pow(nh, 90.0) * 0.16) * ATTENUATION;
}
