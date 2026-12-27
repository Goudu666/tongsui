shader_type canvas_item;
render_mode blend_disabled, unshaded;
// 照片的成品（scripts/pursuit/paint_art.gd）：彩色胶卷、暗房里放的黑白、照相馆里坐着照的。
// 手生的毛病都是真相机上有的：端歪了、按的时候手动了、后盖漏了光、手指头挡着镜头。fault 是这一张犯哪样，skill 高了就没有。

uniform sampler2D src_tex : filter_linear, repeat_disable;
uniform int medium = 6;            // 6 彩色 7 黑白 8 照相馆
uniform float skill = 0.5;
uniform float seed = 0.0;
uniform float aspect = 1.5;
uniform vec2 px;
uniform int fault = 0;             // 0 端歪了 1 手动了 2 漏光 3 手指头 4 没对准，虚的
uniform int wound = 0;             // 1 补好的老照片（折过） 2 撕开过又对上
uniform vec3 paper : source_color = vec3(0.985, 0.978, 0.955);

const float EDGE = 0.032;          // 照片四周那道白边

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// 底片曲线：暗处抬起来一点，亮处慢慢收
vec3 curve(vec3 c, float punch) {
	vec3 s = c * c * (3.0 - 2.0 * c);
	return mix(c, s, punch) * 0.93 + 0.045;
}

vec3 take(vec2 uv, float bad) {
	vec3 c = textureLod(src_tex, uv, 0.0).rgb;
	if (fault == 1) {              // 按下去那一下手往一边带
		vec2 go = vec2(0.030, 0.008 * (hash(vec2(3.0)) - 0.5) * 2.0) * bad;
		vec3 sum = vec3(0.0);
		for (int i = 0; i < 9; i++) sum += textureLod(src_tex, uv + go * (float(i) / 8.0 - 0.5), 0.0).rgb;
		c = sum / 9.0;
	} else if (fault == 4) {       // 焦没对上
		vec3 sum = c;
		for (int i = 0; i < 16; i++) {
			float a = float(i) * 2.399963;
			float r = sqrt((float(i) + 0.5) / 16.0) * 9.0 * bad;
			sum += textureLod(src_tex, uv + vec2(cos(a), sin(a)) * r * px, 0.0).rgb;
		}
		c = sum / 17.0;
	}
	return c;
}

void fragment() {
	float clumsy = 1.0 - skill;
	float bad = smoothstep(0.30, 0.85, clumsy);
	vec2 q = UV * vec2(aspect, 1.0);
	vec2 mid = UV - 0.5;
	// 歪：转一点，再放大一点，角上不露白
	float tilt = (hash(vec2(9.0)) > 0.5 ? 1.0 : -1.0) * (fault == 0 ? 0.13 * bad : 0.02 * clumsy);
	vec2 m = mid * vec2(aspect, 1.0);
	m = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * m / (1.0 + abs(tilt) * 1.7);
	vec2 uv = m / vec2(aspect, 1.0) + 0.5;
	vec2 tear = vec2(0.0);
	float crack = 0.0;
	if (wound == 2) {              // 撕口：两半对回去，差着一丝
		float line = 0.52 + (noise(vec2(q.y * 9.0, 4.0)) - 0.5) * 0.10 + (noise(vec2(q.y * 60.0, 8.0)) - 0.5) * 0.014 + mid.y * 0.12;
		float far = UV.x - line;
		tear = far > 0.0 ? vec2(0.004, 0.007) : vec2(0.0);
		crack = 1.0 - smoothstep(0.0012, 0.0055, abs(far));
	}
	vec3 c = take(uv + tear, bad);
	float l = lum(c);

	// 亮的地方往外洇一圈
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.399963;
		vec3 b = textureLod(src_tex, uv + vec2(cos(a), sin(a)) * px * (5.0 + float(i) * 2.4), 0.0).rgb;
		glow += max(b - 0.74, 0.0);
	}
	glow /= 12.0;

	vec3 res;
	if (medium == 7) {
		float g = dot(c, vec3(0.38, 0.52, 0.10));       // 镜头前头加了块黄滤镜，天压得住
		g = mix(g, g * g * (3.0 - 2.0 * g), mix(0.30, 0.85, skill));
		g = g * 0.92 + 0.05 + lum(glow) * 0.8;
		res = mix(vec3(0.085, 0.08, 0.085), vec3(0.975, 0.965, 0.935), clamp(g, 0.0, 1.0));
	} else {
		vec3 k = clamp(l + (c - l) * (medium == 8 ? 0.98 : 1.08), 0.0, 1.0);
		k = curve(k, mix(0.10, 0.55, skill));
		k += glow * vec3(0.95, 0.52, 0.30);             // 胶片背面反回来的一圈红
		k *= mix(vec3(0.95, 1.01, 1.035), vec3(1.02, 1.0, 0.965), smoothstep(0.12, 0.72, l));    // 暗处发青，亮处发黄
		res = k;
	}

	// 颗粒：中间调最看得见
	float grain = noise(q * 420.0) + noise(q * 790.0 + 31.0) - 1.0;
	res += grain * (medium == 7 ? 0.095 : 0.050) * (0.35 + 1.3 * l * (1.0 - l) * 2.0);
	// 四角暗下去一点
	float corner = dot(mid * vec2(1.0, 0.9), mid * vec2(1.0, 0.9));
	res *= 1.0 - smoothstep(0.12, 0.52, corner) * (medium == 8 ? 0.42 : 0.30);

	if (fault == 2) {              // 后盖没扣严
		float side = hash(vec2(5.0)) > 0.5 ? UV.x : 1.0 - UV.x;
		float leak = (1.0 - smoothstep(0.0, 0.42, side + (noise(vec2(UV.y * 3.0, 2.0)) - 0.5) * 0.30)) * bad;
		vec3 hot = medium == 7 ? vec3(0.98, 0.96, 0.92) : mix(vec3(0.98, 0.36, 0.12), vec3(1.0, 0.86, 0.52), leak);
		res = 1.0 - (1.0 - res) * (1.0 - hot * leak * 0.95);
	} else if (fault == 3) {       // 手指头：离得太近，糊成一团肉色
		vec2 at = vec2(hash(vec2(6.0)) > 0.5 ? aspect + 0.05 : -0.05, 1.02) - q;
		float tip = length(at * vec2(0.85, 1.0));
		float cover = (1.0 - smoothstep(0.24, 0.47, tip + (1.0 - bad) * 0.4));
		vec3 skin = medium == 7 ? vec3(0.34) : mix(vec3(0.50, 0.22, 0.17), vec3(0.86, 0.56, 0.44), smoothstep(0.02, 0.44, tip));
		res = mix(res, skin, cover * 0.96);
	}
	if (wound > 0) {               // 老照片：黄了，折过的地方白一道
		res = mix(res, vec3(lum(res)) * vec3(1.05, 0.95, 0.78) + vec3(0.03, 0.02, 0.0), wound == 1 ? 0.92 : 0.35);
		if (wound == 1) {
			float fold = min(abs(UV.y - 0.48 + (noise(vec2(q.x * 5.0, 1.0)) - 0.5) * 0.008), abs(UV.x - 0.63 + (noise(vec2(q.y * 5.0, 7.0)) - 0.5) * 0.010));
			crack = (1.0 - smoothstep(0.0008, 0.0042, fold)) * (0.35 + 0.65 * noise(q * 70.0));
			res += (noise(q * 5.0 + 60.0) - 0.5) * 0.06;
		}
		res = mix(res, paper * 0.97, crack * 0.85);
	}
	// 白边
	vec2 rim = min(q, vec2(aspect, 1.0) - q);
	float inside = smoothstep(EDGE - 0.0012, EDGE + 0.0012, min(rim.x, rim.y));
	vec3 border = paper * (0.985 + 0.02 * noise(q * 160.0));
	COLOR = vec4(clamp(mix(border, res, inside), 0.0, 1.0), 1.0);
}
