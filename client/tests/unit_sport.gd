extends "res://tests/unit_pursuit.gd"
## 羽毛球（birdie3d.gd）和游泳（swim3d.gd）。球：碰球那一刻球就在拍面上，拍头最快在碰球前后，脚踩着地不滑，没接着的会去捡；
## 水：来回游的路线接得上，换气那一下嘴在水面上，别的时候人不飞出来，两个人并排照一个钟。--say 把数全打出来
##   godot --headless --path client -s res://tests/unit_sport.gd -- --say [--stage=teen]
const Swim := preload("res://scripts/world3d/swim3d.gd")
const Gear := preload("res://scripts/world3d/gear3d.gd")


func _which() -> Array:
	return ["birdie"]


func _rest() -> void:
	for stage: String in STAGES:
		for skill: float in [0.0, 0.9]:
			_solo(stage, skill)
			_pair(stage, skill)
	_strokes()
	_lengths()
	_shoots()
	_aims()
	_goggles()


## 来练投篮的多半在投，来练拍球的一个不投
func _aims() -> void:
	var n := {}
	for way: String in ["", "sp_bk_drib", "sp_bk_shoot"]:
		var f := _build("mei", "young")
		f.way = way
		f.skill = 0.6
		var was := ""
		for i in int(600.0 / 0.25):
			var now: String = f._everyday().pursuit._now("dribble", i * 0.25).name
			if now == "shoot" and was != "shoot":
				n[way] = int(n.get(way, 0)) + 1
			was = now
		f.free()
	if say:
		print("十分钟投几回（一回两个）：%s" % n)
	_need(int(n.get("sp_bk_drib", 0)) == 0 and int(n.get("sp_bk_shoot", 0)) > 40 and int(n.get("", 0)) in range(5, 30), "投篮的次数不对：%s" % n)


## 投篮：托着、接着的时候两只手都贴在球上；球在天上飞的是抛物线，不跳；老人不离地，别人离地不高过两个拳头
func _shoots() -> void:
	for who: String in ["qing", "mei"]:
		for stage: String in STAGES:
			for sd: float in [0.1, 0.45, 0.8]:
				var f := _build(who, stage, 1 if sd < 0.5 else -1)
				f._seed = sd
				f.skill = 1.0 - sd
				_start(f, "dribble")
				var p: RefCounted = f._everyday().pursuit
				p.only("dribble", "shoot")
				var near := -1.0 if sd < 0.5 else 1.0
				var off := 0.0
				var hop := 0.0
				var fast := 0.0
				var tall := 0.0
				var was := Vector3.INF
				for i in int(5.0 / DT):
					f.animate(DT)
					var now: Dictionary = p._now("dribble", f.loop_t)
					var u := float(now.u)
					if now.name != "shoot" or u < 0.75 or u > 5.0:
						continue
					var s: Dictionary = p._shot(u, near)
					var ball: Vector3 = f._pose.prop_at
					if was.x < 1e6:
						fast = maxf(fast, was.distance_to(ball) / DT)
					was = ball
					tall = maxf(tall, ball.y / f.height)
					hop = maxf(hop, minf(_sole(f, "l"), _sole(f, "r")))
					if float(s.free) > 0.0 or float(s.gaze) > 0.3:
						continue
					for n: String in ["l", "r"]:
						off = maxf(off, ((f._rel(f.j["hand_" + n]) as Transform3D) * (f._pose["ik_of_" + n] as Vector3)).distance_to(f._pose["ik_at_" + n]))
				if say:
					print("%s %s 投篮：手离球 %.0f 毫米，离地 %.0f，球最高到身高的 %.2f，最快一秒 %.1f 米" % [who, stage, off * 1000.0, hop * 1000.0, tall, fast])
				_need(off < 0.075, "%s %s 投篮：手离球 %.0f 毫米" % [who, stage, off * 1000.0])
				_need(fast < 6.0, "%s %s 投篮：球一秒跑了 %.1f 米" % [who, stage, fast])
				_need(tall > 1.25, "%s %s 投篮：球没出手" % [who, stage])
				_need(hop < (0.02 if stage == "old" else 0.20), "%s %s 投篮：离地 %.0f 毫米" % [who, stage, hop * 1000.0])
				f.free()


func _sweet(f: Node3D) -> Vector3:
	return (f.props.racket as Node3D).global_transform * Vector3(0, Gear.SWEET * f.height, 0)


func _ball(f: Node3D) -> Vector3:
	return (f.j.root as Node3D).global_transform * (f.props.shuttle as Node3D).position


func _solo(stage: String, skill: float) -> void:
	var f := _build("mei", stage)
	f.skill = skill
	f.loop = "kick"
	f.live = "birdie"
	_play("%s 颠球 %.1f" % [stage, skill], [f], 26.0)
	f.free()


func _pair(stage: String, skill: float) -> void:
	var a := _build("qing", stage, 1)
	var b := _build("mei", stage, -1)
	a.position.x = -Pursuit.Birdie.FAR
	b.position.x = Pursuit.Birdie.FAR
	for f: Node3D in [a, b]:
		f.skill = skill
		f.loop = "kick"
		f.live = "birdie"
	a.vs = b
	b.vs = a
	_play("%s 对打 %.1f" % [stage, skill], [a, b], 40.0)
	a.free()
	b.free()


## 演 long 秒，按单子上的时刻一下一下对。手和东西都过弹簧，慢 LAG 秒，照慢了的那一刻量
func _play(label: String, who: Array, long: float) -> void:
	var f: Node3D = who[0]
	var book: RefCounted = f._everyday().pursuit.birdie
	var worst := 0.0
	var hits := 0
	var most := 0
	var drops := 0
	var slip := 0.0
	var hand := 0.0
	var peak: Array = []
	var was := {}
	var fast := {}
	var seen := {}
	var miss := {}        ## 碰球前后三帧里最近的一回：拍头一帧就走三十厘米，单看一帧看不准
	var how := {}
	for i in int(long / DT):
		var t := i * DT
		for g: Node3D in who:
			g.vs_t = t
		for g: Node3D in who:
			g.animate(DT)
		var clock: float = t if who.size() > 1 else f.loop_t
		if i < 90:
			continue
		var ball := Vector3.INF
		for g: Node3D in who:
			if g.props.has("shuttle") and (g.props.shuttle as Node3D).visible:
				ball = _ball(g)
				_need(ball.is_finite() and ball.y > -0.02 and ball.y < 4.2 * f.height, "%s：球飞到 %s" % [label, ball])
		_need(ball != Vector3.INF, "%s：第 %.2f 秒球没了" % [label, t])
		for k in who.size():
			var g: Node3D = who[k]
			var at := _sweet(g)
			for n: String in ["l", "r"]:
				var foot: Vector3 = (g.j["an_" + n] as Node3D).global_position
				var key := "%d%s" % [k, n]
				if was.has(key) and _sole(g, n) < 0.012 and float(was[key + "low"]) < 0.012:
					var d: Vector3 = foot - was[key]
					slip = maxf(slip, Vector2(d.x, d.z).length() / DT)
				was[key] = foot
				was[key + "low"] = _sole(g, n)
			hand = maxf(hand, ((g.j["hand_l" if g.dir < 0 else "hand_r"] as Node3D).global_position).distance_to((g.props.racket as Node3D).global_position) / g.scale.x if g.dir != 0 else 0.0)
			var far: Vector3 = ball - at
			var near := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, was.get("f%d" % k, far), far).length() / g.scale.x      # 两帧当中也算：拍头一帧就走三十厘米
			was["f%d" % k] = far
			var speed := (at - (was.get("s%d" % k, at) as Vector3)).length() / DT
			was["s%d" % k] = at
			for one: Dictionary in book._shots:
				if int(one.by) != k or one.how == "pick" or i < 90 + int(0.2 / DT):
					continue
				if float(one.t) + Pursuit.Birdie.LAG > clock - t + long - DT * 3.0:
					continue        # 收场的时候拍子才抡到一半，这一下不算
				var u: float = clock - float(one.t) - Pursuit.Birdie.LAG
				if absf(u) > 0.13:
					continue
				var id := "%d %.4f" % [k, one.t]
				var top: Array = fast.get(id, [0.0, 0.0, one.how])
				if speed > float(top[0]):
					fast[id] = [speed, u, one.how]
				if absf(u) < DT * 1.6 and not one.get("miss", false):
					miss[id] = minf(miss.get(id, INF), near)
					how[id] = one.how
				if absf(u) <= DT * 0.51 and not seen.has(id):
					seen[id] = true
					most = maxi(most, int(one.n))
					if one.get("miss", false):
						drops += 1
					else:
						hits += 1
	var worse := ""
	for id: String in miss:
		if float(miss[id]) > worst:
			worst = miss[id]
			worse = how[id]
	var over: Array = []
	for id: String in fast:
		var top: Array = fast[id]
		if top[2] == "over":
			over.append(float(top[0]))
			peak.append(float(top[1]))
	var mean := func(q: Array) -> float: return q.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / maxf(q.size(), 1.0)
	if say:
		print("%-24s 碰球 %2d 下，最长一串 %2d，没接着 %d；球离拍面最远 %3.0f 毫米（%s），手离握把 %3.0f 毫米，脚滑 %.2f 米每秒；头顶球拍头 %.1f 米每秒，最快在碰球 %+.0f 毫秒" % [label, hits, most, drops, worst * 1000.0, worse, hand * 1000.0, slip, mean.call(over), 1000.0 * mean.call(peak)])
	_need(hits > long / 4.0, "%s：%.0f 秒才碰了 %d 下球" % [label, long, hits])
	_need(worst < 0.18, "%s：碰球那一刻球离拍面 %.0f 毫米" % [label, worst * 1000.0])
	if f.skill < 0.1:
		_need(drops > 0, "%s：生手一个也没漏" % label)
	else:
		_need(most >= 8, "%s：熟手最多才连着打 %d 下" % [label, most])


## 每一种游法在每个岁数身上摆一遍：手够得着，胯不出水面，头在水面上下
func _strokes() -> void:
	for stage: String in STAGES:
		for way: String in ["sp_sw_frog", "sp_sw_free", "sp_sw_float", "sp_sw_wade", "sp_sw_dip", "sp_sw_teach"]:
			for skill: float in [0.0, 0.9]:
				var f := _build("mei", stage)
				f.way = way
				f.skill = skill
				f.loop = "kick"
				f.live = "swim"
				var pool: Swim = f._everyday().pool()
				var mouth := -INF
				var hips := -INF
				var under := INF
				var kind := ""
				for i in int(16.0 / DT):
					pool.spot = {"st": "in", "two": false}
					pool.step(DT, 2.6)
					f.animate(DT)
					pool.splashes.clear()
					for n: String in ["head", "hips", "hand_l", "hand_r", "an_l", "an_r"]:
						_need((f.j[n] as Node3D).global_position.is_finite(), "%s %s：%s 飞了" % [stage, way, n])
					if pool.go > 0.98:
						kind = pool.stroke()
						var head: Vector3 = f._on_head(Vector3(0, -0.5, 0.9))
						head = (f.j.root as Node3D).transform * head
						mouth = maxf(mouth, head.y)
						under = minf(under, head.y)
						hips = maxf(hips, ((f.j.root as Node3D).transform * (f._rel(f.j.hips).origin as Vector3)).y)
				if kind != "" and say:
					print("%-10s %-7s %.1f：嘴最高离水面 %+.2f 米，最低 %+.2f；胯最高 %+.2f" % [stage, kind, skill, mouth, under, hips])
				if kind != "":
					_need(mouth > 0.0, "%s %s：一直没换上气，嘴最高在水面下 %.2f 米" % [stage, kind, -mouth])
					_need(kind == "wade" or hips < 0.12, "%s %s：胯露出水面 %.2f 米" % [stage, kind, hips])
				f.free()


## 路线：一帧一帧接得上，不出道；两个人照一个钟
func _lengths() -> void:
	var a := _build("qing", "young")
	var b := _build("mei", "young", -1)
	for f: Node3D in [a, b]:
		f.way = "sp_sw_free"
		f.skill = 0.7
	var pa: Swim = a._everyday().pool()
	var pb: Swim = b._everyday().pool()
	var was := pa.step(0.0, 2.6)
	var laps := 0
	var still := true
	for i in int(90.0 / DT):
		pa.spot = {"st": "in", "two": true, "pal": null}
		pb.spot = {"st": "in", "two": true, "pal": pa}
		var off := pa.step(DT, 2.6)
		var mate := pb.step(DT, 2.6)
		_need(off.distance_to(was) < 3.2 * DT, "游泳：一帧跳了 %.0f 毫米" % (off.distance_to(was) * 1000.0))
		_need(absf(off.x) < 2.7 and absf(off.z) < 1.4, "游泳：游出道了 %s" % off)
		_need(off.distance_to(mate) < 0.10, "游泳：并排的两个人差了 %.2f 米" % off.distance_to(mate))
		if still and pa.go > 0.9:
			laps += 1
		still = pa.go < 0.5 or still and pa.go <= 0.9
		was = off
	_need(laps >= 2, "游泳：一分半钟只游了 %d 趟" % laps)
	a.free()
	b.free()


## 泳镜：十身泳衣都有。埋脸游的时候罩在眼睛上，别的时候在额头上；拉上拉下那一下手得在镜子旁边，不是自己飞上去的
func _goggles() -> void:
	for who: String in ["qing", "mei"]:
		for stage: String in STAGES:
			for way: String in ["sp_sw_free", "sp_sw_frog", "sp_sw_float"]:
				var f := Figure.new()
				root.add_child(f)
				f.build(who, stage, {"season": "swim"})
				f.set_process(false)
				_need(f.goggles != null, "%s %s 的泳衣没有泳镜" % [who, stage])
				if f.goggles == null:
					f.free()
					continue
				f.way = way
				f.skill = 0.8
				f.loop = "exercise"
				f.live = "swim"
				var pool: Swim = f._everyday().pool()
				var pulls := 0
				var wrong := 0
				var off := 0.0
				var was: float = f.goggles.lift
				for i in int(70.0 / DT):
					pool.spot = {"st": "in", "two": false, "pal": null}
					pool.step(DT, 2.6)
					f.animate(DT)
					var k: float = f.goggles.lift
					var face := way != "sp_sw_float"
					if pool.go > 0.9 and absf(k - (0.0 if face else 1.0)) > 0.01:
						wrong += 1
					if (k >= 0.5) != (was >= 0.5):
						pulls += 1
						for n: String in ["l", "r"]:
							if f._pose.has("ik_at_" + n):
								var at: Vector3 = (f._rel(f.j["hand_" + n]) as Transform3D) * (f._pose["ik_of_" + n] as Vector3)
								off = maxf(off, at.distance_to(f._pose["ik_at_" + n]))
							else:
								off = 9.0
					was = k
				if say:
					print("%s %s %s 泳镜：拉了 %d 回，手差 %.0f 毫米，不该在那儿的 %d 帧" % [who, stage, way, pulls, off * 1000.0, wrong])
				_need(wrong == 0, "%s %s %s：游着的时候泳镜不在该在的地方，%d 帧" % [who, stage, way, wrong])
				_need(off < 0.06, "%s %s %s：拉泳镜手差 %.0f 毫米" % [who, stage, way, off * 1000.0])
				_need(pulls >= 2 if way != "sp_sw_float" else pulls == 0, "%s %s %s：泳镜拉了 %d 回" % [who, stage, way, pulls])
				f.free()
