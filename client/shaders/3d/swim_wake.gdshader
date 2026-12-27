shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// 游泳的人身边那一片水面：贴着身子的白沫、一圈圈往外的波纹、身后拖着的两道、手脚拍起来的水花，还有水底下那团人影（wake3d.gd）。
// 全是硬边的条子，和水面（river_water）一个画法。

global uniform float g_night;
uniform float going = 0.0;        // 0 踩着水，1 游开了
uniform float pace = 0.0;         // 一秒几米
uniform float along = 0.0;        // 游过去多少米：白沫跟着往后退
uniform float half_len = 0.8;     // 身子半截多长
uniform vec4 spots[8];            // 水花：xy 在哪（y 往人前头），z 过了几秒，w 多大
uniform vec3 foam_col : source_color = vec3(0.95, 0.985, 1.0);
uniform vec3 deep_col : source_color = vec3(0.05, 0.20, 0.30);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(3.2, 4.4);      // y 往人前头
	float aa = max(fwidth(p.y), 0.004);
	float t = TIME;
	float wob = noise(p * 5.0 + vec2(t * 0.8, along * 5.0)) - 0.5;
	// 身子：竖着是一小圆，趴着是一长条
	vec2 half_size = mix(vec2(0.26, 0.24), vec2(0.27, half_len), going);
	vec2 c = p - vec2(0.0, mix(0.0, -0.10, going));
	vec2 q = abs(c) - (half_size - 0.20);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.20;
	float foam = 0.0;
	// 贴着身子一圈白沫
	float rim = d + wob * 0.16;
	// 游开了只有肩膀前头那一段是连着的，越往后越碎，不然像拿粉笔描了一圈
	float whole = mix(1.0, smoothstep(-half_len * 0.55, half_len * 0.75, p.y), going);
	float torn = step(0.62 - whole * 0.62, noise(p * vec2(4.0, 3.2) + vec2(t * 0.6, along * 3.2)));
	float thick = mix(0.018, 0.045, whole);
	foam = max(foam, (smoothstep(-thick - aa, -thick, rim) - smoothstep(thick, thick + aa, rim)) * torn * mix(0.75, 0.9, going));
	// 踩水：一圈一圈往外
	for (int i = 0; i < 2; i++) {
		float a = fract(t * 0.42 + float(i) * 0.5);
		float r = 0.16 + a * 0.95;
		float ring = abs(d + wob * 0.05 - r);
		float w = 0.022 * (1.0 - a);
		foam = max(foam, (1.0 - smoothstep(w, w + aa, ring)) * (1.0 - a) * 0.75 * (1.0 - going) * step(0.36, noise(vec2(atan(p.y, p.x) * 2.0, float(i) * 7.0 + floor(t * 0.42 + float(i) * 0.5)))));
	}
	// 游开了：两道往后张开的浪，当中一溜碎沫
	float back = -(p.y - half_len * 0.55);
	if (back > 0.0) {
		float arm = abs(abs(p.x) - (0.20 + back * 0.30) + wob * 0.10);
		float w2 = 0.030 * (1.0 - back / 3.4);
		foam = max(foam, (1.0 - smoothstep(w2, w2 + aa, arm)) * going * (1.0 - smoothstep(1.6, 2.7, back)) * clamp(pace * 1.2, 0.0, 0.85));
		float bits = noise(vec2(p.x * 7.0, (p.y + along) * 4.0));
		float lane = (1.0 - smoothstep(0.05, 0.30, abs(p.x))) * step(half_len * 1.15, back);
		foam = max(foam, step(0.66, bits) * lane * going * (1.0 - smoothstep(1.4, 2.6, back)) * 0.8);
	}
	// 拍起来的水花：一团白，散成一圈
	for (int i = 0; i < 8; i++) {
		vec4 s = spots[i];
		if (s.w <= 0.0 || s.z > 1.1) {
			continue;
		}
		vec2 e = p - s.xy;
		float r = length(e) + (noise(e * 9.0 + float(i) * 3.0) - 0.5) * 0.16;
		float big = 0.10 + s.w * 0.62;
		float a = s.z / 1.1;
		float blob = (1.0 - smoothstep(big * (0.55 + 0.5 * a), big * (0.55 + 0.5 * a) + aa, r)) * step(a * 1.35, noise(e * 14.0 + float(i)) + 0.18);
		float ring = 1.0 - smoothstep(0.024 * (1.0 - a), 0.024 * (1.0 - a) + aa, abs(r - big * (0.7 + 1.3 * a)));
		foam = max(foam, max(blob * (1.0 - a * 0.6), ring * (1.0 - a) * 0.8));
	}
	// 水底下的人影
	vec2 sh = mix(vec2(0.34, 0.30), vec2(0.36, half_len * 1.15), going);
	float shade = (1.0 - smoothstep(0.55, 1.25, length(c / sh) + wob * 0.5)) * 0.42;
	float fade = 1.0 - smoothstep(0.80, 1.0, max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0);
	vec3 white = mix(foam_col, foam_col * vec3(0.40, 0.46, 0.66), g_night);
	foam *= fade;
	float al = max(foam, shade * fade);
	ALBEDO = mix(deep_col, white, al > 0.0 ? foam / max(foam + shade * (1.0 - foam), 0.001) : 0.0);
	ALPHA = clamp(al, 0.0, 1.0);
}
