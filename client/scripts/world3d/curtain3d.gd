extends RefCounted
## 上台跳、谢幕（docs/MOTION.md「一直做一件事」）：跳一段，末一下定住亮相，喘匀了，鞠躬，两边各谢一谢，冲最后一排挥手，再鞠一躬，走回原处接着跳。
## 鞠躬是从胯上折，屁股往后让，重心还在脚上；头最后低下去、最后抬起来。怎么谢看是谁、熟不熟：手按胸口、屈膝礼、抱拳、手顺着大腿滑到膝盖；生手扭头就想走，想起来了赶紧补一个。
## TA 也在台上（stage3d 的 _face_off 把两个人摆成肩挨肩）：照一个钟跳，手拉手举起来一块儿鞠，直起身把 TA 让给底下看。
const ALL := ["show"]
const NEAR := 0.60           ## 跳的时候两个人正中到正中多远（平均身高的几分之几）：胳膊抡开了不打着 TA
const CLOSE := 0.068         ## 谢幕各往当中挪多少：垂着的手往外一伸正好拉住
const DANCE := 21.0          ## 跳多久
const SOLO := 14.2           ## 谢多久：一个人
const DUO := 15.4            ## 两个人
const STEP := 0.32           ## 一步几秒
const BACK := 0.8            ## 末了走回跳舞起头的站法用几秒

var f: Node3D
var pursuit: RefCounted
var since := -1.0
var last := {}               ## 给测试看：这会儿是跳还是谢、躬弯了多少、两只脚踩着没有、牵着的手在哪


func _init(figure: Node3D, owner: RefCounted) -> void:
	f = figure
	pursuit = owner


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


static func _chance(n: int, salt: float) -> float:
	return fposmod(sin(n * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


func play(p: Dictionary, t: float, dir: int) -> void:
	var mate: Node3D = f.vs if f.vs != null and is_instance_valid(f.vs) and f.vs.live == "show" else null
	var clock := t
	if mate == null:
		since = -1.0
	else:
		if since < 0.0:
			var his: float = mate._everyday().pursuit.curtain.since
			since = his if his >= 0.0 else f.vs_t
		clock = f.vs_t - since
	var long := DUO if mate != null else SOLO
	var n := int(floorf(clock / (DANCE + long)))
	var u := fposmod(clock, DANCE + long)
	if u < DANCE:
		_dance(p, u, dir)
		last = {"bow": 0.0, "on": false, "u": u - DANCE if u > DANCE * 0.5 else u + long}
		return
	_bows(p, u - DANCE, long, n, dir, mate)


func _dance(p: Dictionary, u: float, dir: int) -> void:
	var was: float = f.duo_t
	f.duo_t = -1.0           # 拍子照这儿的钟，不照两个人挨着多久
	f._everyday()._dance(p, u, dir)
	f.duo_t = was


# ======================================================================
# 谢幕
# ======================================================================

## 这个人怎么鞠躬
func _way(n: int) -> String:
	var girl: bool = f.role == "mei" or bool(f.look.get("girl", false))
	if f.stage == "childhood":
		return "deep"
	if f.skill < 0.35:
		return "knees"
	if girl:
		return "heart" if f.stage == "old" or n % 2 == 1 else "curtsy"
	if f.stage in ["middle", "old"]:
		return "fist" if n % 2 == 0 else "heart"
	return "heart" if n % 2 == 0 else "knees"


func _bows(p: Dictionary, u: float, long: float, n: int, dir: int, mate: Node3D) -> void:
	var H: float = f.height
	var hh: float = f._spec.hip_half
	var raw: float = 1.0 - smoothstep(0.25, 0.55, f.skill)
	var old: bool = f.stage == "old"
	var kid: bool = f.stage == "childhood"
	# ---- 从跳舞那一格接过来，末了再接回去：底下先摆那一格，上头按 e 盖
	var leave := smoothstep(0.0, 0.42, u)
	var back := smoothstep(long - BACK, long - 0.1, u)
	var e := leave * (1.0 - back)
	var from := {}
	var to := {}
	if e < 1.0:
		var feet_now := {}
		_dance(p, DANCE if back <= 0.0 else 0.0, dir)
		for n_: String in ["l", "r"]:
			var ankle: Vector3 = f._ankle_of(p, 1.0 if n_ == "l" else -1.0)
			feet_now[n_] = Vector3(ankle.x, maxf(ankle.y - float(f._spec.ankle), 0.0), ankle.z)
		if back <= 0.0:
			from = feet_now
		else:
			to = feet_now
	for k: String in ["hips", "spine", "chest", "neck", "head"]:
		p[k] = (p.get(k, Vector3.ZERO) as Vector3) * (1.0 - e)
	# ---- 什么时候干什么
	var way := _way(n) if mate == null else "pair"
	var pose := _beat(u, 0.05, 0.42, 1.9, 2.5)                    # 亮相
	var one := [2.9, 3.7, 4.5, 5.5]                                # 头一躬：下去、停、起来
	var two := [9.9, 10.8, 11.9, 13.0]
	if mate != null:
		two = [8.6, 9.5, 10.6, 11.7]
	elif way in ["knees", "deep"]:
		one = [3.0, 3.5, 3.9, 4.6]
	if raw > 0.5 and mate == null:
		one = [4.0, 4.4, 4.7, 5.3]                                 # 扭头就走，想起来还没鞠躬
	var gone := raw * _beat(u, 2.5, 3.0, 3.5, 3.9) * float(mate == null)
	var a := _beat(u, one[0], one[1], one[2], one[3])
	var b := _beat(u, two[0], two[1], two[2], two[3])
	var bow := maxf(a, b)
	var slow := maxf(_beat(u, one[0] + 0.12, one[1] + 0.15, one[2] + 0.25, one[3] + 0.30), _beat(u, two[0] + 0.12, two[1] + 0.15, two[2] + 0.25, two[3] + 0.30))      # 头晚一拍
	var most: float = {"deep": 1.25, "knees": 1.05, "heart": 1.00, "curtsy": 0.46, "fist": 0.42, "pair": 0.95}[way] * (0.72 if old or mate != null and mate.stage == "old" else 1.0)
	var low := a * most + b * (0.70 if old or mate != null and mate.stage == "old" else 1.12)
	var curtsy := a * float(way == "curtsy")
	var left := _beat(u, 5.7, 6.3, 7.0, 7.6) * float(mate == null)      # 往两边各谢一谢
	var right := _beat(u, 7.1, 7.7, 8.3, 8.9) * float(mate == null)
	var far := _beat(u, 8.5, 8.9, 9.5, 10.0) * float(mate == null)       # 最后一排
	var give := _beat(u, 11.9, 12.5, 13.9, 14.5) * float(mate != null)   # 把 TA 让给底下看
	# ---- 站哪、朝哪
	var tilt: float = f._facing(dir * deg_to_rad(20.0 if f.stage in ["childhood", "teen", "young"] else 16.0))      # 和跳舞的时候一样，脚不用跟着转
	p.yaw = tilt - dir * 0.95 * gone
	var beat := int(n + float(f.role == "mei")) % 3
	var side := 1.0 if (n + int(f.role == "mei")) % 2 == 0 else -1.0     # 亮相重心在哪条腿
	p.x = lerpf(float(p.get("x", 0.0)), hh * (0.40 * side * pose + 0.34 * (left - right) + 0.10 * sin(u * 1.1) * (1.0 - bow)), e)
	p.z = lerpf(float(p.get("z", 0.0)), (0.022 if not old else 0.004) * H - 0.105 * H * sin(minf(low, 1.3)) * 0.8, e)
	p.y = 0.0
	# ---- 从胯上折下去：胯占一半，腰和胸各分一点
	p.hips = (p.hips as Vector3) + Vector3(0.50 * low, 0.0, 0.05 * side * pose + 0.075 * (left - right))
	p.spine = (p.spine as Vector3) + Vector3(0.22 * low, 0.16 * (left - right), -0.05 * side * pose - 0.085 * (left - right))
	p.chest = (p.chest as Vector3) + Vector3(0.28 * low - 0.13 * pose, 0.20 * (left - right), -0.05 * side * pose)
	var pant := (1.0 - smoothstep(3.0, 9.0, u)) * smoothstep(0.3, 0.8, u) * e      # 刚跳完，胸口一起一伏，越来越匀
	var puff := sin(u * TAU * 0.85)
	p.chest = (p.chest as Vector3) + Vector3(-0.045 * puff * pant, 0, 0)
	_add(p, "cl_l", Vector3(0, 0, 0.045 * maxf(puff, 0.0) * pant))
	_add(p, "cl_r", Vector3(0, 0, -0.045 * maxf(puff, 0.0) * pant))
	_add(p, "neck", Vector3(0.40 * slow * minf(most, 0.9) - 0.10 * pose - 0.10 * far + 0.02 * puff * pant, 0.16 * (left - right), 0.05 * side * pose) * e)
	_add(p, "head", Vector3(0.14 * slow - 0.05 * pose, 0.0, 0.05 * side * pose) * e)
	# ---- 脚：定住就不动，要换地方就抬起来迈过去；屈膝礼一只脚撤到后头，回来再并上
	var near := Vector3.ZERO           # 往 TA 那边挪的那一步
	if mate != null:
		near = Basis(Vector3.UP, -tilt) * Vector3(signf(mate.global_position.x - f.global_position.x) * CLOSE * H, 0, 0)
		p.x = float(p.x) + near.x * e
		p.z = float(p.z) + near.z * e
	var feet := []
	var ground := {}
	for sg: float in [1.0, -1.0]:
		var steps := []          # [第几秒起步, 落在哪, 朝哪, 脚跟抬多少]，跟着站定的那个朝向，不跟着身子转
		var home := near + Vector3(sg * hh * 0.80, 0.0, 0.010 * H * sg * side)
		var lead := 0.0 if sg > 0.0 else 0.22
		if not from.is_empty():
			steps.append([-9.0, from["l" if sg > 0.0 else "r"], 0.0, 0.0])
		var out := near + Vector3(sg * hh * (1.55 if beat == 1 else 1.25), 0.0, (0.055 * H if beat == 0 and sg != side else 0.0))
		steps.append([lead, out, 0.0, 0.30 * float(beat == 0 and sg != side)])
		steps.append([2.15 + (0.0 if sg == side else 0.25), home, 0.0, 0.0])
		if raw > 0.5 and mate == null:
			steps.append([2.75 + lead, home + Vector3(0, 0, 0.02 * H * sg * dir), -dir * 0.95, 0.0])
			steps.append([3.45 + lead, home, 0.0, 0.0])
		if way == "curtsy" and sg == -side:
			steps.append([one[0] - 0.45, near + Vector3(side * hh * 0.35, 0.0, -0.125 * H), 0.0, 0.62])
			steps.append([one[3] - 0.10, home, 0.0, 0.0])
		if not to.is_empty():
			steps.append([long - BACK + 0.1 + lead, to["l" if sg > 0.0 else "r"], 0.0, 0.0])
		var i := 0
		while i < steps.size() - 1 and u >= float(steps[i + 1][0]):
			i += 1
		var now: Array = steps[i]
		var was: Array = steps[maxi(i - 1, 0)]
		var v := clampf((u - float(now[0])) / STEP, 0.0, 1.0)
		var s := v * v * (3.0 - 2.0 * v)
		var at := (was[1] as Vector3).lerp(now[1], s)
		var far_ := (was[1] as Vector3).distance_to(now[1]) / H + 0.10 * absf(float(now[2]) - float(was[2]))
		at.y += 0.030 * H * sin(PI * v) * minf(far_ / 0.06, 1.0)
		var turn := angle_difference(tilt, f._yaw)
		feet.append([sg, Basis(Vector3.UP, -turn) * at, lerpf(was[3], now[3], s) + 0.22 * sin(PI * v) * minf(far_ / 0.06, 1.0), 0.18 + sg * (lerpf(was[2], now[2], s) - turn)])
		ground[sg] = v >= 1.0
	f._plant(p, feet, 0.985 if not old else 0.965, H * (0.075 * curtsy + 0.010 * bow))
	last = {"bow": low, "u": u, "long": long, "on": u > 0.7 and u < long - BACK, "ground": ground, "clasp": null}
	# ---- 手
	for sg: float in [1.0, -1.0]:
		_rest(p, sg, e, bow, way)
	_pose_arms(p, pose, beat, side)
	if mate != null:
		_together(p, u, e, one, two, give, n, mate)
	else:
		_thanks(p, u, a, b, way, side, one, two)
		for one_side: Array in [[1.0, left], [-1.0, right]]:
			var sg: float = one_side[0]
			var w: float = one_side[1]
			var open := smoothstep(0.0, 1.0, w)
			pursuit._to(p, sg, w, f._on_chest(Vector3(sg * lerpf(0.09, 0.27, open), lerpf(-0.03, 0.035, open), lerpf(0.13, 0.16, open)) * H), Vector3(sg * 0.85, 0.15, 0.45), Vector3(-sg * 0.10, 0.80, 0.55), Vector3(sg * 0.5, -1.0, -0.3), "wrist", "open")
			f._bend(p, 0.10 * w, sg * 0.10 * w, 0.0, 0.9)
		if far > 0.0:
			pursuit._to(p, -side, far, f._on_chest(Vector3(-side * (0.17 + 0.035 * sin(u * 11.0)), 0.245, 0.06) * H), Vector3(-side * (0.10 + 0.22 * sin(u * 11.0)), 1.0, 0.05), Vector3(0, 0.05, 1.0), Vector3(-side, -0.45, 0.0), "wrist", "open")
	if gone > 0.0:       # 想起来了：手往后脑勺上一搁
		var oh := raw * _beat(u, 3.25, 3.6, 3.9, 4.3)
		pursuit._to(p, -1.0, oh, f._on_head(Vector3(-0.55, 0.45, -0.62)), Vector3(0.55, 0.65, -0.45), Vector3(0.45, -0.2, 0.85), Vector3(-1.0, -0.1, 0.4), "tips", "relax")
	_face(p, u, e, pose, bow, slow, left, right, far, give, gone, raw, puff * pant, mate)


## 闲着的手：垂在身边；身子折下去，胳膊还是往下垂
func _rest(p: Dictionary, sg: float, e: float, bow: float, _w: String) -> void:
	var H: float = f.height
	var hang: Vector3 = f._on_hips(Vector3(sg * (float(f._spec.hip_half) + 0.055 * H), -0.008 * H, 0.020 * H))
	var chest: Vector3 = f._on_chest(Vector3(sg * 0.120 * H, -0.220 * H, 0.030 * H))
	pursuit._to(p, sg, e, hang.lerp(chest, 0.35 * bow), Vector3(sg * 0.08, -1.0, 0.12), Vector3(-sg, -0.05, 0.10), Vector3(sg * 0.35, -0.2, -1.0), "wrist", "relax")


## 亮相的三种：一只手指天、一只叉腰；两只手扬开；一手往前递、一手往后甩
func _pose_arms(p: Dictionary, w: float, kind: int, side: float) -> void:
	if w <= 0.0:
		return
	var H: float = f.height
	var tall: float = 0.80 if f.stage == "old" else 1.0
	match kind:
		0:
			pursuit._to(p, side, w, f._on_chest(Vector3(side * 0.130, 0.330 * tall, 0.020) * H), Vector3(side * 0.30, 1.0, 0.0), Vector3(-side * 0.35, 0.05, 0.90), Vector3(side, -0.3, 0.0), "wrist", "open")
			pursuit._to(p, -side, w, f._on_hips(Vector3(-side * (float(f._spec.hip_half) + 0.030 * H), 0.055 * H, 0.012 * H)), Vector3(side * 0.55, -0.45, 0.65), Vector3(side * 0.8, 0.0, -0.3), Vector3(-side, 0.0, -0.35), "palm", "soft")
		1:
			for sg: float in [1.0, -1.0]:
				pursuit._to(p, sg, w, f._on_chest(Vector3(sg * 0.255, 0.225 * tall, 0.045) * H), Vector3(sg * 0.75, 0.75, 0.05), Vector3(-sg * 0.10, 0.25, 0.95), Vector3(sg * 0.6, -0.8, -0.2), "wrist", "open")
		2:
			pursuit._to(p, side, w, f._on_chest(Vector3(side * 0.200, 0.105, 0.235) * H), Vector3(side * 0.50, 0.30, 0.80), Vector3(0.0, 0.85, 0.45), Vector3(side * 0.6, -0.9, 0.0), "wrist", "open")
			pursuit._to(p, -side, w, f._on_chest(Vector3(-side * 0.275, -0.050, -0.070) * H), Vector3(-side * 0.85, -0.40, -0.25), Vector3(0.0, -0.75, 0.55), Vector3(-side * 0.4, -0.6, -0.8), "wrist", "open")


## 一个人谢：头一躬按各人的来，后一躬两只手从两边扫下去
func _thanks(p: Dictionary, u: float, a: float, b: float, way: String, side: float, one: Array, two: Array) -> void:
	var H: float = f.height
	var hold := _beat(u, one[0] - 0.55, one[0] + 0.05, one[3] - 0.35, one[3] + 0.25)
	match way:
		"heart":
			# 右手先往外一递，收回来按在胸口上，再弯
			var out := _beat(u, one[0] - 1.0, one[0] - 0.55, one[0] - 0.45, one[0] + 0.10)
			pursuit._to(p, -1.0, out, f._on_chest(Vector3(-0.245, 0.060, 0.165) * H), Vector3(-0.75, 0.25, 0.60), Vector3(0.10, 0.80, 0.55), Vector3(-0.5, -1.0, -0.2), "wrist", "open")
			pursuit._to(p, -1.0, _beat(u, one[0] - 0.45, one[0] + 0.15, one[3] - 0.10, one[3] + 0.55), f._on_chest(Vector3(0.028, 0.020, 0.0) * H + Vector3(0, 0, _front())), Vector3(0.88, 0.32, 0.10), Vector3(0, 0, -1.0), Vector3(-0.9, -0.55, 0.25), "palm", "flat")
		"curtsy":
			for sg: float in [1.0, -1.0]:
				pursuit._to(p, sg, hold, f._on_chest(Vector3(sg * lerpf(0.215, 0.250, a), lerpf(-0.070, -0.125, a), lerpf(0.075, 0.020, a)) * H), Vector3(sg * 0.80, -0.50, 0.25), Vector3(sg * 0.05, 0.35, 0.90), Vector3(sg * 0.7, -0.5, -0.7), "wrist", "soft")
		"fist":
			var shake := 0.012 * H * sin((u - one[0]) * TAU * 1.9) * a
			var at: Vector3 = f._on_chest(Vector3(0.0, 0.055 * H + shake, 0.185 * H))
			pursuit._to(p, -1.0, hold, at + Vector3(-0.010 * H, 0, -0.004 * H), Vector3(0.75, 0.35, 0.45), Vector3(0.35, -0.20, -0.90), Vector3(-1.0, -0.35, -0.1), "palm", "fist")
			pursuit._to(p, 1.0, hold, at + Vector3(0.012 * H, 0.004 * H, 0.012 * H), Vector3(-0.70, 0.62, 0.20), Vector3(-0.45, -0.15, -0.85), Vector3(1.0, -0.35, -0.1), "palm", "drape")
		"knees", "deep":
			for sg: float in [1.0, -1.0]:
				var n := "l" if sg > 0.0 else "r"
				var leg: Transform3D = f._rel(f.j["th_" + n])
				var down: float = float(f._spec.thigh) * lerpf(0.30, 0.78, a)
				pursuit._to(p, sg, hold, leg * Vector3(sg * 0.012 * H, -down, 0.050 * H), Vector3(-sg * 0.10, -1.0, 0.10), Vector3(-sg * 0.15, 0.05, -1.0), Vector3(sg * 0.8, 0.1, -0.6), "palm", "soft")
	# 后一躬：两只手举开，顺着两边扫下去，直起来再打开一点
	var lift := _beat(u, two[0] - 0.75, two[0] - 0.10, two[0] + 0.05, two[1])
	var tall: float = 0.75 if f.stage == "old" else 1.0
	for sg: float in [1.0, -1.0]:
		pursuit._to(p, sg, lift, f._on_chest(Vector3(sg * 0.245, 0.140 * tall, 0.090) * H), Vector3(sg * 0.80, 0.55, 0.25), Vector3(0.0, 0.45, 0.90), Vector3(sg * 0.6, -0.9, -0.2), "wrist", "open")
		pursuit._to(p, sg, _beat(u, two[0] + 0.05, two[1], two[2], two[2] + 0.55), f._on_chest(Vector3(sg * 0.180, -0.160, 0.055) * H), Vector3(sg * 0.35, -0.90, 0.10), Vector3(0.0, 0.10, 1.0), Vector3(sg * 0.8, 0.1, -0.7), "wrist", "open")


## 胸口的皮在胸那根骨头前头多远
func _front() -> float:
	return f.height * (0.072 if f.stage == "childhood" else 0.078) + 0.012


# ======================================================================
# 两个人一块儿
# ======================================================================

static func _world(who: Node3D, v: Vector3) -> Vector3:
	return (who.j.root as Node3D).global_transform * v


## 牵着手举起来、一块儿弯下去、直起来互相看一眼，再把 TA 让给底下看
func _together(p: Dictionary, u: float, e: float, one: Array, two: Array, give: float, n: int, mate: Node3D) -> void:
	var H: float = f.height
	var mine: Vector3 = f.global_position
	var his: Vector3 = mate.global_position
	var sg := 1.0 if his.x > mine.x else -1.0             # TA 在我哪只手边（脸朝着台下）
	var U: float = (H * f.scale.x + mate.height * mate.scale.x) * 0.5
	var low: float = minf(H * f.scale.x, mate.height * mate.scale.x)
	var a := _beat(u, one[0], one[1], one[2], one[3])
	var b := _beat(u, two[0], two[1], two[2], two[3])
	var held := _beat(u, 1.9, 2.6, 13.6, 14.3) * e
	var up := maxf(_beat(u, one[0] - 0.55, one[0] - 0.05, one[0], one[1] - 0.1), _beat(u, two[0] - 0.75, two[0] - 0.10, two[0], two[1] - 0.1))
	up = maxf(up, 0.92 * _beat(u, 6.3, 6.9, 7.3, 7.8))     # 当中再举一回：给最后一排看
	var y := lerpf(0.480, 0.840, up) - 0.135 * maxf(a, b)
	var at := (mine + his) * 0.5
	at.y = mine.y + low * y
	at.z = maxf(mine.z, his.z) + U * (0.035 + 0.075 * up + 0.085 * maxf(a, b))
	last.clasp = at
	last.held = held
	var own: Vector3 = (f.j.root as Node3D).global_transform.affine_inverse() * at
	var under: bool = f.role == "qing"       # 他的手在底下托着
	var turn: Basis = (f.j.root as Node3D).global_transform.basis.orthonormalized().inverse()
	var along := turn * (Vector3(sg * 0.55, -0.80, 0.15).lerp(Vector3(sg * 0.25, 0.95, 0.10), up))
	var palm := turn * Vector3(sg * 0.9, 0.0, -0.35 if under else 0.35)
	pursuit._to(p, sg, held, own + turn * Vector3(-sg * 0.006, -0.002 if under else 0.002, -0.003 if under else 0.003) * U, along, palm, Vector3(sg * 0.5, -0.6, -0.6), "palm", "hold")
	# 空着的手：头一躬按胸口；后一躬往外一扬；让 TA 的时候从身前递过去
	pursuit._to(p, -sg, _beat(u, one[0] - 0.4, one[0] + 0.2, one[3] - 0.1, one[3] + 0.5), f._on_chest(Vector3(sg * 0.028, 0.020, 0.0) * H + Vector3(0, 0, _front())), Vector3(sg * 0.88, 0.32, 0.10), Vector3(0, 0, -1.0), Vector3(-sg * 0.9, -0.55, 0.25), "palm", "flat")
	pursuit._to(p, -sg, _beat(u, two[0] - 0.75, two[0] - 0.1, two[0], two[1]), f._on_chest(Vector3(-sg * 0.250, 0.150, 0.070) * H), Vector3(-sg * 0.75, 0.65, 0.15), Vector3(0.0, 0.40, 0.90), Vector3(-sg * 0.6, -0.9, -0.2), "wrist", "open")
	var show: bool = (n % 2 == 0) == (f.role == "qing")    # 这一回谁让谁
	if show:
		pursuit._to(p, -sg, give, f._on_chest(Vector3(-sg * 0.010, -0.020, 0.200) * H), Vector3(sg * 0.90, 0.10, 0.30), Vector3(0.0, 0.85, 0.45), Vector3(-sg * 0.9, -0.8, 0.1), "wrist", "open")
	else:
		f._bend(p, 0.20 * give * absf(sin((u - 11.9) * 1.9)), 0.0, 0.0, 0.8)
		pursuit._to(p, -sg, give, f._on_chest(Vector3(sg * 0.028, 0.020, 0.0) * H + Vector3(0, 0, _front())), Vector3(sg * 0.88, 0.32, 0.10), Vector3(0, 0, -1.0), Vector3(-sg * 0.9, -0.55, 0.25), "palm", "flat")
	var glance := maxf(_beat(u, 5.6, 5.9, 6.4, 6.8), give * float(show))
	_add(p, "neck", Vector3(0.0, sg * 0.42 * glance, 0.0))
	_add(p, "head", Vector3(0.0, sg * 0.20 * glance, 0.0))
	last.glance = sg * glance


# ======================================================================
# 脸
# ======================================================================

func _face(p: Dictionary, u: float, e: float, pose: float, bow: float, slow: float, left: float, right: float, far: float, give: float, gone: float, raw: float, puff: float, mate: Node3D) -> void:
	var grin := smoothstep(1.2, 2.2, u)
	p.smile = lerpf(float(p.get("smile", 0.5)), lerpf(0.55, 0.92, grin), e)
	p.happy = lerpf(float(p.get("happy", 0.2)), 0.25 + 0.45 * maxf(maxf(left, right), maxf(far, give)) + 0.30 * _beat(u, 5.2, 5.7, 6.2, 6.8), e)
	p.open = lerpf(float(p.get("open", 0.2)), 0.10 + 0.26 * maxf(puff, 0.0) + 0.30 * far + 0.20 * give, e) * (1.0 - 0.8 * slow)
	p.brow_up = 0.25 * pose + 0.45 * far + 0.20 * grin
	p.brow_knit = 0.0
	p.flush = 0.30 * e
	p.blink = 0.80 * slow
	var look := Vector2(0.0, 0.10 * pose + 0.30 * far - 0.85 * slow) + Vector2(0.45, 0.0) * left - Vector2(0.45, 0.0) * right
	if mate != null:
		look.x += 0.6 * float(last.get("glance", 0.0))
	p.look = (p.get("look", Vector2.ZERO) as Vector2).lerp(look, e)
	if gone > 0.0:
		var oh := raw * _beat(u, 3.2, 3.45, 3.8, 4.2)
		p.wide = 0.8 * oh
		p.round = 0.5 * oh
		p.open = maxf(float(p.open), 0.35 * oh)
		p.brow_up = maxf(float(p.brow_up), 0.8 * oh)
		p.smile = lerpf(float(p.smile), 0.2, oh)


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)
