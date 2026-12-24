shader_type spatial;
// 晾衣绳上的布（标题页楼顶）：上沿夹在绳上不动，越往下被风吹得越鼓、越飘；一阵一阵的风。
// 光和场景一套（set_light：两块、硬边）；布薄，太阳在哪面照两面都亮，褶子的凹处落在影里。
render_mode cull_disabled, specular_disabled;
#include "set_light.gdshaderinc"

uniform vec3 col : source_color = vec3(0.95, 0.93, 0.89);
uniform int pattern = 0;      // 0 素色 1 横条（毛巾） 2 红底大花（被面）
uniform float height = 1.4;   // 布多长（米）：上沿在 +height/2
uniform float gust = 1.0;     // 吹得多厉害
uniform float seed = 0.0;

varying float hang;
varying float fold;
varying vec2 uv2;

void vertex() {
	hang = clamp((height * 0.5 - VERTEX.y) / height, 0.0, 1.0);
	float t = TIME * 1.6 + seed;
	// 一阵一阵：慢的包络乘快的波
	float g = 0.55 + 0.45 * sin(t * 0.37 + seed * 2.0) * sin(t * 0.23 + 1.3);
	float w = sin(t * 2.1 - VERTEX.x * 3.2 + hang * 2.4) * 0.6 + sin(t * 3.7 + VERTEX.x * 5.1 - hang * 3.0) * 0.25;
	float bulge = (0.22 + 0.16 * w) * g * gust;
	VERTEX.z += bulge * pow(hang, 1.2);
	// 下摆被风掀起来一点、往一边扯
	VERTEX.y += bulge * pow(hang, 2.0) * 0.35;
	VERTEX.x += sin(t * 1.3 + hang * 2.0) * 0.04 * hang * gust;
	fold = w;
	uv2 = vec2(VERTEX.x, VERTEX.y);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 c = col;
	if (pattern == 1) {
		float s = step(0.5, fract(uv2.y * 6.0));
		c = mix(col, vec3(0.93, 0.92, 0.88), s);
	} else if (pattern == 2) {
		// 红底大花被面：一朵朵粉白的花、绿叶
		vec2 p = uv2 * 3.2;
		vec2 cell = floor(p);
		vec2 f = fract(p) - 0.5 + (vec2(hash(cell), hash(cell + 3.1)) - 0.5) * 0.4;
		float d = length(f);
		float petal = (1.0 - smoothstep(0.26, 0.32, d + 0.06 * sin(atan(f.y, f.x) * 5.0)));
		float leaf = (1.0 - smoothstep(0.06, 0.12, abs(d - 0.36))) * step(0.5, hash(cell + 7.0));
		c = mix(c, vec3(0.32, 0.55, 0.38), leaf * 0.9);
		c = mix(c, vec3(0.98, 0.78, 0.74), petal);
		c = mix(c, vec3(0.98, 0.86, 0.4), (1.0 - smoothstep(0.03, 0.08, d)) * petal);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}

void light() {
	float px = 5.0 * VIEWPORT_SIZE.y / 1080.0;
	if (LIGHT_IS_DIRECTIONAL) {
		// 透光：正反面都算照着；风鼓起来的褶子背后留一条影
		float lit = shadow_edge(ATTENUATION, FRAGCOORD.xy, px) * ink_step(-0.28, fold);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit;
	} else {
		DIFFUSE_LIGHT += lamp_lit(LIGHT_COLOR / PI, abs(dot(NORMAL, LIGHT)), ATTENUATION, FRAGCOORD.xy, px, 0.0);
	}
}
