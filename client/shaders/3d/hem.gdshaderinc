// 吊着的那一截布（大衣下摆、裤脚）往哪偏：离固定边一米偏多少米，人自己的坐标。由 hem3d.gd 的弹簧喂，零就是跟着骨头不动。
// 布和它外头那圈描边都用这一份，不然下摆荡开了线还留在原地。
uniform vec3 hem_coat = vec3(0.0);
uniform vec3 hem_l = vec3(0.0);
uniform vec3 hem_r = vec3(0.0);

// at、n：蒙好皮的位置和法线；c：顶点色（r 是颜色格，b 是离固定边几米）
vec3 hem_sway(vec3 at, vec3 n, vec4 c) {
	vec3 hem = int(c.r * 16.0) != 3 ? hem_coat : at.x > 0.0 ? hem_l : hem_r;
	vec3 off = hem * c.b * smoothstep(0.0, 0.25, c.b);
	// 往腿里钻的那一份挡掉大半：布搭在腿上，不穿过去
	vec2 out_dir = normalize(n.xz + vec2(0.0001));
	off.xz -= out_dir * min(0.0, dot(off.xz, out_dir)) * 0.8;
	return off;
}
