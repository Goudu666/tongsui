extends "res://tests/unit_moves.gd"
## 两个人搂着跳（ballroom3d.gd）：牵着的两只手真碰在一块儿，搭着的手没离开对方，脚不互相踩、踩着的脚不打滑，
## 两个人一直隔那么远；换了岁数、一高一矮也一样。TA 不在跟前就自己跳
##   godot --headless --path client -s res://tests/unit_ballroom.gd -- --say
const Ballroom := preload("res://scripts/world3d/ballroom3d.gd")
const PAIRS := [["young", "young"], ["middle", "middle"], ["old", "old"], ["teen", "teen"], ["childhood", "childhood"], ["old", "middle"], ["young", "teen"]]


func _initialize() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		say = say or a == "--say"
	for row: Array in PAIRS:
		for what: String in Ballroom.ALL:
			if what == "sway" and "childhood" in row:
				continue
			for left: bool in [true, false]:
				_dance(row, what, left, 0.2 if left else 0.9)
	_alone()
	if bad == 0:
		print("✓ unit_ballroom：搂着跳，手牵得住、脚不打架")
	quit(1 if bad else 0)


func _dance(row: Array, what: String, left: bool, skill: float) -> void:
	var a := _build("qing", row[0], 1)
	var b := _build("mei", row[1], -1)
	var far: float = Ballroom.near_of(a, b) * 0.25 * (a.height * a.scale.x + b.height * b.scale.x)
	a.position.x = -far if left else far
	b.position.x = -a.position.x
	for f: Node3D in [a, b]:
		f.skill = skill
		f.vs = b if f == a else a
		f.loop = "exercise"
		f.live = what
		f.loop_t = 0.0
	var worst := {"牵着的手差": [], "够不着": [], "两个人的脚离": [], "脚打滑": []}
	var was := {}
	for i in int(75.0 / DT):
		for f: Node3D in [a, b]:
			f.vs_t = 4.0 + i * DT
			f.animate(DT)
		if i < 60:
			continue
		var x: Dictionary = a._everyday().pursuit.ballroom.last
		if what == "waltz":
			worst["牵着的手差"].append(_palm(a, "l").distance_to(_palm(b, "r")) * 1000.0)
		for f: Node3D in [a, b]:
			for n: String in ["l", "r"]:
				if float(f._pose.get("w_" + n, 0.0)) > 0.98:
					worst["够不着"].append((f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)).distance_to(f._pose["ik_at_" + n]) * 1000.0)
		var feet := {}
		for f: Node3D in [a, b]:
			for n: String in ["l", "r"]:
				feet[[f, n]] = _world(f, "an_" + n)
				if was.has([f, n]) and _down(f, 1.0 if n == "l" else -1.0):
					worst["脚打滑"].append(Vector2(feet[[f, n]].x - was[[f, n]].x, feet[[f, n]].z - was[[f, n]].z).length() / DT * 1000.0)
		for n: String in ["l", "r"]:
			for m: String in ["l", "r"]:
				worst["两个人的脚离"].append(-(feet[[a, n]] as Vector3).distance_to(feet[[b, m]]) * 1000.0)
		was = feet
	var name := "%s+%s %s %s" % [row[0], row[1], what, "左" if left else "右"]
	var got := {}
	for k: String in worst:
		(worst[k] as Array).sort()
		got[k] = absf(worst[k][int(worst[k].size() * 0.95)]) if not (worst[k] as Array).is_empty() else 0.0
		if k == "两个人的脚离":
			got[k] = -worst[k][-1]
	if say:
		print(name, "  ", got)
	_need(got["牵着的手差"] < 35.0, "%s：牵着的两只手差 %.0f 毫米" % [name, got["牵着的手差"]])
	_need(got["够不着"] < 45.0, "%s：手离该搭的地方差 %.0f 毫米" % [name, got["够不着"]])
	_need(got["两个人的脚离"] > 55.0, "%s：两个人的脚叠到一块儿，只隔 %.0f 毫米" % [name, got["两个人的脚离"]])
	_need(got["脚打滑"] < 75.0, "%s：踩着的脚一秒滑 %.0f 毫米" % [name, got["脚打滑"]])
	a.free()
	b.free()


## 这只脚这会儿踩着没动：前后都没有它的一步
func _down(f: Node3D, sg: float) -> bool:
	var now: Dictionary = f._everyday().pursuit.ballroom.last
	return not (now.falls as Array).any(func(q: Array) -> bool: return float(q[1]) == sg and absf(wrapf(float(now.u) - float(q[0]) - float(now.step) * 0.5 - 0.03, -float(now.T) * 0.5, float(now.T) * 0.5)) < float(now.step) * 0.5 + 0.10)


func _world(f: Node3D, n: String) -> Vector3:
	return (f.j.root as Node3D).global_transform * (f._rel(f.j[n]) as Transform3D).origin


func _palm(f: Node3D, n: String) -> Vector3:
	return (f.j.root as Node3D).global_transform * (f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3))


## TA 走开了：不搂着空气，自己跳
func _alone() -> void:
	var f := _build("mei", "young")
	f.loop = "exercise"
	f.live = "waltz"
	f.vs = null
	for i in 90:
		f.animate(DT)
	_need(f._everyday().pursuit.ballroom.since < 0.0, "一个人跳慢三步，还当 TA 在怀里")
	f.free()
