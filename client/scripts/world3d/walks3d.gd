extends RefCounted
## 走法表：两位主角每个岁数平常怎么走，再往上叠心情、天气。数直接并进 motion3d.gd 的 _gait()。
## 平常走的数照真人步态量过再调（步频、步宽、头上下起伏、胯肩对拧），来历见 docs/MOTION.md「走法」。
## v 这个人平常走多快（自己坐标里的米每秒）；k 步子多长（_natural_stride 的系数）；g 盖掉 _gait 的同名数；
## carry 手怎么放，一趟换一种：swing 甩着 / pockets 两手插兜 / pocket 一手插兜 / behind 背着 / strap 揪着书包带 / penguin 翘着手 /
## nape 抱着后脑勺 / beam 张着胳膊踩砖缝
const BASE := {
	"qing_childhood": {"v": 1.10, "k": 2.60, "g": {"width": 0.60, "dip": 0.055, "arm": 0.62}, "carry": ["strap", "swing", "beam"]},
	"mei_childhood": {"v": 1.10, "k": 2.60, "g": {"width": 0.50, "dip": 0.050, "roll": 0.09, "pyaw": 0.12, "arm": 0.55}, "carry": ["penguin", "beam", "swing"]},
	"qing_teen": {"v": 1.25, "k": 2.45, "g": {"width": 0.40, "dip": 0.028, "shoulder": 0.06, "pyaw": 0.09, "sway": 0.015, "arm": 0.46, "arm_out": 0.10}, "carry": ["swing", "pockets", "nape", "pocket"]},
	"mei_teen": {"v": 1.20, "k": 2.45, "g": {"width": 0.25, "dip": 0.030, "shoulder": 0.06, "pyaw": 0.11, "sway": 0.015, "roll": 0.095, "arm": 0.46}, "carry": ["swing", "behind", "swing", "beam"]},
	"qing_young": {"v": 1.30, "k": 2.40, "g": {"width": 0.35, "dip": 0.028, "shoulder": 0.055, "pyaw": 0.09, "sway": 0.015, "arm": 0.46, "arm_out": 0.10, "ahead": 0.038}, "carry": ["swing", "pocket", "nape", "pockets"]},
	"mei_young": {"v": 1.20, "k": 2.40, "g": {"width": 0.20, "dip": 0.028, "shoulder": 0.06, "pyaw": 0.11, "sway": 0.015, "roll": 0.095, "arm": 0.42}, "carry": ["swing", "behind", "swing", "beam"]},
	"qing_middle": {"v": 1.22, "k": 2.35, "g": {"width": 0.42, "dip": 0.022, "arm": 0.32, "shoulder": 0.05, "sway": 0.014, "roll": 0.075}, "carry": ["swing", "pocket", "pockets"]},
	"mei_middle": {"v": 1.15, "k": 2.35, "g": {"width": 0.35, "dip": 0.020, "arm": 0.30, "roll": 0.090, "sway": 0.014}, "carry": ["swing", "pocket"]},
	"qing_old": {"v": 0.90, "k": 2.25, "g": {"width": 0.45, "duty": 0.64, "dip": 0.014, "arm": 0.27, "arm_out": 0.09}, "carry": ["swing", "behind"]},
	"mei_old": {"v": 0.86, "k": 2.20, "g": {"width": 0.40, "duty": 0.65, "dip": 0.012, "arm": 0.25, "arm_out": 0.09}, "carry": ["swing", "behind"]},
}
## 叠上去的：v、k、mul 是乘，add 是加；pose 是各节再加的角度（弧度；x 正 = 往前低，cl 是耸肩，左右镜像）
const OVER := {
	"glad": {"v": 1.08, "k": 1.04, "mul": {"arm": 1.30, "clr": 1.25, "dip": 1.5, "shoulder": 1.3}, "add": {"el1": 0.12}},
	"low": {"v": 0.72, "k": 0.94, "mul": {"arm": 0.52, "clr": 0.85, "toe": 0.80, "heel": 0.65, "dip": 0.45, "sway": 1.35, "shoulder": 0.6}, "add": {"duty": 0.025}, "pose": {"spine": 0.05}},
	"tired": {"v": 0.80, "k": 0.95, "mul": {"arm": 0.65, "clr": 0.80, "toe": 0.75, "heel": 0.60, "dip": 0.8, "sway": 1.3}, "add": {"duty": 0.03}, "pose": {"spine": 0.03, "cl": -0.05}},
	"cold": {"v": 1.08, "k": 0.92, "mul": {"arm": 0.30, "arm_out": 0.5, "shoulder": 0.6}, "add": {"el0": 0.35}, "pose": {"chest": 0.08, "neck": 0.05, "head": -0.04, "cl": 0.14}},
	"snow": {"v": 0.80, "k": 0.89, "mul": {"heel": 0.45, "toe": 0.60, "dip": 0.6, "arm": 0.6}, "add": {"reach": -0.014, "arm_out": 0.20, "duty": 0.02, "width": 0.20}, "pose": {"head": 0.10, "cl": 0.05}},
	"rain": {"v": 1.12, "k": 0.90, "mul": {"clr": 1.30, "heel": 0.80, "arm": 0.6}, "add": {"lean": 0.05}, "pose": {"head": 0.10, "cl": 0.12}},
}


## over：[[OVER 里的名字, 几分（0 到 1）], …]。返回 {k, v, g, pose}
static func mix(who: String, over: Array, gait: Dictionary) -> Dictionary:
	var b: Dictionary = BASE[who]
	var g := gait.duplicate()
	g.merge(b.g, true)
	var r := {"v": float(b.v), "k": float(b.k), "g": g, "pose": {}}
	for q: Array in over:
		var o: Dictionary = OVER[q[0]]
		var w: float = q[1]
		r.v *= lerpf(1.0, o.v, w)
		r.k *= lerpf(1.0, o.k, w)
		for n: String in o.get("mul", {}):
			g[n] = float(g[n]) * lerpf(1.0, o.mul[n], w)
		for n: String in o.get("add", {}):
			g[n] = float(g[n]) + float(o.add[n]) * w
		for n: String in o.get("pose", {}):
			r.pose[n] = float(r.pose.get(n, 0.0)) + float(o.pose[n]) * w
	return r


## 这会儿该叠哪几样。air 是 stage3d.gd 喂的光景
static func overlays(felt: float, tired: float, air: Dictionary, covered := false) -> Array:
	var out: Array = []
	if felt > 0.05:
		out.append(["glad", clampf(felt, 0.0, 1.0)])
	elif felt < -0.05:
		out.append(["low", clampf(-felt, 0.0, 1.0)])
	if tired > 0.05:
		out.append(["tired", clampf(tired, 0.0, 1.0) * 0.8])
	if not bool(air.get("inside", false)):
		var sky := str(air.get("weather", ""))
		if sky == "snow":
			out.append(["snow", 0.9])
		elif sky == "rain" and not covered:
			out.append(["rain", 1.0])
		elif str(air.get("season", "")) == "winter":
			out.append(["cold", 0.8])
	return out


## 这一趟手怎么放。n 是第几趟
static func carry(who: String, n: int, felt: float, air: Dictionary) -> String:
	var list: Array = BASE[who].carry
	var boy := who.begins_with("qing")
	if felt > 0.55:
		return "swing"
	if felt < -0.40 and boy and not who.ends_with("childhood"):
		return "behind" if who.ends_with("old") else "pockets"
	if str(air.get("season", "")) == "winter" and not bool(air.get("inside", false)) and str(air.get("weather", "")) != "snow" and not who.ends_with("childhood") and not who.ends_with("old"):
		return "pockets"
	return list[n % list.size()]
