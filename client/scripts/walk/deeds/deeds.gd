extends Node
## 城里能做的事（docs/TOWN_DEEDS.md）：走到一样东西跟前，它边上冒出一张小纸签，点一下人就走过去做起来。
## 清单和规则都在服务端（content/town.yaml、server/src/town.ts）：这边只管问「跟前这几样能做什么」、把人摆到位、照着演、把结果画出来。
## 爱好和上班点一下就一直做，推一下摇杆就停。walk.gd 只在三处叫它：setup、tick、tap。

const Map := preload("res://scripts/walk/map.gd")
const City := preload("res://scripts/walk/city.gd")
const Ui := preload("res://scripts/walk/deeds/deeds_ui.gd")
const Folk := preload("res://scripts/walk/deeds/deeds_folk.gd")
const Daily := preload("res://scripts/world3d/daily3d.gd")
const Loops := preload("res://scripts/world3d/act_loops.gd")   ## 哪件事演哪套动作
const PURSUIT := 51                 ## net/protocol.gd 的同名消息

const SEE := 15.0                   ## 多近的东西冒纸签
const MOST := 3                     ## 一眼最多几张
const TOUCH := 2.6                  ## 走到这么近，底下的大按钮就是它
const ASK := 4.0                    ## 隔多久重新问一遍跟前能做什么
const SHOW := 4.2                   ## 做完那一句留多久
const LOST := 2.5                   ## 规则那边这么久没认，就当没成

var walk: Node3D
var rules: RefCounted = null
var ui: Control
var folk: Node
var things := []                    ## content.town.things
var _in := {}                       ## 地点 → 归哪块场景
var by := {}                        ## id → 那一条
var near := []                      ## 跟前的：{t, d, seen}，近的在前
var offers := {}                    ## id → 能做的几样（规则排好先后）
var going := {}                     ## 正往那儿走：{t, o}
var now := {}                       ## 我手上：{t, o, sec, at, sure, way}
var said := {}                      ## 谁刚做完那一句：{role: {text, bits, t, ta}}
var minute := 0.0

var _names := {}                    ## 爱好 id → 名字、做法 id → 名字
var _look_t := 0.0
var _near_t := 0.0
var _asked := ""
var _n := {}                        ## 每个人的 last.n、k，变了才是新的
var _ta := {}                       ## TA 手上：{key, t, at, there}
var _clock := 0.0
var _did := ""                      ## 刚做过的那样东西
var _idle := 0.0                    ## 我站住多久了
var _night := false                 ## 都睡下了，天还没亮
var _hush := false                  ## 这会儿停手是自己收的，不用跟规则说
var _marks := {}                    ## 东西 → Label3D


func setup(p_walk: Node3D) -> void:
	walk = p_walk
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Ui.new()
	ui.deeds = self
	layer.add_child(ui)
	folk = Folk.new()
	add_child(folk)
	folk.setup(walk)
	walk.me.rested.connect(_rested)
	if walk.has_signal("leaving"):
		walk.leaving.connect(_leave)
		walk.arrived.connect(_arrive)
	_bind()


## 接上规则。只试走、没有规则的时候什么也不摆
func _bind() -> void:
	if walk.rules == null or walk.rules == rules:
		return
	rules = walk.rules
	rules.world_changed.connect(_world)
	if rules.net != null and rules.net.has_signal("pursuit_heard"):
		rules.net.pursuit_heard.connect(_heard)
	var town: Variant = (rules.content as Dictionary).get("town")
	things = town.get("things", []) if town is Dictionary else []
	for t: Dictionary in things:
		by[t.id] = t
	for q: Dictionary in (town.get("places", []) if town is Dictionary else []):
		_in[q.id] = str(q.b)
	var p: Variant = (rules.content as Dictionary).get("pursuits")
	for d: Dictionary in (p.get("list", []) if p is Dictionary else []):
		_names[d.id] = str(d.name)
		for w: Dictionary in d.ways:
			_names[w.id] = str(w.name)
			_names[str(w.id) + "@"] = str(w.get("like", ""))
	folk.names(rules.content)
	if not rules.world.is_empty():
		_world(rules.world)


func tick(delta: float) -> void:
	if walk.rules != rules:
		_bind()
	if rules == null or things.is_empty():
		return
	_clock += delta
	minute += delta
	_find(delta)
	_go(delta)
	_busy()
	_mate(delta)
	folk.tick(delta)
	for who: String in said.keys():
		said[who].t += delta
		if float(said[who].t) > SHOW:
			said.erase(who)
	ui.queue_redraw()


## 点了屏幕：点着纸签、按钮、单子就是我的，返回 true
func tap(at: Vector2) -> bool:
	if rules == null:
		return false
	var hit: Dictionary = ui.hit(at)
	if hit.is_empty():
		if ui.sheet != "":
			ui.sheet = ""
			return true
		if not now.is_empty():          # 手上做着，点别处就是要走
			walk.me.rest()
		going = {}
		return false
	match str(hit.what):
		"offer":
			choose(hit.t, hit.o)
		"more":
			ui.open(str(hit.t.id))
		"stop":
			walk.me.rest()
			now = {}
	return true


## 定了做哪一样：够得着就动手，够不着先走过去
func choose(t: Dictionary, o: Dictionary) -> void:
	ui.sheet = ""
	if o.has("lack"):
		_send(t, o)                     # 差着的也问一声，规则那边会说差在哪儿
		return
	if not now.is_empty():
		_hush = true
		walk.me.rest()
		_hush = false
		now = {}
	var s := stand(t, walk.me, str(o.id))
	going = {"t": t, "o": o, "s": s}
	if Map.flat(walk.me.position).distance_to(Map.flat(s.at)) < 1.0:
		_begin()
	elif not walk.walk_to(Map.flat(s.near)):
		_begin()


# ---------- 跟前有什么 ----------

func _find(delta: float) -> void:
	_near_t -= delta
	_look_t -= delta
	if _near_t <= 0.0:
		_near_t = 0.25
		var me: Vector3 = walk.me.position
		near = []
		for t: Dictionary in things:
			if not here(t):
				continue
			var d := Map.flat(me).distance_to(_at(t))
			if d < SEE and absf(me.y - float(t.h)) < 2.5:
				near.append({"t": t, "d": d, "seen": d < TOUCH or _open(t)})
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)
		near = near.slice(0, 6)
	var key := ",".join(near.map(func(q: Dictionary) -> String: return q.t.id))
	if key != "" and (_look_t <= 0.0 or (key != _asked and _look_t < ASK - 0.5)):
		_look_t = ASK
		_asked = key
		rules.send(PURSUIT, {"part": "town", "look": near.map(func(q: Dictionary) -> String: return q.t.id)})


## 城是一块一块装的：walk 上写着 block（块的 id）就只认这一块里的东西，没写就整城都认
func here(t: Dictionary) -> bool:
	if walk.get("below") != null:      # 下到地铁站里了：口子上的那些事留在街上
		return false
	var b: Variant = walk.get("block")
	return b == null or str(b) == "" or _in.get(t.place, "") == str(b)


## 换到另一块之前：往那儿走的不走了，单子合上，摆出来的街坊收走。手上的事 walk 会叫 me.rest()，照旧走 _rested
func _leave(_area: String) -> void:
	going = {}
	near = []
	offers = {}
	_asked = ""
	if not _ta.is_empty():
		walk.ta.rest()
		if walk.ta.fig != null:
			walk.ta.fig.live = ""
		_ta = {}
	ui.sheet = ""
	folk.clear()


func _arrive(_area: String) -> void:
	_near_t = 0.0
	_look_t = 0.0
	for id: String in _marks:
		_marks[id].visible = here(by[id])


static func _at(t: Dictionary) -> Vector2:
	return Vector2(t.at[0], t.at[1])


func top(t: Dictionary) -> Vector3:
	return Map.to3(_at(t), float(t.h) + 1.25)


## 从我这儿看得见它：当中没隔着墙
func _open(t: Dictionary) -> bool:
	var from: Vector3 = walk.me.position + Vector3.UP * 1.6
	var to := top(t)
	var q := PhysicsRayQueryParameters3D.create(from, to - (to - from).normalized() * 1.1, City.HIT)
	return walk.me.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## 底下大按钮对着哪一样：够得着、有事可做的里头，离得近、正对着的那样；刚做过的那样优先，省得做完一回按钮就换了
func hand() -> Dictionary:
	var best := {}
	var bv := INF
	var me: Vector3 = walk.me.position
	var ahead := Vector2(sin(walk.me.face), -cos(walk.me.face))
	for q: Dictionary in near:
		if not q.seen or q.d > TOUCH + (2.0 if q.t.has("home") else 0.0) or (offers.get(q.t.id, []) as Array).is_empty():
			continue
		var to := _at(q.t) - Map.flat(me)
		var v: float = q.d - 0.8 * to.normalized().dot(ahead) - (1.6 if q.t.id == _did else 0.0)
		if v < bv:
			bv = v
			best = q.t
	return best


func list(t: Dictionary) -> Array:
	return offers.get(t.get("id", ""), [])


# ---------- 站哪儿、怎么演 ----------

## 站到哪儿、朝哪：坐得下的坐下（deed 是要做的那件，写着 seat 的听它的）；别的挑一处走得到、离它半臂、离我最近的地方。near 是坐下之前先走到的那一点
func stand(t: Dictionary, who: Node3D, deed := "") -> Dictionary:
	var c := _at(t)
	var h := float(t.h)
	var others: Array = [walk.ta if who == walk.me else walk.me] + walk.crowd.people
	others = others.filter(func(n: Node3D) -> bool: return absf(n.position.y - h) < 1.5 and Map.flat(n.position).distance_to(c) < 5.0)
	var sit: Variant = t.get("seat", false)
	for d: Dictionary in t.deeds:
		if d.id == deed and d.has("seat"):                 # 有的事自己写了坐哪儿；写 false 是站着做的
			sit = d.seat
	if sit is Array:
		var s: Array = sit
		var at := Map.to3(Vector2(s[0], s[1]), h)
		if others.all(func(n: Node3D) -> bool: return Vector2(n.position.x - at.x, n.position.z - at.z).length() > 0.5):
			var by_it: Vector2 = Vector2(s[0], s[1]) if h > 1.0 else walk.city.near(Vector2(s[0], s[1]))
			return {"at": at, "near": Map.to3(by_it, h), "yaw": PI - deg_to_rad(float(s[3])), "place": {"seat": float(s[2]), "yaw": 0.0}}
	var from := Map.flat(who.position)
	var best := c + (from - c).normalized() * 1.0
	if h < 1.0:
		var bv := INF
		for r: float in [0.85, 1.2, 1.7, 2.4]:
			for i in 12:
				var p := c + Vector2.from_angle(TAU * i / 12.0) * r
				var on: Vector2 = walk.city.near(p)
				var v := p.distance_to(on) * 4.0 + r * 1.4 + on.distance_to(from) * 0.12
				for n: Node3D in others:
					if Map.flat(n.position).distance_to(on) < 0.8:
						v += 6.0
				if v < bv:
					bv = v
					best = on
	var to := c - best
	return {"at": Map.to3(best, h), "near": Map.to3(best, h), "yaw": atan2(to.x, -to.y), "place": {}}


## 动作：[身子底下那套, 手上那一出]
func play(act: String, way := "", hobby := "") -> Array:
	var loop := Loops.of(act, way)
	var live: String = Daily.live_for(way, hobby, str(Daily.LIVE.get(act, "")))
	return [loop, "jog" if live == "laps" else live]      # 在原地颠着跑，不绕出去


func act_on(w: CharacterBody3D, s: Dictionary, moves: Array, way := "", lv := 0) -> void:
	w.work(str(moves[0]), s.at, s.yaw, s.place)
	if w.fig != null:
		w.fig.live = str(moves[1])
		w.fig.way = way
		w.fig.skill = clampf(lv / 10.0, 0.05, 1.0)


## 进了自家的门：人在屋里，门口不留人
func _inside(t: Dictionary, o: Dictionary) -> bool:
	return t.has("home") and str(o.k) in ["do", "act", "sleep"]


# ---------- 我 ----------

func _go(delta: float) -> void:
	if going.is_empty():
		return
	if walk._stick().length() > 0.15:
		going = {}
		return
	var left := Map.flat(walk.me.position).distance_to(Map.flat(going.s.near))
	going.still = float(going.get("still", 0.0)) + delta if walk.me.pace < 0.3 and left < 1.8 else 0.0      # 沙发、凳子自己就挡着路：挨上了就算到
	if left < 0.45 or going.still > 0.25 or not walk._pilot.busy():
		if left < 2.2:
			_begin()
		else:
			going = {}


func _begin() -> void:
	var t: Dictionary = going.t
	var o: Dictionary = going.o
	var s: Dictionary = stand(t, walk.me, str(o.id))
	going = {}
	walk._pilot.stop()
	if str(o.k) == "hire":
		rules.send(PURSUIT, {"part": "work", "hire": o.id})
		_look_t = 0.4
		return
	var d := deed(t, str(o.id)) if str(o.k) == "deed" else {}
	var like := str(d.get("like", "chat" if str(o.k) == "folk" else o.id))
	if str(o.k) == "do":
		like = str(_names.get(str(o.way) + "@", ""))
	now = {"t": t, "o": o, "sec": float(d.get("sec", 5.0)), "at": _clock, "sure": false, "way": str(o.get("way", ""))}
	act_on(walk.me, s, play(like, now.way, str(o.id) if str(o.k) == "do" else ""), now.way, int(o.get("lv", 3)))
	walk.me.visible = not _inside(t, o)
	said.erase(walk.me.role)
	_did = t.id
	_send(t, o)


func _send(t: Dictionary, o: Dictionary) -> void:
	if str(o.k) == "do":
		rules.send(PURSUIT, {"do": o.id, "way": o.way if str(o.id) == "visit" or o.has("lack") else "mix", "at": t.id})
	else:
		rules.send(PURSUIT, {"part": "town", "at": t.id, "k": o.k, "id": o.id})


func deed(t: Dictionary, id: String) -> Dictionary:
	for d: Dictionary in t.get("deeds", []):
		if d.id == id:
			return d
	return {}


## 推了摇杆、点了别处：手上的活停了
func _rested() -> void:
	walk.me.visible = true
	if walk.me.fig != null:
		walk.me.fig.live = ""
		walk.me.fig.way = ""
	if walk.me.position.y < 1.0:            # 从凳子上、从屋里出来，落到走得了的地上
		var at: Vector2 = walk.city.near(Map.flat(walk.me.position))
		walk.me.position = Map.to3(at, walk.me.position.y)
	if not now.is_empty() and not _hush:
		rules.send(PURSUIT, {"stop": true})
	now = {}
	_look_t = minf(_look_t, 0.3)


func _finish() -> void:
	_hush = true
	walk.me.rest()
	_hush = false
	now = {}


## 手上这件照规则那边说的走：认了没有，换没换做法，是不是停了
func _busy() -> void:
	if now.is_empty():
		return
	var mine := doing(walk.me.role)
	if not mine.is_empty():
		now.sure = true
		if str(now.o.k) == "do" and str(mine.get("show", "")) != str(now.get("show", "")):
			now.show = mine.show
			now.way = mine.way
			if walk.me.fig != null and not walk.me.working.is_empty():
				walk.me.fig.loop = mine.moves[0]
				walk.me.fig.live = mine.moves[1]
				walk.me.fig.way = mine.way
	elif _clock - float(now.at) > LOST:
		_finish()


## 规则说这个人手上是什么：{key, t, label, moves, way, full}。没有是空的
func doing(who: String) -> Dictionary:
	var part: Variant = rules.world.get("part_town")
	var a: Variant = (part.get("who", {}) as Dictionary).get(who) if part is Dictionary else null
	if a is Dictionary and by.has(a.th):
		return {"key": "%s.%s" % [a.th, a.id], "k": a.k, "id": a.id, "t": by[a.th], "label": a.label, "moves": play(str(a.like)), "way": "", "sec": a.sec}
	var free: Variant = rules.world.get("free")
	var f: Variant = (free.get("who", {}) as Dictionary).get(who) if free is Dictionary and free.get("who") is Dictionary else null
	if not f is Dictionary or not by.has(f.get("town", "")) or str(f.st) == "sleep":
		return {}
	var way := str(f.way)
	var st := str(f.st)
	var moves := play(str(_names.get(way + "@", "")), way, str(f.id))
	if st == "eat":
		moves = ["eat", ""]
	elif st == "rest" or st == "hear":
		moves = ["sit", ""]
	return {"key": "%s.%s" % [f.town, f.id], "k": "do", "t": by[f.town], "label": _names.get(way, way), "hobby": _names.get(f.id, f.id), "st": st, "way": way, "show": way + st, "moves": moves, "full": float(f.m) / 60.0, "lv": _lv(who, str(f.id))}


func _lv(who: String, id: String) -> int:
	var all: Variant = rules.world.get("pursuit")
	var mine: Variant = all.get(who) if all is Dictionary else null
	var e: Variant = mine.get(id) if mine is Dictionary else null
	return int(e.get("lv", 0)) if e is Dictionary else (int(e[0]) if e is Array and not e.is_empty() else 0)


# ---------- TA ----------

## TA 手上有事：电脑陪着的，走到那样东西跟前演；真人自己走着来，站定了就照着演
func _mate(delta: float) -> void:
	var ta: CharacterBody3D = walk.ta
	var d := doing(ta.role) if ta.visible else {}
	if not d.is_empty() and not here(d.t):
		d = {}
	if d.is_empty() or (str(_ta.get("key", "")) != str(d.key) and not _ta.is_empty()):
		if not _ta.is_empty():
			ta.rest()
			ta.visible = true
			if ta.fig != null:
				ta.fig.live = ""
			if not walk.real():
				walk.mate.mode = "stay"
				walk.mate._wait = 40.0
		_ta = {}
		if d.is_empty():
			_along(ta, delta)
			return
	if walk._held() > 0:
		return
	if _ta.is_empty():
		_ta = {"key": d.key, "t": d.t, "s": stand(d.t, ta, str(d.get("id", ""))), "there": false, "t0": _clock}
		if not walk.real():
			walk.mate.pilot.set_off(ta.position, Map.flat(_ta.s.near))
	if walk.real():
		if not _ta.there and ta.pace < 0.2:
			_ta.there = true
			act_on(ta, {"at": ta.position, "yaw": ta.face, "place": _ta.s.place}, d.moves, d.way, int(d.get("lv", 3)))
		return
	walk.mate.mode = "wander"               # 陪着的那个归这边领：走到了就站住
	walk.mate._wait = 3.0
	if not _ta.there and (Map.flat(ta.position).distance_to(Map.flat(_ta.s.near)) < 0.8 or _clock - float(_ta.t0) > 12.0 or not walk.mate.pilot.busy()):
		_ta.there = true
		walk.mate.pilot.stop()
		if ta.position.distance_to(_ta.s.at) < 9.0:
			act_on(ta, _ta.s, d.moves, d.way, int(d.get("lv", 3)))
	elif _ta.there and str(_ta.get("show", "")) != str(d.get("show", "")):
		_ta.show = d.get("show", "")
		if ta.fig != null and not ta.working.is_empty():
			ta.fig.loop = d.moves[0]
			ta.fig.live = d.moves[1]


## 手空着的时候，电脑陪着的那个跟在我左右（规则那边也当 TA 在我跟前）；隔得太远就从我身后那头走过来
func _along(ta: CharacterBody3D, delta: float) -> void:
	if walk.real() or not ta.visible or not walk.opts.mate == 0:
		return
	if walk.mate.mode == "wander" and (walk.me.pace > 0.3 or not walk.mate.pilot.busy()):
		walk.mate.mode = "stay"
	if walk.mate.mode == "stay":
		walk.mate._wait = 40.0
	if walk.me.position.y < 1.0 and ta.position.distance_to(walk.me.position) > 45.0:
		var back := Map.flat(walk.cam.position) + (Map.flat(walk.cam.position) - Map.flat(walk.me.position)).normalized() * 3.0
		var on: Vector2 = walk.city.near(back)
		if not walk.city.route(on, Map.flat(walk.me.position)).is_empty():
			ta.jump(Map.to3(on))
	# 我站住了，TA 别待在镜头后头：绕到我边上来，看得见，也够得着手
	var cam: Camera3D = walk.cam
	var ahead := Vector2(sin(cam.yaw), -cos(cam.yaw))
	var me := Map.flat(walk.me.position)
	_idle = _idle + delta if walk.me.pace < 0.2 else 0.0
	if _idle > 1.5 and walk.me.position.y < 1.0 and walk.mate.mode == "stay" and (Map.flat(ta.position) - me).dot(ahead) < -0.8 and ta.position.distance_to(walk.me.position) < 9.0:
		_idle = -4.0
		for side: float in [1.0, -1.0]:
			var to := me + ahead.rotated(PI * 0.5) * side * 1.5 + ahead * 0.4
			if walk.city.near(to).distance_to(to) < 0.4 and walk.mate.pilot.set_off(ta.position, to):
				walk.mate.mode = "wander"
				return


# ---------- 规则那边来的 ----------

func _heard(d: Dictionary) -> void:
	var r: Variant = d.get("reply")
	if str(d.get("part", "")) == "town" and r is Dictionary and r.get("look") is Dictionary:
		for id: String in r.look:
			offers[id] = r.look[id]


func _world(w: Dictionary) -> void:
	var free: Variant = w.get("free")
	if free is Dictionary and free.has("min"):
		minute = float(free.min)
	var dark: bool = free is Dictionary and bool(free.get("night", false))
	if _night and not dark:
		_finish()
		_told(walk.me.role, "天亮了。", [], false)
	_night = dark
	var part: Variant = w.get("part_town")
	if not part is Dictionary:
		return
	folk.place(part.get("folk", {}), part.get("work", {}))
	_mark(part.get("marks", {}))
	var last: Variant = part.get("last")
	for who: String in ["qing", "mei"]:
		var l: Variant = last.get(who) if last is Dictionary else null
		if l is Dictionary:
			var first := not _n.has(who)
			if int(l.n) != int(_n.get(who, 0)):
				_n[who] = int(l.n)
				if not first or who == walk.me.role and not now.is_empty():
					_told(who, str(l.text), _bits(l), bool(l.get("ta", false)))
					if who == walk.me.role and not now.is_empty() and str(now.o.id) == str(l.id):
						_finish()
		_round(who, free)


## 一直做着的，过了一轮：长了什么，轻轻报一句
func _round(who: String, free: Variant) -> void:
	var f: Variant = (free.get("who") as Dictionary).get(who) if free is Dictionary and free.get("who") is Dictionary else null
	if not f is Dictionary or not f.get("last") is Dictionary:
		return
	var key := "k" + who
	if int(f.k) == int(_n.get(key, -1)):
		return
	var first := not _n.has(key)
	_n[key] = int(f.k)
	if first and int(f.k) > 1:
		return
	var l: Dictionary = f.last
	var bits := []
	if float(l.get("xp", 0)) > 0.0:
		bits.append("%s +%d" % [_names.get(f.id, f.id), roundi(float(l.xp))])
	bits.append_array(_stats(l.get("s", {})))
	if l.has("lv"):
		bits.push_front("%s %d 级" % [_names.get(f.id, f.id), int(l.lv)])
	var text := str(l.get("say", l.get("step", "")))
	if l.get("made") is Dictionary:
		text = str(l.made.text)
	_told(who, text, bits, false)


func _told(who: String, text: String, bits: Array, both: bool) -> void:
	if text != "" or not bits.is_empty():
		said[who] = {"text": text, "bits": bits, "t": 0.0, "ta": both}
	_look_t = minf(_look_t, 0.3)


func _bits(l: Dictionary) -> Array:
	var out := _stats(l.get("s", {}))
	for q: Array in l.get("lv", []):
		out.push_front("%s %d 级" % [_names.get(q[0], q[0]), int(q[1])])
	var xp: Variant = l.get("xp")
	if xp is Dictionary:
		for k: String in xp:
			out.append("%s +%d" % [_names.get(k, k), int(xp[k])])
	if l.has("money") and str(l.money) != "":
		out.append(str(l.money))
	return out


## 能力值在界面上都按一百算：0.05 写成 +0.5
static func _stats(s: Dictionary) -> Array:
	var out := []
	for k: String in ["body", "mind", "charm"]:
		var v := float(s.get(k, 0.0)) * 10.0
		if v >= 0.05:
			out.append("%s +%.1f" % [{"body": "体魄", "mind": "心智", "charm": "魅力"}[k], v])
	return out


## 留在东西上的一行行字
func _mark(all: Dictionary) -> void:
	for id: String in all:
		if not by.has(id):
			continue
		var text := "\n".join((all[id] as Array).map(func(m: Dictionary) -> String: return str(m.t)))
		if not _marks.has(id):
			var l := Label3D.new()
			l.font = ui.hand_font()
			l.font_size = 48
			l.pixel_size = 0.0032
			l.modulate = Color("#f6f1e6")
			l.outline_modulate = Color(0.08, 0.07, 0.1, 0.7)
			l.outline_size = 8
			l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			l.visibility_range_end = 9.0
			l.position = Map.to3(_at(by[id]), float(by[id].h) + 1.0)
			walk.air.world.add_child(l)
			l.visible = here(by[id])
			_marks[id] = l
		if _marks[id].text != text:
			_marks[id].text = text
