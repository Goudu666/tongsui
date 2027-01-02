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
uniform float lap_len = 1.0;            // 裙子从腰头到下摆多长
const float LAP_FALL = 0.07;            // 绕过膝盖以后再垂多少米
uniform float lap_squat = 0.0;          // 是蹲着还是坐着，1 是蹲
uniform float lap_seat = -9.0;          // 凳子面有多高

// 把裙子上的一点搭到腿上，朝向一起改（不改的话压下去的那块还照原来的朝向受光，发灰）。
// 前片：贴着大腿面往前铺，两腿当中绷平、略往下兜，到了膝盖头绕过去，像帘子一样垂在膝盖前头；两侧和后片：往下落，落到凳子面为止。
// 交回来的数：这一点是不是搭在腿上的前片。
// 裙子到膝盖那么长的，前片放长一点，垂得下来，不敞着口；超短的不放，到哪儿算哪儿。
float lap_drape(int slot, float hang, inout vec3 at, inout vec3 n) {
	float k = slot == 3 ? mix(lap.y, lap.x, smoothstep(-0.05, 0.05, at.x)) * smoothstep(0.0, 0.06, hang) : 0.0;
	if (k <= 0.001) {
		return 0.0;
	}
	float laid = 0.0;
	vec4 hip = (lap_hip_l + lap_hip_r) * 0.5;
	vec4 knee = (lap_knee_l + lap_knee_r) * 0.5;
	vec2 run = knee.xz - hip.xz;
	float reach = max(length(run), 0.01);
	vec2 ahead = run / reach;
	vec2 left = vec2(ahead.y, -ahead.x);
	float d = dot(at.xz - hip.xz, ahead);                  // 离胯往前多远
	float front = smoothstep(-0.02, 0.05, at.y - mix(hip.y, knee.y, clamp(d / reach, 0.0, 1.0)));
	float knob = knee.w;                                  // 膝盖头有多圆
	float edge = reach + knob;
	float path = max(edge - hip.w + LAP_FALL, lap_len);
	float far = hip.w + hang / lap_len * path;
	// 蹲着一条腿高一条腿低，前片绷不平，不往前铺
	float even = min(lap.x, lap.y) * (1.0 - smoothstep(0.04, 0.10, abs(lap_knee_l.y - lap_knee_r.y)));
	d = mix(d, far, front * even * smoothstep(0.7, 0.85, (lap_len + hip.w) / edge));
	float s = clamp(d / reach, 0.0, 1.0);
	vec4 mid = mix(hip, knee, s);
	vec4 l = mix(lap_hip_l, lap_knee_l, s);
	vec4 r = mix(lap_hip_r, lap_knee_r, s);
	float u = dot(at.xz - hip.xz, left);
	float ul = dot(l.xz - hip.xz, left);
	float ur = dot(r.xz - hip.xz, left);
	float t = clamp((u - ur) / max(ul - ur, 1e-3), 0.0, 1.0);
	vec4 leg = mix(r, l, t);
	float off = u - clamp(u, ur, ul);                       // 出了两条腿外侧多少米
	vec3 to = at;
	vec3 face = n;                                          // 垂下去的那几片朝向没变，不用改
	float fold = clamp((at.y - leg.y - leg.w) * 0.25, -0.008, 0.012);     // 褶子一层压一层，留住厚薄，不然叠在一个面上打架
	to.xz = hip.xz + left * u + ahead * (min(d, edge) + fold * smoothstep(reach, edge, d));
	to.y -= hang * 0.9;
	// 蹲着的时候，膝盖前头垂着的那片比腿宽（坐着的不用，两侧自己垂得好）：宽出来的收到腿边上一起垂，不然一列搭着、一列掉下去，边上叠出一排尖角
	float wide = leg.w * (1.0 + 1.5 * smoothstep(reach - 0.06, reach, d) * lap_squat);
	bool on_leg = at.y > leg.y && abs(off) < wide;
	if (on_leg) {
		float held = mix(off, clamp(off, -leg.w * 0.96, leg.w * 0.96), lap_squat);
		to.xz += left * (held - off) * 0.8;
		off = held;
		float rise = sqrt(max(leg.w * leg.w - off * off, 0.0));
		float between = 4.0 * t * (1.0 - t) * smoothstep(0.06, 0.16, ul - ur);
		float turn = clamp((d - reach) / knob, 0.0, 1.0);
		float top = leg.y + (rise - 0.35 * leg.w * between) * sqrt(1.0 - turn * turn) - max(0.0, d - edge);
		if (top > to.y || turn > 0.0) {
			laid = k;
			to.y = top + fold * (1.0 - turn);
			face = vec3(left * off + ahead * turn * leg.w * 1.5, rise * (1.0 - turn) + 0.02).xzy;
		}
	}
	// 够不着往下垂的那一截堆在凳子面上，往腿底下收，不然摊成一片尖
	float left_over = clamp((lap_seat - to.y) * 6.0, 0.0, 0.75) * (1.0 - lap_squat);
	if (!on_leg) {
		to.y = max(to.y, lap_seat + (to.y - lap_seat) * 0.08);
		to.xz = mix(to.xz, leg.xz, left_over);
	}
	at = mix(at, to, k);
	n = normalize(mix(n, normalize(face), k * 0.85));
	return laid;
}

// 跪下的时候后片拖到地上：到地面就往外摊开，不往下穿
uniform float lap_floor = -9.0;         // 地面多高；不是裙子的不管
void lap_ground(int slot, float hang, inout vec3 at) {
	float under = lap_floor + 0.012 - at.y;
	if (slot != 3 || under <= 0.0) {
		return;
	}
	vec2 out_dir = normalize(at.xz - (lap_hip_l.xz + lap_hip_r.xz) * 0.5 + vec2(0.0001));
	at.xz += out_dir * under * 0.7;
	at.y = lap_floor + 0.012 + 0.010 * smoothstep(0.0, 0.10, under);
}

// 站着、走着、跑着，腿往前迈、往后蹬，顶到裙子：把挨着腿的布往外让，裙子绕着腿鼓出来，膝盖不从布里穿出来。
// 一条腿两截，胯到膝盖、膝盖到脚脖子，和搭腿用的是同一副骨头；坐下、蹲下归 lap_drape 管。
uniform vec4 leg_foot_l = vec4(0.0);    // 脚脖子在哪，w 是小腿多粗；过膝的长裙才喂，别的一直是零
uniform vec4 leg_foot_r = vec4(0.0);

const float FOLD = 0.014;               // 褶子里外一共多厚

vec2 leg_out(vec3 at, vec2 out_dir, vec4 hip, vec4 knee, vec4 foot) {
	vec4 a = at.y > knee.y ? hip : knee;
	vec4 b = at.y > knee.y ? knee : foot;
	vec4 leg = mix(a, b, clamp((a.y - at.y) / max(a.y - b.y, 0.02), 0.0, 1.0));
	// 腿迈到前头去了，挨着它的布都顺着腿迈的方向让；各往各的外头让，布会从腿正面往两边豁开
	vec2 stride = leg.xz - (lap_hip_l.xz + lap_hip_r.xz) * 0.5;
	float gone = length(stride);
	stride /= max(gone, 0.001);
	out_dir = normalize(out_dir + stride * 1.5 * max(dot(stride, out_dir), 0.0) * smoothstep(0.08, 0.18, gone));
	vec2 from = at.xz - leg.xz;
	float ahead = dot(from, out_dir);
	float aside = length(from - out_dir * ahead) / (leg.w * 1.7);     // 鼓得比腿宽：布是绷过去的，不是贴着腿裹一圈
	float calf = at.y < knee.y + 0.03 ? max(-out_dir.y, 0.0) * 0.042 : 0.0;     // 小腿肚子往后鼓
	float need = (leg.w + calf + 0.014) * sqrt(max(1.0 - aside * aside, 0.0));
	// 往外让，褶子里外的先后不能乱：顶到的那几层压进 FOLD 这么厚里，不是都推到一个面上，不然里层从外层的缝里翻出来
	float far = ahead - need - FOLD;
	float push = far < 0.0 ? FOLD * exp(far / FOLD) - FOLD - far : 0.0;
	return out_dir * push * (1.0 - smoothstep(0.55, 1.0, aside));
}

void leg_push(int slot, float hang, inout vec3 at) {
	float k = smoothstep(0.03, 0.14, hang) * (1.0 - max(lap.x, lap.y));
	if (slot != 3 || leg_foot_l.w <= 0.0 || k <= 0.001) {
		return;
	}
	// 往外是从身子正中往外，不是这一点的朝向：百褶裙一褶朝左一褶朝右，照朝向推会推散
	vec2 out_dir = normalize(at.xz - (lap_hip_l.xz + lap_hip_r.xz) * 0.5 + vec2(0.0001));
	vec2 l = leg_out(at, out_dir, lap_hip_l, lap_knee_l, leg_foot_l);
	vec2 r = leg_out(at, out_dir, lap_hip_r, lap_knee_r, leg_foot_r);
	at.xz += (dot(l, l) > dot(r, r) ? l : r) * k;
}
