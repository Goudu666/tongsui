shader_type canvas_item;
render_mode blend_add, unshaded;
// 投胎「推门」（ui/birth_gate.gd）：门缝、门洞里往外射的光。每扇门一份：门洞在屏幕上的框（像素）、颜色、多亮、开了几成。
// 光是一道道的，硬边，慢慢转；框里头是一片亮，框外头越远越淡。
uniform vec2 px = vec2(1920.0, 1080.0);
uniform vec4 box_a = vec4(0.0);      // 中心 xy，半宽半高
uniform vec4 box_b = vec4(0.0);
uniform vec3 col_a : source_color = vec3(1.0);
uniform vec3 col_b : source_color = vec3(1.0);
uniform vec2 power = vec2(0.0);      // 射多远多亮
uniform vec2 gap = vec2(0.0);        // 开了几成：没开的时候光只从中间那条缝和底下出来
uniform float flash = 0.0;           // 整屏泛一下
uniform vec3 flash_col : source_color = vec3(1.0);
uniform float t = 0.0;

float h1(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(h1(i), h1(i + 1.0), f * f * (3.0 - 2.0 * f));
}

vec3 door(vec2 p, vec4 box, vec3 col, float k, float open, float seed) {
	if (k <= 0.004) return vec3(0.0);
	vec2 q = p - box.xy;
	float half_w = mix(box.z * 0.02, box.z, clamp(open, 0.0, 1.0));
	// 离那条缝（或者门洞）多远
	vec2 d2 = vec2(max(abs(q.x) - half_w, 0.0), max(abs(q.y) - box.w, 0.0));
	float d = length(d2) / box.w;
	// 光心在门洞中间偏上：射线从那儿散开
	vec2 dir = q - vec2(0.0, -box.w * 0.15);
	float ang = atan(dir.y, dir.x);
	float r = n1(ang * 7.0 + seed + t * 0.22) * 0.55 + n1(ang * 17.0 - seed * 2.0 - t * 0.37) * 0.45;
	float beam = smoothstep(0.46, 0.60, r) * 0.75 + 0.25;
	float reach = 0.35 + 1.9 * k;
	float fall = exp(-d * 2.6 / reach);
	float core = exp(-d * 13.0);
	// 门开了，门洞里头站着人：别拿光把人糊没了
	float in_box = (1.0 - step(box.z, abs(q.x))) * (1.0 - step(box.w, abs(q.y)));
	float clear = 1.0 - in_box * smoothstep(0.25, 0.7, open) * 0.84;
	return col * (beam * fall * 0.62 + core * 0.7) * k * clear;
}

void fragment() {
	vec2 p = UV * px;
	vec3 c = door(p, box_a, col_a, power.x, gap.x, 3.1) + door(p, box_b, col_b, power.y, gap.y, 11.7);
	c += flash_col * flash;
	COLOR = vec4(c, 1.0);
}
