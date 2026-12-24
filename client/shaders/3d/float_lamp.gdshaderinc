// 漂在水上的河灯怎么走（shore3d.gd 的 float_lamps，一个 MultiMesh）：顺着水慢慢往右，走到头从左边再来；一起一伏。
// 自定义数据：x 颜色挑哪个，y 走多快，z 相位，w 天多黑才点（越黑亮得越多）。mirror = 1 是水底下倒着的那份。
uniform float x0 = -30.0;
uniform float wide = 90.0;
uniform float lit = 0.0;          // 天黑几成
uniform float level = -0.62;      // 水面多高
uniform float mirror = 0.0;
varying vec3 tint;
varying float hot;
varying float on;

vec3 float_at(vec3 v, vec4 k, mat4 m, float t) {
	vec3 at = m[3].xyz;
	float x = x0 + mod(at.x - x0 + t * (0.05 + k.y * 0.10), wide);
	float turn = k.z * 6.28 + sin(t * 0.3 + k.z * 17.0) * 0.4;
	v *= length(m[1].xyz) * step(k.w, 0.10 + lit);
	v.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * v.xz;
	v.y += sin(t * 0.9 + k.z * 40.0) * 0.018;
	return vec3(x + v.x, level + (mirror > 0.5 ? -v.y : v.y), at.z + sin(t * 0.2 + k.z * 30.0) * 0.12 + v.z);
}

vec3 lamp_tint(float k) {
	return k < 0.45 ? vec3(1.0, 0.56, 0.42) : (k < 0.75 ? vec3(1.0, 0.72, 0.36) : (k < 0.9 ? vec3(1.0, 0.50, 0.58) : vec3(0.98, 0.90, 0.70)));
}
