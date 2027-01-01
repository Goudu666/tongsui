// 后背的褶子（cloth.gdshader 用）。镜头跟在身后，看得最多的就是这一块，烘好的图里它是平的。
// 受力褶（tension fold）：肩胛中间往下两道是平常就有的；上身一拧，从肩头斜着拉到对面腰上；胳膊往前甩，袖窿往脊柱拉几道。
// 走一步换一边，都是 free_figure.gd 每帧照关节角给的，不晃顶点，只动法线和深浅。
// back_at 把世界坐标换成后心的坐标（身高是 1，+x 是他自己的左边，+y 朝上，-z 是背后）；back_pull：x 拧了多少、y 左胳膊、z 右胳膊往前几成、w 总共画几成（0 不画）
uniform mat4 back_at = mat4(1.0);
uniform vec4 back_pull = vec4(0.0);

// 一道褶：从 a 到 b，中间往边上弓 bow，两头收尖。沟是负的，沟边上挤出一道棱是正的
float crease(vec2 p, vec2 a, vec2 b, float bow, float w) {
	vec2 d = b - a;
	float len = length(d);
	d /= len;
	vec2 q = p - a;
	float t = clamp(dot(q, d) / len, 0.0, 1.0);
	float x = (dot(q, vec2(-d.y, d.x)) - bow * 4.0 * t * (1.0 - t) * len) / (w * (0.35 + 0.65 * sin(3.14159 * t)));
	float tip = smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.70, 1.0, t));
	return (0.7 * exp(-(x - 1.7) * (x - 1.7)) - exp(-x * x)) * tip;
}

float back_height(vec3 at) {
	vec2 p = at.xy;
	vec2 m = vec2(abs(p.x), p.y);
	float h = 0.55 * crease(m, vec2(0.050, 0.082), vec2(0.020, -0.030), 0.07, 0.0060);
	h += 0.50 * crease(m, vec2(0.078, -0.030), vec2(0.022, -0.085), -0.06, 0.0065);
	float tw = clamp(back_pull.x, -1.0, 1.0);
	vec2 s = vec2(p.x * sign(tw + 1e-5), p.y);
	h += abs(tw) * (crease(s, vec2(0.076, 0.112), vec2(-0.050, -0.070), 0.05, 0.0075)
		+ 0.8 * crease(s, vec2(0.084, 0.070), vec2(-0.012, -0.088), 0.06, 0.0070)
		+ 0.6 * crease(s, vec2(0.040, 0.108), vec2(-0.072, -0.022), 0.05, 0.0060));
	float arm = p.x > 0.0 ? back_pull.y : back_pull.z;
	h += arm * (0.9 * crease(m, vec2(0.090, 0.088), vec2(0.014, 0.060), -0.05, 0.0055)
		+ 0.7 * crease(m, vec2(0.088, 0.060), vec2(0.020, 0.022), -0.06, 0.0055));
	return h * back_pull.w * (1.0 - smoothstep(-0.025, 0.0, at.z));
}
