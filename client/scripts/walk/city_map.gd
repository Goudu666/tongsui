extends Control
## 地图：全城一张纸，去过的块印上颜色，点它的牌子就到；没去过的只有铅笔线，点了自己走过去，或者到车站坐车去。
## 走到站牌、地铁口、码头跟前再打开，牌子就换成「坐到哪儿」。两个人在哪儿都画着。
## 富贵人家的车随叫随到（lift "car"）：没去过的块也送，图上点着小点的地方点哪儿停哪儿。穷人家的孩子会抄近路（"lane"）：隔壁那块没去过也钻得到。
## 图上的尺寸全照城图（data/walk/plan.json）；哪几块铺好了听 map.gd 的 LAID。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Map := preload("res://scripts/walk/map.gd")

signal go(area: String, station: Dictionary)      ## 点了一块：station 是空的就走着去，不然坐到那一站
signal shut

const INKS := {"hepan": P.QING, "xuexiao": P.LAMP, "yangfang": P.MEI, "zhongxin": P.OVERLAP, "zaoshi": P.LAMP, "laochang": P.INK_MID, "dayuan": P.QING, "gongyuan": P.QING, "xiaoqu": P.OVERLAP, "daxue": P.LAMP, "leyuan": P.MEI, "dongwuyuan": P.QING}
const HOW := {"公交": "坐公交", "地铁": "坐地铁", "渡船": "坐渡船"}
const PLATE := 54.0                                ## 牌子多高
const REACH := 48.0                                ## 手指点在小点旁边多远还算点着了

var been := []                    ## 去过哪几块
var at_station := {}              ## 站在哪个站打开的；空的就是随手翻的地图
var year := 1990
var me := {"at": Vector2.ZERO, "face": 0.0, "col": P.QING, "name": "我"}
var notes: Array = []             ## 今天哪儿有事（notes.gd 的 list）
var ta := {}                      ## 同样几样；TA 不在了就是空的
var lift := ""                    ## 我会哪一种（规则的 liftKind）：car 家里有车 / lane 会抄近路 / 空
var plates := []                  ## [块, 框, 什么样：here 在这儿 / go 点了就到 / walk 走着去 / wait 去不了, 底下那句]
var _k := 5.0
var _o := Vector2.ZERO
var _pins: Control
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Kit.theme()
	_pins = Control.new()
	_pins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pins.draw.connect(_draw_pins)
	add_child(_pins)
	var b := Kit.button(self, "收起", close)
	b.name = "Shut"
	b.size = Vector2(170, 80)
	resized.connect(_fit)
	_fit()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, P.T_FAST)


func close() -> void:
	shut.emit()
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	_pins.queue_redraw()


## 城图上的一点在纸上哪儿
func px(p: Vector2) -> Vector2:
	return _o + Vector2(p.x, -p.y) * _k


func _fit() -> void:
	var safe := Kit.safe_sides(self)
	(get_node("Shut") as Control).position = Vector2(size.x - safe.y - 210, 36)
	var box := Rect2(-150, -92, 302, 186)          # 城图上露出来的那一片
	var room := Rect2(safe.x + 24, 96, size.x - safe.x - safe.y - 48, size.y - 120)
	_k = minf(room.size.x / box.size.x, room.size.y / box.size.y)
	_o = room.get_center() - Vector2(box.get_center().x, -box.get_center().y) * _k
	_set_plates()
	queue_redraw()


# ---------- 哪儿去得了 ----------

static func laid(id: String) -> bool:
	return Map.whole or id in Map.LAID


## 这一站这一年开没开
static func runs(s: Dictionary, in_year: int) -> bool:
	var ten := 80 if in_year < 1990 else (90 if in_year < 2000 else mini(in_year / 10 * 10, 2030) % 100)
	if not (s["年代"] as Array).has(float(ten)):
		return false
	return s["方式"] in HOW


## 这一年开着的地铁线：一条线上的站都开着才算通了。只看图上的「年代」，街上的口子也是照它搭的，两边不会两样
static func lines(in_year: int) -> Array:
	return (Map.plan["地铁线"] as Array).filter(func(l: Dictionary) -> bool:
		return (Map.plan["车站"] as Array).all(func(s: Dictionary) -> bool: return not s.id in l["站"] or runs(s, in_year)))


static func stations(id: String, in_year: int) -> Array:
	return (Map.plan["车站"] as Array).filter(func(s: Dictionary) -> bool: return s["块"] == id and runs(s, in_year))


## 跟前的车站：{} 没有
static func near_station(p: Vector2, in_year: int) -> Dictionary:
	for s: Dictionary in stations(Map.area, in_year):
		if p.distance_to(Vector2(s.x, s.y)) < 3.0:
			return s
	return {}


## 从这一站坐到那一块，在哪一站下；坐不到是空的
func _stop_in(id: String) -> Dictionary:
	for s: Dictionary in stations(id, year):
		if s["方式"] == at_station["方式"] and s.id != at_station.id:
			if s["方式"] != "地铁" or _joined(at_station.id, s.id):
				return s
	return {}


## 两站通不通：同一条线，或者换一回车
func _joined(a: String, b: String) -> bool:
	var open := lines(year)
	return open.any(func(l: Dictionary) -> bool: return a in l["站"] and b in l["站"]) \
		or open.size() == 2 and [a, b].all(func(s: String) -> bool: return open.any(func(l: Dictionary) -> bool: return s in l["站"]))


## [什么样, 底下那句, 在哪一站下]
func state(id: String) -> Array:
	if id == Map.area:
		return ["here", "你在这儿", {}]
	if not laid(id):
		return ["wait", "前头修路", {}]
	if not at_station.is_empty():
		var s := _stop_in(id)
		return ["go", "%s，坐到%s" % [HOW[s["方式"]], s["名"]], s] if not s.is_empty() else ["wait", "这趟不到", {}]
	if lift == "car":
		return ["go", "叫车，直接到", stop_at(id, "车")]
	if id in been:
		var all := stations(id, year)
		return ["go", "点一下就到", all[0] if not all.is_empty() else {"块": id, "名": Map.AREAS[id]["名"], "x": px_mid(id).x, "y": px_mid(id).y, "方式": ""}]
	if lift == "lane" and Map.toward(id).get("to", "") == id:
		return ["go", "抄近路，钻过去", stop_at(id, "近路")]
	return ["walk", "还没去过，走过去", {}] if not Map.toward(id).is_empty() else ["wait", "坐车才到", {}]


## 不从车站走的到法：落在那一块叫得出名字的地方，或者图上点的那一处
static func stop_at(id: String, by: String, place := {}) -> Dictionary:
	var at := Vector2(place.x, place.y) if not place.is_empty() else heart(id)
	return {"块": id, "名": place.get("名", Map.AREAS[id]["名"]), "x": at.x, "y": at.y, "方式": by}


## 车停得到的地方：铺好了的块里，外头叫得出名字的每一处
static func doors() -> Array:
	return (Map.plan["地点"] as Array).filter(func(q: Dictionary) -> bool: return q["里外"] == "外" and laid(q["块"]))


## 图上这一点跟前、车停得到的那一处；没有是空的
func door_at(p: Vector2) -> Dictionary:
	if lift != "car" or not at_station.is_empty():
		return {}
	var best := {}
	var least := REACH
	for q: Dictionary in doors():
		var d := px(Vector2(q.x, q.y)).distance_to(p)
		if d < least:
			least = d
			best = q
	return best


## 一块的正中：它那几个点的平均
static func px_mid(id: String) -> Vector2:
	var out := Vector2.ZERO
	var all: Array = Map.AREAS[id]["点"]
	for k: String in all:
		out += Map.P[k]
	return out / maxf(all.size(), 1.0)


## 走着去一块，走到哪儿算到：离正中最近的那处叫得出名字的地方。只按路口找，早市会走进菜摊后头的死胡同
static func heart(id: String) -> Vector2:
	var mid := px_mid(id)
	var best := Map.P[Map.AREAS[id]["点"][0]] as Vector2
	var least := INF
	for q: Dictionary in Map.plan["地点"]:
		var at := Vector2(q.x, q.y)
		if q["块"] == id and q["里外"] == "外" and at.distance_to(mid) < least:
			least = at.distance_to(mid)
			best = at
	return best


func _set_plates() -> void:
	plates = []
	var f := P.font()
	for id: String in Map.AREAS:
		var q := state(id)
		var w := maxf(f.get_string_size(str(Map.AREAS[id]["名"]), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x, f.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x if q[0] != "wait" else 0.0) + 32.0
		var h := PLATE + (30.0 if q[0] != "wait" else 0.0)
		var r := Rect2(px(px_mid(id)) - Vector2(w, h) * 0.5, Vector2(w, h))
		for i in 12:                # 牌子别压着牌子：往空的那边挪
			var hit := plates.filter(func(o: Array) -> bool: return (o[1] as Rect2).grow(6.0).intersects(r))
			if hit.is_empty():
				break
			var away: Vector2 = r.get_center() - (hit[0][1] as Rect2).get_center()
			r.position += Vector2(signf(away.x) * 26.0, signf(away.y) * 16.0)
		r.position = r.position.clamp(Vector2(20, 110), size - r.size - Vector2(20, 20))
		plates.append([id, r, q[0], q[1], q[2]])


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	for q: Array in plates:
		if (q[1] as Rect2).grow(10.0).has_point(e.position):
			tap(q[0])
			return
	var door := door_at(e.position)
	if not door.is_empty():
		go.emit(door["块"], stop_at(door["块"], "车", door))
		close()


## 点了哪一块的牌子
func tap(id: String) -> void:
	var q := state(id)
	if q[0] in ["go", "walk"]:
		go.emit(id, q[2])
		close()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# ---------- 画 ----------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.PAPER)
	paint(self, _k, _o, been + [Map.area])
	_draw_lines()
	for id: String in Map.AREAS:
		for s: Dictionary in stations(id, year):
			if laid(id) and s["方式"] != "地铁":
				_mark(px(Vector2(s.x, s.y)), "船" if s["方式"] == "渡船" else "车", P.INK)
	if lift == "car" and at_station.is_empty():
		for q: Dictionary in doors():
			draw_circle(px(Vector2(q.x, q.y)), 8.0, P.INK)
			draw_circle(px(Vector2(q.x, q.y)), 5.5, P.MEI)
	var safe := Kit.safe_sides(self)
	var title: String = "地图" if at_station.is_empty() else "%s · %s" % [at_station["名"], HOW[at_station["方式"]]]
	draw_string(P.serif(), Vector2(safe.x + 48, 92), title, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_HERO, P.INK)
	draw_string(P.font(), Vector2(safe.x + 50, 136), _how(), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_MID)
	for q: Array in plates:
		_plate(q)


func _how() -> String:
	if not at_station.is_empty():
		return "点牌子，坐到那儿"
	return {"car": "家里的车等着，点到哪儿送到哪儿", "lane": "去过的点牌子就到，隔壁的抄近路也到"}.get(lift, "去过的，点牌子就到")


func _plate(q: Array) -> void:
	var r: Rect2 = q[1]
	var f := P.font()
	var name: String = Map.AREAS[q[0]]["名"]
	if q[2] == "wait":
		_line(r, name, P.FS_LABEL, Color(P.INK, 0.42), 36.0)
		return
	var ink: Color = INKS[q[0]]
	var go_there: bool = q[2] == "go"
	draw_rect(Rect2(r.position + Vector2(6, 6), r.size), ink if go_there else P.SHADE)
	draw_rect(r, P.INK if q[2] == "here" else P.PAPER_HI)
	draw_rect(r, P.INK, false, P.LINE)
	_line(r, name, P.FS_LABEL, P.PAPER_HI if q[2] == "here" else P.INK, 36.0)
	_line(r, q[3], P.FS_CAPTION, P.PAPER_HI if q[2] == "here" else P.INK_MID, 70.0)


func _line(r: Rect2, text: String, fs: int, col: Color, down: float) -> void:
	draw_string(P.font(), Vector2(r.position.x, r.position.y + down), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)


func _mark(at: Vector2, text: String, col: Color) -> void:
	draw_circle(at, 17.0, P.PAPER_HI)
	draw_arc(at, 17.0, 0, TAU, 28, col, P.LINE, true)
	draw_string(P.font(), at + Vector2(-20, 9), text, HORIZONTAL_ALIGNMENT_CENTER, 40, P.FS_CAPTION, col)


## 地铁线：两站之间先横后斜，像站里墙上贴的那种图
func _draw_lines() -> void:
	var by := {}
	for s: Dictionary in Map.plan["车站"]:
		by[s.id] = Vector2(s.x, s.y)
	for l: Dictionary in lines(year):
		var way := PackedVector2Array()
		for id: String in l["站"]:
			var p := px(by[id])
			if not way.is_empty():
				var d := p - way[-1]
				var s := minf(absf(d.x), absf(d.y))
				way.append(p - Vector2(signf(d.x), signf(d.y)) * s)
			way.append(p)
		var col := Color(str(l["颜色"]))
		draw_polyline(way, P.PAPER_HI, 15.0, true)
		draw_polyline(way, col, 8.0, true)
		for id: String in l["站"]:
			draw_circle(px(by[id]), 12.0, P.PAPER_HI)
			draw_arc(px(by[id]), 12.0, 0, TAU, 28, col, 5.0, true)


## 「这儿有事」的点：黄的去了就碰得上，空心的还差一样
static func dot(ci: CanvasItem, at: Vector2, r: float, lock: bool) -> void:
	ci.draw_circle(at, r + 2.5, P.INK)
	ci.draw_circle(at, r, P.PAPER_HI if lock else P.LAMP)


func _draw_pins() -> void:
	for q: Dictionary in notes:
		dot(_pins, px(q.at), 12.0, q.lock)
	for q: Dictionary in [ta, me]:
		if q.is_empty():
			continue
		var at := px(q.at)
		var dir := Vector2(sin(q.face), cos(q.face))      # 0 朝南（纸上往下）、π/2 朝东
		var beat := 1.0 + 0.06 * sin(_t * 4.0)
		_pins.draw_colored_polygon(PackedVector2Array([at, at + dir.rotated(0.5) * 64.0, at + dir * 74.0, at + dir.rotated(-0.5) * 64.0]), Color(q.col, 0.28))
		_pins.draw_circle(at, 25.0 * beat, P.PAPER_HI)
		_pins.draw_circle(at, 21.0 * beat, q.col)
		_pins.draw_string(P.font(), at + Vector2(-25, 10), str(q.name).left(1), HORIZONTAL_ALIGNMENT_CENTER, 50, P.FS_LABEL, P.PAPER_HI)


## 城本身：河、楼、街、高地标。ci 画在谁身上，k 一米几个像素，o 城图的原点在哪儿，known 去过哪几块（别的只有铅笔线）
## 小地图（hud.gd）用的是同一份
static func paint(ci: CanvasItem, k: float, o: Vector2, known: Array, small := false) -> void:
	var to := func(p: Vector2) -> Vector2: return o + Vector2(p.x, -p.y) * k
	var mid := PackedVector2Array((Map.plan["河"]["中线"] as Array).map(func(a: Array) -> Vector2: return to.call(Vector2(a[0], a[1]))))
	var wide: float = float(Map.plan["河"]["半宽"]) * 2.0 * k
	ci.draw_polyline(mid, P.INK, wide + 5.0, true)
	ci.draw_polyline(mid, Color("#bfe3dc"), wide, true)
	if not small:
		for j in 3:                # 水纹
			for i in 46:
				var x := -148.0 + i * 6.6 + j * 2.3
				var c: Vector2 = to.call(Vector2(x, _river_y(x) + (j - 1) * 6.4))
				ci.draw_arc(c, 6.0, 0.3, PI - 0.3, 8, Color(P.QING, 0.55), 2.0, true)
	for r: Dictionary in Map.plan["路"]:
		var on: bool = (r["块"] in known) if r["块"] is String else (r["块"] as Array).any(func(b: String) -> bool: return b in known)
		var a: Vector2 = to.call(Map.P[r["从"]])
		var b: Vector2 = to.call(Map.P[r["到"]])
		var w := maxf(float(r["宽"]) * k, 4.0)
		if on:
			ci.draw_line(a, b, P.INK, w + 4.0, true)
			ci.draw_circle(a, w * 0.5 + 2.0, P.INK)
			ci.draw_circle(b, w * 0.5 + 2.0, P.INK)
		elif not small:
			ci.draw_dashed_line(a, b, Color(P.INK, 0.25), 3.0, 9.0)
	for r: Dictionary in Map.plan["路"]:
		if (r["块"] in known) if r["块"] is String else (r["块"] as Array).any(func(b: String) -> bool: return b in known):
			var a: Vector2 = to.call(Map.P[r["从"]])
			var b: Vector2 = to.call(Map.P[r["到"]])
			var w := maxf(float(r["宽"]) * k, 4.0)
			ci.draw_line(a, b, P.PAPER_HI, w, true)
			ci.draw_circle(a, w * 0.5, P.PAPER_HI)
			ci.draw_circle(b, w * 0.5, P.PAPER_HI)
	for h: Dictionary in Map.plan["楼"]:
		var q := PackedVector2Array((h["外框"] as Array).map(func(a: Array) -> Vector2: return to.call(Vector2(a[0], a[1]))))
		var edge := q.duplicate()
		edge.append(q[0])
		var id := str(h["块"])
		if not id in known:
			if not small:
				ci.draw_polyline(edge, Color(P.INK, 0.16), 1.5, true)
			continue
		if not small:
			ci.draw_colored_polygon(PackedVector2Array(Array(q).map(func(v: Vector2) -> Vector2: return v + Vector2(5, 5))), P.SHADE)
		ci.draw_colored_polygon(q, (INKS[id] as Color).lerp(P.PAPER_HI, 0.55 if float(h["檐口高"]) > 5.0 else 0.72))
		ci.draw_polyline(edge, P.INK, 1.5 if small else 2.0, true)
	if small:
		return
	for name: String in Map.plan["高地标"]:
		var q: Dictionary = Map.plan["高地标"][name]
		_tall(ci, to.call(Vector2(q.x, q.y)), float(q["顶高"]), str(q["样子"]))


static func _river_y(x: float) -> float:
	var mid: Array = Map.plan["河"]["中线"]
	for i in range(1, mid.size()):
		if x <= mid[i][0]:
			return remap(x, mid[i - 1][0], mid[i][0], mid[i - 1][1], mid[i][1])
	return mid[-1][1]


## 高地标立着画一小个：抬头看得见的，图上也看得见
static func _tall(ci: CanvasItem, at: Vector2, h: float, kind: String) -> void:
	var up := Vector2(0, -clampf(h * 1.3, 18.0, 62.0))
	match kind:
		"圆的":
			ci.draw_line(at, at + up, P.INK, 5.0)
			ci.draw_circle(at + up, 17.0, P.INK)
			ci.draw_circle(at + up, 14.5, Color("#7fc98f"))
		"尖的":
			ci.draw_rect(Rect2(at + up * 0.8 - Vector2(8, 0), Vector2(16, -up.y * 0.8)), P.PAPER_HI)
			ci.draw_rect(Rect2(at + up * 0.8 - Vector2(8, 0), Vector2(16, -up.y * 0.8)), P.INK, false, 2.5)
			ci.draw_colored_polygon(PackedVector2Array([at + up * 0.8 + Vector2(-11, 0), at + up * 1.25, at + up * 0.8 + Vector2(11, 0)]), P.MEI)
			ci.draw_circle(at + up * 0.62, 5.0, P.INK)
		"直的":
			ci.draw_line(at, at + up, P.INK, 12.0)
			ci.draw_line(at + Vector2(0, -2), at + up + Vector2(0, 2), Color("#c9776a"), 7.0)
			ci.draw_arc(at + up + Vector2(14, -10), 9.0, 0, TAU, 20, Color(P.INK, 0.5), 2.5, true)
		"顶个圆罐":
			for x: float in [-7, 7]:
				ci.draw_line(at + Vector2(x, 0), at + up, P.INK, 2.5)
			ci.draw_circle(at + up, 11.0, P.INK)
			ci.draw_circle(at + up, 8.5, P.PAPER_DARK)
		"一个圈":
			ci.draw_arc(at + up * 0.6, 24.0, 0, TAU, 36, P.INK, 7.0, true)
			ci.draw_arc(at + up * 0.6, 24.0, 0, TAU, 36, P.MEI, 3.0, true)
			for i in 4:
				ci.draw_line(at + up * 0.6 + Vector2.from_angle(i * PI / 4) * 23.0, at + up * 0.6 - Vector2.from_angle(i * PI / 4) * 23.0, P.INK, 1.5)
		"一串灯笼":
			ci.draw_line(at, at + up * 1.3, P.INK, 3.0)
			for i in 3:
				ci.draw_circle(at + up * (1.2 - i * 0.35) + Vector2(5, 0), 6.0, P.MEI)
		"一格一格":
			for i in 5:
				var c := at + Vector2(0, (i - 2) * 24.0)
				ci.draw_line(c + Vector2(-13, 0), c + Vector2(13, 20), P.INK, 2.5)
				ci.draw_line(c + Vector2(13, 0), c + Vector2(-13, 20), P.INK, 2.5)
