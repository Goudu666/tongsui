extends SceneTree
## 地铁站（docs/METRO3D.md）：两条线八个站换得过来，从街上走进来、下到站台、坐一站、再走出去，一路不卡、不掉、不穿墙。
##   godot --headless --path client -s res://tests/unit_metro.gd

const Metro := preload("res://scripts/metro3d/metro3d.gd")
const Mouth := preload("res://scripts/town3d/metro_mouth.gd")
const Walker := preload("res://scripts/walk/walker.gd")
const Air := preload("res://scripts/town3d/town_air3d.gd")
const TownSound := preload("res://scripts/audio/town_sound.gd")
const MetroSound := preload("res://scripts/audio/metro_sound.gd")
const STEP := 1.0 / 60.0

var failed := 0
var metro: Node3D
var me: CharacterBody3D
var outs: Array = []
var stops: Array = []
var gone: Array = []
var sound: Node = null
var heard: Array = []                 ## [响了什么, 那会儿车走到第几秒]


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


func _initialize() -> void:
	await process_frame
	Engine.physics_ticks_per_second = 1200      # 二十倍快放，每一步还是六十分之一秒
	Engine.time_scale = 20.0
	Engine.max_physics_steps_per_frame = 64
	metro = Metro.new()
	root.add_child(metro)
	metro.build(Metro.LINE_1, 1)
	check(metro.hall.tris > 50000 and metro.hall.tris < 200000, "站 %d 面，该在五万到二十万之间" % metro.hall.tris)
	check(metro.car.tris < 60000, "车 %d 面，超了六万" % metro.car.tris)
	check(metro.hall.lamps.size() <= 8, "站里 %d 盏灯，一样东西最多吃八盏" % metro.hall.lamps.size())
	_names()
	_ways()
	_mouth()
	metro.left.connect(func(w: Dictionary) -> void: outs.append(w))
	metro.boarded.connect(func(s: Dictionary) -> void: gone.append(s))
	metro.arrived.connect(func(s: Dictionary) -> void: stops.append(s))
	await _trip()
	var air := Air.new()      # 站里的光：换个钟点，站里一样亮，天还是外头的天
	root.add_child(air)
	metro.dress(air, 1320.0)
	var dark: Color = air.sky.get_shader_parameter("zenith")
	var inside: Color = air.env.ambient_light_color
	metro.dress(air, 720.0)
	check(air.env.ambient_light_color.is_equal_approx(inside), "半夜和中午，站里的光不一样")
	check(not dark.is_equal_approx(air.sky.get_shader_parameter("zenith")), "半夜和中午，出口看见的天一样")
	if failed == 0:
		print("✓ unit_metro")
	quit(1 if failed > 0 else 0)


func _names() -> void:
	for line: Dictionary in [Metro.LINE_2, Metro.LINE_1]:
		metro.set_line(line)
		for i in (line["站"] as Array).size():
			var s: Dictionary = line["站"][i]
			metro.arrive(str(s["id"]))
			check(metro.at == i, "%s到不了%s" % [line["名"], s["名"]])
			for q: Array in metro.hall.names:
				check(str(q[0].text) != "", "%s有块站名是空的" % s["名"])
				if str(q[1]) == "tall":
					check(str(q[0].text).replace("\n", "") == s["名"], "%s的柱子上写着 %s" % [s["名"], q[0].text])
			for q: Array in metro.hall.exits:
				check(str(s["出口"][q[2]]["到"]) in str(q[0].text), "%s的出口牌写着 %s" % [s["名"], q[0].text])
			for q: Array in metro.hall.next_signs:
				if str(q[1]) == "to":
					var n: Dictionary = metro._near_stop(int(q[2]))
					check((str(n.get("名", "终点站"))) in str(q[0].text), "%s的方向牌写着 %s" % [s["名"], q[0].text])
			check(metro._mural.get_child_count() > 0, "%s没有壁画" % s["名"])
	metro.arrive_at(1)


func _ways() -> void:
	var w: RefCounted = metro.ways
	for k in 2:
		var p: Vector3 = metro.door(k)[0]
		check(w.open_at(p), "%d 号口进来站的地方被挡着" % k)
		for i in [0, 4, 8]:
			check(w.route(p, metro.platform_spot(i)).size() > 20, "从 %d 号口走不到站台第 %d 个门" % [k, i])
	check(w.route(metro.door(0)[0], metro.door(1)[0]).size() > 20, "两个出口当中走不通")
	var car := Vector3(metro.Hall.door_x(4), 0, metro.Car.MID)
	check(w.route(metro.platform_spot(), car).is_empty(), "没车的时候能走到轨道上去")
	w.dock(1)
	check(not w.route(metro.platform_spot(), car).is_empty(), "车停好了走不进去")
	check(not w.route(car, Vector3(metro.Hall.WEST + 2.0, 0, metro.Car.MID)).is_empty(), "车里走不到头一节")
	check(w.route(metro.platform_spot(), car * Vector3(1, 1, -1)).is_empty(), "没停车的那一侧能下去")
	w.dock(0)


func _mouth() -> void:
	var pos := Vector3(10, 0, -4)
	for yaw: float in [0.0, 1.1, PI]:
		var out: Array = Mouth.door(pos, yaw)
		check(not Mouth.entered(out[0], pos, yaw), "从站里出来又算进了站")
		check(Mouth.entered(pos + Basis(Vector3.UP, yaw) * Vector3(0, 0, -1.2), pos, yaw), "走进地铁口没算进站")
	# 三套年代、深的浅的都搭得起来，挡人的盒子不出占地（宽 5 米，前头到台阶边）；同一站叫两回只搭一座
	for era: String in ["old", "mil", "now"]:
		for deep: float in [3.3, 6.6]:
			for fenced: bool in [false, true]:
				var kit := preload("res://scripts/town3d/town3d.gd").new()
				kit.era = era
				kit._house_mats()
				var spec := {"名": "东大街", "深": deep}
				for twice in 2:
					if fenced:
						Mouth.fence(kit, Vector3.ZERO, 0.0, spec)
					else:
						Mouth.build(kit, Vector3.ZERO, 0.0, spec)
				var tag := "%s 深 %.1f%s" % [era, deep, " 围着" if fenced else ""]
				check(kit.solids.size() in ([1] if fenced else [3, 5]), "%s：叫两回搭了两座，%d 个盒子" % [tag, kit.solids.size()])
				var shut := false
				for q: Array in kit.solids:
					var c: Vector3 = q[0]
					var h: Vector2 = q[1]
					check(absf(c.x) + h.x <= 2.51 and c.z + h.y <= 0.56 and c.z - h.y >= -deep - 0.01, "%s：挡人的出了占地" % tag)
					shut = shut or absf(c.x) < h.x and absf(c.z + 1.0) < h.y
				check(shut == fenced, "%s：门口%s" % [tag, "没围住" if fenced else "堵着"])
				kit.free()


## 照着 ways 走到 to，最多走 limit 秒
func _walk(to: Vector3, what: String, limit := 60.0) -> void:
	var path: PackedVector3Array = metro.ways.route(me.position, to)
	check(not path.is_empty(), "%s：没有路" % what)
	var i := 0
	var t := 0.0
	while i < path.size() and t < limit:
		var d := path[i] - me.position
		if Vector2(d.x, d.z).length() < 0.3:
			i += 1
			continue
		me.go(Vector2(d.x, d.z).normalized() * 0.5, STEP)
		t += STEP
		await _tick()
	var end := me.position
	var g: float = metro.ways.ground(end.x, end.z)
	check(i >= path.size(), "%s：卡在 %s，还差 %d 步" % [what, end, path.size() - i])
	check(not is_nan(g) and absf(end.y - g) < 0.35, "%s：脚在 %.2f，地在 %.2f" % [what, end.y, g])


func _tick() -> void:
	await physics_frame
	metro.walk_to(STEP, me.position)
	if sound != null:
		sound._process(STEP)


func _trip() -> void:
	me = Walker.new()
	me.bare = true
	root.add_child(me)
	me.setup("mei", "young", metro.door(0)[0])
	me.add_to_group("walkers")
	metro.running = false
	await _walk(metro.platform_spot(4), "从 A 口下到站台")
	var ears := TownSound.new()      # 真的报站和进站声接上，坐这一站
	root.add_child(ears)
	ears.setup(metro)
	sound = MetroSound.new()
	root.add_child(sound)
	metro.listen(sound, ears)
	sound.set_process(false)      # 快放的时候一帧有一秒长，跟着走路的步子一起拨才准
	sound.step.connect(func(what: String) -> void: heard.append([what, metro.clock]))
	metro.running = true
	metro.side = -1      # 下一趟停南边，往后一站开
	metro._go("empty")
	var t := 0.0
	while metro.ways.docked != 1 and t < 40.0:
		t += STEP
		me.go(Vector2.ZERO, STEP)
		await _tick()
	check(metro.ways.docked == 1, "等了四十秒车没来")
	await _walk(Vector3(metro.Hall.door_x(4) + 1.2, 0, metro.Car.MID), "上车", 12.0)
	check(metro.inside(me.position), "没在车里，在 %s" % me.position)
	var was := me.position
	t = 0.0
	while stops.is_empty() and t < 90.0:
		t += STEP
		me.go(Vector2.ZERO, STEP)
		await _tick()
	check(gone.size() == 1 and gone[0]["id"] == "m_zhongxin", "上了车没报开走：%s" % [gone])
	check(stops.size() == 1 and stops[0]["id"] == "m_zhongxin", "坐了一站没到百货大楼")
	check(t < 60.0, "坐一站要 %.0f 秒，太久" % t)
	check(was.distance_to(me.position) < 0.3, "坐着车人挪了 %.2f 米" % was.distance_to(me.position))
	check(metro.hall.visible and absf(metro.hall.position.x) < 0.01, "到站了站没停正")
	while metro.ways.docked != 1 and t < 99.0:
		t += STEP
		await _tick()
	var out: Vector3 = metro.door(1)[0]
	await _walk(out, "下车，从 B 口出去")
	await _walk(out + Vector3(0, 3, 7.9), "上到街面", 20.0)
	check(outs.size() == 1 and outs[0]["到"] == "电影院", "走出 B 口没报：%s" % [outs])
	_heard(ears)
	check(me.fell == 0, "掉出去 %d 回" % me.fell)


## 声音和车对得上：广播、进站、开门、关门、开走、报下一站，一样不少，前后差不到 0.2 秒
func _heard(ears: Node) -> void:
	var at := {"train": [5.0], "stop": [Metro.STOP], "open": [Metro.OPEN, Metro.STOP, Metro.OPEN], "next": [8.5]}
	var names := heard.map(func(a: Array) -> String: return a[0])
	for w: String in at:
		check(w in names, "坐一趟车没听见 %s：%s" % [w, names])
	for a: Array in heard:
		if at.has(a[0]):
			check((at[a[0]] as Array).any(func(k: float) -> bool: return absf(float(a[1]) - k) < 0.2), "%s 响的时候车走到 %.1f 秒" % a)
	check(sound.stop == "zhongxin", "到了百货大楼，报站还当在 %s" % sound.stop)
	check(ears.inside == "metro_hall", "下了车还响着车厢里的声音")
	for line: Dictionary in [Metro.LINE_1, Metro.LINE_2]:
		var all: Array = line["站"]
		for i in all.size():
			var id := str(all[i]["id"]).trim_prefix("m_")
			for f: String in ["next", "at"] + (["to"] if i == 0 or i == all.size() - 1 else []):
				check(ResourceLoader.exists("res://audio/metro/say_%s_%s.ogg" % [f, id]), "%s 没录 say_%s" % [all[i]["名"], f])
