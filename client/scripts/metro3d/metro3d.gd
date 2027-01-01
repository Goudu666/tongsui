extends Node3D
## 一座可以反复用的地铁站（docs/METRO3D.md）：站台、楼梯扶梯、站厅、两个出口、一列能走进去的车。
## 站只搭一次，坐到下一站是把站名、线路色、出口、壁画换掉，不用再读一遍。
##   var metro := Metro.new(); 父节点.add_child(metro); metro.build(线)      线 = {"名", "色", "站": [一站一份，写法见 LINE_1]}
##   metro.arrive("哪一站的 id")                       站到那一站
##   metro.dress(air, 分钟, 天气)                     站里的光（town_air3d.gd）；air.town = metro
##   metro.walk_to(delta, 主角脚下)                    每帧
##   left(出口)        走到出口的楼梯顶上了，该换到街上去
##   boarded / arrived(站)   车门关上开走 / 到站开门
## 坐车的时候主角不动，是站往后退：走路、镜头那边什么都不用管。

signal left(way: Dictionary)
signal boarded(next: Dictionary)
signal arrived(stop: Dictionary)

const Hall := preload("res://scripts/metro3d/metro_hall.gd")
const Car := preload("res://scripts/metro3d/metro_car.gd")
const Ways := preload("res://scripts/metro3d/metro_ways.gd")
const Folk := preload("res://scripts/metro3d/metro_folk.gd")
const Kit3 := preload("res://scripts/metro3d/metro_kit.gd")

## 城里的两条线，站和全城总平面（主项目的 city.json）对得上。一条线写成这样；id 和 出口 由用的人定，这儿只管显示和原样报出去。画：河 / 年画 / 风筝
const LINE_1 := {"名": "一号线", "色": "#D9364F", "站": [
	{"id": "m_laochang", "名": "火车站", "拼音": "HUO CHE ZHAN", "画": "河", "出口": [{"字": "A", "到": "站前广场"}, {"字": "B", "到": "筒子楼"}]},
	{"id": "m_xuexiao", "名": "东大街", "拼音": "DONG DA JIE", "画": "风筝", "出口": [{"字": "A", "到": "中学"}, {"字": "B", "到": "游戏厅"}]},
	{"id": "m_zhongxin", "名": "百货大楼", "拼音": "BAI HUO DA LOU", "画": "河", "出口": [{"字": "A", "到": "百货大楼"}, {"字": "B", "到": "电影院"}]},
	{"id": "m_gongyuan", "名": "公园", "拼音": "GONG YUAN", "画": "年画", "出口": [{"字": "A", "到": "公园门口"}, {"字": "B", "到": "梧桐路"}]},
]}
const LINE_2 := {"名": "二号线", "色": "#0FA594", "站": [
	{"id": "m_xiaoqu", "名": "新小区", "拼音": "XIN XIAO QU", "画": "风筝", "出口": [{"字": "A", "到": "小区门口"}, {"字": "B", "到": "小区花园"}]},
	{"id": "m_zaoshi", "名": "戏台", "拼音": "XI TAI", "画": "年画", "出口": [{"字": "A", "到": "戏台空地"}, {"字": "B", "到": "早市"}]},
	{"id": "m_zhongxin", "名": "百货大楼", "拼音": "BAI HUO DA LOU", "画": "河", "出口": [{"字": "A", "到": "百货大楼"}, {"字": "B", "到": "电影院"}]},
	{"id": "m_dayuan", "名": "医院", "拼音": "YI YUAN", "画": "风筝", "出口": [{"字": "A", "到": "医院门口"}, {"字": "B", "到": "大院"}]},
	{"id": "m_daxue", "名": "大学", "拼音": "DA XUE", "画": "年画", "出口": [{"字": "A", "到": "大学门口"}, {"字": "B", "到": "银杏道"}]},
]}

const AWAY := 58.0                 ## 站退出去这么远就看不见了，换成一直跑的隧道
const EMPTY := 4.0                 ## 两趟车当中空多久
# 一趟车的钟。和报站、进站声对过（client/audio/town.json 的 metro），要改两边一起改
const SEEN := 9.5                  ## 从听见广播起，几秒车头露出来
const STOP := 15.1                 ## 停稳
const OPEN := 16.0                 ## 开门
const SHUT := 28.5                 ## 关门
const GO := 30.5                   ## 开走
const GONE := 41.0                 ## 走没了
const TRIP := 24.0                 ## 坐一站几秒，头上 UP 秒加速，末了 DOWN 秒减速
const UP := 7.0
const DOWN := 7.5
const ROAD := 234.0                ## 一站多长（米）：得是 4.5 的整数倍，隧道的花纹才接得上

var hall := Hall.new()
var car := Car.new()
var tube := Kit3.new()
var ways := Ways.new()
var folk := Folk.new()              ## 站里的几位
var riders := Folk.new()            ## 车上的几位
var line := {}
var at := 0                        ## 眼下是第几站
var side := 1                      ## 这一趟停哪一侧：1 南边往后一站开，-1 北边往前一站开
var state := "empty"               ## empty 没车 / in 听见了，正在来 / open 停着 / out 开走，没带主角 / ride 带着主角在路上
var clock := 0.0                   ## empty 空了几秒；ride 开出来几秒；别的是这一趟走到第几秒，照上头那张钟
var aboard := false
var sound: Node = null             ## 报站和进站声（audio/metro_sound.gd），用 listen() 接上；没有也照样走
var follow := false                ## 两台手机在同一站：这台照着那台的车走（sync），不自己叫车
var also := Vector3.INF            ## 另一个人脚下在哪：TA 站在车门当中也不关门
var era := "old"                   ## 哪一套年代：old 九十年代、mil 千禧、now 现在。在 build() 以前给，站里车上的人跟着换
var running := true                ## 关了车就不来（截图、考试用）

var _hit_station := StaticBody3D.new()
var _low_station := StaticBody3D.new()
var _hit_train := StaticBody3D.new()
var _low_train := StaticBody3D.new()
var _veil := StaticBody3D.new()    ## 车厢两边的帘子：人在车里的时候只挡镜头，别从门洞、车窗退到车外头去
var _shutters := {}                ## 哪一侧的门洞 -> StaticBody3D：没开门的时候挡着
var _mural := Node3D.new()
var _aloft := Node3D.new()      ## 站厅顶上吊着的，和画一起换
var _t := 0.0
var _me := Vector3.ZERO
var _speed := 0.0
var _gone := 0.0                   ## 这一趟开出去多少米
var _told := false                 ## 「到了」换上没有
var _was_out := -1
var _was_gate := false
var _places := {}
var _paint := ""


func build(p_line := LINE_1, stop := 0, people := true) -> void:
	line = p_line
	hall.line_col = Color(str(line["色"]))
	add_child(hall)
	hall.name = "station"
	hall._rng.seed = 7
	hall._deco.seed = 7
	hall.look = "young"
	hall._metro_mats()
	hall._begin()
	hall.platform()
	hall.hall()
	hall._commit(hall)
	hall.flush()
	hall.build_leaves()
	hall.build_belts()
	hall.add_child(_mural)
	hall.add_child(_aloft)
	_floors()
	add_child(car)
	car.name = "train"
	car._rng.seed = 3
	car.build_train(hall.line_col)
	add_child(tube)
	tube.name = "tube"
	tube._metro_mats()
	tube._begin()
	tube.tunnel(-90.0, 70.0)
	tube._commit(tube)
	tube.flush()
	tube.visible = false
	if people:
		hall.add_child(folk)
		folk.settle(Folk.STATION, "autumn", era)
		car.add_child(riders)
		riders.settle(Folk.TRAIN, "autumn", era)
		for f: Node3D in folk.people + riders.people:
			var q := [f.position + Vector3(0, 0.8, 0), Vector3(0.5, 1.6, 0.5), 0.0, 0.0, true]
			(hall.hits if f in folk.people else car.hits).append(q)
	_bodies()
	ways.build(hall.hits, car.hits)
	arrive_at(stop)
	_park(1, false)
	car.visible = false


## 两块打蜡的地：灯、柱子在哪
func _floors() -> void:
	var p: ShaderMaterial = hall._mat("floor_p")
	var mid := (Hall.WEST + Hall.EAST) * 0.5
	var half := (Hall.EAST - Hall.WEST) * 0.5
	p.set_shader_parameter("roof", 4.25)
	p.set_shader_parameter("strips", 4)
	p.set_shader_parameter("strip", [Vector4(mid, 0.9, half, 0.10), Vector4(mid, -0.9, half, 0.10), Vector4(mid, Hall.POST - 0.27, half, 0.05), Vector4(mid, -Hall.POST + 0.27, half, 0.05)])
	p.set_shader_parameter("posts", Vector4(Hall.WEST + 0.6, Hall.DOOR, Hall.POST, 0.34))
	p.set_shader_parameter("border", Vector4(Hall.EDGE - 1.28, Hall.EDGE - 0.5, 0, 0))
	var h: ShaderMaterial = hall._mat("floor_h")
	h.set_shader_parameter("roof", Hall.ROOF)
	h.set_shader_parameter("strips", 4)
	var s: Array = []
	for x: float in Hall.LINES:
		s.append(Vector4(x, 0.0, -(Hall.WIDE - 0.9), 0.15))
	h.set_shader_parameter("strip", s)
	h.set_shader_parameter("posts", Vector4(Hall.PILLARS[0], Hall.PILLARS[1] - Hall.PILLARS[0], 5.2, 0.42))
	h.set_shader_parameter("border", Vector4(Hall.WIDE - 0.9, Hall.WIDE - 0.3, 0, 0))
	h.set_shader_parameter("col_a", Color("#b5aca5"))


# ---------------------------------------------------------------- 撞得着的

const WALL_LAYER := 1
const EYE_LAYER := 16              ## 只挡镜头（walk/city.gd 的 EAVES）
const LOW_LAYER := 4               ## 矮的：挡人不挡镜头（和 scripts/walk/ 一样）

func _bodies() -> void:
	hall.add_child(_hit_station)
	hall.add_child(_low_station)
	car.add_child(_hit_train)
	car.add_child(_low_train)
	_low_station.collision_layer = LOW_LAYER
	_low_train.collision_layer = LOW_LAYER
	for q: Array in hall.hits:
		_shape(_low_station if q[4] else _hit_station, q)
	for q: Array in car.hits:
		_shape(_low_train if q[4] else _hit_train, q)
	_veil.collision_layer = 0
	add_child(_veil)
	for e: float in [-1.0, 1.0]:
		_shape(_veil, [Vector3((Hall.WEST + Hall.EAST) * 0.5, 1.5, e * Car.HW), Vector3(Hall.EAST - Hall.WEST, 3.0, 0.1), 0.0, 0.0, false])
	for s: int in [-1, 1]:
		var b := StaticBody3D.new()
		b.collision_layer = LOW_LAYER
		hall.add_child(b)
		_shutters[s] = b
		_shape(b, [Vector3((Hall.WEST + Hall.EAST) * 0.5, 1.0, s * (Hall.EDGE - 0.16)), Vector3(Hall.EAST - Hall.WEST, 2.0, 0.16), 0.0, 0.0, true])


func _shape(to: StaticBody3D, q: Array) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = q[1]
	c.shape = b
	c.transform = Transform3D(Basis(Vector3.UP, float(q[2])) * Basis(Vector3.RIGHT, float(q[3])) * Basis(Vector3.BACK, float(q[5]) if q.size() > 5 else 0.0), q[0])
	to.add_child(c)


# ---------------------------------------------------------------- 站名、出口、壁画

func stop_now() -> Dictionary:
	return line["站"][at]


## 换一条线（换乘，或者从另一条线的站口进来）：只换颜色和字，不重搭
func set_line(p_line: Dictionary, id := "") -> void:
	line = p_line
	hall.recolor(Color(str(line["色"])))
	car.recolor(Color(str(line["色"])))
	at = 0
	arrive(id if id != "" else str(line["站"][0]["id"]))


func arrive(id: String) -> void:
	for i in (line["站"] as Array).size():
		if str(line["站"][i]["id"]) == id:
			arrive_at(i)
			return


func _near_stop(d: int) -> Dictionary:
	var i := at + d
	return line["站"][i] if i >= 0 and i < (line["站"] as Array).size() else {}


func arrive_at(i: int) -> void:
	at = i
	var s := stop_now()
	var nm := str(s["名"])
	for q: Array in hall.names:
		var l: Label3D = q[0]
		match str(q[1]):
			"tall": l.text = "\n".join(nm.split(""))
			"latin": l.text = str(s.get("拼音", ""))
			_: l.text = nm.trim_suffix("站") + "站" if nm.length() < 4 else nm
	for q: Array in hall.exits:
		var w: Dictionary = s["出口"][q[2]] if int(q[2]) < (s["出口"] as Array).size() else {}
		match str(q[1]) if not w.is_empty() else "":
			"": (q[0] as Label3D).text = ""
			"gate": (q[0] as Label3D).text = "%s口  %s" % [w["字"], w["到"]]
			"way": (q[0] as Label3D).text = str(w["到"])
			"mouth": (q[0] as Label3D).text = "%s 口  %s" % [w["字"], w["到"]]
	for q: Array in hall.next_signs:
		if str(q[1]) == "to":
			var n := _near_stop(int(q[2]))
			(q[0] as Label3D).text = "往 %s" % n["名"] if not n.is_empty() else "终点站"
	_line_maps()
	_say_next(0)
	_repaint(str(s.get("画", "河")))
	_waits()


## 线路图：几站就几个点，匀着排开；眼下这站是红的
func _line_maps() -> void:
	var all: Array = line["站"]
	var n := all.size()
	for q: Array in hall.stops:
		var i: int = q[2]
		for k in 2:
			var l: Label3D = q[k]
			l.visible = i < n
			if i < n:
				var was := (q[5] as Transform3D).affine_inverse() * l.position
				l.position = (q[5] as Transform3D) * Vector3(float(q[3]) + float(q[4]) * lerpf(-0.40, 0.40, float(i) / maxf(1.0, n - 1.0)), was.y, was.z)
				l.modulate = Color("#D9485F") if i == at else Kit3.INK_P
		if i < n:
			(q[1] as Label3D).text = "\n".join(str(all[i]["名"]).split(""))
	var row := PackedStringArray()
	for i in n:
		row.append(("●" if i == at else "○") + str(all[i]["名"]))
	for l: Label3D in car.maps:
		l.text = " ".join(row)


## 车里的走字屏。d：0 眼下在站里，1 / -1 正往哪边开；soon：站牌已经换成下一站了，人还在路上
func _say_next(d: int, soon := false) -> void:
	for q: Array in car.boards:
		var l: Label3D = q[0]
		if str(q[1]) == "dest":
			var all: Array = line["站"]
			l.text = str(all[-1 if side > 0 else 0]["名"])
		else:
			l.text = "下一站  %s" % stop_now()["名"] if soon else "%s到了" % stop_now()["名"] if d == 0 else "下一站  %s" % _near_stop(d).get("名", "")


func _repaint(what: String) -> void:
	if what == _paint:
		return
	_paint = what
	for c in _mural.get_children():
		c.free()
	hall._begin()
	hall.paint(what)
	hall._hull = null
	hall._commit(_mural, false)
	_mural.transform = hall.mural_at
	for c in _aloft.get_children():
		c.free()
	hall._begin()
	hall.aloft(what)
	hall._hull = null
	hall._commit(_aloft, false)
	_aloft.position = Vector3(hall.TOP + 13.0, hall.HALL, 0.0)


# ---------------------------------------------------------------- 车

## 把车摆到哪一侧。北边那侧整列转半圈
func _park(s: int, open: bool) -> void:
	side = s
	car.rotation.y = 0.0 if s > 0 else PI
	_slide_train(0.0)
	tube.rotation.y = car.rotation.y
	tube.position = Vector3.ZERO if s > 0 else Vector3(-22.5, 0, 0)      # 4.5 的整数倍，花纹才接得上
	_doors(1.0 if open else 0.0)
	_lock(open)
	_say_next(0)


func _slide_train(x: float) -> void:
	car.position = Vector3((0.0 if side > 0 else Hall.WEST + Hall.EAST) + x, 0, 0)


## 门开了几成
func _doors(k: float) -> void:
	var w := smoothstep(0.0, 1.0, k) * 0.74
	(hall.leaves[side][0] as Node3D).position.x = -w
	(hall.leaves[side][1] as Node3D).position.x = w
	(car.leaves[0] as Node3D).position.x = -w
	(car.leaves[1] as Node3D).position.x = w


func _lock(open: bool) -> void:
	for s: int in [-1, 1]:
		(_shutters[s] as StaticBody3D).collision_layer = 0 if open and s == side else LOW_LAYER
	ways.dock(side if open else 0)


## 主角在不在车里
func inside(p: Vector3) -> bool:
	return absf(p.z * side - Car.MID) < Car.HW + 0.02 and p.x > Hall.WEST and p.x < Hall.EAST


## 站进车厢里头了，不是刚跨过车门
func deep_in(p: Vector3) -> bool:
	return inside(p) and absf(p.z * side - Car.MID) < Car.HW - 0.4


func _go(s: String) -> void:
	state = s
	clock = 0.0


func _train(delta: float) -> void:
	clock += delta
	match state:
		"empty":
			if clock > EMPTY + (3.0 if follow else 0.0):
				# 人在站台上就来 TA 跟前这一侧的，不在就两边轮着来
				_come((1 if _me.z > 0.0 else -1) if _me.y < 1.0 and absf(_me.z) > 1.0 and absf(_me.z) < Hall.EDGE else -side)
		"in":
			car.visible = clock >= SEEN - 0.3
			_slide_train(-side * 90.0 * pow(1.0 - clampf((clock - SEEN) / (STOP - SEEN), 0.0, 1.0), 2.0))
			if clock >= STOP:
				state = "open"
		"open":
			_doors(clampf((clock - OPEN) / 0.9, 0.0, 1.0) if clock < SHUT else clampf(SHUT + 0.9 - clock, 0.0, 1.0))
			if clock > OPEN + 0.5 and clock < SHUT and ways.docked == 0:
				_lock(true)
			if clock >= SHUT - 0.1 and ways.docked != 0:
				if _in_doorway(_me) or also.is_finite() and _in_doorway(also):      # 有人站在门当中，再等等
					clock = SHUT - 0.3
					if sound != null:
						sound.t = clock
				elif clock >= SHUT:
					_lock(false)
			if clock >= GO:
				_gone = 0.0
				aboard = inside(_me)
				if not aboard:
					state = "out"
					return
				_go("ride")
				_freeze(true)
				_say_next(side)
				if sound != null:
					sound.ride(_block(_near_stop(side)), TRIP)
				boarded.emit(_near_stop(side))
		"out":
			_slide_train(side * 100.0 * pow(clampf((clock - GO) / (GONE - GO), 0.0, 1.0), 2.0))
			if clock >= GONE:
				car.visible = false
				_go("empty")
		"ride":
			_riding()


## 照着另一台手机上的车走：state、side、clock 是那边的。差半秒以内不动，省得一抖一抖；人在自己这趟车里就不硬换
func sync(s: String, sd: int, c: float) -> void:
	if s == "ride" or state == "ride":
		if s == state and side == sd and absf(c - clock) > 0.5 and (c < TRIP * 0.5) == (clock < TRIP * 0.5):
			_set_clock(c)
		return
	if s == "empty":
		if state != "empty" and not (state == "out" and clock > GONE - 2.0) and not inside(_me) and not (state == "in" and clock < 1.0):
			car.visible = false
			_doors(0.0)
			_lock(false)
			_go("empty")
			if sound != null:
				sound.t = -1.0
		return
	if state == "empty" or side != sd:
		if inside(_me) or s == "out" and c > GONE - 1.0:
			return
		_doors(0.0)
		_come(sd)
	elif absf(c - clock) < 0.5:
		return
	_set_clock(c)
	state = "in" if c < STOP else ("open" if c < GO else "out")
	car.visible = c >= SEEN - 0.3
	if state != "in":
		_slide_train(0.0)
	_lock(c > OPEN + 0.5 and c < SHUT)
	_doors(clampf((c - OPEN) / 0.9, 0.0, 1.0) if c < SHUT else clampf(SHUT + 0.9 - c, 0.0, 1.0))


func _set_clock(c: float) -> void:
	clock = c
	if sound != null:
		sound.t = c


## 来一趟停 s 那一侧的。到头的那一侧没有车
func _come(s: int) -> void:
	if _near_stop(s).is_empty():
		s = -s
	_park(s, false)
	_go("in")
	_slide_train(-side * 90.0)
	if sound != null:
		_places["track"] = [Vector3(Car.car_x(1) - side * 60.0, 1.0, side * Car.MID), Vector3(Car.car_x(1) + side * 60.0, 1.0, side * Car.MID)]
		sound.come(_block((line["站"] as Array)[-1 if side > 0 else 0]))


## 开出来多远只看几秒，快慢一条线：慢慢起来，平着跑，慢慢停
func _riding() -> void:
	var top := ROAD / (TRIP - (UP + DOWN) * 0.5)
	var ease_ := func(x: float) -> float: return x * x * x - x * x * x * x * 0.5
	_speed = top * smoothstep(0.0, UP, clock) * (1.0 - smoothstep(TRIP - DOWN, TRIP, clock))
	var done: float = top * (UP * ease_.call(minf(clock / UP, 1.0)) + maxf(0.0, clock - UP))
	var rest: float = top * (DOWN * ease_.call(clampf((TRIP - clock) / DOWN, 0.0, 1.0)) + maxf(0.0, TRIP - DOWN - clock))
	if clock < TRIP * 0.5:
		_gone = done
	else:
		if _gone > 0.0:
			arrive_at(at + side)      # 下一站的牌子趁看不见的时候换好
			_say_next(0, true)
		if clock >= TRIP - 4.0 and not _told:
			_told = true
			_say_next(0)
		_gone = -rest
	hall.visible = absf(_gone) < AWAY
	tube.visible = not hall.visible
	hall.position.x = -side * _gone
	_run()
	if clock >= TRIP:
		hall.position.x = 0.0
		_gone = 0.0
		_speed = 0.0
		_told = false
		_freeze(false)
		_run()
		aboard = false
		state = "open"
		clock = STOP
		if sound != null:
			sound.stop = _block(stop_now())
			sound.halt(_block((line["站"] as Array)[-1 if side > 0 else 0]))
		arrived.emit(stop_now())


func _run() -> void:
	var m: ShaderMaterial = tube._mat("tunnel")
	m.set_shader_parameter("run", _gone)
	m.set_shader_parameter("speed", _speed)
	(hall._mat("tunnel") as ShaderMaterial).set_shader_parameter("speed", _speed)


## 车在开：站的碰撞先收起来，别蹭着车里的人；车门洞由车自己挡住
func _freeze(on: bool) -> void:
	_hit_station.collision_layer = 0 if on else WALL_LAYER
	_low_station.collision_layer = 0 if on else LOW_LAYER
	var b: StaticBody3D = _shutters[side]
	b.position.z = side * 0.34 if on else 0.0
	b.reparent(self if on else hall, false)


func _in_doorway(p: Vector3) -> bool:
	return p.z * side > Hall.EDGE - 0.5 and p.z * side < Hall.EDGE + 0.55 and p.x > Hall.WEST and p.x < Hall.EAST


func _waits() -> void:
	for q: Array in hall.next_signs:
		if str(q[1]) == "wait":
			var s: int = q[2]
			var n := _near_stop(s)
			if n.is_empty():
				(q[0] as Label3D).text = "本站终点"
			elif s == side and (state == "open" or state == "in" and clock > SEEN):
				(q[0] as Label3D).text = "往 %s  到站" % n["名"]
			else:
				(q[0] as Label3D).text = "往 %s  %d 分钟" % [n["名"], 2 if s == side else 1]


# ---------------------------------------------------------------- 声音

## 接上报站、进站声：p_sound 是 audio/metro_sound.gd，ears 是 audio/town_sound.gd。之后来车、上车、刷卡都由这边叫
func listen(p_sound: Node, ears: Node) -> void:
	sound = p_sound
	_places = {
		"track": [Vector3(-60, 1, Car.MID), Vector3(60, 1, Car.MID)],
		"horns": [Vector3(Hall.door_x(1), 3.6, 0), Vector3(Hall.door_x(6), 3.6, 0), Vector3(Hall.TOP + 10.0, Hall.HALL + 3.4, 0)],
		"gates": [Vector3(Hall.BAR, Hall.HALL + 1.2, 0)],
	}
	sound.setup(ears, _places, _block(stop_now()))
	if state == "in" or state == "open":
		_go("empty")
		car.visible = false
		_lock(false)
		_doors(0.0)


## 站的 id 去掉 m_ 就是那一块的名字
func _block(s: Dictionary) -> String:
	return str(s.get("id", "")).trim_prefix("m_")


# ---------------------------------------------------------------- 每帧、出入口

var _tell := 0.0

## 每帧喊：主角脚下在哪，镜头在哪
func walk_to(delta: float, me: Vector3, eye := Vector3.INF) -> void:
	_t += delta
	if hall.visible:
		folk.walk_to(delta, me, eye)
	if car.visible:
		riders.walk_to(delta, me, eye)
	_me = me
	hall.roll(_t)
	if running:
		_train(delta)
	_veil.position.z = side * Car.MID
	_veil.collision_layer = EYE_LAYER if deep_in(me) else 0
	_tell -= delta
	if _tell < 0.0:
		_tell = 1.0
		_waits()
	var g := absf(me.x - Hall.BAR) < 0.9 and me.y > Hall.HALL - 0.3 and absf(me.z) < 2.5 * Hall.LANE
	if g and not _was_gate and sound != null:
		sound.beep(Vector3(me.x, Hall.HALL + 1.2, me.z))
	_was_gate = g
	var k := gate_at(me)
	if k != _was_out:
		_was_out = k
		if k >= 0:
			left.emit(stop_now()["出口"][k])


## 站在扶梯上的人该被带着往哪边走（米每秒），不在扶梯上是 0
func drift(p: Vector3) -> Vector3:
	if p.x < Hall.EAST - 0.2 or p.x > Hall.TOP + 0.2 or absf(absf(p.z) - 2.72) > 0.62:
		return Vector3.ZERO
	return Vector3(0.68, 0, 0) * (1.0 if p.z > 0.0 else -1.0)


## 走到哪个出口的顶上了：0 是 A（北）、1 是 B（南），都不是 -1
func gate_at(p: Vector3) -> int:
	if absf(p.z) < Hall.WIDE + Hall.OUT + Hall.UP + 0.5 or p.y < Hall.HALL + Hall.RISE - 0.4 or p.x < Hall.WAY[0] or p.x > Hall.WAY[1]:
		return -1
	return 0 if p.z < 0.0 else 1


## 从第几个出口进来站在哪：[脚下, 脸朝哪（yaw，0 朝北，往东为正）]
func door(k: int) -> Array:
	var z := (Hall.WIDE + Hall.OUT - 0.6) * (-1.0 if k == 0 else 1.0)
	return [Vector3((Hall.WAY[0] + Hall.WAY[1]) * 0.5, Hall.HALL, z), PI if k == 0 else 0.0]


## 在车门口、站台当中落脚（测试、剧情用）
func platform_spot(i := 4) -> Vector3:
	return Vector3(Hall.door_x(i), 0, 1.6)


# ---------------------------------------------------------------- 光。town_air3d 当它是一片街来喊的那几样

const KEY := Color(0.96, 0.925, 0.865)
const SHADE := Color(0.60, 0.555, 0.655)
const SKY_KEYS := ["zenith", "mid", "horizon", "cloud_col", "cloud_shadow", "disc_col", "night_k", "cloud_amt", "sun_dir", "low", "disc_r"]

## 站里的光：不管几点都是顶上的灯。天还是外头那一会儿的天，出口看得见
func dress(air: Node, minute: float, weather := "", snowing := false) -> void:
	air.town = self
	air.clock(minute, weather, snowing)
	var keep := {}
	for k: String in SKY_KEYS:
		keep[k] = air.sky.get_shader_parameter(k)
	var night: float = air.night
	air.clock(720.0, "")
	for k: String in SKY_KEYS:
		air.sky.set_shader_parameter(k, keep[k])
	for g: String in ["g_night", "g_wet", "g_snow"]:
		RenderingServer.global_shader_parameter_set(g, 0.0)
	air._to_sun = Vector3(0.30, 0.90, 0.32).normalized()
	air.sun.look_at_from_position(Vector3.ZERO, -air._to_sun, Vector3.UP)
	air.sun.light_color = Color(KEY.r - SHADE.r, KEY.g - SHADE.g, KEY.b - SHADE.b)
	air.sun.shadow_opacity = 0.75
	air.env.ambient_light_color = SHADE
	air._turn_lights()
	var out_ := (keep["horizon"] as Color).lerp(Color.WHITE, 0.55 * (1.0 - night)) * lerpf(1.0, 0.55, night)
	air.figures = air.figures.filter(func(f: Variant) -> bool: return is_instance_valid(f) and not f in folk.people and not f in riders.people)
	for f: Node in folk.people + riders.people:
		f.sunlit(air.skin)
	(hall._mat("out") as StandardMaterial3D).albedo_color = Color(out_.r, out_.g, out_.b)
	(hall._mat("out_win") as StandardMaterial3D).albedo_color = Color(1, 1, 1).lerp(Color(2.0, 1.5, 0.9), night)


func set_tone(_t_: Dictionary) -> void:
	pass


func set_sky_tint(c: Color) -> void:
	hall.set_sky_tint(c)


func set_mirror(_m: Texture2D) -> void:
	pass


func light_up(_on: float) -> void:
	for l: Array in hall.lamps:
		(l[0] as OmniLight3D).visible = true
		(l[0] as OmniLight3D).light_energy = float((l[0] as Node).get_meta("energy"))


func water_sky(_sky: ShaderMaterial) -> void:
	pass


func near_lamps(_me_: Vector3) -> void:
	pass


## 镜头能退多远：撞站里的墙（和 town3d.room_for 一个写法，没开物理的时候用）
func room_for(me: Vector3, dir: Vector3, back: float, high: float) -> float:
	var a := me + Vector3(0, high, 0)
	var way := Vector3(dir.x, 0, dir.z).normalized()
	var best := back + 0.25
	for q: Array in hall.hits + (car.hits if car.visible and side > 0 else []):
		if q[4] or float(q[3]) != 0.0 or q.size() > 5:
			continue
		var b := Basis(Vector3.UP, float(q[2]))
		var box := AABB(-(q[1] as Vector3) * 0.5, q[1]).grow(0.1)
		var l: Vector3 = b.inverse() * (a - (q[0] as Vector3))
		if box.has_point(l):
			continue
		var at_: Variant = box.intersects_segment(l, l + b.inverse() * way * best)
		if at_ != null:
			best = minf(best, l.distance_to(at_))
	return maxf(best - 0.25, 0.5)
