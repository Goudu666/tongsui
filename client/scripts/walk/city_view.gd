extends "res://scripts/world/world_view.gd"
## 正式的主界面底下，把横版的街换成能走的城（docs/WALK.md「挂进主界面」）。
## main.gd 只认 world_view.gd 那一套（问跟前有什么点位、TA 在哪、钟几点），这儿接着它，画面换成 walk.gd：
##   横版的两个小人（actor.gd）留着，不画，只当账本：谁在忙什么、动作是哪一套，都从它身上读；
##   站在哪儿由城里的脚说了算，一秒报十回（MOVE.c）；服务器照「挨着哪一处」把横版的 x、y 放过去（server/src/city.ts）；
##   跟前能做什么：挨着的那一处（content 的 town.places）底下的点位，老的行动按钮照样用。
## TA 是电脑陪着的：规则说 TA 去了哪一处，这边替 TA 走过去，路上的位置也由这边报；是真人就照报上来的画。

const Walk := preload("res://scripts/walk/walk.gd")
const Rules := preload("res://scripts/walk/rules.gd")
const Map := preload("res://scripts/walk/map.gd")
const TOP := 3.0                 ## 离地这么高算上了房顶（和 town.ts 的 TOWN_TOP 一个数）
const STILL := 40.0              ## 日子自己过着，这么久没碰屏幕，才带着人去看它怎么过
const CUT_REST := 6.0             ## 带着人看的时候，两刀之间至少隔这么久
const CUT := 22.0                ## 日子自己过着，要去的地方比这还远就切过去
const REPORT := 0.1              ## 隔多久报一回位置
## 街还没铺到的那些图，门先开在哪儿（城图上的点名）。铺到哪一处，那一处就照城图的「地点」来，不看这张表
const DOORS := {"building": "三号楼门口", "yard": "院门", "villa": "小洋楼门", "tongzi": "老楼后身", "compound": "背街", "rental": "老街拐弯", "newhome": "楼东口", "nook": "胡同中",
	"primary": "老街拐弯", "middle": "梧桐路", "across": "桥南头", "station": "桥南头", "away": "桥南头"}

var city: Node3D                 ## walk.gd
var rules := Rules.new()
var places: Array = []           ## 城图上的一处一处
var _here := {}                  ## 我挨着的那一处
var _zone_at := {}               ## 老地点 → 城图上的点
var _things := {}                ## 街上看得见、自己摆着的点位（deeds/ 管）：底下那个大按钮不再重复
var _zone_in := {}               ## 老地点 → 在哪一块
var _report := 0.0
var _said := []
var _min_shown := -1.0
var _ta_at := Vector2.INF
var _placed := false
var _covered := false              ## 双人戏、相册把城整个盖着：不画
var curtain := false:             ## 两个人正演着、正对着 TA 走完的那几天：小地图、摇杆、街上的字都收起来
	set(v):
		if v != curtain and city != null:
			curtain = v
			_bare(v)
var _quiet := 0.0                 ## 多久没碰屏幕了
var _since_cut := 99.0
var _own := false                 ## 没碰上事的时候，脚是不是归自己
var _ev := ""                     ## 正碰上的那件事
var _pal := false                ## TA 是不是电脑陪着的


func setup(p_content: Dictionary, role: String, names: Dictionary) -> void:
	rules.net = net
	rules.role = role
	rules.names = names
	rules.content = p_content
	places = (p_content.get("town", {}) as Dictionary).get("places", [])
	for t: Dictionary in (p_content.get("town", {}) as Dictionary).get("things", []):
		if Map.area_at(Vector2(t.at[0], t.at[1])) in Map.LAID:
			for id: String in t.get("spots", []):
				_things[id] = true
	for p: Dictionary in Map.plan["地点"]:
		_zone_at[str(p.id)] = Vector2(float(p.x), float(p.y))
		_zone_in[str(p.id)] = str(p["块"])
	free_walk = true
	city = Walk.new()
	city.rules = rules
	super.setup(p_content, role, names)
	visible = false              # 横版的画一样不画；城在自己的画布上，不跟着藏
	camera.enabled = false
	add_child(city)


## 横版的那几张画都不摆：只记住在哪张图上
func _enter_scene(sc: Dictionary) -> void:
	if not sc.is_empty():
		scene = sc


func _apply_3d(_sc: Dictionary) -> void:
	_flat_idle(true)


func set_minute(m: float) -> void:
	minute = m
	slot = slot_at(m)
	if street != null:
		street.set_minute(m)


func _process(delta: float) -> void:
	if city == null or not city.on or city.crossing():
		return
	var a := me()
	if a == null:
		return
	if not _placed:
		_place()
	if stage3d.napping() != _covered:
		_covered = not _covered
		city.air.still(_covered)
		city.set_process(not _covered)
	city.hold = not controllable
	_dress()
	_company()
	_quiet = 0.0 if city.hud.stick.length() > 0.1 or not city.me.working.is_empty() and city.deeds != null and not city.deeds.now.is_empty() else _quiet + delta
	_since_cut += delta
	_led()
	_here = place_at(city.me_at(), city.me.position.y) if city.below == null else {}
	_enter_scene(scene_at(a.position.y))
	_busy(a)
	if watching != "":
		return
	_report += delta
	if _report >= REPORT and net != null and net.is_online():
		_report = 0.0
		var said := [_said_at(city.me), Map.area, weather.kind if weather != null and weather.kind != "" else "clear"]
		if _pal:
			said.append_array([_said_at(city.ta), city.ta_area()])
		else:
			said.append_array([[], ""])
		said.append_array([city.below.say() if city.below != null and not _pal else [], roaming()])
		if said != _said:
			_said = said
			net.callv("send_city", said)


func _unhandled_input(_e: InputEvent) -> void:
	pass


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventKey:
		_quiet = 0.0


## 日子照着心思自己过，人在街上接着逛：脚归我，日子不拽着我走
func roaming() -> bool:
	return drift and _quiet < STILL


## 报给规则的位置：在地铁站里就报那一站在街上的点
func _said_at(w: Node3D) -> Array:
	var c := _c(w)
	if city.below != null and (w == city.me or city.ta_below):
		var p: Vector2 = city.me_at()
		return [p.x, p.y, 0.0, c[3]]
	return c


static func _c(w: Node3D) -> Array:
	var p := Map.flat(w.position)
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(maxf(w.position.y, 0.0), 0.01), snappedf(wrapf(w.face, -PI, PI), 0.01)]


func on_life(p_life: Dictionary, solo: bool) -> void:
	_pal = solo
	rules.net = net
	rules.take_snapshot({"life": p_life, "solo": solo})


## 进门：上回站在哪儿就在哪儿；头一回站在自己家门口
func _place() -> void:
	_placed = true
	var mine: Variant = _life_actor(my_role).get("c")
	var at := Vector2(mine[0], mine[1]) if mine is Array and mine.size() == 4 else home_at(my_role)
	if Map.area_at(at) != Map.area:       # 上回是在别的块里收的手
		city.open_in(Map.area_at(at))
	for w: CharacterBody3D in [city.me, city.ta]:
		var c: Variant = _life_actor(w.role).get("c")
		if c is Array and c.size() == 4:
			w.jump(Map.to3(Vector2(c[0], c[1]), float(c[2])))
			w.face = float(c[3])
		else:
			var home := home_at(w.role)
			w.jump(Map.to3(city.near_road(home) if Map.area_at(home) == Map.area else home))
	city.ta_back()
	city.cam.snap(city.me)
	city.cam.settle(city.me)      # 家门口多半挨着墙、挨着摊子：从宽敞的那一侧看


func _life_actor(r: String) -> Dictionary:
	var w: Variant = rules.life.get("world")
	var all: Variant = w.get("actors") if w is Dictionary else null
	var a: Variant = all.get(r) if all is Dictionary else null
	return a if a is Dictionary else {}


## 这个人家的门口
func home_at(r: String) -> Vector2:
	var bed := _spot(str(beds.get(r, "")))
	if not bed.is_empty():
		return zone_at(str(bed.zone), str(bed.scene))
	var abode: Variant = rules.life.get("abode")
	return _door(str(abode.get(r, "building")) if abode is Dictionary else "building")


func _door(sc: String) -> Vector2:
	return Map.P.get(DOORS.get(sc, ""), Map.P["三号楼门口"])


## 老地点在城图上哪儿；城图上没有的、街还没铺到走不过去的，是那张图的门口
func zone_at(zone: String, sc := "") -> Vector2:
	if _zone_at.has(zone):
		if _zone_in[zone] != Map.area and _zone_in[zone] in Map.LAID:
			return _zone_at[zone]
		var at: Vector2 = city.near_road(_zone_at[zone]) if city.on and _zone_in[zone] == Map.area else Vector2.INF
		if at.is_finite() and at.distance_to(_zone_at[zone]) < 7.0:
			return at
	if sc == "":
		for z: Dictionary in map.zones:
			if str(z.id) == zone:
				sc = str(z.scene)
	return _door(sc)


## 城图上这一点算哪一处（站在几圈里头算小的那个）：{id, name, x, y, r}，哪儿都不挨着是空的。规矩和 town.ts 的 townAt 一样
func place_at(p: Vector2, high := 0.0) -> Dictionary:
	var best := {}
	var best_top := false
	var up := high >= TOP
	for q: Dictionary in places:
		var top := str(q.get("at", "")) == "top"
		if (top and high < TOP) or p.distance_to(Vector2(q.x, q.y)) > float(q.r):
			continue
		if best.is_empty() or (up and top and not best_top) or (float(q.r) < float(best.r) and not (up and best_top and not top)):
			best = q
			best_top = top
	return best


# ---------- 喂给城 ----------

func _dress() -> void:
	var wear := {}
	for r: String in actors:
		wear[r] = stage3d.clothes_season(r)
	city.live(str(me().stage), wear)
	if absf(minute - _min_shown) >= 1.0:
		_min_shown = minute
		city.clock(minute, weather.kind if weather != null else "")


## 这会儿过着自由日子：岁数停着，做什么都在城里的东西跟前点
func _free() -> bool:
	return rules.world.get("free") is Dictionary and rules.world.free.has("day")


## TA 在哪、忙什么
func _company() -> void:
	var r: String = city.ta.role
	var t: Node = actors[r]
	var loop: String = "" if t.asleep else str(t.loop_name())
	var row := rules.actor(r)
	if _pal and _free():
		city.ta_net = {}
		city.ta_goal = {}            # 自由日子里：TA 跟着我，去哪样东西跟前归 deeds 领
	elif _pal:
		city.ta_net = {}
		var z := _zone_of(Vector2(t.position)) if row.is_empty() else _zone_of(Vector2(float(row.x), float(row.y)))
		city.ta_goal = {"at": _beside(z, r), "loop": loop}
	else:
		city.ta_goal = {"at": Map.flat(city.ta.position), "loop": loop}     # 还没报过位置：先站在原地
		city.hear(row)


## 有的时候人不是自己走过去的：碰上一件事（那件事在哪儿，人就在哪儿），日子照着心思自己过。
## 远的切一刀，从几步外走过去；近的直接走
func _led() -> void:
	var row := rules.actor()
	if row.is_empty():
		return
	var ev: Variant = rules.world.get("event")
	var id := str(ev.get("eventId", "")) if ev is Dictionary and my_role in ev.get("roles", []) else ""
	var fresh := id != "" and id != _ev and not _own      # 自己逛着碰上的：事就在脚底下，不用挪
	_ev = id
	if id == "":
		_own = roaming() or _free()
	if (city.followed() or _free()) and not fresh:
		return      # 被牵着：脚跟着领路的那个，不归日子管
	if not fresh and (roaming() or not led and not drift or city.below != null):
		return
	var to := _beside(_zone_of(Vector2(float(row.x), float(row.y))), my_role)
	var far: float = city.me_at().distance_to(to)
	if fresh and far > 8.0 or far > CUT and _since_cut > CUT_REST:
		_since_cut = 0.0
		city.cut(to, fresh)
	elif far > 2.0 and far <= CUT and not city.walking_to(to):
		city.walk_to(to)


func _zone_of(p: Vector2) -> Vector2:
	for z: Dictionary in map.zones:
		if Rect2(z.rect[0], z.rect[1], z.rect[2], z.rect[3]).has_point(p):
			return zone_at(str(z.id), str(z.scene))
	return _door(str(scene_at(p.y).get("id", "")))


## 两个人去同一处，别站在一个点上
func _beside(at: Vector2, r: String) -> Vector2:
	var p := at + Vector2(0.7 if r == "qing" else -0.7, 0.4)
	var on: Vector2 = city.near_road(p) if Map.area_at(at) == Map.area else at
	return on if on.is_finite() else at      # 跟前没处站：宁可挤在一个点上


## 我手上的事：规则说在忙，人就站定了做；做完、撤了，手就放下。睡着了站在门口歇着
func _busy(a: Node) -> void:
	if city.deeds != null and (not city.deeds.now.is_empty() or not city.me.working.is_empty() and a.doing == ""):
		return      # 点了城里的一样东西在做（deeds/），归那边管
	var loop: String = "" if a.asleep or roaming() else str(a.loop_name())
	if a.doing != "" and loop != "" and str(city.me.working.get("loop", "")) != loop:
		city.me.work(loop, city.me.position, city.me.face)
	elif (a.doing == "" or loop == "") and not city.me.working.is_empty():
		city.me.rest()


# ---------- main.gd 和底下那排按钮来问的 ----------

func apply_world(view: Dictionary) -> void:
	rules.take_world(view)
	super.apply_world(view)
	var row := rules.actor(city.ta.role) if city.ta != null else {}
	if row.has("x"):
		actors[city.ta.role].position = Vector2(row.x, row.y)
		actors[city.ta.role].visible = true      # 在不在跟前由城里的镜头说，界面那边一概当看得见
	_traces()


## 今天哪儿有事：字贴在那个地方，地图上点一个点。TA 一个人的事不露给我；还没到钟点的写明几点以后
func _traces() -> void:
	if city == null or not city.on:
		return
	var out := []
	for h: Variant in hints:
		if not h is Dictionary or str(h.get("role", my_role)) != my_role or not _zone_in.get(str(h.get("zone", "")), "") in Map.LAID:
			continue      # 街还没铺到的地方：说了也走不过去
		var text := str(h.get("text", ""))
		var span: Array = h.get("when", []) if h.get("when") is Array else []
		if span.size() == 2 and minute < float(span[0]):
			text += "（%s以后）" % P.clock(float(span[0]))
		elif not _pal and h.get("role") == null and not h.has("lock"):
			text += "（等两个人到齐）"      # 对面是真人：一个人去了什么也碰不上，写明白。电脑陪着的自己会过来
		out.append({"at": zone_at(str(h.zone)), "text": text, "lock": h.has("lock")})
	city.notes.show_all(out)


## 横版的位置全听服务器的：脚底下那份在城里
func _reconcile(a: Actor, server_pos: Vector2, _busy_now: bool, _seq: int) -> void:
	a.position = server_pos
	a.walk_target = server_pos


## 挨着的这一处能做什么。今天该去的、该睡的先摆；再就是头一件做得了的
func nearest_spot() -> Dictionary:
	var a := me()
	if a == null or a.action_label != "" or a.asleep or playing or city.below != null:
		return {}
	var at: Vector2 = city.me_at()
	var want: Dictionary = aim().get("spot", {})
	if not want.is_empty() and not _things.has(str(want.id)) and at.distance_to(spot_at(want)) < 6.0 and not action_of(want).is_empty():
		return want
	var near := str(_here.get("id", ""))
	var mine: Array = []
	if at.distance_to(home_at(my_role)) < 6.0:
		mine.append(str(_spot(str(beds.get(my_role, ""))).get("zone", "")))
	for sp: Dictionary in map.spots:
		if not _things.has(str(sp.id)) and (str(sp.zone) == near or str(sp.zone) in mine) and not action_of(sp).is_empty():
			return sp
	return {}


func spot_at(sp: Dictionary) -> Vector2:
	return zone_at(str(sp.zone), str(sp.scene))


func nearest_exit() -> Dictionary:
	return {}


## 该去的那处不在跟前：屏幕边上那个「去」照它在哪边贴（guide.gd 拿画布换成屏上的点，这儿先换回去）
func aim_mark() -> Dictionary:
	var a := aim()
	if a.is_empty() or city == null or not city.on or city.below != null:
		return {}
	var to := spot_at(a.spot)
	if city.me_at().distance_to(to) < 6.0:
		return {}
	var gate := Map.toward(Map.area_at(to), Map.flat(city.me.position), to)
	if not gate.is_empty():
		to = gate.mid                # 在别的块：先指着去那块的口子
	return {"at": get_canvas_transform().affine_inverse() * _seen_at(Map.to3(to, 1.6)), "x": 0.0, "label": a.label}


## 「该去那儿」点一下：自己走过去
func walk_to_aim() -> bool:
	var sp: Dictionary = aim().get("spot", {})
	return not sp.is_empty() and controllable and city.walk_to(spot_at(sp))


## 城里的一点在屏上哪儿；画面外头的推到那个方向老远，贴边的箭头自己会收回来
func _seen_at(p: Vector3) -> Vector2:
	var s: Dictionary = city._spot(p)
	var mid: Vector2 = city.hud.size * 0.5
	return mid + ((s.at as Vector2) - mid) * (12.0 if s.off else 1.0)


func _body(a: Node2D) -> Node3D:
	return city.me if a == me() else city.ta


## 横版的人 h 像素高，城里的人几米高：按这个换
func on_screen(a: Node2D, up := 0.0) -> Vector2:
	if city == null or not city.on:
		return super.on_screen(a, up)
	var w := _body(a)
	var tall: float = w.head().y - w.position.y
	return _seen_at(w.position + Vector3.UP * (up / maxf(a._height() * a.BODY_3D_K, 1.0) * tall))


func px_of(a: Node2D) -> float:
	if city == null or not city.on:
		return 1.0
	return on_screen(a).distance_to(on_screen(a, 100.0)) / 100.0


## 贴着屏幕边的圆要是压住小地图，挪到它底下多高；右边压住「喊」那几个圆按钮，就挪到最上头那个的上面
func clear_mini(at: Vector2) -> float:
	if at.x > city.hud.size.x * 0.5:
		var y := at.y
		for q: Array in city.hud.buttons():
			if at.distance_to(q[1]) < float(q[2]) + 40.0:
				y = minf(y, _above(q[1]) - 40.0)
		return y
	var mini: Vector2 = city.hud.mini_at()
	var gap: float = city.hud.MINI + 50.0
	return mini.y + gap if absf(at.y - mini.y) < gap and at.x < mini.x + gap + 90.0 else at.y


## 右边那一摞圆按钮（「喊」和它底下的）的顶
func _above(at: Vector2) -> float:
	var top := at.y
	for q: Array in city.hud.buttons():
		if (q[1] as Vector2).x > city.hud.size.x * 0.5 and absf((q[1] as Vector2).x - at.x) < 140.0:
			top = minf(top, (q[1] as Vector2).y - float(q[2]))
	return top


func ta_far() -> bool:
	return city.on and (not city.ta_here() or city.me.position.distance_to(city.ta.position) > 8.0)


func walk_to_ta() -> bool:
	return controllable and city.walk_to(city.ta_at())


func walk_to_x(_x: float) -> bool:
	return false


func place_name(pos: Vector2, role: String) -> String:
	var w: Node3D = city.me if role == my_role else city.ta
	if city.on and city.below != null and (w == city.me or city.ta_below):
		return city.below.stop_name().trim_suffix("站") + "站"
	var p := place_at(Map.flat(w.position), w.position.y) if city.on else {}
	if p.has("name"):
		return str(p.name)
	return str(Map.AREAS[Map.area if w == city.me else city.ta_area()]["名"]) if city.on else super.place_name(pos, role)


# ---------- 拍照、相册 ----------

func picture() -> Node:
	return city.air if city.on and not city.crossing() else null


func in_picture(a: Node2D, up: float) -> Vector2:
	var w := _body(a)
	return city.cam.unproject_position(w.position.lerp(w.head(), up)) / Vector2(city.air.vp.size)


func ta_beside() -> bool:
	return city.on and city.ta.visible and city.me.position.distance_to(city.ta.position) < 3.5


func on_foot() -> bool:
	return city.me.pace > 0.35


## 取景：摇杆、按钮都收起来，手指拖着转镜头
func set_photo_mode(on: bool) -> void:
	_taking_photo = on
	_bare(on)
	for w: Node3D in [city.me, city.ta]:
		if w.fig != null:
			w.fig.portrait = on and photo_close      # 拍脸才换最细的网格
	city.cam.away = 0.72 if on and photo_close else 1.0


## 城里自己那几样（摇杆、小地图、街上的字）收起来
func _bare(on: bool) -> void:
	city.hud.shut = on
	city.hud.visible = not on
	if city.deeds != null and city.deeds.ui != null:
		city.deeds.ui.visible = not on


func photo_turn(by: Vector2) -> void:
	city.cam.drag(by)


func draw_marks(_c2: CanvasItem) -> void:
	pass
