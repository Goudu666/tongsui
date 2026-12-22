// 画风公用件（docs/ART_DIRECTION.md）：墨色、暗面、网点。场景和人物都引用这一份。
// 颜色是线性空间的值，直接乘在 ALBEDO 上。

const vec3 INK = vec3(0.0070, 0.0060, 0.0103);        // #14121A
const vec3 PAPER = vec3(0.9216, 0.8796, 0.7913);      // #F6F1E6
const vec3 DUSK_TINT = vec3(0.34, 0.285, 0.47);       // 暗面 = 底色乘它，偏影紫

// 暗面的颜色。deep 0 是平常的背光面，1 是窝里，直接到墨。
vec3 ink_shade(vec3 c, float deep) {
	return mix(c * DUSK_TINT, INK, clamp(deep, 0.0, 1.0));
}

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
