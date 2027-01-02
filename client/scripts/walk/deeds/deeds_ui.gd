extends Control
## 城里做事的那层纸（deeds.gd 喂）：东西边上的小纸签、手边的大按钮、「还有几样」的单子、正做着的那一条、做完的那一句。
## 只画，不收手指：点没点着归 hit()，手指都由 hud.gd 接。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const ROW := 78.0
const WIDE := 620.0
const ROWS := 7

var deeds: Node
var sheet := ""                    ## 单子摊开在哪样东西上
var _hits := []                    ## 这一帧画出来能点的：[Rect2, {what, t, o}]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func hand_font() -> Font:
	return P.hand()


func open(id: String) -> void:
	sheet = "" if sheet == id else id


func hit(at: Vector2) -> Dictionary:
	for i in range(_hits.size() - 1, -1, -1):
		if (_hits[i][0] as Rect2).grow(8.0).has_point(at):
			return _hits[i][1]
	return {}


## 3D 里一点在屏幕上哪儿；在身后是 INF
func _spot(p: Vector3) -> Vector2:
	var cam: Camera3D = deeds.walk.cam
	if cam.is_position_behind(p):
		return Vector2.INF
	return cam.unproject_position(p) / deeds.walk._px()


func _wide(text: String, fs: int) -> float:
	return P.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


func _word(at: Vector2, text: String, fs: int, col: Color) -> void:
	draw_string(P.font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _paper(r: Rect2, bg: Color, edge: Color, round_ := 10) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(round_)
	s.shadow_color = Color(P.INK, 0.18 * bg.a)
	s.shadow_size = 4
	s.shadow_offset = Vector2(2, 4)
	draw_style_box(s, r)


func _draw() -> void:
	_hits = []
	if deeds == null or deeds.rules == null or deeds.walk.hud.shut:
		return
	var busy: bool = not deeds.now.is_empty()
	if busy and str(deeds.now.o.k) == "sleep":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.12, clampf((deeds._clock - float(deeds.now.at)) * 0.4, 0.0, 0.82)))
	var free: Variant = deeds.rules.world.get("free")
	if free is Dictionary and bool(free.get("night", false)):
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.1, 0.9))
		_centre("天亮还有一会儿", size * 0.5, P.FS_H, P.PAPER_HI)
		return
	if not busy and sheet == "":
		_tags()
	_names()
	_said()
	if busy:
		_strip()
	else:
		_button()
		if sheet != "":
			_sheet()


func _centre(text: String, at: Vector2, fs: int, col: Color) -> void:
	_word(at + Vector2(-_wide(text, fs) * 0.5, fs * 0.36), text, fs, col)


## 东西边上的小纸签：最要紧的那样写在上头，点它就走过去做
func _tags() -> void:
	var hand: Dictionary = deeds.hand()
	var n := 0
	var mini: Vector2 = deeds.walk.hud.mini_at()
	var took := [Rect2(mini, Vector2.ZERO).grow(104.0)]      # 小地图那一块不盖
	for q: Dictionary in deeds.near:
		if n >= deeds.MOST:
			return
		var list: Array = deeds.list(q.t)
		if not q.seen or list.is_empty() or q.t.id == hand.get("id", "") or list[0].has("lack"):
			continue
		var at := _spot(deeds.top(q.t))
		if not at.is_finite() or at.x < 60.0 or at.x > size.x - 60.0 or at.y < 90.0 or at.y > size.y - 120.0:
			continue
		var text := str(list[0].label)
		var fs := P.FS_LABEL if q.d < 7.0 else P.FS_CAPTION
		var w := _wide(text, fs)
		var r := Rect2(at - Vector2(w * 0.5 + 18.0, fs * 0.9), Vector2(w + 36.0, fs * 1.75))
		if (took + _kept()).any(func(o: Rect2) -> bool: return o.intersects(r)):
			continue
		var a := clampf((deeds.SEE - float(q.d)) / 4.0, 0.0, 1.0) * 0.95
		draw_line(Vector2(at.x, r.end.y), Vector2(at.x, r.end.y + 16.0), Color(P.INK, 0.5 * a), 2.0)
		_paper(r, Color(P.PAPER_HI, a), Color(P.INK, 0.55 * a), 6)
		_word(Vector2(r.position.x + 18.0, r.position.y + fs * 1.22), text, fs, Color(P.INK, a))
		if bool(list[0].get("ta", false)):
			draw_circle(Vector2(r.end.x - 4.0, r.position.y + 4.0), 8.0, Color(P.role_color(deeds.walk.ta.role), a))
		_hits.append([r, {"what": "offer", "t": q.t, "o": list[0]}])
		took.append(r)
		n += 1


## 主界面占着的几处，纸签不往底下钻：左下「接着过」和「想做点什么」、右边两只圆按钮、顶上两头
func _kept() -> Array:
	var safe := Kit.safe_sides(self)
	var l := safe.x
	var e := size.x - safe.y
	return [Rect2(l, size.y - 160.0, 600.0, 160.0), Rect2(l, 0.0, 350.0, 110.0), Rect2(e - 500.0, 0.0, 500.0, 190.0), Rect2(e - 200.0, 460.0, 200.0, 160.0), Rect2(e - 410.0, 660.0, 170.0, 160.0)]


## 走近了的街坊，头上写着名字
func _names() -> void:
	for id: String in deeds.folk.people:
		var f: Node3D = deeds.folk.people[id].fig
		var d: float = f.position.distance_to(deeds.walk.me.position)
		if d > 9.0 or not f.visible:
			continue
		var at := _spot(f.position + Vector3.UP * (float(f.height) * 1.3 + 0.25))
		if at.is_finite():
			var a := clampf((9.0 - d) / 2.0, 0.0, 1.0)
			var text: String = deeds.folk.name_of(id)
			var o := at + Vector2(-_wide(text, P.FS_CAPTION) * 0.5, 0)
			draw_string_outline(P.font(), o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, 8, Color(P.PAPER_HI, 0.9 * a))
			_word(o, text, P.FS_CAPTION, Color(P.INK, a))


## 右下角那排圆按钮的左边，留给手边这样东西
func _edge() -> Vector2:
	var safe := Kit.safe_sides(self)
	var left := size.x - safe.y - 436.0
	for b: Control in get_tree().get_nodes_in_group("dock_btn"):      # 主界面底下那颗大按钮（main.gd）有长有短，挨着它左边摆
		if b.is_visible_in_tree():
			left = minf(left, b.get_global_rect().position.x - 24.0)
	return Vector2(left, size.y - 96.0)


func _button() -> void:
	var t: Dictionary = deeds.hand()
	var list: Array = deeds.list(t)
	if list.is_empty() or sheet != "":
		return
	var o: Dictionary = list[0]
	var text := str(o.label)
	var dim := o.has("lack")
	var w := maxf(_wide(text, P.FS_BODY) + 64.0, 220.0)
	var e := _edge()
	var r := Rect2(e - Vector2(w, 44.0), Vector2(w, 88.0))
	_paper(r, P.PAPER if dim else P.LAMP, Color(P.INK, 0.75), 16)
	_centre(text, r.get_center(), P.FS_BODY, Color(P.INK, 0.5 if dim else 1.0))
	_hits.append([r, {"what": "offer", "t": t, "o": o}])
	var sub := str(t.name) if not bool(o.get("ta", false)) else "TA 正做着，一块儿"
	if dim:
		sub = str(o.lack)
	draw_string_outline(P.font(), r.position + Vector2(6, -14), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, 8, Color(P.PAPER_HI, 0.9))
	_word(r.position + Vector2(6, -14), sub, P.FS_CAPTION, P.INK if not bool(o.get("ta", false)) else P.role_color(deeds.walk.ta.role))
	if list.size() > 1:
		var more := "还有 %d 样" % (list.size() - 1)
		var mw := _wide(more, P.FS_LABEL) + 44.0
		var m := Rect2(Vector2(r.position.x - mw - 16.0, e.y - 32.0), Vector2(mw, 64.0))
		_paper(m, P.PAPER_HI, Color(P.INK, 0.45), 32)
		_centre(more, m.get_center(), P.FS_LABEL, P.INK)
		_hits.append([m, {"what": "more", "t": t}])


## 单子：一行一样，点了就做。灰的写着差什么
func _sheet() -> void:
	var t: Dictionary = deeds.by.get(sheet, {})
	var list: Array = deeds.list(t)
	if list.is_empty() or not deeds.near.any(func(q: Dictionary) -> bool: return q.t.id == sheet and q.d < 5.0):
		sheet = ""
		return
	var two := list.size() > ROWS                   # 回了家能做的多：排两列
	var col := 500.0 if two else WIDE
	var n := mini(list.size(), ROWS * 2)
	var deep := ceili(n / 2.0) if two else n
	var e := _edge()
	var wide := col * 2.0 if two else col
	var h := deep * ROW + 92.0
	var r := Rect2(Vector2(e.x - wide, e.y + 44.0 - h), Vector2(wide, h))
	_paper(r, P.PAPER_HI, Color(P.INK, 0.8), 14)
	_hits.append([r, {"what": "none"}])
	_word(r.position + Vector2(30, 54), str(t.name), P.FS_LABEL, P.INK_MID)
	for i in n:
		var o: Dictionary = list[i]
		var row := Rect2(r.position + Vector2(14.0 + (i / deep) * col, 76.0 + (i % deep) * ROW), Vector2(col - 28.0, ROW - 6.0))
		var dim := o.has("lack")
		if i % deep > 0:
			draw_line(row.position + Vector2(14, -3), row.position + Vector2(row.size.x - 14, -3), P.HAIR, 1.5)
		var right := str(o.get("lack", ""))
		if right == "":
			right = "TA 正做着" if bool(o.get("ta", false)) else ("%d 级" % int(o.lv) if int(o.get("lv", 0)) > 0 else "")
		var rw := _wide(right, P.FS_CAPTION) if right != "" else 0.0
		var left := str(o.label)
		var fs := P.FS_BODY if _wide(left, P.FS_BODY) + rw < row.size.x - 60.0 else P.FS_LABEL
		while _wide(left, fs) + rw > row.size.x - 50.0 and left.length() > 4:
			left = left.left(left.length() - 2) + "…"
		_word(row.position + Vector2(16, 48), left, fs, Color(P.INK, 0.45 if dim else 1.0))
		if right != "":
			_word(Vector2(row.end.x - 16.0 - rw, row.position.y + 46.0), right, P.FS_CAPTION, P.role_color(deeds.walk.ta.role) if bool(o.get("ta", false)) else P.INK_SOFT)
		_hits.append([row, {"what": "offer", "t": t, "o": o}])


## 正做着的那一条：做什么、做到几成。一直做下去的那种点一下就停
func _strip() -> void:
	var d: Dictionary = deeds.doing(deeds.walk.me.role)
	var long: bool = str(deeds.now.o.k) == "do"
	var text := str(deeds.now.o.label)
	var full := clampf((deeds._clock - float(deeds.now.at)) / maxf(float(deeds.now.sec), 0.1), 0.0, 1.0)
	if long:
		text = str(d.get("label", text))
		full = float(d.get("full", 0.0))
		if str(d.get("st", "")) == "eat":
			text = "吃口东西，回来接着"
		elif str(d.get("st", "")) == "rest":
			text = "歇会儿，回来接着"
		elif int(d.get("lv", 0)) > 0:
			text = "%s %d 级  %s" % [d.hobby, int(d.lv), text]
	elif str(deeds.now.o.k) == "sleep":
		text = "睡下了"
		full = 0.0
	if deeds._inside(deeds.now.t, deeds.now.o):
		text = "屋里：" + text
	var w := maxf(_wide(text, P.FS_LABEL) + 60.0, 300.0)
	var e := _edge()
	var r := Rect2(e - Vector2(w, 36.0), Vector2(w, 72.0))
	_paper(r, Color(P.PAPER_HI, 0.96), Color(P.INK, 0.7), 14)
	if full > 0.0:
		draw_rect(Rect2(r.position + Vector2(10, r.size.y - 12), Vector2((w - 20.0) * full, 5)), P.role_color(deeds.walk.me.role))
	_centre(text, r.get_center() - Vector2(0, 4), P.FS_LABEL, P.INK)
	var s := Rect2(Vector2(r.position.x - 104.0, r.position.y), Vector2(88.0, 72.0))
	_paper(s, P.PAPER_HI, Color(P.INK, 0.45), 32)
	_centre("停", s.get_center(), P.FS_LABEL, P.INK)
	_hits.append([s, {"what": "stop"}])


## 做完那一句，写在头顶上；长了什么，一枚一枚跟在底下
## 我的先画；一块儿做的那句两个人一样，只说一遍；挨着站的时候，TA 那句往上摞
func _said() -> void:
	var mine: String = deeds.walk.me.role
	var took := Rect2()
	for who: String in [mine, deeds.walk.ta.role]:
		if not deeds.said.has(who) or who != mine and deeds.said.has(mine) and deeds.said[who].text != "" and deeds.said[who].text == deeds.said[mine].text:
			continue
		var w: CharacterBody3D = deeds.walk.me if who == mine else deeds.walk.ta
		if w != deeds.walk.me and (not w.visible or w.position.distance_to(deeds.walk.me.position) > 14.0):
			continue
		var q: Dictionary = deeds.said[who]
		var t := float(q.t)
		var a := clampf(t * 6.0, 0.0, 1.0) * clampf((deeds.SHOW - t) * 2.0, 0.0, 1.0)
		var at := _spot(w.head() + Vector3.UP * 0.45)
		if not at.is_finite():
			continue
		var lines := _fold(str(q.text), 18)
		var wide := 0.0
		for l: String in lines:
			wide = maxf(wide, _wide(l, P.FS_LABEL))
		var y := maxf(at.y, 150.0 + 40.0 * lines.size()) - 10.0 * clampf(t * 3.0, 0.0, 1.0)
		at.x = clampf(at.x, wide * 0.5 + 60.0, size.x - wide * 0.5 - 60.0)
		var tall := (52.0 if not (q.bits as Array).is_empty() else 0.0) + (lines.size() * 40.0 + 24.0 if not lines.is_empty() else 0.0)
		var box := Rect2(at.x - wide * 0.5 - 30.0, y - tall, wide + 60.0, tall)
		for k: Rect2 in _kept():                     # 顶上两头摆着主界面的东西，往当中让一让
			if k.position.y == 0.0 and box.intersects(k):
				box.position.x = k.end.x + 12.0 if k.position.x < size.x * 0.5 else k.position.x - box.size.x - 12.0
				at.x = box.get_center().x
		if took.has_area() and box.intersects(took):
			y = took.position.y - 12.0 if took.position.y - 12.0 - tall > 100.0 else took.end.y + 12.0 + tall
			box.position.y = y - tall
		took = box
		if not (q.bits as Array).is_empty():
			var sum := 0.0
			for b: String in q.bits:
				sum += _wide(b, P.FS_CAPTION) + 36.0
			var x := at.x - sum * 0.5
			for b: String in q.bits:
				var bw := _wide(b, P.FS_CAPTION) + 28.0
				_paper(Rect2(x, y - 40.0, bw, 40.0), Color(P.LAMP, a), Color(P.INK, 0.5 * a), 20)
				_word(Vector2(x + 14.0, y - 11.0), b, P.FS_CAPTION, Color(P.INK, a))
				x += bw + 8.0
			y -= 52.0
		if lines.is_empty():
			continue
		var h := lines.size() * 40.0 + 24.0
		var r := Rect2(at.x - wide * 0.5 - 26.0, y - h, wide + 52.0, h)
		_paper(r, Color(P.PAPER_HI, 0.97 * a), Color(P.role_color(who), a), 12)
		for i in lines.size():
			_word(Vector2(r.position.x + 26.0, r.position.y + 42.0 + i * 40.0), lines[i], P.FS_LABEL, Color(P.INK, a))
		if bool(q.ta):
			Kit.draw_pair(self, Vector2(r.end.x - 4.0, r.position.y + 2.0), 11.0, 12.0, a)


## 一行最多几个字；标点不落在行头
static func _fold(text: String, most: int) -> Array:
	var out := []
	most = ceili(text.length() / ceilf(text.length() / float(most))) if text != "" else most      # 匀着折，不剩一两个字挂在底下
	while text.length() > most:
		var n := most
		if text[n] in "，。、！？；：」…":
			n += 1
		out.append(text.left(n))
		text = text.substr(n)
	if text != "":
		out.append(text)
	return out
