// 逆光和轮廓光（人物各着色器的 light() 共用）。
// 太阳、补的那盏轮廓光从人背后来的时候，正脸不该跟着亮，只在朝光的那条边上留一道硬的亮线。
// 用法：开头算 back，原来那份光乘 (1.0 - back)，再把 edge_glow 加进 SPECULAR_LIGHT。

// 光有几成是从背后来的（只管太阳这一类平行光，路灯、台灯不算）。
// front 是世界的 +Z（VIEW_MATRIX[2].xyz）：布景和人都朝那边。不拿镜头的方向比，不然拍照绕到侧面，轮廓光就成了正脸光
float backlit(bool directional, vec3 light, vec3 front) {
	return directional ? smoothstep(0.05, 0.30, -dot(light, front)) : 0.0;
}

// 亮边：正对镜头的地方没有，越往轮廓越满；thick 越大边越宽
vec3 edge_glow(vec3 lc, vec3 normal, vec3 view, vec3 light, float att, float back, float thick) {
	float e = 1.0 - max(dot(normal, view), 0.0);
	float at = mix(0.66, 0.40, thick);
	return lc * smoothstep(0.04, 0.14, dot(normal, light)) * smoothstep(at, at + 0.14, e) * mix(0.35, 1.0, att) * back;
}
