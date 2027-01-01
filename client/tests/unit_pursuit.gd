extends "res://tests/unit_moves.gd"
## 一直做一件事（pursuit3d.gd）：十二样，每样的每出小动作都演一遍，再接着干十来秒。脚不陷不悬，手够得着琴、书、笔，放下的东西不留在脚边，脸不老挡着；
## 花样不重样地轮，生手常出错、熟手常露一手；跑圈跑得回来、快慢不突变。--say 把数全打出来
##   godot --headless --path client -s res://tests/unit_pursuit.gd -- --say [--stage=teen]
const Pursuit := preload("res://scripts/world3d/pursuit3d.gd")
const LOOP := {"ink": "write", "water": "gaze", "waltz": "exercise", "sway": "exercise", "pad": "exercise", "show": "exercise", "pore": "read", "strum": "sing", "keys": "piano", "draw": "brush", "laps": "exercise", "juggle": "kick", "dribble": "kick", "rally": "kick", "birdie": "kick", "sing": "sing", "lead": "sing", "score": "write", "huqin": "sing", "recite": "read", "chalk": "write", "tell": "sing", "lab": "write", "pen": "write", "mural": "brush", "wok": "cook", "dough": "cook", "soup": "cook", "garden": "gaze", "prune": "gaze", "repot": "gaze", "mason": "work", "filing": "work", "till": "work", "books": "work", "ward": "gaze", "board": "chess", "lens": "gaze", "tray": "gaze"}


## 哪一秒插哪出小动作、身子怎么晃，起点平时取自实例号：别处多读一个文件就换一个，没碰的动作也会忽然红。
## 这里钉住一个；改了动作拿 --seed=0.1 到 --seed=6 多扫几个，别只信这一个
func _build(role: String, stage: String, dir := 1) -> Node3D:
	var f := super(role, stage, dir)
	f._seed = 0.84
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--seed="):
			f._seed = float(s.get_slice("=", 1))
	return f


func _initialize() -> void:
	await process_frame
	say = "--say" in OS.get_cmdline_user_args()
	Figure.humans = true
	var only := STAGES
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--stage="):
			only = [s.get_slice("=", 1)]
	for stage: String in only:
		for role: String in ["qing", "mei"]:
			var f := _build(role, stage)
			for what: String in _which():
				_all_of(f, what, "%s_%s %s" % [stage, role, what])
			f.free()
	_rest()
	if bad == 0:
		print("✓ %s：%s，每出小动作脚踩得实、手够得着" % [get_script().resource_path.get_file().get_basename(), "、".join(_which())])
	quit(1 if bad else 0)


## 音乐、念书那几样和羽毛球另开文件跑（unit_pursuit_music.gd、unit_study.gd、unit_sport.gd），一个文件跑不过两分钟的限
func _which() -> Array:
	return Pursuit.ALL.filter(func(n: String) -> bool: return not n in Pursuit.Music.ALL + Pursuit.Study.ALL + Pursuit.Chores.ALL + Pursuit.Trades.ALL + Pursuit.Leisure.ALL + Pursuit.Ink.ALL + Pursuit.Ballroom.ALL + Pursuit.Pad.ALL + Pursuit.Curtain.ALL and n != "birdie")


func _rest() -> void:
	_roam()
	_deals()


func _start(f: Node3D, what: String) -> void:
	f.loop = ""
	f.live = ""
	for i in 20:
		f.animate(DT)
	f.loop = LOOP[what]
	f.live = what
	f.loop_t = 0.0
	f.animate(DT)


func _all_of(f: Node3D, what: String, label: String) -> void:
	_start(f, what)
	var hops := what in ["laps", "dribble", "pad"]      # 投篮那一出、跳舞毯上并着脚要起跳；别的几出下面单演的时候照样查脚
	for i in 30:
		f.animate(DT)
	var m := {}
	for i in 240:
		f.animate(DT)
		_watch(m, f, i * DT)
	_judge(m, label, hops, 0.045)
	for trick: String in Pursuit.DECK[what]:
		if not f._everyday().pursuit._suits(what, trick):
			continue
		if what == "lens":
			_start(f, what)      # 相机贴着眼的时候不演小动作（手本来就在脸前），从头找景的那两秒里演
		f._everyday().pursuit._plan[what] = [[f.loop_t + 1.2, 0.01, trick]]      # 平常两出当中总隔着几秒，这里也先干一秒
		for i in 36:
			f.animate(DT)
		f._everyday().pursuit.only(what, trick)
		var len := float(Pursuit.DECK[what][trick][0])
		m = {}
		var hid := 0.0
		for i in int((len + 1.0) / DT):
			f.animate(DT)
			_watch(m, f, i * DT)
			if _masks(f):
				hid += DT
			for k: String in f.props:
				var n: Node3D = f.props[k]
				if not k.begins_with("own_") and n.visible and f._rel(n).origin.length() < 0.05 * f.height:
					_need(false, "%s %s：%s 掉在脚边（第 %.1f 秒）" % [label, trick, k, i * DT])
					break
		_judge(m, "%s %s" % [label, trick], what in ["laps", "pad"] or trick == "shoot", 0.045)
		_need(hid < len * 0.55, "%s %s：手挡着脸 %.2f 秒" % [label, trick, hid])


## 跑圈：跑回起点才歇，一帧一帧的位置和快慢都接得上，朝向就是在走的方向
func _roam() -> void:
	for dir: int in [1, -1]:
		var f := _build("qing", "teen", dir)
		var p: RefCounted = f._everyday().pursuit
		var was: Dictionary = p.roam(DT, dir)
		var far := 0.0
		var stops := 0
		for i in int(60.0 / DT):
			var now: Dictionary = p.roam(DT, dir)
			var step: Vector3 = now.off - was.off
			_need(step.length() < (float(now.v) + 0.2) * DT + 0.004, "跑圈：一帧跳了 %.0f 毫米" % (step.length() * 1000.0))
			_need(absf(float(now.v) - float(was.v)) < 0.35, "跑圈：快慢突变 %.2f" % (float(now.v) - float(was.v)))
			if step.length() > 0.02:
				_need(Vector3(sin(now.heading), 0, cos(now.heading)).dot(step.normalized()) > 0.9, "跑圈：脸没朝着跑的方向")
			if float(now.v) == 0.0 and float(was.v) > 0.0:
				stops += 1
				_need((now.off as Vector3).length() < 0.08, "跑圈：没跑回来就歇了，差 %.2f 米" % (now.off as Vector3).length())
			far = maxf(far, absf((now.off as Vector3).x))
			was = now
		_need(stops >= 1 and stops <= 6, "跑圈：一分钟歇了 %d 回" % stops)
		_need(far <= Pursuit.TRACK.x + 0.01, "跑圈：跑出去 %.1f 米" % far)
		f.free()


## 发牌：看上十分钟，同一出不连着来，会的都轮得到；手生的弹错多，手熟的炫得多
func _deals() -> void:
	var seen := {}
	for skill: float in [0.0, 1.0]:
		var f := _build("mei", "young")
		f.skill = skill
		var p: RefCounted = f._everyday().pursuit
		var last := ""
		var was := ""
		var n := {}
		for i in int(600.0 / 0.25):
			var now: String = p._now("strum", i * 0.25).name
			if now != "" and now != was:
				_need(now != last, "弹吉他：%s 连着来了两回" % now)
				last = now
				n[now] = int(n.get(now, 0)) + 1
			was = now
		seen[skill] = n
		f.free()
	if say:
		print("十分钟弹吉他，生手 %s；熟手 %s" % [seen[0.0], seen[1.0]])
	_need(int(seen[0.0].get("flub", 0)) > int(seen[1.0].get("flub", 0)), "生手没比熟手多弹错：%s" % seen)
	_need(int(seen[1.0].get("solo", 0)) > 0 and int(seen[0.0].get("solo", 0)) == 0, "熟手才来得了一段 solo：%s" % seen)
