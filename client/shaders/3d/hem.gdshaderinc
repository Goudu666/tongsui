// 下摆和裤脚吊着的那一截往哪偏：布（cloth）和它的描边（figure_line）共用，不然一走路线就和布分家。
// 离固定边一米偏多少米，人自己的坐标。由 hem3d.gd 的弹簧喂，零就是跟着骨头不动。
uniform vec3 hem_coat = vec3(0.0);
uniform vec3 hem_l = vec3(0.0);
uniform vec3 hem_r = vec3(0.0);

// slot 是颜色格（3 是裤子、裙子，14 是裤脚翻上来的那道边），hang 是离吊着它的那条边多远（米）
vec3 hem_off(int slot, float hang, vec3 at, vec3 n) {
	if (hang <= 0.001) {
		return vec3(0.0);
	}
	// 裙子是整的一圈，左右两边在正中慢慢换过去，不然从中间劈开
	vec3 hem = slot != 3 && slot != 14 ? hem_coat : mix(hem_r, hem_l, smoothstep(-0.05, 0.05, at.x));
	vec3 off = hem * hang * smoothstep(0.0, 0.25, hang);
	// 往腿里钻的那一份挡掉大半：布搭在腿上，不穿过去
	vec2 out_dir = normalize(n.xz + vec2(0.0001));
	off.xz -= out_dir * min(0.0, dot(off.xz, out_dir)) * 0.8;
	return off;
}
