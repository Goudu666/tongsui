// 画风公用件（docs/ART_DIRECTION.md）：墨色、影子、网点。场景和人物都引用这一份。
// GL Compatibility 的着色器里没有线性空间，颜色一律写 sRGB 原值。
//
// 光的约定（场景 stage3d 定，场景和人共用）：
//   环境光 = 这个时段的影色；太阳光 LIGHT_COLOR / PI = 主光色 - 影色。
//   暗面 = ALBEDO × 环境光，亮面 = ALBEDO × (环境光 + LIGHT_COLOR / PI)。light() 里只判断照没照到，不要再乘一遍影色。

const vec3 INK = vec3(0.078, 0.071, 0.102);     // #14121A
const vec3 PAPER = vec3(0.965, 0.945, 0.902);   // #F6F1E6

// 硬边：x 过了 at 就是 1，只留抗锯齿那一点宽度。
float ink_step(float at, float x) {
	return smoothstep(at - 0.012, at + 0.012, x);
}

// 45 度网点。frag 是 FRAGCOORD.xy，cell 是一格多少像素，tone 是这块墨多浓（0 全白，1 全黑）。返回 1 = 有墨。
float ink_dots(vec2 frag, float cell, float tone) {
	vec2 p = vec2(frag.x + frag.y, frag.x - frag.y) * 0.70711 / cell;
	vec2 q = fract(p) - 0.5;
	float r = sqrt(clamp(tone, 0.0, 1.0)) * 0.72;
	float aa = 0.75 / cell;
	return (1.0 - smoothstep(r - aa, r + aa, length(q))) * step(0.004, tone);
}

// 自带的光：GL Compatibility 会把 EMISSION 当 sRGB 再解一遍，这里先编回去，写多少就亮多少
vec3 own_glow(vec3 v) {
	return mix(v * 12.92, 1.055 * pow(max(v, vec3(0.0031)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), v));
}

// 皮肤的暗面不是灰紫：太阳照不到的地方也留住这几成主光，红多蓝少，看着是暖的肤色（脸、脖子、手共用）
const vec3 SKIN_SHADE = vec3(0.66, 0.36, 0.20);

// 夜里的影色是蓝的，乘在皮肤上会发青发白：先把皮肤往暖里垫一点，乘完还是肤色
vec3 skin_night(vec3 c, float night) {
	return c * mix(vec3(1.0), vec3(1.16, 0.85, 0.60), night);
}

// 街灯、灯箱照在皮肤上：灯是橙的，脸不能跟着变成橙的（眼睛会把灯色校掉大半）；几盏灯叠上来也不许糊成一片亮。
vec3 skin_lamp(vec3 key) {
	float l = dot(key, vec3(0.30, 0.55, 0.15));
	return mix(vec3(l), key, 0.26) * 0.55 / (1.0 + 1.1 * l);
}
