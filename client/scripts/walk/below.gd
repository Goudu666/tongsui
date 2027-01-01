extends Node3D
## 地铁站接在走着玩的城上（docs/WALK.md「坐地铁」）：walk.gd 下到站里的时候，碰撞、寻路、画面都换成它。
## 它顶 city.gd 和 street.gd 两个的班，walk.gd 照旧问 route、near、thin；站长什么样、车怎么开归 metro3d/。
## 站里的坐标是站自己的，和城图没关系：城里问「我在哪儿」，答的是这一站在街上的那个点（here()）。

signal up(block: String, at: Vector2, face: float)      ## 走到出口顶上了，街上落在哪儿、脸朝哪儿
signal stopped(block: String)                            ## 坐到了另一站

const Metro := preload("res://scripts/metro3d/metro3d.gd")
const Map := preload("res://scripts/walk/map.gd")
const CityMap := preload("res://scripts/walk/city_map.gd")
const MetroSound := preload("res://scripts/audio/metro_sound.gd")

var metro := Metro.new()
var walk: Node3D
var thin: Array = []
var gray := Node3D.new()
var deep := true                  ## 楼梯上下也照格子绕，不是上了房顶（pilot.gd）
var year := 1995
var boss := true                  ## 两台手机都在这一站：车听不听我这台的（先到的说了算）
var _since := 0.0                 ## 到这一站多久了
var _met := false                 ## 已经和 TA 对上了
var _apart := 0.0                 ## 对不上有多久了
var _end := -1                    ## 在哪个终点站喊过下车了
var look := ""                    ## 照哪个年代搭的（Map.look_of）：不对了 walk.gd 就重搭一座
var _minute := 720.0
var _weather := ""


func _init(p_walk: Node3D) -> void:
	walk = p_walk
	add_child(gray)
	gray.visible = false


func open(stop: String, p_year: int) -> void:
	year = p_year
	_end = -1
	if metro.get_parent() == null:
		look = Map.look_of(year)
		metro.set("era", look)        # 站里车上的人照它换；那边还没分年代就没这一样
		add_child(metro)
		metro.build(_line(stop))
		metro.left.connect(_left)
		metro.boarded.connect(_boarded)
		metro.arrived.connect(func(s: Dictionary) -> void:
			if not _met:
				_since = 0.0
			stopped.emit(_block(s)))
	_since = 0.0
	_met = false
	_apart = 0.0
	boss = true
	metro.follow = false
	metro.also = Vector3.INF
	metro.set_line(_line(stop), stop)
	metro.running = (metro.line["站"] as Array).size() > 1      # 只通了一站：没有车
	if walk.ears != null:
		if metro.sound != null:
			metro.sound.leave()
		var voice := MetroSound.new()
		add_child(voice)
		metro.listen(voice, walk.ears)


# ---------- 两台手机 ----------

const STATES := ["empty", "in", "open", "out", "ride"]

## 报给对面那台：我在站里哪儿、车走到哪儿了（city.ts 的 u）
func say() -> Array:
	var p: Vector3 = walk.me.position
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(wrapf(walk.me.face, -PI, PI), 0.01),
		line_no(), STATES.find(metro.state), metro.side, snappedf(metro.clock, 0.1), 1 if boss else 0]


## 对面那台报来的；没在站里、坏数，都是空的
static func heard(u: Variant, block: String) -> Dictionary:
	if not u is Array or u.size() != 9 or int(u[5]) < 0 or int(u[5]) >= STATES.size():
		return {}
	return {"block": block, "pos": Vector3(u[0], u[1], u[2]), "face": float(u[3]), "line": int(u[4]), "state": STATES[int(u[5])], "side": 1 if float(u[6]) > 0.0 else -1, "clock": float(u[7]), "boss": int(u[8]) == 1}


func line_no() -> int:
	return 2 if metro.line["名"] == Metro.LINE_2["名"] else 1


## TA 也在这一站、这条线上，而且都在车上或者都不在：看得见、碰得着
func together(q: Dictionary) -> bool:
	return not q.is_empty() and q.block == Map.area and q.line == line_no() and (q.state == "ride") == (metro.state == "ride") and (q.state != "ride" or q.side == metro.side)


## 每帧：和 TA 那台对表。返回这会儿算不算在一块儿（差一口气的时候不算散）
func pair(q: Dictionary, delta: float) -> bool:
	_since += delta
	if not together(q):
		_apart += delta
		if _apart > 1.0:
			_met = false
			metro.follow = false
			metro.also = Vector3.INF
		return _met
	_apart = 0.0
	if not _met:
		_met = true
		boss = _since > 1.5
	if boss == q.boss and _since > 3.0:      # 一起下来的，两边都以为自己先到、或者都让着
		boss = walk.me.role == "qing"
	metro.follow = not boss
	metro.also = q.pos
	if not boss:
		metro.sync(q.state, q.side, q.clock)
	return true


## 出站了：车、报站都收声，耳朵还给街上
func shut() -> void:
	if metro.sound != null:
		metro.sound.leave()
		metro.sound = null


## 这一站走的是哪条线：只留街铺好了的站。两条线都停的先给一号线
func _line(stop: String, other := false) -> Dictionary:
	var all := [Metro.LINE_1, Metro.LINE_2].filter(func(l: Dictionary) -> bool:
		return _runs(l) and (l["站"] as Array).any(func(s: Dictionary) -> bool: return s.id == stop))
	var l: Dictionary = (all[-1 if other else 0] if not all.is_empty() else Metro.LINE_1).duplicate()
	l["站"] = (l["站"] as Array).filter(func(s: Dictionary) -> bool: return CityMap.laid(_block(s)) or s.id == stop)
	return l


func _runs(l: Dictionary) -> bool:
	return CityMap.lines(year).any(func(q: Dictionary) -> bool: return q["名"] == l["名"])


static func _block(s: Dictionary) -> String:
	return str(s.id).trim_prefix("m_")


## 两条线都停的站：换另一条；换不了是空的
func other_line() -> String:
	var s: String = metro.stop_now().id
	var l := _line(s, true)
	return str(l["名"]) if l["名"] != metro.line["名"] and (l["站"] as Array).size() > 1 and not metro.aboard else ""


func change() -> void:
	metro.set_line(_line(metro.stop_now().id, metro.line["名"] == Metro.LINE_1["名"]), metro.stop_now().id)
	metro.running = (metro.line["站"] as Array).size() > 1
	if metro.sound != null:
		metro.sound.stop = _block(metro.stop_now())


func stop_name() -> String:
	return str(metro.stop_now()["名"])


## 这一站在城图上的那个点
func here() -> Vector2:
	for s: Dictionary in Map.plan["车站"]:
		if s.id == metro.stop_now().id:
			return Vector2(s.x, s.y)
	return Vector2.ZERO


func _left(way: Dictionary) -> void:
	var s: Dictionary = (Map.plan["车站"] as Array).filter(func(q: Dictionary) -> bool: return q.id == metro.stop_now().id)[0]
	var land := Map.out_of(s) if way.get("字", "A") == "A" else spot(_block(metro.stop_now()), str(way.get("到", "")), here())      # A 口就是街上搭着的那个口子
	up.emit(_block(metro.stop_now()), land[0], land[1])


## 出站落在哪儿：出口上写的那个地方在这一块里就到它跟前的路上，不然就在站牌边上。脸朝这条路长的那一头
static func spot(block: String, to: String, sign: Vector2) -> Array:
	var want := sign
	if Map.P.has(to) and to in Map.AREAS[block]["点"]:
		want = Map.P[to]
	var at := want
	var look := CityMap.px_mid(block) - want
	var best := INF
	for r: Dictionary in Map.plan["路"]:
		if r["块"] is String and r["块"] == block:
			var c := Geometry2D.get_closest_point_to_segment(want, Map.P[r["从"]], Map.P[r["到"]])
			if c.distance_to(want) < best:
				best = c.distance_to(want)
				at = c
				look = [Map.P[r["从"]] - c, Map.P[r["到"]] - c].reduce(func(a: Vector2, b: Vector2) -> Vector2: return a if a.length() > b.length() else b)
	return [at, atan2(look.x, -look.y)]


## 关门开走了：TA 跟着我的，落在站台上就拉上来
func _boarded(_next: Dictionary) -> void:
	var ta: CharacterBody3D = walk.ta
	if walk.ta_below and not walk.real() and not metro.inside(ta.position):
		ta.jump(beside(walk.me.position))


## 紧挨着 p 站得住的一点（TA 落脚用）
func beside(p: Vector3) -> Vector3:
	for a: float in [0.0, PI, PI * 0.5, -PI * 0.5]:
		var q := p + Vector3(cos(a), 0, sin(a)) * 0.9
		var n: Vector3 = metro.ways.near(q, 2)
		if n.distance_to(p) > 0.5 and n.distance_to(p) < 1.6 and metro.inside(n) == metro.inside(p):
			return n
	return p


## 开着门、人还在车里：要去街上别处的自己下车；到头了都得下，快关门了还没动就送到站台上，车不往没有站的地方开
func _off(me: Vector3) -> void:
	if metro.state != "open" or metro.ways.docked == 0 or not metro.inside(me):
		return
	if walk._beyond.is_finite():
		if not walk._pilot.busy():
			walk.walk_to(walk._beyond)
	elif metro._near_stop(metro.side).is_empty() and metro.clock < metro.SHUT - 0.2:
		if _end != metro.at:
			_end = metro.at
			walk.hud.toast("终点站到了")
			walk._pilot.set_off(me, _platform())
		if metro.clock > metro.SHUT - 1.0:
			walk.me.jump(Vector3(_platform().x, 0.0, -_platform().y))


## 我这个门口外头的站台
func _platform() -> Vector2:
	var p: Vector3 = metro.platform_spot(4)
	return Vector2(p.x, -p.z * metro.side)


# ---------- 顶 city.gd、street.gd 的班 ----------

func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector3 in metro.ways.route(_deep(a), _deep(b)):
		out.append(Map.flat(p))
	return out


func near(p: Vector2) -> Vector2:
	return Map.flat(metro.ways.near(_deep(p)))


func _deep(p: Vector2) -> Vector3:
	var g: float = metro.ways.ground(p.x, -p.y)
	return Vector3(p.x, 0.0 if is_nan(g) else g, -p.y)


## 从 k 号口子（0 是 A、1 是 B）进来站在哪、脸朝哪。那边的朝向 0 是北，这边 0 是南
func door(k: int) -> Array:
	var d: Array = metro.door(k)
	return [d[0], wrapf(PI - float(d[1]), -PI, PI)]


func clock(minute: float, weather: String) -> void:
	_minute = minute
	_weather = weather
	walk.air.figures = [walk.me.fig, walk.ta.fig]
	metro.dress(walk.air, minute, weather, weather == "snow")


func air(_c: Color, _night: float) -> void:
	pass


func walk_to(delta: float, me: Vector3) -> void:
	metro.walk_to(delta, me, walk.cam.position)
	_off(me)
	if walk.ta_below and not walk.real() and metro.inside(me) != metro.inside(walk.ta.position):      # 一个在车里一个在外头
		if metro.state == "out":
			walk.ta.jump(beside(me))      # 车开走了，TA 没来得及下
		elif metro.ways.docked != 0 and walk.mate.mode != "come":
			walk.mate.called()
	var slide: Vector3 = metro.drift(me)
	if slide != Vector3.ZERO and walk.me.is_on_floor():      # 站在扶梯上，扶梯带着走
		walk.me.position += slide * delta
