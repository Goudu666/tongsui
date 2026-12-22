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

// 腿抬平了，裙子前片跟着大腿走，过了大腿就该塌下来：往下落，搭住大腿面为止；坐着的时候后片落到凳子面，不往下漏。
// 两条大腿各一根（胯到膝盖，w 是那一头的粗细），由 hem3d.gd 喂；不是裙子的 lap 一直是零。
uniform vec4 lap_hip_l = vec4(0.0);
uniform vec4 lap_hip_r = vec4(0.0);
uniform vec4 lap_knee_l = vec4(0.0);
uniform vec4 lap_knee_r = vec4(0.0);
uniform vec2 lap = vec2(0.0);           // 左右腿各抬得多平，0 是站着
uniform float lap_seat = -9.0;          // 凳子面有多高

// 这条大腿在 at 正上方的面有多高；at 不在腿的正上方，或者本来就在腿底下，返回很低
float lap_top(vec4 hip, vec4 knee, vec3 at) {
	vec2 run = knee.xz - hip.xz;
	float s = clamp(dot(at.xz - hip.xz, run) / max(dot(run, run), 1e-4), 0.0, 1.0);
	vec4 mid = mix(hip, knee, s);
	float off = distance(at.xz, mid.xz);
	if (off >= mid.w || at.y < mid.y) {
		return -9.0;
	}
	return mid.y + sqrt(mid.w * mid.w - off * off);
}

vec3 lap_off(int slot, float hang, vec3 at) {
	float k = slot == 3 ? mix(lap.y, lap.x, smoothstep(-0.05, 0.05, at.x)) : 0.0;
	if (k <= 0.001 || hang <= 0.001) {
		return vec3(0.0);
	}
	float y = at.y - hang * 0.9;
	y = max(y, max(lap_top(lap_hip_l, lap_knee_l, at), lap_top(lap_hip_r, lap_knee_r, at)));
	// 够不着往下垂的那一截堆在凳子面上，往腿底下收，不然摊成一片尖
	float left = clamp((lap_seat - y) * 6.0, 0.0, 0.75);
	y = max(y, lap_seat + (y - lap_seat) * 0.08);
	vec3 thigh = at.x > 0.0 ? mix(lap_hip_l.xyz, lap_knee_l.xyz, 0.4) : mix(lap_hip_r.xyz, lap_knee_r.xyz, 0.4);
	return vec3((thigh.x - at.x) * left, y - at.y, (thigh.z - at.z) * left) * k * smoothstep(0.0, 0.06, hang);
}
