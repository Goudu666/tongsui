extends SceneTree
## 两位主角五个岁数的表演（acting3d.gd、acting_child3d.gd、acting_teen3d.gd、acting_middle3d.gd、acting_old3d.gd）：每一出都演得完，脚不陷地、不悬空，手碰得到该碰的地方，
## 停住了还在动，左右镜像，眼睛比头先到。
##   godot --headless --path client -s res://tests/unit_acting.gd
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Acting := preload("res://scripts/world3d/acting3d.gd")
const DT := 1.0 / 60.0
var bad := 0


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _build(role: String, what: String, dir := 1, stage := "young") -> Node3D:
	var f: Node3D = Figure.new()
	root.add_child(f)
	f.build(role, stage)
	f.set_process(false)
	f.dir = dir
	if what == "talk":
		f.loop = what
	elif what != "idle":
		f.emote = what
	return f


## 鞋底离地多少米（脚踝减去脚踝高）
func _sole(f: Node3D, n: String) -> float:
	return f._rel(f.j["an_" + n]).origin.y - float(f._spec.ankle)


func _initialize() -> void:
	await process_frame
	Figure.humans = true
	for stage: String in ["childhood", "teen", "young", "middle", "old"]:
		for key: String in Acting.PLAYS:
			_play(stage, key)
	# 眼睛先到，头后到：望街那头那一下，眼神走到一半时头还没走到一半
	var q := _build("qing", "idle")
	q.animate(DT)
	q._actor().deck.only("street")
	var eye := -1.0
	var head_at := -1.0
	for i in int(12.0 / DT):
		q.animate(DT)
		if q._since < 0.45:
			continue
		if eye < 0.0 and q._look.x > 0.04:
			eye = q._since
		if head_at < 0.0 and (q._pose.head as Vector3).y > 0.06:
			head_at = q._since
	_need(eye > 0.0 and head_at > eye, "转头时头不该抢在眼睛前头（眼 %.2f 秒，头 %.2f 秒）" % [eye, head_at])
	# 原地转身：身子转过去的半秒里，两只脚都提起来过
	var m := _build("mei", "idle")
	for i in 90:
		m.animate(DT)
	m.dir = -1
	var up := {"l": 0.0, "r": 0.0}
	for i in 45:
		m.animate(DT)
		for n: String in up:
			up[n] = maxf(up[n], _sole(m, n))
	_need(m._yaw < -0.35, "转身没转过去")
	_need(up.l > 0.015 and up.r > 0.015, "转身时脚在地上拖（左 %.0f、右 %.0f 毫米）" % [up.l * 1000.0, up.r * 1000.0])
	await _peek()
	_lap()
	_long_skirt()
	print("✓ 表演" if bad == 0 else "✗ 表演：%d 处" % bad)
	quit(1 if bad else 0)


## 一出从头演到尾，边演边量
func _play(stage: String, key: String) -> void:
	var role := key.get_slice("_", 0)
	var what := key.get_slice("_", 1)
	var f := _build(role, what, 1, stage)
	var other := _build(role, what, -1, stage)
	f._seed = 0.3  # 晃动的起点平时取自实例号，别处多建几个对象就换一个，压线的那几条跟着跳：量之前先钉住（unit_balance.gd 同一个办法）
	other._seed = f._seed
	if what == "idle":           # 小动作一出一出地量在 unit_moves.gd，这儿只管站着
		for g: Node3D in [f, other]:
			g.animate(0.0001)
			g._actor().deck.only("")
	var low := INF
	var high := 0.0
	var miss := 0.0
	var still := 0.0
	var skew := 0.0
	var before := Vector3.ZERO
	for i in int((16.5 if what == "idle" else (8.5 if what == "talk" else 2.4)) / DT):
		f.animate(DT)
		other.animate(DT)
		var t := (i + 1) * DT
		low = minf(low, minf(_sole(f, "l"), _sole(f, "r")))
		if t > 1.2:
			high = maxf(high, minf(_sole(f, "l"), _sole(f, "r")))
		for n: String in ["l", "r"]:
			if float(f._pose.get("w_" + n, 0.0)) > 0.98 and f.speed_of("ik_at_" + n) < 0.05:
				var got: Vector3 = f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)
				miss = maxf(miss, got.distance_to(f._pose["ik_at_" + n]))
		var head: Vector3 = f._rel(f.j.head) * Vector3(0, 0.1, 0.1)
		if t > 1.6 and t < 2.4:
			still += head.distance_to(before)
		before = head
		if absf(t - 1.5) < DT * 0.6:
			var a: Vector3 = f._rel(f.j.hand_r).origin
			var b: Vector3 = other._rel(other.j.hand_l).origin
			skew = a.distance_to(Vector3(-b.x, b.y, b.z))
	_need(low > -0.012, "%s：脚陷进地里 %.0f 毫米" % [stage + " " + key, -low * 1000.0])
	# 小孩、少年招手踮着脚，脚踝高出来的那点是脚尖撑着的，不是悬空
	_need(high < (0.045 if stage in ["childhood", "teen"] else 0.035), "%s：站定了两只脚还都离地 %.0f 毫米" % [stage + " " + key, high * 1000.0])
	_need(miss < 0.020, "%s：手离该碰的地方差 %.0f 毫米" % [stage + " " + key, miss * 1000.0])
	_need(still > 0.0008, "%s：停住以后像照片，头只动了 %.2f 毫米" % [stage + " " + key, still * 1000.0])
	_need(skew < (0.04 if stage == "childhood" else 0.03), "%s：朝左朝右不是镜像，手差 %.0f 毫米" % [stage + " " + key, skew * 1000.0])
	f.free()
	other.free()


## 并排坐着各看各的书：小满偷看一眼，阿蘅转过来，他赶紧别开脸；两个人照同一个钟，手一直没离开书
func _peek() -> void:
	var q := _build("qing", "idle")
	var m := _build("mei", "idle")
	q.position.x = -0.4
	m.position.x = 0.4
	var clock := 0.0
	var top := {"qing": 0.0, "mei": 0.0}
	var when := {"qing": -1.0, "mei": -1.0}
	var red := 0.0
	var away := 0.0
	var chin := -INF
	for i in int(7.0 / DT):
		clock += DT
		for f: Node3D in [q, m]:
			f.loop = "read"
			f.mate = (m if f == q else q).position
			f.duo_t = clock
			f.animate(DT)
			var at := ((f._pose.neck as Vector3).y + (f._pose.head as Vector3).y) * (1.0 if f == q else -1.0)   # 正数 = 朝着对方
			if clock > 1.0 and when[f.role] < 0.0 and at > 0.3:
				when[f.role] = clock
			top[f.role] = maxf(top[f.role], at)
			if f == q and clock > 4.0 and clock < 5.0:
				away = minf(away, at)
			var up := 0.0
			for n: String in ["hips", "spine", "chest", "neck", "head"]:
				up += (f._pose[n] as Vector3).x
			chin = maxf(chin, up)
		red = maxf(red, q._flush)
	_need(top.qing > 0.35 and top.mei > 0.3, "该看对方的时候没转过去（小满 %.2f，阿蘅 %.2f）" % [top.qing, top.mei])
	_need(when.qing > 0.0 and when.mei > when.qing + 0.8, "先后乱了：小满 %.1f 秒，阿蘅 %.1f 秒" % [when.qing, when.mei])
	_need(away < -0.15 and red > 0.5, "叫人逮着了，脸没别开、没红（%.2f，%.2f）" % [away, red])
	_need(chin < 0.42, "看书时头低得只剩头顶（%.2f）" % chin)
	q.free()
	m.free()


## 穿裙子的坐下：两膝并着，裙子知道自己有多长、搭在哪两条腿上；站起来就不搭了
func _lap() -> void:
	for stage: String in ["young", "teen"]:
		var m := _build("mei", "idle", 1, stage)
		m.place = {"seat": 0.42}
		m.loop = "sit"
		for i in 120:
			m.animate(DT)
		var knees: float = (m._rel(m.j.kn_l).origin - m._rel(m.j.kn_r).origin).length()
		_need(knees < float(m._spec.leg_r) * 2.6, "%s 阿蘅坐着两膝敞着 %.0f 毫米" % [stage, knees * 1000.0])
		_need(m.hem.long > 0.2, "%s 阿蘅的裙子没量出长短" % stage)
		_need((m.hem.mat.get_shader_parameter("lap") as Vector2).x > 0.9, "%s 阿蘅坐下了，裙子没搭到腿上" % stage)
		m.loop = ""
		for i in 120:
			m.animate(DT)
		_need((m.hem.mat.get_shader_parameter("lap") as Vector2).length() < 0.05, "%s 阿蘅站起来了，裙子还当她坐着" % stage)
		m.free()


## 过膝的长裙知道小腿在哪，走起来布让着腿；大衣底下的短裙不让，一让就从大衣里顶出来
func _long_skirt() -> void:
	for season: String in ["summer", "rich", "rich_summer", "poor_summer", "rich_winter"]:
		var m: Node3D = Figure.new()
		root.add_child(m)
		m.build("mei", "middle", {"season": season})
		m.walking = true
		for i in 10:
			m.animate(DT)
		var foot: Variant = m.hem.mat.get_shader_parameter("leg_foot_l")
		var fed: bool = foot is Vector4 and (foot as Vector4).w > 0.0
		_need(fed == (season != "rich_winter"), "中年阿蘅 %s：%s" % [season, "大衣底下的裙子也往外让了" if fed else "长裙没让着腿，膝盖要露出来"])
		m.free()
