shader_type spatial;
// 街边地铁口往下去的那一截楼梯（docs/METRO3D.md「街上那一头」）。街上的地是整片的，不挖洞：
// 这是贴在地上的一块板，顺着视线往底下算，碰着楼梯、碰着两边的墙各是什么颜色，从哪边看都像真有个洞。
// 板子自己的坐标：x 左右，z 从 0（门口）往负的走；楼梯一直往 -z 下去。
render_mode unshaded, shadows_disabled;

#include "grain.gdshaderinc"

global uniform float g_night;
uniform float wide = 1.75;            // 半宽
uniform float deep = 5.2;             // 板子多长
uniform float fall = 0.52;            // 每走一米下去多少
uniform vec3 wall_a : source_color = vec3(0.59, 0.345, 0.29);
uniform vec3 wall_b : source_color = vec3(0.76, 0.66, 0.565);
uniform vec3 stone : source_color = vec3(0.70, 0.66, 0.62);
uniform vec3 line : source_color = vec3(0.85, 0.21, 0.31);

varying vec3 own;
varying vec3 eye;

void vertex() {
	own = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(own - eye);
	d.y = min(d.y, -0.0005);
	float t_side = (d.x > 0.0 ? wide - own.x : -wide - own.x) / (abs(d.x) < 0.0005 ? 0.0005 : d.x);
	float slope = d.y - fall * d.z;      // 负的才碰得着楼梯
	float t_step = slope < -0.0005 ? (fall * own.z - own.y) / slope : 1e4;
	float t_roof = slope > 0.0005 ? (fall * own.z + 2.9 - own.y) / slope : 1e4;      // 顺着楼梯斜下去的顶：平着看过去碰着的是它
	float t_end = d.z < -0.0005 ? (-9.0 - own.z) / d.z : 1e4;      // 楼梯底下对着的那堵墙
	float t = min(min(t_side, t_step), min(t_roof, t_end));
	vec3 p = own + d * t;
	float down = clamp(-p.y / 6.0, 0.0, 1.0);
	vec3 col;
	vec2 fw = vec2(fwidth(p.z), fwidth(p.y));
	float fine = 1.0 - smoothstep(0.02, 0.06, max(fw.x, fw.y));      // 离远了砖缝、台阶糊成一片均匀的颜色，不闪
	if (t_end <= t) {
		float h = p.y + 9.0 * fall;
		col = mix(vec3(0.93, 0.88, 0.80), line, step(abs(h - 2.3), 0.12));
	} else if (t_roof <= t) {
		float s = fract(-p.z / 1.3);
		col = mix(vec3(0.62, 0.56, 0.66), vec3(1.25, 1.18, 1.02), step(abs(p.x), 1.2) * step(0.42, s) * step(s, 0.56));
	} else if (t_side <= t) {
		vec2 q = vec2(p.z, p.y);
		float row = floor(q.y / 0.085);
		vec2 b = vec2(fract(q.x / 0.32 + 0.5 * mod(row, 2.0)) * 0.32, fract(q.y / 0.085) * 0.085);
		float gap = step(min(min(b.x, 0.32 - b.x), min(b.y, 0.085 - b.y)), 0.006);
		col = mix(wall_a * (0.92 + 0.16 * fract(sin(row * 12.9 + floor(q.x / 0.32 + 0.5 * mod(row, 2.0)) * 78.2) * 43758.5)), wall_b, mix(0.18, gap * 0.8, fine));
		float h = p.y - fall * p.z;      // 离楼梯面多高
		col = mix(col, line, step(abs(h - 0.16), 0.05));
		col = mix(col, vec3(0.78, 0.80, 0.82), step(abs(h - 0.95), 0.035));
		col *= d.x > 0.0 ? 1.0 : 0.80;
	} else {
		float s = -p.z / 0.32;
		float f = fract(s);
		float steps_ = 1.0 - smoothstep(0.10, 0.34, fwidth(s));
		float tread = mix(0.62, step(0.36, f), steps_);
		col = stone * mix(0.66, 1.0, tread) * (0.97 + 0.06 * fract(sin(floor(s) * 91.7) * 4375.5));
		col = mix(col, vec3(0.17, 0.165, 0.2), step(0.36, f) * step(f, 0.46) * steps_);
	}
	// 上头是天光，下头是站里的灯
	vec3 day = mix(vec3(1.0, 0.98, 0.94), vec3(0.32, 0.34, 0.50), g_night);
	vec3 inside = vec3(1.02, 0.96, 0.84);
	col *= mix(day, inside * 0.80, smoothstep(0.04, 0.30, down));
	col = mix(col, vec3(1.0, 0.93, 0.78), smoothstep(0.50, 1.0, down) * 0.6);      // 底下透上来的亮
	ALBEDO = col;
}
