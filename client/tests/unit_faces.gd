extends SceneTree
## 表情册（faces3d.gd）和两个人互相变脸（regard3d.gd）：
## 册子里写的键都认得；走向里用到的脸都有；五个岁数的同一张脸真的不一样；憋笑、忍泪确实是两股劲；
## 他一发火，另一个人隔一小会儿脸上才接，接着闹别扭，笑一个就好了；人走开、睡着，脸上的戏就收
const Faces := preload("res://scripts/world3d/faces3d.gd")
const Regard := preload("res://scripts/world3d/regard3d.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")
const AGES := ["childhood", "teen", "young", "middle", "old"]
var _bad := 0


func _initialize() -> void:
	_book()
	_arcs()
	await process_frame
	_pair()
	if _bad == 0:
		print("✓ unit_faces：%d 张脸、%d 段走向、两个人的脸一来一回" % [Faces.BOOK.size(), Faces.ARCS.size()])
	quit(1 if _bad > 0 else 0)


func _want(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		push_error(what)
		print("✗ ", what)


func _book() -> void:
	_want(Faces.BOOK.size() >= 40, "表情册少于四十张：%d" % Faces.BOOK.size())
	var names := {}
	for id: String in Faces.BOOK:
		var e: Dictionary = Faces.BOOK[id]
		_want(not names.has(e.name), "重名：%s" % e.name)
		names[e.name] = true
		for k: String in e.face:
			_want(k in Faces.KEYS, "%s 用了不认得的键 %s" % [id, k])
		for role: String in ["qing", "mei"]:
			for st: String in AGES:
				var one := Faces.of(id, st, role)
				for k: String in one:
					_want(k in Faces.KEYS and absf(one[k]) <= 1.0, "%s %s %s 的 %s 出格：%s" % [id, role, st, k, one[k]])
	for st: String in Faces.BY_AGE:
		for id: String in Faces.BY_AGE[st]:
			_want(Faces.BOOK.has(id), "BY_AGE.%s 里的 %s 册子里没有" % [st, id])
	# 同一种心情，五个岁数两两不是一张脸
	for id: String in ["soft", "smile", "sad", "shy", "mad", "cry"]:
		for i in AGES.size():
			for n in range(i + 1, AGES.size()):
				var gap := _gap(Faces.of(id, AGES[i], "mei"), Faces.of(id, AGES[n], "mei"))
				_want(gap > 0.12, "%s：%s 和 %s 几乎一样（%.2f）" % [id, AGES[i], AGES[n], gap])
	# 忍：想笑又抿着，想哭又抿着，都在抖
	for st: String in AGES:
		_want(Faces.of("hold_tears", st, "mei").tear < 0.62, "%s：忍着不哭，眼泪却掉下来了" % st)      # 过了 0.62 就往下淌
	var laugh := Faces.of("hold_laugh", "young", "mei")
	var tears := Faces.of("hold_tears", "young", "mei")
	_want(laugh.smile > 0.7 and laugh.press > 0.5 and laugh.shake > 0.5, "憋笑得是笑着抿、抿着抖")
	_want(tears.ache > 0.6 and tears.press > 0.5 and tears.shake > 0.5 and tears.tear < 0.62, "忍泪得是抿着、抖着，眼泪还没掉")
	for pose: String in Faces.POSE_OWN.qing:
		_want(Faces.POSE.has(pose) and Faces.BOOK.has(Faces.POSE_OWN.qing[pose]), "小满单换的姿势 %s 不对" % pose)
	for pose: String in Faces.POSE:
		_want(Faces.BOOK.has(Faces.POSE[pose]), "姿势 %s 要的脸 %s 没有" % [pose, Faces.POSE[pose]])


func _gap(a: Dictionary, b: Dictionary) -> float:
	var sum := 0.0
	for k: String in Faces.KEYS:
		sum += absf(float(a.get(k, 0.0)) - float(b.get(k, 0.0)))
	return sum


func _arcs() -> void:
	for arc: String in Faces.ARCS:
		var last := -1.0
		for r: Array in Faces.ARCS[arc]:
			_want(Faces.BOOK.has(r[2]), "走向 %s 用了没有的脸 %s" % [arc, r[2]])
			_want(float(r[0]) > last, "走向 %s 的时间没往前走" % arc)
			last = float(r[0])
		# 一帧一帧走：各张脸的分量加起来总是一，脸上的数不会一帧跳过头
		var was := {}
		for i in int(Faces.length(arc, "young") * 60.0):
			var now := Faces.at(arc, i / 60.0, "young", "mei")
			if not was.is_empty():
				for k: String in ["smile", "brow_knit", "open", "happy"]:
					_want(absf(float(now.face[k]) - float(was.face[k])) < 0.45, "%s 第 %.2f 秒 %s 一帧跳了 %.2f" % [arc, i / 60.0, k, absf(float(now.face[k]) - float(was.face[k]))])
			was = now
	for p: String in Regard.PLAYS:
		_want(Faces.ARCS.has(Regard.PLAYS[p].a) and Faces.ARCS.has(Regard.PLAYS[p].b), "对戏 %s 缺走向" % p)
	for e: String in Regard.ANSWER:
		_want(Faces.ARCS.has(Regard.ANSWER[e]), "接 %s 的走向没有" % e)
	for pool: String in Regard.SOLO:
		for q: Array in Regard.SOLO[pool]:
			_want(Faces.BOOK.has(q[0]), "一个人待着的 %s 没有" % q[0])
	_want(Faces.length("shy", "old") > Faces.length("shy", "young"), "老人换脸该慢一些")


func _who(role: String, x: float) -> Node3D:
	var f := Figure.new()
	root.add_child(f)
	f.build(role, "young", {})
	f.set_process(false)
	f.position.x = x
	return f


func _pair() -> void:
	var q := _who("qing", -0.5)
	var m := _who("mei", 0.5)
	var brain := Regard.new(11)
	brain.tick(0.016, q, m, true)
	# 小满发火
	q.emote = "mad"
	q.emote_n += 1
	var began := -1.0
	for i in 120:
		brain.tick(1.0 / 60.0, q, m, true)
		if began < 0.0 and float(m.regard.get("w", 0.0)) > 0.05:
			began = i / 60.0
	_want(began > 0.25 and began < 0.75, "他发火，她脸上该隔三四百毫秒才接，量到 %.2f 秒" % began)
	_want(q.regard.is_empty(), "正演着动作的那个，脸归动作")
	_want(brain.cold > 10.0, "发完火该闹一阵别扭")
	q.emote = ""
	var both := false
	var turned := 0
	for i in 60 * 14:
		brain.tick(1.0 / 60.0, q, m, true)
		if brain.play == "cold" and not q.regard.is_empty() and not m.regard.is_empty():
			both = true
			if float(q.regard.mix.look.x) < -0.3 and float(m.regard.mix.look.x) < -0.3:
				turned += 1
	_want(both and turned > 60, "闹别扭时两个人该各看各的，别着脸的只有 %d 帧" % turned)
	# 她笑一个：给台阶下了
	m.emote = "joy"
	m.emote_n += 1
	for i in 60:
		brain.tick(1.0 / 60.0, q, m, true)
	_want(brain.cold == 0.0, "笑一个就该好了")
	_want(not q.regard.is_empty(), "他该绷不住")
	m.emote = ""
	# 盖到姿势上：真的写进了骨头和脸
	for i in 90:
		brain.tick(1.0 / 60.0, q, m, true)
		q.animate(1.0 / 60.0)
	# 走开、睡着：收
	for i in 60:
		brain.tick(1.0 / 60.0, q, m, false)
	q.asleep = true
	for i in 60:
		brain.tick(1.0 / 60.0, q, m, false)
	_want(q.regard.is_empty(), "睡着了脸上还在演")
	q.asleep = false
	# 一个人待着，二十秒里脸上总得有点事
	var saw := 0
	for i in 60 * 20:
		brain.tick(1.0 / 60.0, q, m, false)
		saw += int(not q.regard.is_empty())
	_want(saw > 60, "一个人站二十秒，脸上什么都没有")
	q.free()
	m.free()
