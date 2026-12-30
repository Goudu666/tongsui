extends SceneTree
## 站着的小动作（fidgets3d.gd）、对手戏（duo3d.gd）、各处的日常（daily3d.gd）和跑步：一出一出演完，边演边量。
## 脚不陷地、站定了不悬空，手碰得到该碰的地方，朝左朝右是镜像；跑起来有腾空、脚不打滑，停下来不倒退。--say 把数全打出来
##   godot --headless --path client -s res://tests/unit_moves.gd -- --say
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Fidgets := preload("res://scripts/world3d/fidgets3d.gd")
const Duo := preload("res://scripts/world3d/duo3d.gd")
const DT := 1.0 / 30.0
const STAGES := ["childhood", "teen", "young", "middle", "old"]   ## --stage= 只量一个
const HOPS := ["spin", "hop", "jog", "laps"]          # 本来就要离地的
var bad := 0
var say := false


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _build(role: String, stage: String, dir := 1) -> Node3D:
	var f: Node3D = Figure.new()
	root.add_child(f)
	f.build(role, stage)
	f.set_process(false)
	f.dir = dir
	f.animate(0.001)
	return f


## 鞋底最低的地方离地多少米：脚跟和脚尖里低的那个
func _sole(f: Node3D, n: String) -> float:
	var foot: Transform3D = f._rel(f.j["an_" + n])
	var toe: Transform3D = f._rel(f.j["ft_" + n])
	return minf(foot.origin.y - float(f._spec.ankle), toe.origin.y - float(f._spec.ankle) * 0.30)


## 边演边量，每样记最坏的一下和它在第几秒
func _watch(m: Dictionary, f: Node3D, t: float) -> void:
	var lo := minf(_sole(f, "l"), _sole(f, "r"))
	if lo < float(m.get("low", INF)):
		m.low = lo
		m.low_t = t
	if lo > float(m.get("high", 0.0)):
		m.high = lo
		m.high_t = t
	m.up = float(m.get("up", 0.0)) + DT if lo > 0.03 else 0.0
	m.hung = maxf(m.get("hung", 0.0), m.up)
	for n: String in ["l", "r"]:
		if float(f._pose.get("w_" + n, 0.0)) > 0.98 and f.speed_of("y") < 0.05 and f.speed_of("ik_at_" + n) < 0.05:
			var got: Vector3 = f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)
			var e := got.distance_to(f._pose["ik_at_" + n])
			if e > float(m.get("miss", 0.0)):
				m.miss = e
				m.miss_t = t


func _judge(m: Dictionary, what: String, hops: bool, reach := 0.030) -> void:
	if say:
		print("%-32s 陷地 %4.0f（%.1f 秒）  悬空 %4.0f（%.1f 秒）  手差 %4.0f（%.1f 秒）  镜像差 %4.0f 毫米" % [what, -float(m.low) * 1000.0, m.low_t, float(m.get("high", 0.0)) * 1000.0, m.get("high_t", 0.0), m.get("miss", 0.0) * 1000.0, m.get("miss_t", 0.0), m.get("skew", 0.0) * 1000.0])
	_need(m.low > -0.028, "%s：脚陷进地里 %.0f 毫米" % [what, -float(m.low) * 1000.0])
	_need(hops or float(m.get("high", 0.0)) < 0.045, "%s：两只脚都离地 %.0f 毫米" % [what, float(m.get("high", 0.0)) * 1000.0])
	_need(float(m.get("hung", 0.0)) < 0.5, "%s：人挂在半空 %.1f 秒没落地" % [what, m.get("hung", 0.0)])
	_need(float(m.get("miss", 0.0)) < reach, "%s：手离该碰的地方差 %.0f 毫米" % [what, float(m.get("miss", 0.0)) * 1000.0])
	# 小孩站着左右晃，朝左朝右晃的先后不分，多留一点
	_need(float(m.get("skew", 0.0)) < (0.13 if what.begins_with("childhood") else 0.06), "%s：朝左朝右不是镜像，差 %.0f 毫米" % [what, float(m.get("skew", 0.0)) * 1000.0])


func _skew(a: Node3D, b: Node3D) -> float:
	var worst := 0.0
	for k: Array in [["hand_r", "hand_l"], ["an_r", "an_l"], ["head", "head"]]:
		var p: Vector3 = a._rel(a.j[k[0]]).origin
		var q: Vector3 = b._rel(b.j[k[1]]).origin
		worst = maxf(worst, p.distance_to(Vector3(-q.x, q.y, q.z)))
	return worst


## 有没有手挡在脸前头：手掌中间落在脸的宽窄、高低里头，又在脸的前面
func _masks(f: Node3D) -> bool:
	var r: float = f._spec.hr
	var head: Transform3D = f._rel(f.j.head)
	for n: String in ["l", "r"]:
		var at: Vector3 = head.affine_inverse() * (f._rel(f.j["hand_" + n]) * Vector3(0, -0.58 * float(f._spec.hand), 0))
		if absf(at.x) < r * 0.6 and at.z > 0.0 and absf(at.y - float(f._spec.head_c[1])) < r * 0.8:
			return true
	return false


## 哪几个岁数归这一份量。动作多了，一份跑完快要两分钟，后两个岁数分给 unit_moves_late.gd
func _part() -> Array:
	return ["childhood", "teen", "young"]


func _initialize() -> void:
	await process_frame
	say = "--say" in OS.get_cmdline_user_args()
	Figure.humans = true
	var only := _part()
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--stage="):
			only = [s.get_slice("=", 1)]
	for stage: String in STAGES:
		if stage not in only:
			continue
		var who := {}
		for role: String in ["qing", "mei"]:
			who[role] = [_build(role, stage), _build(role, stage, -1)]
			who[role][1]._seed = who[role][0]._seed
			_fidgets(who[role], role, stage)
			_daily(who[role][0], role, stage)
			_run(who[role][0], role, stage)
		_duos(who.qing[0], who.mei[0], stage)
		for role: String in who:
			for f: Node3D in who[role]:
				f.free()
	print("✓ 小动作和对手戏" if bad == 0 else "✗ 小动作和对手戏：%d 处" % bad)
	quit(1 if bad else 0)


func _fidgets(pair: Array, role: String, stage: String) -> void:
	for name: String in Fidgets.DECK:
		var d: Dictionary = Fidgets.DECK[name]
		if not stage in d.at or d.get("who", role) != role:
			continue
		for f: Node3D in pair:
			f._actor().deck.only(name, f._since * f._actor().pace)
		var m := {}
		var secs: float = (0.5 + float(d.len) + 0.6) / float(pair[0]._actor().pace)
		for i in int(secs / DT):
			for f: Node3D in pair:
				f.animate(DT)
			if i * DT * float(pair[0]._actor().pace) < 0.4 + float(d.len):       # 往回收的那一下不量手
				_watch(m, pair[0], i * DT)
			if name == "stretch" and _masks(pair[0]):
				m.mask = float(m.get("mask", 0.0)) + DT
			if i == int(secs * 0.45 / DT):
				m.skew = _skew(pair[0], pair[1])
		_need(float(m.get("mask", 0.0)) == 0.0, "%s %s %s：手从脸前头划过去，挡了 %.2f 秒" % [stage, role, name, m.get("mask", 0.0)])
		_judge(m, "%s %s %s" % [stage, role, name], name in HOPS, 0.060 if name == "skirt" else 0.030)      # 理裙摆是顺着往下抹，不是按住一点


func _daily(f: Node3D, role: String, stage: String) -> void:
	for what: String in Figure.Daily.ALL:
		f.loop = "exercise"
		f.live = what
		f.loop_t = 0.0
		var m := {}
		for i in int(6.0 / DT):
			f.animate(DT)
			if i > 36:
				_watch(m, f, i * DT)
		_judge(m, "%s %s 日常 %s" % [stage, role, what], what in HOPS or what == "dribble", 0.050)      # 拍着球赶上投篮就要起跳；跳多高在 unit_sport.gd 里查
	f.loop = ""
	f.live = ""
	for i in 30:
		f.animate(DT)


func _duos(q: Node3D, g: Node3D, stage: String) -> void:
	for name: String in Duo.SHOW:
		var d: Dictionary = Duo.SHOW[name]
		if not (stage in d.at or name == "pinky"):
			continue
		for turn in 2:
			var gap: float = Duo.gap(name, stage) * (q.height + g.height) * 0.5
			q.position = Vector3(-gap * 0.5, 0, 0)
			g.position = Vector3(gap * 0.5, 0, 0)
			var mq := {}
			var mg := {}
			for f: Node3D in [q, g]:
				f.partner = g if f == q else q
				f.mate = f.partner.position
				f.dir = 1 if f == q else -1
				f.duet = name
				f.duet_n = turn
			for i in int(float(d.len) / DT):
				for f: Node3D in [q, g]:
					f.duet_t = i * DT
					f.animate(DT)
				if i > 8:
					_watch(mq, q, i * DT)
					_watch(mg, g, i * DT)
			_judge(mq, "%s 对手戏 %s 小满 %d" % [stage, name, turn], name == "rps", 0.045)
			_judge(mg, "%s 对手戏 %s 阿蘅 %d" % [stage, name, turn], name == "rps", 0.045)
	for f: Node3D in [q, g]:
		f.duet = ""
		f.partner = null
	for i in 30:
		for f: Node3D in [q, g]:
			f.animate(DT)


## 照游戏里的走速跑：步子由人自己挑，跟真人差不多；踩着地的脚不滑；停下来不往回退
func _run(f: Node3D, role: String, stage: String) -> void:
	const V := 2.54
	var dt := 1.0 / 60.0
	f.dir = 1
	var goal := Vector3.ZERO
	f.position = Vector3.ZERO
	var steps := 0
	var air := 0
	var n := 0
	var slip := 0.0
	var held := 0
	var was := {"l": Vector3.INF, "r": Vector3.INF}
	var beat: float = f.phase
	for i in 240:
		goal.x += V * dt
		f.position = f.follow(goal, dt, true)
		f.animate(dt)
		if i < 90:
			beat = f.phase
			continue
		n += 1
		if f.phase < beat - 0.5:
			steps += 1
		beat = f.phase
		var up := 0
		for s: String in was:
			var h := _sole(f, s)
			var at: Vector3 = f.j["ft_" + s].global_position
			if h > 0.022:
				up += 1
				was[s] = Vector3.INF
			else:
				if is_finite((was[s] as Vector3).x):
					slip += absf(at.x - (was[s] as Vector3).x)
					held += 1
				was[s] = at
		air += int(up == 2)
	var hz := steps / (n * dt)
	var skid := slip / maxf(held * dt, 0.001) / V
	if say:
		print("%s %s 跑：一秒 %.1f 个来回，腾空 %.0f%%，着地的脚滑 %.0f%%（%s）" % [stage, role, hz, 100.0 * air / n, skid * 100.0, "跑" if f._runs else "走"])
	_need(hz > 0.8 and hz < 2.1, "%s %s：步子频率不像人，一秒 %.1f 个来回" % [stage, role, hz])
	_need(not f._runs or air > 0, "%s %s：跑起来没有腾空" % [stage, role])
	_need(skid < (0.30 if f._runs else 0.36), "%s %s：着地的脚在滑，%.0f%%" % [stage, role, skid * 100.0])
	var back := 0.0
	var x: float = f.position.x
	for i in 60:
		f.position = f.follow(goal, dt, false)
		f.animate(dt)
		back = maxf(back, x - f.position.x)
		x = maxf(x, f.position.x)
	_need(back < 0.02, "%s %s：停下来往回退了 %.0f 毫米" % [stage, role, back * 1000.0])
	_need(absf(f.position.x - goal.x) < 0.01, "%s %s：没停在该停的地方" % [stage, role])
	f.position = Vector3.ZERO
	for i in 40:
		f.animate(DT)
