shader_type canvas_item;
// 实时 3D 的成片。料子的颜色在场景里写死，这里管的是「一眼看过去什么感觉」（docs/ART_DIRECTION.md 第 5 节、docs/STAGE3D.md「调色」）：
//   透光：灯、窗、晚霞往外漫一圈（glow，十六分之一的糊图）；
//   一头来的光：太阳那一角整片染上一层（wash）；
//   冷暖：暗处往影色偏、亮处往光色偏，中间调拉一点反差（cool / warm / punch / vivid）；
//   四角收一点（corner_soft），眼睛留在中间；
//   光落在人身上（pool）：离人越远越往暗、往冷里收。白天的屋子到处一样亮，没有它就是平的一张。
// 每个时段一套数，在 look3d.gd。sharp 原画，soft 四分之一糊图；focus_y 人站的那条线在屏幕上的高度（0 顶 1 底）
#include "../3d/ink.gdshaderinc"
uniform sampler2D sharp : filter_linear;
uniform sampler2D soft : filter_linear;
uniform sampler2D far_glow : filter_linear, hint_default_black;
uniform vec2 soft_px = vec2(0.0021, 0.0037);
uniform float focus_y = 0.6;
uniform float focus_band = 0.34;   // 清楚的那条有多宽（半宽）
uniform float tilt = 0.0;          // 移轴强弱（0 关）
uniform float corner = 0.0;        // 四角的墨（网点），平时关着，要紧的镜头再开
uniform float halo = 0.0;          // 夜里灯边上的一圈光
uniform float grain = 0.010;
uniform float fade = 0.0;          // 换图时压黑一下
uniform float dot_px = 5.0;
uniform float glow = 0.0;          // 透光多强
uniform vec3 glow_col : source_color = vec3(1.0, 0.88, 0.72);
uniform vec3 wash_col : source_color = vec3(1.0, 0.7, 0.4);
uniform float wash = 0.0;          // 太阳那一角染多浓
uniform vec2 wash_at = vec2(0.1, 0.05);
uniform float wash_r = 1.1;        // 染多大一片（屏高的几倍）
uniform vec3 cool : source_color = vec3(0.5);   // 暗处往哪偏（0.5 不偏）
uniform vec3 warm : source_color = vec3(0.5);   // 亮处往哪偏
uniform float punch = 0.0;         // 反差
uniform float vivid = 1.0;         // 颜色多浓
uniform float gain = 1.0;          // 整体亮多少
uniform float clean = 0.0;         // 白天的白收回来几成
uniform float ripe = 0.0;          // 半下午的柠檬黄往桃色收几成
uniform float corner_soft = 0.0;   // 四角暗多少
uniform float pool = 0.0;          // 离人远的地方收多少（0 关）
uniform float pool_x = 0.5;        // 人在屏幕上的左右位置（高低用 focus_y）
uniform vec3 pool_col = vec3(0.44, 0.44, 0.60);  // 收到底是原来的几成：三个通道不一样，暗处就带着冷

float hash_fast(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec3 c = texture(sharp, uv).rgb;
	if (tilt > 0.0 || halo > 0.0) {
		vec3 b = texture(soft, uv).rgb;
		float d = uv.y - focus_y;
		c = mix(c, b, smoothstep(focus_band, focus_band + 0.35, abs(d)) * tilt);
		vec3 hi = max(b - vec3(0.62), vec3(0.0));
		c = max(c, c + hi * halo * vec3(1.0, 0.78, 0.42));
	}
	float wide = soft_px.y / soft_px.x;   // 屏幕宽是高的几倍
	c *= gain;
	// 透光、染色都用「滤色」叠：亮的地方不冲成死白
	vec3 add = texture(far_glow, uv).rgb * glow * glow_col;
	float near = clamp(1.0 - length((uv - wash_at) * vec2(wide, 1.0)) / wash_r, 0.0, 1.0);
	add += wash_col * (near * near * wash);
	c = 1.0 - (1.0 - clamp(c, 0.0, 1.0)) * (1.0 - clamp(add, 0.0, 1.0));
	float l = dot(c, vec3(0.30, 0.56, 0.14));
	c = mix(vec3(l), c, vivid);
	c += (cool - 0.5) * (1.0 - smoothstep(0.0, 0.55, l)) + (warm - 0.5) * smoothstep(0.35, 0.95, l);
	c = clamp(c, 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), punch);
	float off = length((uv - vec2(pool_x, focus_y)) * vec2(wide * 0.62, 1.0));   // 横着宽一点的一团
	c *= mix(vec3(1.0), pool_col, smoothstep(0.16, 0.80, off) * pool) * (1.0 + vec3(0.24, 0.13, -0.05) * pool * (1.0 - smoothstep(0.0, 0.50, off)));   // 人身边亮一点、暖一点
	// 白衬衫、白墙在暖光里只该是奶白。上头几步一层层加黄，亮又淡的颜色会冲成柠檬黄：把蓝补回来；本来就艳的黄不动，
	// 红比绿多的（皮肤、木头、暖砖）也不动，不然脸跟着洗白了
	float top = max(c.r, c.g);
	float sat = (top - c.b) / max(top, 0.01);
	float pale = clean * smoothstep(0.62, 0.92, top) * smoothstep(0.08, 0.18, sat) * (1.0 - smoothstep(0.30, 0.50, sat));
	pale *= 1.0 - smoothstep(0.03, 0.10, (c.r - c.g) / max(c.r, 0.01));
	pale *= smoothstep(-0.40, -0.15, (c.r - c.g) / max(c.r, 0.01));   // 青的、薄荷绿的也不动：把绿收到跟红一样，太阳底下的青就成了蓝
	c.b = mix(c.b, top * 0.87, pale * 0.7);
	c.g = mix(c.g, min(c.g, c.r * 0.97), pale);
	// 下午四五点，日光从白走到金，半路上是柠檬黄，地和脸都发黄发青。真的夕阳是往桃色走的：黄的把绿收一点、蓝补一点；
	// 红的、绿的（砖、树叶）不动
	float lean = (c.r - c.g) / max(c.r, 0.01);
	float lemon = ripe * smoothstep(0.10, 0.25, sat) * smoothstep(0.30, 0.60, top) * smoothstep(-0.08, 0.0, lean) * (1.0 - smoothstep(0.14, 0.26, lean));
	c.g = mix(c.g, min(c.g, c.r * 0.84), lemon * 0.75);
	c.b = mix(c.b, max(c.b, c.r * 0.60), lemon * 0.75);
	vec2 v = abs(uv - 0.5) * 2.0;
	c *= 1.0 - corner_soft * smoothstep(0.55, 1.75, dot(v, v));
	float t = smoothstep(1.28, 1.95, v.x + v.y) * corner;
	c = mix(c, INK, ink_dots(FRAGCOORD.xy, dot_px * 1.4, t) * 0.9);
	c += (hash_fast(floor(FRAGCOORD.xy) + 0.5) - 0.5) * grain;
	COLOR = vec4(clamp(c, 0.0, 1.0) * (1.0 - fade), 1.0);
}
