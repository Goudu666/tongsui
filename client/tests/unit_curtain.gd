extends "res://tests/unit_moves.gd"
## 上台跳、谢幕（curtain3d.gd）：一整轮跳完、谢完、再接着跳。谢的时候踩着的脚不打滑，弯下去重心还在脚上，躬真鞠得下去；
## 两个人牵着的手真碰在一块儿，一块儿弯。接回去跳的那一下脚不蹿
##   godot --headless --path client -s res://tests/unit_curtain.gd -- --say
const Curtain := preload("res://scripts/world3d/curtain3d.gd")
const PAIRS := [["young", "young"], ["middle", "middle"], ["old", "old"], ["teen", "teen"], ["childhood", "childhood"], ["old", "middle"]]


func _initialize() -> void:
	await process_frame
	say = "--say" in OS.get_cmdline_user_args()
	Figure.humans = true
	_need(Figure.Daily.live_for("dn_stage", "dance", "") == "show", "上台跳没认成 show")
	for role: String in ["qing", "mei"]:
		for stage: String in STAGES:
			for skill: float in [0.1, 0.9]:
				_solo(role, stage, skill)
	for row: Array in PAIRS:
		_pair(row, row[0] == "middle" or row[0] == "teen")
	if bad == 0:
		print("✓ unit_curtain：谢幕脚站得住、手牵得上")
	quit(1 if bad else 0)


static func _p95(a: Array) -> float:
	a.sort()
	return a[int(a.size() * 0.95)] if not a.is_empty() else 0.0


func _ready_for(f: Node3D, skill: float) -> void:
	f.skill = skill
	f.loop = "exercise"
	f.live = "show"
	f.loop_t = 0.0


func _solo(role: String, stage: String, skill: float) -> void:
	var f := _build(role, stage)
	_ready_for(f, skill)
	f.loop_t = Curtain.DANCE - 1.0
	var slip := []
	var off := []
	var lean := []
	var jump := 0.0
	var deep := 0.0
	var was := {}
	for i in int((Curtain.DANCE + 2.0 * Curtain.SOLO + 1.0) / DT):      # 谢两回：两种鞠躬都演到
		f.animate(DT)
		if i < 30:
			continue
		var last: Dictionary = f._everyday().pursuit.curtain.last
		var feet := {}
		for n: String in ["l", "r"]:
			feet[n] = (f.j.root as Node3D).basis * (f._rel(f.j["an_" + n]) as Transform3D).origin
			if was.has(n):
				var v: float = Vector2(feet[n].x - was[n].x, feet[n].z - was[n].z).length() / DT * 1000.0
				if last.on and last.ground[1.0 if n == "l" else -1.0]:
					slip.append(v)
			if last.on and float(f._pose.get("w_" + n, 0.0)) > 0.98 and f.speed_of("ik_at_" + n) < 0.05:
				off.append((f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)).distance_to(f._pose["ik_at_" + n]) * 1000.0)
		if last.on:
			var chest: Vector3 = (f._rel(f.j.chest) as Transform3D).basis.y.normalized()
			deep = maxf(deep, rad_to_deg(chest.angle_to(Vector3.UP)))
			if last.bow > 0.4:
				# 屁股让到脚后头去，胸口探到脚前头来，两头一抵重心才在脚上
				var hips: Vector3 = (f._rel(f.j.hips) as Transform3D).origin
				var top: Vector3 = (f._rel(f.j.neck) as Transform3D).origin
				var mid: Vector3 = (f.j.root as Node3D).basis.inverse() * ((feet.l + feet.r) * 0.5)
				lean.append((hips.z * 0.45 + top.z * 0.55 - mid.z) / f.height)
		if float(last.u) < 0.8 and float(last.u) > -0.2 or float(last.u) > Curtain.SOLO - 0.9 and float(last.u) < Curtain.SOLO + 0.2:
			for n: String in was:
				jump = maxf(jump, (feet[n] as Vector3).distance_to(was[n]) / DT)
		was = feet
	var name := "%s %s %.1f" % [stage, role, skill]
	lean.sort()
	if say:
		print("%s：踩着的脚一秒滑 %.0f 毫米，手差 %.0f，弯下去 %.0f 度，重心在脚前 %.3f 到 %.3f 个身高，脚最快 %.1f 米每秒" % [name, _p95(slip), _p95(off), deep, lean[0], lean[-1], jump])
	_need(_p95(slip) < 90.0, "%s：踩着的脚一秒滑 %.0f 毫米" % [name, _p95(slip)])
	_need(_p95(off) < 45.0, "%s：手离该放的地方 %.0f 毫米" % [name, _p95(off)])
	_need(deep > (30.0 if stage == "old" else 45.0) and deep < 95.0, "%s：躬弯了 %.0f 度" % [name, deep])
	_need(lean[0] > -0.06 and lean[-1] < 0.13, "%s：弯下去人要栽，重心 %.3f 到 %.3f" % [name, lean[0], lean[-1]])
	_need(jump < 4.5, "%s：跳和谢接着的地方脚蹿得太快，%.1f 米每秒" % [name, jump])
	f.free()


func _pair(row: Array, swap: bool) -> void:
	var a := _build("qing", row[0], 1)
	var b := _build("mei", row[1], -1)
	var half: float = Curtain.NEAR * 0.25 * (a.height * a.scale.x + b.height * b.scale.x)
	a.position.x = half if swap else -half
	b.position.x = -a.position.x
	for f: Node3D in [a, b]:
		_ready_for(f, 0.7)
		f.vs = b if f == a else a
		f.dir = -int(signf(f.position.x))
	var gap := []
	var apart := []
	var near := INF
	for i in int((Curtain.DANCE + Curtain.DUO) * 2.0 / DT):
		for f: Node3D in [a, b]:
			f.vs_t = 3.0 + i * DT
			f.animate(DT)
		var x: Dictionary = a._everyday().pursuit.curtain.last
		var y: Dictionary = b._everyday().pursuit.curtain.last
		if float(x.get("held", 0.0)) > 0.99:
			gap.append(_palm(a, "l" if b.position.x > a.position.x else "r").distance_to(_palm(b, "r" if b.position.x > a.position.x else "l")) * 1000.0)
			apart.append(absf(float(x.bow) - float(y.bow)))
		for n: String in ["l", "r"]:
			near = minf(near, absf(_palm(a, n).x - _head(b).x) if _palm(a, n).distance_to(_head(b)) < 0.14 else INF)
	var name := "%s+%s" % [row[0], row[1]]
	if say:
		print("%s：牵着的手差 %.0f 毫米，一块儿弯差 %.2f" % [name, _p95(gap), _p95(apart)])
	_need(gap.size() > 200 and _p95(gap) < 55.0, "%s：牵着的手差 %.0f 毫米" % [name, _p95(gap)])
	_need(near == INF, "%s：手打着 TA 的脸了" % name)
	a.free()
	b.free()


func _palm(f: Node3D, n: String) -> Vector3:
	return (f.j.root as Node3D).global_transform * (f._rel(f.j["hand_" + n]) * ((f._pose["ik_of_" + n] as Vector3) if f._pose.has("ik_of_" + n) else Vector3.ZERO))


func _head(f: Node3D) -> Vector3:
	return (f.j.root as Node3D).global_transform * (f._on_head(Vector3.ZERO) as Vector3)
