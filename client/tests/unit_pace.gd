extends SceneTree
## 稳帧（world3d/pace3d.gd）：装一台台不一样的手机，喂帧时间，看它锁在哪、画质降到哪、来不来回跳。
const Pace := preload("res://scripts/world3d/pace3d.gd")
const Heat := preload("res://scripts/world3d/heat3d.gd")
var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


## 一台手机：cost 是第 0 级画质一帧要多少毫秒，每降一级快两成；锁了帧就等到那么久，再按 hz 取整（垂直同步）
class Phone extends RefCounted:
	var pace: RefCounted
	var cost := 10.0
	var hz := 60.0
	var log: Array = []

	func _init(ms: float, p_hz := 60.0) -> void:
		cost = ms
		hz = p_hz
		pace = Pace.new()
		pace.gears = Pace.gears_for(hz)

	func frame() -> float:
		var ms := cost * pow(0.8, pace.rung)
		var beat := 1000.0 / hz
		return maxf(ceilf(ms / beat - 0.001) * beat, pace.target() * 1000.0) / 1000.0

	func run(secs: float) -> void:
		var t := 0.0
		while t < secs:
			var d := frame()
			t += d
			var w: String = pace.step(d)
			if w != "":
				log.append(w)


func _initialize() -> void:
	# 挡位：都要能整除刷新率
	check(Pace.gears_for(60.0) == [60.0, 30.0], "60 Hz 该是 60 / 30")
	check(Pace.gears_for(90.0) == [45.0, 30.0], "90 Hz 该是 45 / 30，现在 %s" % [Pace.gears_for(90.0)])
	check(Pace.gears_for(120.0) == [40.0, 30.0], "120 Hz 平时该是 40 / 30，现在 %s" % [Pace.gears_for(120.0)])
	check(Pace.gears_for(120.0, true) == [60.0, 40.0, 30.0], "120 Hz 要更顺该是 60 / 40 / 30，现在 %s" % [Pace.gears_for(120.0, true)])
	for hz: float in [48.0, 50.0, 60.0, 72.0, 90.0, 120.0, 144.0, 165.0, 240.0]:
		for smooth: bool in [false, true]:
			var g: Array = Pace.gears_for(hz, smooth)
			for f: float in g:
				check(is_equal_approx(hz / f, roundf(hz / f)), "%d Hz 的 %.1f 帧除不尽" % [hz, f])
			check(g[-1] >= 23.0 and g[-1] <= 31.0 and g.size() >= 2, "%d Hz 的慢挡该在三十上下，现在 %s" % [hz, g])
	check(Pace.gears_for(-1.0) == [60.0, 30.0] and Pace.gears_for(NAN) == [60.0, 30.0], "问不到刷新率当 60 Hz")
	check(Pace.cap_for(30.0) > 30 and Pace.cap_for(30.0) < 34, "锁帧的数要比那一挡略快一点点")

	var fast := Phone.new(11.0)
	fast.run(300.0)
	check(fast.log.is_empty(), "撑得住 60 帧的手机不该动，动了 %s" % [fast.log])

	# 四五十帧的手机：锁到稳稳的 30，画质一点不掉
	var mid := Phone.new(24.0)
	mid.run(30.0)
	check(mid.pace.gear == 1 and mid.pace.rung == 0, "一帧 24 毫秒该锁 30 帧、画质不掉")
	var before := mid.log.size()
	mid.run(1800.0)
	check(mid.pace.gear == 1 and mid.pace.rung == 0, "半小时以后还该在 30 帧")
	check(mid.log.size() - before <= 12, "半小时里来回试了 %d 次，太勤" % (mid.log.size() - before))

	# 慢手机：30 帧也撑不住，降画质降到撑得住为止，不退 2D
	var slow := Phone.new(45.0)
	slow.run(120.0)
	check(slow.pace.gear == 1 and slow.pace.rung in [1, 2] and slow.frame() < 0.034, "一帧 45 毫秒该降一两级画质稳在 30 帧，现在第 %d 级" % slow.pace.rung)
	check(not "flat" in slow.log, "带得动 3D 就别退 2D")

	# 实在带不动的
	var dead := Phone.new(260.0)
	dead.run(120.0)
	check("flat" in dead.log and dead.pace.rung == dead.pace.last_rung, "画质降到底还不到 15 帧，该退回 2D")
	var dead2 := Phone.new(260.0)
	dead2.pace.can_flat = false
	dead2.run(120.0)
	check(not "flat" in dead2.log, "选了实时 3D 不许退")

	# 卡一下（搭图、编着色器）不算吃力
	var hitch := Phone.new(11.0)
	for i in 20:
		hitch.run(2.0)
		hitch.pace.step(1.5)
	check(hitch.log.is_empty(), "偶尔卡一下不该降")

	# 一阵子忙（开了别的东西），过后该自己回来
	var busy := Phone.new(45.0)
	busy.run(60.0)
	busy.cost = 9.0
	busy.run(400.0)
	check(busy.pace.rung == 0 and busy.pace.gear == 0, "缓过来了该一级一级回到头，现在 %d 挡 %d 级" % [busy.pace.gear, busy.pace.rung])

	# 歇着：只画慢挡，不算掉帧，也不算撑得住快挡
	var idle := Phone.new(24.0)
	idle.run(30.0)
	idle.pace.rest = true
	idle.log.clear()
	idle.run(600.0)
	check(idle.log.is_empty() and idle.pace.gear == 1, "歇着的时候不该换挡，换了 %s" % [idle.log])
	var doze := Phone.new(11.0)
	for i in 200:
		doze.pace.rest = i % 2 == 0
		doze.run(1.7)
	check(doze.log.is_empty(), "一会儿歇一会儿动，撑得住的手机不该换挡，换了 %s" % [doze.log])
	var hard := Phone.new(45.0)
	hard.pace.rest = true
	hard.run(60.0)
	check(hard.pace.rung >= 1, "歇着都画不到三十帧，照样该降画质")

	# 屏幕报 120，系统只给 60：四十帧就成了一长一短，换成 60 那一套
	var liar := Phone.new(9.0, 60.0)
	liar.pace.gears = Pace.gears_for(120.0)
	var owe := 0.0
	for i in 400:   # 每帧该等 25 毫秒，只能落在 16.7 的格子上
		owe += 25.0
		var beats := roundf(owe / (1000.0 / 60.0))
		owe -= beats * 1000.0 / 60.0
		var w: String = liar.pace.step(beats / 60.0)
		if w != "":
			liar.log.append(w)
			break
	check(liar.log == ["beat"] and liar.pace.gears == [60.0, 30.0], "该看出来屏幕其实是 60 赫兹，现在 %s %s" % [liar.log, liar.pace.gears])

	# 发热：烫了锁慢挡，很烫隔半分钟降一级，凉了才回来
	var hot := Phone.new(9.0)
	hot.run(10.0)
	hot.pace.heat = 1
	hot.run(5.0)
	check(hot.pace.gear == 1 and hot.pace.rung == 0, "刚温就该锁 30 帧，别等烫了")
	var keen := Phone.new(9.0)
	keen.pace.warm_at = 2
	keen.pace.heat = 1
	keen.run(5.0)
	check(keen.pace.gear == 0, "要更顺的，温着先不收")
	keen.pace.heat = 2
	keen.run(5.0)
	check(keen.pace.gear == 1, "要更顺的，烫了也得收")
	hot.pace.heat = 3
	hot.run(40.0)
	check(hot.pace.rung == 2, "很烫四十秒该降两级，现在 %d" % hot.pace.rung)
	hot.pace.heat = 1
	hot.run(200.0)
	check(hot.pace.gear == 1 and hot.pace.rung == 2, "还温着不该往回试")
	hot.pace.heat = 0
	hot.run(400.0)
	check(hot.pace.gear == 0 and hot.pace.rung == 0, "凉下来该回来")
	hot.pace.saver = true
	hot.run(5.0)
	check(hot.pace.gear == 1, "开了省电该锁 30 帧")

	check(Heat.level(-1.0, 0) == 0 and Heat.level(0.86, 0) == 1 and Heat.level(0.5, 2) == 2 and Heat.level(1.02, 0) == 3 and Heat.level(-1.0, 4) == 3, "发热分级")
	check(Heat.level(-1.0, 0, 37.0) == 0 and Heat.level(-1.0, 0, 39.0) == 1 and Heat.level(0.2, 0, 44.5) == 3, "不给余量的手机照电池温度算")
	check(is_equal_approx(Heat.rate_of(-750000, 2500000, 50), 0.15) and is_equal_approx(Heat.rate_of(750, 2500000, 50), 0.15), "五千毫安时、750 毫安该是一小时掉 15%")
	check(Heat.rate_of(0, 2500000, 50) == 0.0 and Heat.rate_of(500000, 0, 50) == 0.0 and Heat.rate_of(-2147483648, 2500000, 50) == 0.0, "系统不给的数当不知道")
	check(Heat.read().level == 0 and Heat.words() == "", "不是安卓一律不烫")
	if fails == 0:
		print("✓ unit_pace：锁帧、降画质、往回试、发热、省电")
	quit(1 if fails > 0 else 0)
