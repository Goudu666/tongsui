shader_type spatial;
// 画架上那张纸（gear3d.gd 的 own_easel）：先出铅笔稿，再一层层上色，pursuit3d.gd 按画了多久喂 prog。
// hand 是手上的功夫（0 生手，1 熟手）：生手线抖、颜色涂出边。subject 换一张画：0 河上一座桥，1 树底下两个人，2 太阳和小房子（孩子、生手画的），3 高手的油画（rank3d.gd 换 work 那张图）
#include "ink.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"
uniform float prog = 0.0;
uniform float hand = 0.5;
uniform int subject = 0;
uniform sampler2D work : source_color, filter_linear_mipmap, repeat_disable;
uniform float dim = 1.0;      // 立着的大画布正对着夕阳，压暗一点才看得见颜色

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// 这一笔从左往右扫到哪了：a 到 b 是画它的那一段
float swept(vec2 q, float a, float b) {
	float k = (prog - a) / (b - a) * 1.35;
	float at = q.x * 0.8 + noise(q * 7.0 + a * 9.0) * 0.45;
	return 1.0 - smoothstep(k - 0.05, k + 0.05, at + 0.05);
}

float line(float d, float w) {
	float e = fwidth(d) + 0.002;
	return 1.0 - smoothstep(w, w + e, abs(d));
}

float fill(float d) {
	float e = fwidth(d) + 0.003;
	return 1.0 - smoothstep(-e, e, d);
}

float person(vec2 q, vec2 at) {
	vec2 p = (q - at) * vec2(1.32, 1.0);
	float head = length(p + vec2(0.0, 0.085)) - 0.030;
	float body = max(abs(p.x) - 0.026 - 0.22 * max(p.y + 0.05, 0.0) * 0.6, abs(p.y - 0.005) - 0.058);
	return min(head, body);
}

void fragment() {
	OWN_DEPTH
	vec2 q = UV;
	float shake = 1.0 - hand;
	q += (vec2(noise(UV * 9.0), noise(UV * 9.0 + 31.0)) - 0.5) * 0.045 * shake;
	vec3 c = PAPER * (0.985 + 0.03 * noise(UV * 90.0));
	vec3 lead = vec3(0.30, 0.28, 0.33);
	float edge = max(abs(UV.x - 0.5), abs(UV.y - 0.5));
	float inside = 1.0 - smoothstep(0.455, 0.465, edge + 0.012 * noise(UV * 14.0));
	float wash = 0.86 + 0.20 * noise(q * vec2(5.0, 9.0) + 3.0);
	if (subject == 0) {
		float deck = q.y - 0.50 - 0.62 * pow(q.x - 0.55, 2.0);
		float arch = length((q - vec2(0.55, 0.69)) * vec2(1.0, 0.92)) - 0.150;
		float bridge = max(max(-deck, q.y - 0.67), -arch);
		float hill = q.y - 0.47 + 0.07 * sin(q.x * 6.0 + 0.6) + 0.02 * sin(q.x * 17.0);
		float sun = length((q - vec2(0.24, 0.23)) * vec2(1.32, 1.0)) - 0.070;
		c = mix(c, mix(vec3(0.96, 0.78, 0.56), vec3(0.56, 0.76, 0.86), clamp(1.0 - q.y * 1.9, 0.0, 1.0)) * wash, swept(q, 0.26, 0.42) * inside);
		c = mix(c, vec3(0.93, 0.42, 0.33), fill(sun) * swept(q, 0.40, 0.44));
		c = mix(c, vec3(0.42, 0.58, 0.52) * wash, fill(-hill) * step(q.y, 0.62) * swept(q, 0.44, 0.56) * inside);
		float ripple = step(0.62, noise(q * vec2(6.0, 42.0)));
		c = mix(c, mix(vec3(0.24, 0.52, 0.62), vec3(0.93, 0.80, 0.62), ripple * 0.55) * wash, step(0.62, q.y) * swept(q, 0.56, 0.72) * inside);
		c = mix(c, vec3(0.80, 0.68, 0.54) * wash, fill(bridge) * swept(q, 0.70, 0.84));
		c = mix(c, vec3(0.42, 0.30, 0.38), fill(max(arch, -(arch + 0.022))) * step(q.y, 0.67) * swept(q, 0.80, 0.90));
		c = mix(c, lead, max(max(line(bridge, 0.004), line(hill, 0.003) * step(q.y, 0.60) * step(0.0, -bridge + 9.0)), line(sun, 0.004)) * 0.75 * swept(q, 0.02, 0.24));
	} else if (subject == 1) {
		float crown = length((q - vec2(0.62, 0.30)) * vec2(1.1, 1.25)) - 0.235 + 0.05 * noise(q * 11.0);
		float trunk = max(abs(q.x - 0.64 - 0.05 * (q.y - 0.5)) - 0.026, max(0.42 - q.y, q.y - 0.77));
		float ground = 0.76 - q.y + 0.015 * sin(q.x * 9.0);
		float boy = person(q, vec2(0.34, 0.70));
		float girl = person(q, vec2(0.45, 0.715));
		c = mix(c, mix(vec3(0.99, 0.86, 0.66), vec3(0.64, 0.82, 0.88), clamp(1.0 - q.y * 1.6, 0.0, 1.0)) * wash, swept(q, 0.26, 0.40) * inside);
		c = mix(c, vec3(0.60, 0.68, 0.42) * wash, fill(ground) * swept(q, 0.40, 0.52) * inside);
		c = mix(c, vec3(0.45, 0.30, 0.26), fill(trunk) * swept(q, 0.50, 0.58));
		c = mix(c, mix(vec3(0.88, 0.50, 0.56), vec3(0.97, 0.74, 0.74), step(0.5, noise(q * 16.0))), fill(crown) * swept(q, 0.56, 0.74));
		c = mix(c, vec3(0.18, 0.54, 0.48), fill(boy) * swept(q, 0.74, 0.82));
		c = mix(c, vec3(0.85, 0.28, 0.37), fill(girl) * swept(q, 0.82, 0.90));
		c = mix(c, lead, max(max(line(crown, 0.004), line(trunk, 0.003)), max(line(boy, 0.003), max(line(girl, 0.003), line(ground, 0.003)))) * 0.75 * swept(q, 0.02, 0.24));
	} else if (subject == 3) {
		// 高手画油画：先拿大笔铺满大块的颜色，再一处一处往细里收。什么时候停下来看，都已经是一张画
		vec2 dab = (vec2(noise(UV * 13.0), noise(UV * 13.0 + 17.0)) - 0.5) * 0.10;
		vec3 block = textureLod(work, UV + dab, 4.6).rgb;
		vec3 rough = textureLod(work, UV + dab * 0.35, 2.6).rgb;
		float done = noise(UV * 4.0 + 5.0) * 0.6 + noise(UV * 11.0) * 0.4;
		float k = 0.58 + prog * 0.62;
		c = mix(block, rough, 1.0 - smoothstep(k + 0.10, k + 0.22, done));
		c = mix(c, texture(work, UV).rgb, 1.0 - smoothstep(k - 0.12, k, done));
		c = pow(c, vec3(1.35));      // 油彩压得住光，不像水彩纸那么亮
	} else {
		vec2 s = (q - vec2(0.80, 0.20)) * vec2(1.32, 1.0);
		float a = atan(s.y, s.x);
		float sun = length(s) - 0.085 - 0.035 * step(0.55, fract(a / 6.2832 * 11.0)) * step(0.10, length(s));
		float wall = max(abs(q.x - 0.34) - 0.150, abs(q.y - 0.62) - 0.150);
		float roof = max(abs(q.x - 0.34) * 0.80 - (q.y - 0.28), q.y - 0.47);
		float door = max(abs(q.x - 0.34) - 0.038, abs(q.y - 0.70) - 0.072);
		float boy = person(q, vec2(0.62, 0.70));
		float girl = person(q, vec2(0.75, 0.71));
		float grass = 0.78 - q.y - 0.03 * abs(fract(q.x * 13.0) - 0.5);
		c = mix(c, vec3(0.45, 0.72, 0.36), fill(grass) * swept(q, 0.30, 0.44) * inside * step(0.25, noise(q * vec2(40.0, 9.0))));
		c = mix(c, vec3(0.98, 0.76, 0.24), fill(sun) * swept(q, 0.42, 0.50));
		c = mix(c, vec3(0.86, 0.36, 0.30), fill(roof) * swept(q, 0.50, 0.62) * step(0.22, noise(q * vec2(9.0, 40.0))));
		c = mix(c, vec3(0.55, 0.40, 0.30), fill(door) * swept(q, 0.62, 0.68));
		c = mix(c, vec3(0.18, 0.54, 0.48), fill(boy) * swept(q, 0.70, 0.80));
		c = mix(c, vec3(0.85, 0.28, 0.37), fill(girl) * swept(q, 0.80, 0.90));
		c = mix(c, lead, max(max(line(sun, 0.005), max(line(wall, 0.005), line(roof, 0.005))), max(line(door, 0.004), max(line(boy, 0.004), line(girl, 0.004)))) * 0.85 * swept(q, 0.02, 0.26));
	}
	ALBEDO = c * vec3(0.86, 0.85, 0.84) * dim;   // 白纸在大太阳底下别曝成一块
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// 一张纸，半透着光：侧过去也不全黑
		DIFFUSE_LIGHT += lc * mix(0.45, 1.0, ink_step(0.05, dot(NORMAL, LIGHT))) * mix(0.35, 1.0, smoothstep(0.42, 0.58, ATTENUATION));
	} else {
		vec3 c = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, c * 0.9 * smoothstep(0.15, 0.25, ATTENUATION));
	}
}
