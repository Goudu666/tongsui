extends "res://scripts/duet/duo_stage.gd"
## 双人戏「串供」（一辈子五场）：大人把两个人分开问，三个问题，口供得对上。规则在 server/src/duo_alibi.ts，题目在 content/duo.yaml。
##   对词儿  我这块屏幕上只有我听见的那一道，写给 TA 看不了，得说出来。说好了点「走吧」
##   分开问  三张纸片挑一张，说出去收不回来；TA 答没答看窗户上那个影子。「咳一声」TA 那边听得见、手机震一下
##   对口供  各翻各的那张
## 第几张咳几声、挑哪张的窍门，屏幕上不教：两个人自己琢磨出来的才算暗号。

const Room := preload("res://scripts/duet/alibi_set.gd")

const SEALS := {"all": "一字不差", "two": "岔了一句", "one": "就一句真的", "none": "各说各的"}
const PITCH := {"childhood": 1.34, "teen": 1.12, "young": 1.0, "middle": 0.96, "old": 0.88}
const COUGH_FADE := 2.6        ## 屏幕上那几个「咳」留多久
const COUGH_MOST := 6
const LINE_SECS := 3.4         ## 大人那句话在屏幕上留多久
const SLIP := Vector2(420, 150)
const CARD := Vector2(560, 186)

var room := "parlor"
var stage := "childhood"
var asker := {"qing": "granny", "mei": "granny"}

var phase := "huddle"
var n := 0                     ## 问到、翻到第几道
var all := 3
var hear := ""
var found := ""                ## 上一世串过的：门缝里那张旧纸条上写着的一道（只有先蹲下的那个捡着了）
var heard := ""
var plan: Array = []           ## 对面是电脑：我听见的那道，三样说法里点一样给它看
var told := -1
var says := {}                 ## 对面是电脑：它听见的那道，它打算怎么说
var went := {"qing": false, "mei": false}
var ask := ""
var slips: Array = []
var mine := -1
var done := {"qing": false, "mei": false}
var wet := false
var qs: Array = []
var rows: Array = []
var my_says: Array = []
var how := ""

var _phase_t := 0.0
var _ask_t := 0.0
var _pick_t := -9.0
var _cough := {"qing": [0, -9.0], "mei": [0, -9.0]}   ## [这一阵第几声, 什么时候]
var _line := []                ## 大人那句话：[哪句, 什么时候]
var _says_t := -9.0
var _flip_t := {"qing": -9.0, "mei": -9.0}
var _both_t := -9.0
var _hot := ""                 ## 手指头底下是哪一样
var _hot_t := -9.0


func _init(p_role: String, p_names: Dictionary, p_title: String, p_text: String, p_case := {}, p_age := 8) -> void:
	super(p_role, p_names, p_title, p_text)
	room = str(p_case.get("room", room))
	asker = p_case.get("who", asker)
	stage = "childhood" if p_age < 12 else ("teen" if p_age < 18 else ("young" if p_age < 40 else ("middle" if p_age < 60 else "old")))


func _make_set() -> DuoSet:
	return Room.new(my_role, stage, season, room, str(asker.get(my_role, "granny")))


func _set_up() -> void:
	_scene("huddle")
	_feed()


func _scene(_was: String) -> void:
	if back != null:
		(back as Room).go({"huddle": "huddle", "ask": "ask"}.get(phase, "match"))


func _feed() -> void:
	if back == null:
		return
	var b := back as Room
	b.asked = phase == "ask"
	b.chose = mine >= 0
	b.ta_done = bool(done[other()])


# ----------------------------------------------------------------------
# 服务器来的
# ----------------------------------------------------------------------

func _full(f: Dictionary) -> void:
	var was := phase
	var n_was := n
	phase = str(f.get("phase", "huddle"))
	n = int(f.get("n", 0))
	all = int(f.get("all", 3))
	wet = bool(f.get("wet", false))
	for r in ["qing", "mei"]:
		went[r] = bool(_dict(f.get("go")).get(r, false))
	match phase:
		"huddle":
			hear = str(f.get("hear", ""))
			heard = str(f.get("heard", ""))
			found = str(f.get("found", ""))
			plan = f.get("plan", [])
			told = int(f.get("told", -1))
			if f.get("says") is Dictionary and says.is_empty():
				says = f.says
				_says_t = _t
		"ask":
			ask = str(f.get("q", ""))
			slips = f.get("slips", [])
			mine = int(f.get("mine", -1))
			for r in ["qing", "mei"]:
				done[r] = bool(_dict(f.get("done")).get(r, false))
			if was != "ask" or n != n_was:
				_ask_t = 0.0
				_pick_t = -9.0 if mine < 0 else _t - 9.0
				_line = []
				_cough = {"qing": [0, -9.0], "mei": [0, -9.0]}
				cue.emit("page", -4.0, 0.95)
				if back != null:
					(back as Room).ask()
		_:
			qs = f.get("qs", [])
			rows = f.get("rows", [])
			my_says = f.get("mine", [])
			how = str(f.get("how", ""))
			mine = -1
	if phase != was:
		_phase_t = 0.0
		_line = []
		if phase != "end":
			_scene(was)
		if phase == "ask":
			cue.emit("door_close", -2.0, 1.0)
		elif phase == "match":
			cue.emit("door_open", -4.0, 1.0)
	_feed()


func _msg(d: Dictionary) -> void:
	if d.has("go"):
		went[str(d.go)] = true
		if str(d.go) != my_role:
			cue.emit("tap", -5.0, 1.15)
			buzz.emit(30)
	elif d.has("says"):
		says = _dict(d.says)
		_says_t = _t
		cue.emit("act_chat", -8.0, 1.1)
	elif d.has("ans"):
		done[str(d.ans)] = true
		if str(d.ans) != my_role:
			cue.emit("tap", -7.0, 0.8)
			if back != null:
				(back as Room).nod()
	elif d.has("cough"):
		var r := str(d.r)
		_cough[r] = [int(d.cough), _t]
		if r != my_role:
			_hack(r, -5.0)
			buzz.emit(70)
	elif d.has("sus"):
		_line = [str(d.get("line", "")), _t]
		if str(d.get("r", "")) == my_role:
			if int(d.sus) >= 2:
				wet = true
				cue.emit("act_tea", -6.0, 1.0)
			buzz.emit(110)
		cue.emit("xingmu", -9.0, 1.3)
	elif d.has("row"):
		var k := int(d.row)
		var now: Dictionary = _dict(d.get("now"))
		while rows.size() <= k:
			rows.append({"a": {}})
		rows[k] = now
		var by := str(d.get("by", ""))
		_flip_t[by] = _t
		cue.emit("page", -2.0, 1.2)
		if now.has("same"):
			_both_t = _t
			_line = [str(now.get("line", "")), _t + 0.75]
			if back != null:
				if bool(now.same):
					(back as Room).glee = 0.0
				else:
					(back as Room).clash = 0.0
	elif d.has("next"):
		n = int(d.next)
		_flip_t = {"qing": -9.0, "mei": -9.0}
		_both_t = -9.0
		_line = []
		_phase_t = 0.0
		if back != null:
			(back as Room).glee = -1.0
			(back as Room).clash = -1.0
	elif d.has("how"):
		how = str(d.how)
		phase = "end"
		_phase_t = 0.0
		_line = []
		cue.emit("stamp", 0.0, 0.95)
		buzz.emit(120)
	_feed()


## 咳一声：谁咳的谁的嗓子，岁数越小越尖
func _hack(r: String, db: float) -> void:
	cue.emit("cough" if r == "qing" else "cough_mei", db, float(PITCH.get(stage, 1.0)) * (1.0 + 0.03 * sin(_t * 91.0)))
	if back != null:
		(back as Room).cough(r)


# ----------------------------------------------------------------------
# 手指头
# ----------------------------------------------------------------------

func _press(p: Vector2) -> void:
	if can_cough() and _cough_rect().grow(16.0).has_point(p):
		_touch("cough")
		if _t - float(_cough[my_role][1]) > 1.7 or int(_cough[my_role][0]) < COUGH_MOST:
			_hack(my_role, -1.0)
			said.emit({"cough": 1})
		return
	match phase:
		"huddle":
			if not went[my_role] and _go_rect().grow(12.0).has_point(p):
				_touch("go")
				went[my_role] = true
				cue.emit("tap", 0.0, 1.0)
				said.emit({"go": 1})
				return
			for i in plan.size():
				if _plan_rect(i).grow(6.0).has_point(p):
					_touch("plan%d" % i)
					told = i
					cue.emit("tap", -2.0, 1.1)
					said.emit({"tell": i})
					return
		"ask":
			if mine >= 0 or _ask_t < 0.35:
				return
			for i in slips.size():
				if _slip_rect(i).grow(8.0).has_point(p):
					mine = i
					done[my_role] = true
					_pick_t = _t
					cue.emit("stamp", -6.0, 1.15)
					buzz.emit(40)
					said.emit({"say": i})
					_feed()
					return
		"match":
			if not _turned(my_role) and _phase_t > 0.3:
				_touch("flip")
				said.emit({"flip": 1})


func _touch(id: String) -> void:
	_hot = id
	_hot_t = _t


## 手指头刚按下去：往里沉一点
func _sink(id: String) -> float:
	return clampf(1.0 - (_t - _hot_t) / 0.16, 0.0, 1.0) * 6.0 if _hot == id else 0.0


func can_cough() -> bool:
	return phase == "huddle" or phase == "ask" and not wet


func _turned(r: String) -> bool:
	return n < rows.size() and _dict(_dict(rows[n]).get("a")).has(r)


func _scene_tick(delta: float) -> void:
	_phase_t += delta
	_ask_t += delta


# ----------------------------------------------------------------------
# 摆在哪儿
# ----------------------------------------------------------------------

func _cough_rect() -> Rect2:
	var side := Kit.safe_sides(self)
	return Rect2(Vector2(side.x + 48.0, size.y - 178.0), Vector2(208, 124))


func _go_rect() -> Rect2:
	var side := Kit.safe_sides(self)
	return Rect2(Vector2(size.x - side.y - 48.0 - 240.0, size.y - 178.0), Vector2(240, 124))


## 对词儿那张纸：我听见的那一道
func _note_rect() -> Rect2:
	var x0 := _cough_rect().end.x + 40.0
	var x1 := _go_rect().position.x - 40.0
	var h := 262.0 if not plan.is_empty() else 186.0
	return Rect2(Vector2(x0, size.y - 54.0 - h), Vector2(x1 - x0, h))


func _plan_rect(i: int) -> Rect2:
	var r := _note_rect()
	var w := (r.size.x - 72.0 - 2.0 * 20.0) / 3.0
	return Rect2(r.position + Vector2(36.0 + i * (w + 20.0), r.size.y - 100.0), Vector2(w, 76.0))


func _slip_rect(i: int) -> Rect2:
	var x0 := _cough_rect().end.x + 44.0
	var side := Kit.safe_sides(self)
	var room_w := size.x - side.y - 48.0 - x0
	var w := minf(SLIP.x, (room_w - 60.0) / 3.0)
	var left := x0 + (room_w - 3.0 * w - 60.0) / 2.0
	return Rect2(Vector2(left + i * (w + 30.0), size.y - 54.0 - SLIP.y), Vector2(w, SLIP.y))


func _card_rect(r: String) -> Rect2:
	var gap := 56.0
	var w := minf(CARD.x, (size.x - 200.0) / 2.0)
	var x := size.x / 2.0 - w - gap / 2.0 if r == "qing" else size.x / 2.0 + gap / 2.0
	return Rect2(Vector2(x, size.y - 62.0 - CARD.y), Vector2(w, CARD.y))


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _scene_draw() -> void:
	if back == null:
		_draw_wait()
	if not both_ready():
		return
	match phase:
		"huddle":
			_draw_huddle()
		"ask":
			_draw_ask()
		"match":
			_draw_match()
		"end":
			_draw_end()


func _text_w(s: String, f: Font, fs: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## 一行字塞进这么宽：放不下就把字缩小
func _fit(s: String, f: Font, fs: int, w: float) -> int:
	var has := _text_w(s, f, fs)
	return fs if has <= w else maxi(P.FS_CAPTION, int(fs * w / has))


func _mid(at: Vector2, s: String, f: Font, fs: int, col: Color) -> void:
	draw_string(f, at + Vector2(-_text_w(s, f, fs) / 2.0, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _button(r: Rect2, s: String, face: Color, ink: Color, sink: float, small := "") -> void:
	Paper.sheet(get_canvas_item(), Rect2(r.position + Vector2(sink, sink), r.size), face, P.INK, Color(P.INK, 0.9), Vector2(7, 8) - Vector2(sink, sink), 4.0)
	var c := r.get_center() + Vector2(sink, sink)
	_mid(c - Vector2(0, 14.0 if small != "" else 0.0), s, P.display(), 48, ink)
	if small != "":
		_mid(c + Vector2(0, 32), small, P.font(), P.FS_CAPTION, ink)


func _draw_cough_button() -> void:
	var r := _cough_rect()
	if wet and phase == "ask":
		Paper.slab(get_canvas_item(), r, Color(P.INK, 0.62))
		_mid(r.get_center(), "喝着水呢", P.font(), P.FS_BODY, Color(P.PAPER_HI, 0.8))
		return
	_button(r, "咳一声", P.PAPER_HI, P.INK, _sink("cough"))


## 谁咳了几声：「咳」字一个挨一个蹦出来，数得清
func _draw_coughs() -> void:
	for r: String in ["qing", "mei"]:
		var k := _t - float(_cough[r][1])
		var many := int(_cough[r][0])
		if many <= 0 or k > COUGH_FADE:
			continue
		var fade := 1.0 - smoothstep(COUGH_FADE - 0.5, COUGH_FADE, k)
		var left := r == my_role if phase == "ask" else r == "qing"   # 站左边的往左边蹦，站右边的往右边蹦，别盖住脸
		var step := 74.0
		var at := _head(r) + Vector2(-124.0 if left else 124.0, -34.0)
		var x := at.x - step * (many - 1) if left else at.x
		x = clampf(x, 70.0, size.x - 70.0 - step * (many - 1))
		at.y = maxf(at.y, 216.0)
		for i in many:
			var pop := 1.0 + (0.7 * pow(1.0 - clampf(k / 0.18, 0.0, 1.0), 2.0) if i == many - 1 else 0.0)
			var c := Vector2(x + i * step, at.y - 10.0 * float(i % 2))
			draw_circle(c, 35.0 * pop, Color(P.PAPER_HI, fade), true, -1.0, true)
			draw_arc(c, 35.0 * pop, 0.0, TAU, 30, Color(P.role_color(r), fade), 5.0, true)
			_mid(c, "咳", P.serif(), int(42 * pop), Color(P.role_color(r), fade))


func _head(r: String) -> Vector2:
	if back != null:
		return back.on_screen((back as Room).head_at(r))
	return size * (Vector2(0.36 if r == "qing" else 0.62, 0.36) if phase != "ask" else (Vector2(0.28, 0.34) if r == my_role else Vector2(0.50, 0.32)))


## 大人说的话：从右边那个人嘴里出来
func _draw_line() -> void:
	if _line.is_empty():
		return
	var k := _t - float(_line[1])
	if k < 0.0 or k > LINE_SECS:
		return
	var s := str(_line[0])
	var f := P.serif()
	var fs := _fit(s, f, 50, size.x * 0.52)
	var w := _text_w(s, f, fs) + 84.0
	var born := ease(clampf(k / 0.2, 0.0, 1.0), 0.3)
	var side := Kit.safe_sides(self)
	var mouth := back.on_screen((back as Room).head_at("asker")) if back != null else size * Vector2(0.72, 0.36)
	var at := Vector2(clampf(mouth.x - w * 0.36, 60.0 + side.x, size.x - side.y - 60.0 - w), clampf(mouth.y - 250.0, 176.0, size.y * 0.40) + 16.0 * (1.0 - born))
	var r := Rect2(at, Vector2(w, 104.0))
	var tip := Vector2(clampf(mouth.x + 10.0, r.position.x + 80.0, r.end.x - 60.0), r.end.y - 6.0)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-26, 0), tip + Vector2(26, 0), tip + Vector2(14, 44)]), Color(P.INK, born))
	Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, Color(P.INK, 0.0), Vector2.ZERO, 4.0)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-20, -2), tip + Vector2(20, -2), tip + Vector2(11, 34)]), P.PAPER_HI)
	draw_string(f, Vector2(r.position.x + 42.0, r.get_center().y + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.INK)


# ---- 对词儿 ----

func _draw_huddle() -> void:
	var ta := who(other())
	var r := _note_rect()
	var born := ease(clampf(_phase_t / 0.4, 0.0, 1.0), 0.3)
	var off := Vector2(0, (1.0 - born) * 340.0)
	draw_set_transform(off)
	Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.role_color(my_role), Vector2(8, 9), 4.0)
	Kit.text(self, r.position + Vector2(36, 50), hear, P.FS_LABEL, P.INK_MID)
	var fs := _fit(heard, P.serif(), 66, r.size.x - 72.0)
	draw_string(P.serif(), r.position + Vector2(36, 128), heard, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.INK)
	if plan.is_empty():
		Kit.text(self, Vector2(r.position.x + 36, r.end.y - 22.0), "这道只有你听见了", P.FS_LABEL, P.role_color(my_role))
	else:
		for i in plan.size():
			var pr := _plan_rect(i)
			var on := told == i
			var sink := _sink("plan%d" % i)
			Paper.sheet(get_canvas_item(), Rect2(pr.position + Vector2(sink, sink), pr.size), P.role_color(my_role) if on else P.PAPER, P.INK, Color(0, 0, 0, 0), Vector2.ZERO, 3.0)
			var s := str(plan[i])
			_mid(pr.get_center() + Vector2(sink, sink), s, P.font(), _fit(s, P.font(), P.FS_BODY, pr.size.x - 28.0), P.PAPER_HI if on else P.INK)
	draw_set_transform(Vector2.ZERO)
	_draw_cough_button()
	var gr := _go_rect()
	if went[my_role]:
		Paper.slab(get_canvas_item(), gr, Color(P.INK, 0.72))
		_mid(gr.get_center(), "等%s" % ta, P.display(), 40, P.PAPER_HI)
	else:
		_button(gr, "走吧", P.role_color(my_role), P.PAPER_HI, _sink("go"), "%s说走吧" % ta if went[other()] else "")
	if not says.is_empty():
		_draw_pal_says()
	if found != "":
		_draw_found()
	var tip := ""
	if not plan.is_empty():
		tip = "跟%s说好，这道怎么答" % ta if told < 0 else "说好了。还有一道，谁也没听见"
	else:
		tip = "%s听见的是另一道。还有一道，谁也没听见" % ta
	if again:
		tip = "还有一道写在旧纸条上，念给%s听" % ta if found != "" else "%s捡着一张旧纸条，问问上头写的什么" % ta
	_banner(tip, P.INK, 0.075, P.FS_BODY)
	_draw_coughs()


## 门缝里塞着的旧纸条：折过，黄了，摆在自己这一头的墙边上
func _draw_found() -> void:
	var f := P.hand()
	var fs := _fit(found, f, 50, 500.0)
	var w := maxf(_text_w(found, f, fs), 250.0) + 76.0
	var side := Kit.safe_sides(self)
	var k := ease(clampf((_phase_t - 0.5) / 0.4, 0.0, 1.0), 0.3)
	var at := Vector2(side.x + 56.0 if my_role == "qing" else size.x - side.y - 56.0 - w, size.y * 0.20 - 40.0 * (1.0 - k))
	draw_set_transform(at, -0.035 if my_role == "qing" else 0.035)
	Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, Vector2(w, 168)), Color(P.PAPER_DARK.lerp(P.LAMP, 0.18), k), Color(P.INK, k), Color(P.INK, 0.25 * k), Vector2(6, 8), 3.0)
	for x: float in [w * 0.34, w * 0.67]:   # 折过的印
		draw_line(Vector2(x, 6), Vector2(x, 162), Color(P.INK, 0.12 * k), 3.0)
	draw_string(P.font(), Vector2(38, 52), "门缝里的旧纸条", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, Color(P.INK_MID, k))
	draw_string(f, Vector2(38, 122), found, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.INK, k))
	draw_set_transform(Vector2.ZERO)


## 对面是电脑：它听见的那道，它说怎么答
func _draw_pal_says() -> void:
	var k := clampf((_t - _says_t) / 0.25, 0.0, 1.0)
	var c := P.role_color(other())
	var f := P.font()
	var a := "我听见的是：%s" % str(says.get("q", ""))
	var b := "咱就说：%s" % str(says.get("slip", ""))
	var w := maxf(_text_w(a, f, P.FS_LABEL), _text_w(b, P.serif(), 44)) + 72.0
	var side := Kit.safe_sides(self)
	var hd := _head(other())
	var x := clampf(hd.x + 70.0 if other() == "mei" else hd.x - w - 70.0, side.x + 48.0, size.x - side.y - 48.0 - w)
	var r := Rect2(Vector2(x, clampf(hd.y - 170.0, 150.0, size.y * 0.5) + 14.0 * (1.0 - k)), Vector2(w, 148.0))
	Paper.sheet(get_canvas_item(), r, P.PAPER_HI, c, Color(0, 0, 0, 0), Vector2.ZERO, 4.0)
	draw_string(f, r.position + Vector2(36, 52), a, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_MID)
	draw_string(P.serif(), r.position + Vector2(36, 114), b, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, c)


# ---- 分开问 ----

## 顶上那张纸：第几问、问的什么
func _draw_question(s: String, k: float) -> void:
	var f := P.serif()
	var fs := _fit(s, f, 68, size.x - 520.0)
	var w := _text_w(s, f, fs) + 216.0
	var y := lerpf(-150.0, 40.0, ease(clampf(k / 0.32, 0.0, 1.0), 0.3))
	var r := Rect2(Vector2((size.x - w) / 2.0, y), Vector2(w, 118.0))
	Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.OVERLAP, Vector2(8, 9), 4.0)
	Paper.slab(get_canvas_item(), Rect2(r.position + Vector2(24, 26), Vector2(110, 66)), P.OVERLAP)
	_mid(r.position + Vector2(79, 59), "%d / %d" % [n + 1, all], P.display(), 38, P.PAPER_HI)
	draw_string(f, Vector2(r.position.x + 168.0, r.get_center().y + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.INK)


func _draw_ask() -> void:
	_draw_question(ask, _ask_t)
	_draw_window_tag()
	_draw_cough_button()
	var gone := _t - _pick_t
	for i in slips.size():
		var born := ease(clampf((_ask_t - 0.12 - i * 0.07) / 0.3, 0.0, 1.0), 0.3)
		var r := _slip_rect(i)
		var on := mine == i
		var off := Vector2(0, (1.0 - born) * 280.0)
		var tilt: float = [-0.022, 0.008, 0.026][i % 3]
		if mine >= 0 and not on:
			off.y += ease(clampf(gone / 0.35, 0.0, 1.0), 2.2) * 300.0
		elif on:
			off.y -= 26.0 * ease(clampf(gone / 0.2, 0.0, 1.0), 0.3)
			tilt = 0.0
		draw_set_transform(r.get_center() + off, tilt)
		var q := Rect2(-r.size / 2.0, r.size)
		Paper.sheet(get_canvas_item(), q, P.role_color(my_role) if on else P.PAPER_HI, P.INK, Color(P.INK, 0.9), Vector2(7, 8), 4.0)
		var s := str(slips[i])
		_mid(Vector2.ZERO, s, P.serif(), _fit(s, P.serif(), 56, r.size.x - 56.0), P.PAPER_HI if on else P.INK)
		draw_set_transform(Vector2.ZERO)
	_draw_coughs()
	_draw_line()


## 窗户上沿一个小签：隔壁那个人答了没有
func _draw_window_tag() -> void:
	var at := size * Vector2(0.5, 0.205)
	if back != null:
		var pr: Rect2 = Room.Room.PANE
		at = back.on_screen(Vector3(pr.get_center().x, pr.end.y - 0.02, Room.Room.ZB))
		at.y = maxf(at.y, 184.0)
	var ok: bool = done[other()]
	var s := "%s答完了" % who(other()) if ok else "%s在隔壁" % who(other())
	var f := P.font()
	var w := _text_w(s, f, P.FS_LABEL) + 48.0
	var r := Rect2(at + Vector2(-w / 2.0, -4.0), Vector2(w, 52.0))
	Paper.slab(get_canvas_item(), r, P.role_color(other()) if ok else Color(P.INK, 0.7))
	_mid(r.get_center(), s, f, P.FS_LABEL, P.PAPER_HI)


# ---- 对口供 ----

func _draw_match() -> void:
	if n < qs.size():
		_draw_question(str(qs[n]), _phase_t)
	var row: Dictionary = _dict(rows[n]) if n < rows.size() else {}
	for r: String in ["qing", "mei"]:
		_draw_card(r, row)
	if row.has("same"):
		var k := _t - _both_t - 0.42
		_seal(Vector2(size.x / 2.0, _card_rect("qing").position.y - 58.0), "对上了" if row.same else "岔了", P.OVERLAP if row.same else P.MEI, k, 78)
	_draw_line()


func _draw_card(r: String, row: Dictionary) -> void:
	var cr := _card_rect(r)
	var says_: Dictionary = _dict(row.get("a"))
	var c := P.role_color(r)
	var born := ease(clampf(_phase_t / 0.35, 0.0, 1.0), 0.3)
	var u := clampf((_t - float(_flip_t[r])) / 0.28, 0.0, 1.0)
	var open := says_.has(r) and u > 0.5
	var sx := absf(cos(u * PI)) if says_.has(r) and u < 1.0 else 1.0
	var tilt := (-0.018 if r == "qing" else 0.018) * (1.0 if not row.has("same") else 0.4)
	draw_set_transform(cr.get_center() + Vector2(0, (1.0 - born) * 280.0), tilt, Vector2(maxf(0.03, sx), 1.0))
	var q := Rect2(-cr.size / 2.0, cr.size)
	Paper.sheet(get_canvas_item(), q, P.PAPER_HI if open else c, P.INK, Color(P.INK, 0.9), Vector2(7, 8), 4.0)
	if open:
		var s := str(says_[r])
		var old := str(_dict(row.get("then")).get(r, ""))
		Kit.text(self, q.position + Vector2(28, 44), who(r), P.FS_LABEL, c)
		_mid(Vector2(0, 14.0 if old == "" else 2.0), s, P.serif(), _fit(s, P.serif(), 60, cr.size.x - 72.0), P.INK)
		if old != "":
			_mid(Vector2(0, 62), "七岁那年说的：%s" % old, P.font(), _fit("七岁那年说的：%s" % old, P.font(), P.FS_LABEL, cr.size.x - 48.0), P.OVERLAP)
	else:
		_mid(Vector2(0, -18), "%s说的" % who(r), P.serif(), 52, P.PAPER_HI)
		if r == my_role:
			_mid(Vector2(0, 46), "点一下，翻开", P.font(), P.FS_LABEL, Color(P.PAPER_HI, 0.6 + 0.4 * sin(_t * 4.0)))
		else:
			_mid(Vector2(0, 46), "等%s翻" % who(r), P.font(), P.FS_LABEL, Color(P.PAPER_HI, 0.75))
	draw_set_transform(Vector2.ZERO)


func _draw_end() -> void:
	_seal(size * Vector2(0.5, 0.22), str(SEALS.get(how, "")), P.OVERLAP if how == "all" else P.MEI, _phase_t, 130)
	var side := Kit.safe_sides(self)
	var w := minf(1240.0, size.x - side.x - side.y - 160.0)
	var h := 40.0 + 68.0 * rows.size()
	var r := Rect2(Vector2((size.x - w) / 2.0, lerpf(size.y + 20.0, size.y - h - 48.0, ease(clampf((_phase_t - 0.3) / 0.35, 0.0, 1.0), 0.3))), Vector2(w, h))
	Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.OVERLAP, Vector2(8, 9), 4.0)
	draw_set_transform(r.position + Vector2(36, 20))
	var list: Array = []
	for i in rows.size():
		list.append({"q": qs[i] if i < qs.size() else "", "a": _dict(rows[i]).get("named", _dict(rows[i]).get("a", {})), "same": _dict(rows[i]).get("same", false)})
	_table(self, list, w - 72.0, 68.0)
	draw_set_transform(Vector2.ZERO)


## 三行口供并排：问的什么、两个人各说的什么、对没对上
static func _table(c: CanvasItem, list: Array, w: float, line: float) -> void:
	var f := P.font()
	for i in list.size():
		var row: Dictionary = list[i]
		var y := line * i + line * 0.5
		var cols: Array = [[str(row.q), 0.0, 0.40, P.INK_MID], [str(_dict(row.a).get("qing", "")), 0.42, 0.24, P.QING], [str(_dict(row.a).get("mei", "")), 0.68, 0.24, P.MEI]]
		for one: Array in cols:
			var fs := P.FS_BODY
			var has := f.get_string_size(one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if has > w * float(one[2]):
				fs = maxi(P.FS_CAPTION, int(fs * w * float(one[2]) / has))
			c.draw_string(f, Vector2(w * float(one[1]), y + fs * 0.36), one[0], HORIZONTAL_ALIGNMENT_LEFT, w * float(one[2]) + 8.0, fs, one[3])
		var at := Vector2(w - 26.0, y)
		if bool(row.get("same", false)):
			c.draw_arc(at, 17.0, 0.0, TAU, 28, P.OVERLAP, 5.0, true)
		else:
			c.draw_line(at + Vector2(-13, -13), at + Vector2(13, 13), P.MEI, 5.0, true)
			c.draw_line(at + Vector2(-13, 13), at + Vector2(13, -13), P.MEI, 5.0, true)
		if i > 0:
			c.draw_line(Vector2(0, line * i), Vector2(w, line * i), P.HAIR, 1.5)


## 结算卡上头：两份口供
static func result(box: Container, keep: Dictionary, _names: Dictionary) -> void:
	var list: Array = keep.get("rows", [])
	var old: Dictionary = {}
	for row: Dictionary in list:
		if row.get("then") is Dictionary:
			old = row.then
	var c := Control.new()
	c.custom_minimum_size = Vector2(1080, 60.0 * list.size() + (44.0 if not old.is_empty() else 0.0))
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		_table(c, list, 1080.0, 60.0)
		if not old.is_empty():
			Kit.text(c, Vector2(0, 60.0 * list.size() + 34.0), "七岁那年说的：%s，%s" % [old.get("qing", ""), old.get("mei", "")], P.FS_LABEL, P.OVERLAP))
	box.add_child(c)


# ---- 平的（机器扛不住 3D 的时候） ----

func _draw_flat() -> void:
	var skin: Dictionary = Room.Room.ROOMS.get(room, Room.Room.ROOMS.parlor)
	draw_rect(Rect2(Vector2.ZERO, size), Color(str(skin.wall)))
	draw_rect(Rect2(0, size.y * 0.58, size.x, size.y * 0.16), Color(str(skin.dado)))
	draw_rect(Rect2(0, size.y * 0.74, size.x, size.y * 0.26), Color(str(skin.floor)))
	if phase == "ask":
		var w := Rect2(size * Vector2(0.41, 0.20), size * Vector2(0.18, 0.38))
		draw_rect(w, Color(str(skin.next)))
		_blob(Vector2(w.get_center().x, w.end.y), P.role_color(other()).lerp(Color(str(skin.next)), 0.5), 0.8)
		draw_rect(w, Color(str(skin.wood)), false, 16.0)
		_blob(size * Vector2(0.28, 0.74), P.role_color(my_role), 1.0)
		_blob(size * Vector2(0.73, 0.74), P.INK_MID, 1.0)
	else:
		_blob(size * Vector2(0.38, 0.74), P.QING, 1.0)
		_blob(size * Vector2(0.58, 0.74), P.MEI, 1.0)
		if phase != "huddle":
			_blob(size * Vector2(0.80, 0.74), P.INK_MID, 1.0)


func _blob(at: Vector2, c: Color, k: float) -> void:
	draw_line(at, at + Vector2(0, -190.0 * k), c, 90.0 * k, true)
	draw_circle(at + Vector2(0, -262.0 * k), 62.0 * k, c.lightened(0.25), true, -1.0, true)
