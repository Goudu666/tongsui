extends SceneTree
## 站、走、跑：三挡怎么换（actor.gd 的 PACE）、十个人平常走的步频步宽摆臂（walks3d.gd）、原地转身谁先动、每一种站法手脚放得对不对（stands3d.gd）、
## 两个人不同时演同一出小动作。真人的数从哪来见 docs/MOTION.md「走法」
##   godot --headless --path client -s res://tests/unit_walk.gd [-- --say]
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Walks := preload("res://scripts/world3d/walks3d.gd")
const Carry := preload("res://scripts/world3d/carry3d.gd")
const Stands := preload("res://scripts/world3d/stands3d.gd")
const HUG := 0.055  ## 抱着自己的时候，两条小臂至少隔身高的这么多（大人九厘多，一条冬天的袖子）
const Fidgets := preload("res://scripts/world3d/fidgets3d.gd")
const Actor := preload("res://scripts/world/actor.gd")
const DT := 1.0 / 60.0
var bad := 0
var say := false


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _initialize() -> void:
	await process_frame
	say = "--say" in OS.get_cmdline_user_args()
	Figure.humans = true
	_gears()
	for who: String in Walks.BASE:
		var f: Node3D = Figure.new()
		root.add_child(f)
		f.build(who.get_slice("_", 0), who.get_slice("_", 1))
		f.set_process(false)
		# 动作的起点平时按对象编号取，多建一个东西就换一处；49 处里有 1 处，转身时少年正好瞟了一眼别处，头就不算先到。钉住
		f._seed = 0.1 + float(f.role.length()) * 1.3 + float(f.stage.length()) * 0.7
		_cycle(f, who)
		_carries(f, who)
		_turn(f, who)
		_stands(f, who)
		_hug(f, who)
		for gear: float in [1.2] if f.stage == "old" else [1.2, 2.8]:
			_set_off(f, who, gear)
		f.free()
	_apart()
	print("✓ 站、走、跑" if bad == 0 else "✗ 站、走、跑：%d 处" % bad)
	quit(1 if bad else 0)


## 起步：先迈没吃重的那只脚，0.05 秒以后才离地（胯先挪过去），两只脚都不许踩进地里。每种站法各迈一回
func _set_off(f: Node3D, who: String, pace: float) -> void:
	var deck: RefCounted = f._actor().deck
	var worst := [9.0, 0.0]      # 最早离地、最晚离地
	for name: String in ([""] + Stands.OF[who]):
		f.walking = false
		f.follow(Vector3.ZERO, DT, false, true)
		f.animate(DT)
		deck.stand = name
		deck.only("", f._since * f._actor().pace)
		for i in 60:
			f.animate(DT)
		var goal := Vector3.ZERO
		var heavy := float(f._pose.get("x", 0.0))
		var off := ""
		var sole := {}
		for n: String in ["l", "r"]:
			sole[n] = _sole(f, n)
		var lift := -1.0
		for i in 24:
			goal.x += pace * DT
			f._runs = pace > 2.0
			f.position = f.follow(goal, DT, true)
			f.animate(DT)
			if off == "":
				off = "r" if f._off_left else "l"
				if absf(heavy) > 0.012:
					_need(f._off_left == (heavy > 0.0), "%s 从「%s」起步：先迈了吃重的那只脚" % [who, name])
			sole[off] = minf(sole[off], _sole(f, off))      # 站着时脚尖点地的，脚踝本来就高，先落下来再提
			if lift < 0.0 and _sole(f, off) > sole[off] + 0.012:
				lift = i * DT
			for n: String in ["l", "r"]:
				_need(_sole(f, n) > -0.030, "%s 从「%s」起步 %.1f：%s 脚踩进地里 %.0f 毫米" % [who, name, pace, n, -1000.0 * _sole(f, n)])
		worst = [minf(worst[0], lift), maxf(worst[1], lift)]
		f.position = Vector3.ZERO
	deck.stand = ""
	f.walking = false
	f._runs = false
	if say:
		print("%-16s 起步 %.1f 米每秒：没吃重的那只脚 %.2f 到 %.2f 秒离地" % [who, pace, worst[0], worst[1]])
	_need(worst[0] >= 0.05 and worst[1] <= 0.20, "%s 起步 %.1f：没吃重的那只脚 %.2f 到 %.2f 秒离地，该在 0.05 到 0.20" % [who, pace, worst[0], worst[1]])


## 脚踝比踩平时高多少（米）
func _sole(f: Node3D, n: String) -> float:
	return (f._rel(f.j["an_" + n]).origin as Vector3).y - float(f._spec.ankle)


## 走了多久、第一秒走了多远
func _trip(stage: String, far: float, taps := 1) -> Dictionary:
	var a := Actor.new()
	a.is_local = true
	a.stage = stage
	a.position = Vector2.ZERO
	a.walk_target = Vector2(far, 0)
	var first := 0.0
	var secs := 0.0
	for i in 60 * 30:
		if i == 12 and taps > 1:
			a.walk_target = Vector2(far, 0)
		a._t += DT
		a.advance(DT)
		if i == 59:
			first = a.position.x
		if a.position.is_equal_approx(Vector2(far, 0)):
			secs = i * DT
			break
	a.free()
	return {"first": first, "secs": secs}


func _gears() -> void:
	for stage: String in Actor.PACE:
		var p: Dictionary = Actor.PACE[stage]
		_need(p.walk < p.jog and p.jog < p.run and p.run <= Actor.WALK_SPEED, "%s：三挡得一挡比一挡快，都不过限速" % stage)
		var near := _trip(stage, float(p.far[0]) - 10.0)
		var far := _trip(stage, 1600.0)
		_need(absf(near.first - minf(p.walk, float(p.far[0]) - 10.0)) < 1.0, "%s：几步远的地方该走着去，头一秒走了 %.0f" % [stage, near.first])
		_need(absf(far.first - p.run) < 1.0, "%s：远的地方该跑着去，头一秒走了 %.0f" % [stage, far.first])
		_need(near.secs > 0.0 and near.secs < 3.4 and far.secs > 0.0 and far.secs < 7.5, "%s：别让人干等：近的 %.1f 秒，远的 %.1f 秒" % [stage, near.secs, far.secs])
	_need(_trip("young", 400.0, 2).secs < _trip("young", 400.0).secs - 0.5, "走着的时候紧跟着再点一下，该快起来")


## 平常走一趟：步频、步宽、头上下、两只胳膊
func _cycle(f: Node3D, who: String) -> void:
	var v: float = Walks.BASE[who].v
	var goal := Vector3.ZERO
	f._trip = 0
	if (Walks.BASE[who].carry as Array)[0] != "swing":
		f._trip = (Walks.BASE[who].carry as Array).find("swing")
	f.follow(goal, DT, false, true)
	f.heading = PI * 0.5
	var head := Vector2(INF, -INF)
	var arm := {"l": Vector2(INF, -INF), "r": Vector2(INF, -INF)}
	var wide := 0.0
	var n := 0
	for i in 420:
		goal.x += v * DT
		f.position = f.follow(goal, DT, true)
		f.animate(DT)
		if i < 180:
			continue
		n += 1
		var y: float = (f.j.head as Node3D).global_position.y
		head = Vector2(minf(head.x, y), maxf(head.y, y))
		wide += absf((f.j.an_l as Node3D).global_position.z - (f.j.an_r as Node3D).global_position.z)
		for k: String in arm:
			var d: Vector3 = (f.j["hand_" + k] as Node3D).global_position - (f.j["sh_" + k] as Node3D).global_position
			var a := rad_to_deg(atan2(d.x, -d.y))
			arm[k] = Vector2(minf(arm[k].x, a), maxf(arm[k].y, a))
	var beat: float = v / f._stride_len() * 120.0
	var bob := (head.y - head.x) * 1000.0
	wide = wide / n * 100.0
	var held: bool = f.bag != null and f.bag.holding()
	var sw := minf(arm.l.y - arm.l.x, arm.r.y - arm.r.x) if not held else maxf(arm.l.y - arm.l.x, arm.r.y - arm.r.x)      # 拎着包的那只手不大甩
	if say:
		print("%-16s %.2f 米/秒  一分钟 %3.0f 步  头上下 %2.0f 毫米  步宽 %2.0f 厘米  摆臂 %2.0f 度" % [who, v, beat, bob, wide, sw])
	var kid := who.ends_with("childhood")
	_need(not f._runs, "%s：平常走不该跑起来" % who)
	_need(beat > 100.0 and beat < (145.0 if kid else 125.0), "%s：一分钟 %.0f 步" % [who, beat])
	_need(bob > 22.0 and bob < 62.0, "%s：头上下 %.0f 毫米，太平像在滑，太大像在蹦" % [who, bob])
	_need(wide < 12.0, "%s：两脚横着隔 %.0f 厘米，叉着腿走" % [who, wide])
	_need(sw > 20.0, "%s：甩着手走的时候，空着的胳膊都得甩开，%.0f 度" % [who, sw])
	f.heading = INF
	for i in 90:
		f.position = f.follow(goal, DT, false)
		f.animate(DT)


## 每一种手的放法都走一段：手碰得到该碰的地方，两只脚轮着踩得到地
func _carries(f: Node3D, who: String) -> void:
	var list: Array = Walks.BASE[who].carry
	for k in list.size():
		var goal: Vector3 = f.position
		f._trip = k
		f.air = {"inside": true} if f.bag != null and f.bag.clashes(list[k]) else {}     # 背着琴不抱后脑勺，那一种在屋里量
		f.heading = PI * 0.5
		var off := 0.0
		var low := {"l": INF, "r": INF}
		for i in 150:
			goal.x += float(Walks.BASE[who].v) * DT
			f.position = f.follow(goal, DT, true)
			f.animate(DT)
			if i < 60:
				continue
			for n: String in low:
				low[n] = minf(low[n], (f._rel(f.j["an_" + n]).origin as Vector3).y - float(f._spec.ankle))
				if float(f._pose.get("w_" + n, 0.0)) > 0.98:
					off = maxf(off, ((f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)) as Vector3).distance_to(f._pose["ik_at_" + n]))
		_need(f._carry == str(list[k]), "%s：该是 %s，走成了 %s" % [who, list[k], f._carry])
		_need(off < 0.040, "%s 走路 %s：手差 %.0f 毫米" % [who, list[k], off * 1000.0])
		_need(minf(low.l, low.r) > -0.030 and maxf(low.l, low.r) < 0.030, "%s 走路 %s：脚最低 %.0f、%.0f 毫米" % [who, list[k], low.l * 1000.0, low.r * 1000.0])
		f.heading = INF
		for i in 60:
			f.position = f.follow(goal, DT, false)
			f.animate(DT)


## 原地转身：头先到，胯随后，两只脚最后，一前一后
func _turn(f: Node3D, who: String) -> void:
	f._actor().deck.only("", f._since * f._actor().pace)
	for i in 60:
		f.animate(DT)
	var from: float = f._yaw
	f.dir = -f.dir
	var half := {}
	var was := {}
	var yaw := func(n: String) -> float:
		var z: Vector3 = (f.j[n] as Node3D).global_basis.z
		return atan2(z.x, z.z)
	for n: String in ["head", "hips", "an_l", "an_r"]:
		was[n] = yaw.call(n)
	var log := {"head": [], "hips": [], "an_l": [], "an_r": []}
	for i in 60:
		f.animate(DT)
		for n: String in log:
			log[n].append(absf(angle_difference(was[n], yaw.call(n))))
	for n: String in log:
		var end: float = log[n][-1]
		for i in log[n].size():
			if log[n][i] > end * 0.5:
				half[n] = i * DT
				break
	if say:
		print("%-16s 转到一半：头 %.2f 胯 %.2f 脚 %.2f / %.2f 秒" % [who, half.head, half.hips, minf(half.an_l, half.an_r), maxf(half.an_l, half.an_r)])
	_need(absf(angle_difference(from, f._yaw)) > 0.6, "%s：没转过去" % who)
	_need(half.head < half.hips and half.hips < maxf(half.an_l, half.an_r) and absf(half.an_l - half.an_r) > 0.08, "%s：转身该头先、胯跟、脚一前一后：%s" % [who, half])


func _stands(f: Node3D, who: String) -> void:
	var names: Array = Stands.OF[who].duplicate()
	names.append_array(Carry.OF[who].get("stands", []))      # 拎着包才有的那几种
	for name: String in names:
		var deck: RefCounted = f._actor().deck
		deck.stand = name
		deck.only("", f._since * f._actor().pace)
		for i in 75:
			f.animate(DT)
		for n: String in ["l", "r"]:
			var low: float = (f._rel(f.j["an_" + n]).origin as Vector3).y - float(f._spec.ankle)
			_need(low > -0.02 and low < 0.11, "%s 站法 %s：%s 脚离地 %.0f 毫米" % [who, name, n, low * 1000.0])
			if float(f._pose.get("w_" + n, 0.0)) > 0.98:
				var got: Vector3 = f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)
				_need(got.distance_to(f._pose["ik_at_" + n]) < 0.035, "%s 站法 %s：%s 手差 %.0f 毫米" % [who, name, n, got.distance_to(f._pose["ik_at_" + n]) * 1000.0])
		deck.stand = ""


## 冷得抱着自己：两条小臂一里一外，不许对穿（量肘到腕两条线段离得最近的地方）
func _hug(f: Node3D, who: String) -> void:
	var deck: RefCounted = f._actor().deck
	deck.stand = ""
	deck.only("stamp", f._since * f._actor().pace)
	var near := 9.0
	for i in 115:
		f.animate(DT)
		if i < 58:
			continue     # 胳膊正抬上来，两只手从对方跟前掠过去那一下不算；等抱住了再量
		var s := []
		for n: String in ["l", "r"]:
			s.append(f._rel(f.j["el_" + n]).origin)
			s.append(f._rel(f.j["hand_" + n]).origin)
		var q := Geometry3D.get_closest_points_between_segments(s[0], s[1], s[2], s[3])
		near = minf(near, q[0].distance_to(q[1]))
	_need(near > HUG * f.height, "%s 抱着自己：两条小臂只隔 %.0f 毫米，对穿了" % [who, near * 1000.0])
	deck.only("", f._since * f._actor().pace)


## 挨着站的两个人，发牌的时候不发对方手上那一出
func _apart() -> void:
	var q: Node3D = Figure.new()
	var m: Node3D = Figure.new()
	for p: Array in [[q, "qing"], [m, "mei"]]:
		root.add_child(p[0])
		p[0].build(p[1], "young")
		p[0].set_process(false)
	q.partner = m
	m.partner = q
	var same := 0
	for i in 200:
		q._actor().deck._deal(false)
		m._actor().deck._deal(false)
		same += int(q._actor().deck.now == m._actor().deck.now)
	_need(same == 0, "两百回里有 %d 回两个人演同一出" % same)
	q.free()
	m.free()
