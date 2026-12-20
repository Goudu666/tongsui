shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
// 靛蓝透光的八片伞布，边上一道金色压线。迎面那片布缝了一朵梅花补丁。
global uniform float g_night;

float fleck(vec2 cell) {
	return fract(sin(dot(cell, vec2(23.3, 61.7))) * 4263.3);
}

void fragment() {
	vec2 uv = UV;
	float u = fract(uv.x);
	float glint = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	vec3 tint = mix(vec3(0.11, 0.16, 0.26), vec3(0.26, 0.49, 0.58), uv.y);
	tint += 0.06 * sin(uv.x * 3.14159) + glint * vec3(0.4, 0.55, 0.65);
	float alpha = 0.78 - 0.37 * uv.y + glint * 0.14;
	// 斜着一抹天光，被伞骨截断。水珠沿着布滑向伞沿。
	float line = abs(u - 0.28 - uv.y * 0.31);
	float aa = max(0.001, fwidth(uv.y));
	float streak = 1.0 - smoothstep(0.032, 0.042 + aa, line);
	vec2 cell = vec2(uv.x * 8.0, uv.y * 5.0);
	float lane = fleck(vec2(floor(cell.x), 0.3));
	cell.y += lane * 3.0 - TIME * (0.4 + 0.57 * lane);
	float rnd = fleck(floor(cell));
	vec2 local = fract(cell) - vec2(0.24 + rnd * 0.52, 0.14 + fleck(floor(cell).yx) * 0.72);
	float drop = (1.0 - smoothstep(0.048, 0.085 + min(aa, 0.04), length(local))) * step(0.51, rnd);
	float stripe = 1.0 - smoothstep(0.005, 0.008 + aa, abs(uv.y - 0.946));
	tint += vec3(0.76, 0.89, 0.96) * (0.14 * streak + (0.18 + 0.54 * lane) * drop) * smoothstep(0.25, 0.6, uv.y);
	tint = mix(tint, vec3(1.0, 0.79, 0.47), stripe * 0.82);
	vec2 p = (uv - vec2(0.66, 0.74)) * vec2(0.68, 1.0);
	float r = length(p);
	float petal = 0.091 + 0.023 * sin(5.0 * atan(p.y, p.x + 0.00001));
	float flower = 1.0 - smoothstep(petal, petal + aa, r);
	tint = mix(tint, mix(vec3(1.0, 0.84, 0.48), vec3(0.87, 0.22, 0.27), smoothstep(0.017, 0.024 + aa, r)), flower);
	ALBEDO = tint * mix(vec3(1.0), vec3(0.65, 0.72, 0.91), g_night);
	ALPHA = min(0.98, alpha + 0.36 * drop + 0.42 * flower + 0.22 * stripe);
}
