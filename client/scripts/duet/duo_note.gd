extends "res://scripts/duet/duo_stage.gd"
## 双人戏「传纸条」（八岁，上课）：一个画，一个猜，画完换手；老师回头的时候手得停住。规则在 server/src/duo_note.ts。
## 画面从上到下：黑板和老师、前排的后脑勺、课桌。桌上当中是那张纸，左边是现在该干什么，右边八张小纸片。
## 纸是 1000 × 640 的格子；一个点四个字（x、y 各两位三十六进制），一笔存一串，头一个字母是谁画的。

const Sheet := preload("res://scripts/duet/note_sheet.gd")
const Room := preload("res://scripts/duet/note_class.gd")
const PAGE := Sheet.PAGE
const PAGE_W := 960.0
const PAGE_Y := 438.0
const SEND_EVERY := 0.08      ## 多久把攒下的点发一回
const STEP := 7.0             ## 走开这么远才记一个点
const CHUNK := 50             ## 一回最多发几个点（服务器一条收 60 个）
const TELL_AFTER := 12.0      ## 画了多久还没猜着，才摆「凑过去说」
const BOARD := Color("#20302E")
const CHALK := Color(0.93, 0.94, 0.9)
const DESK := Color("#D9C49B")
const DESK_DARK := Color("#B99C6B")
const LOOK_LINE := "谁在底下画呢？"

var phase := "pick"
var turn := 0
var by := "qing"              ## 这一张谁画
var picks: Array = []
var word := ""
var tiles: Array = []
var wrong: Array = []
var how := ""
var mark := -1                 ## 上一世演过：三个词里哪一个是上回头一张画的（只有画的人知道）
var look := 0                 ## 老师：0 背对着、1 粉笔停了、2 转过来了
var caught := ""              ## 叫老师看见的是谁

var _old: Array = []          ## 纸背面透出来的、上一世那张的印子
var _ink: Array = []          ## [{ r, pts: PackedVector2Array（纸上的格子） }]
var _pen := {"qing": -1, "mei": -1}
var _todo: Array = []         ## 对方的点先排着，匀着画出来：[{ r, p, n }]
var _nib := {"qing": Vector2(820, 560), "mei": Vector2(180, 560)}  ## 两支铅笔停在哪儿
var _last := Vector2(-99, -99)
var _out := ""                ## 攒着没发的点
var _fresh := false
var _since_send := 0.0
var _phase_t := 0.0
var _look_t := 9.0
var _look_k := 0.0            ## 老师转过来多少（0~1）
var _caught_t := -1.0
var _miss_t := -9.0
var _miss_i := -1
var _hover := -1
var _in := 1.0                ## 这张纸推过来多少
var _write := 0.0             ## 黑板上抄到哪儿了
var _shake := 0.0
var _mood := ""


# ----------------------------------------------------------------------
# 位置
# ----------------------------------------------------------------------

func _page() -> Rect2:
	var w := minf(PAGE_W, size.x - 920.0)
	var h := w * PAGE.y / PAGE.x
	var x := (size.x - w) / 2.0 - 40.0
	var slide := (1.0 - ease(_in, 0.25)) * (-1.0 if by == my_role else 1.0) * -900.0
	return Rect2(Vector2(x + slide, PAGE_Y), Vector2(w, h))


func _to_page(at: Vector2) -> Vector2:
	var r := _page()
	return (at - r.position) / r.size * PAGE


func _tile_rect(i: int) -> Rect2:
	var side := Kit.safe_sides(self).y
	var x := size.x - side - 40.0 - 2.0 * 196.0 - 16.0
	return Rect2(Vector2(x + (i % 2) * 212.0, 470.0 + (i / 2) * 116.0), Vector2(196, 96))


func _pick_rect(i: int) -> Rect2:
	var r := _page()
	var w := minf(280.0, (r.size.x - 120.0) / 3.0)
	return Rect2(Vector2(r.get_center().x + (i - 1) * (w + 26.0) - w / 2.0, r.position.y + 250.0), Vector2(w, 150))


func _left() -> float:
	return Kit.safe_sides(self).x + 40.0


func _tell_rect() -> Rect2:
	return Rect2(Vector2(_left(), 968.0), Vector2(330, 84))


func _mine() -> bool:
	return by == my_role


# ----------------------------------------------------------------------
# 背后的教室
# ----------------------------------------------------------------------

func _make_set() -> DuoSet:
	return Room.new(other(), season)


func _set_up() -> void:
	(back as Room).look_up(look)


## 旁边那个人这会儿什么样
func _mate_mood() -> String:
	if _caught_t >= 0.0:
		return "oops" if caught == other() else "hush"
	if look > 0:
		return "fake"
	if phase == "show" or _t - _miss_t < 1.6 and _mine() == false:
		return "glad"
	return "work" if by == other() else "peek"


# ----------------------------------------------------------------------
# 服务器来的
# ----------------------------------------------------------------------

func _full(f: Dictionary) -> void:
	var was := "%d%s" % [turn, phase]
	phase = str(f.get("phase", "pick"))
	turn = int(f.get("turn", 0))
	by = str(f.get("by", by))
	picks = f.get("picks", [])
	mark = int(f.get("mark", -1))
	_old = (f.get("old", []) as Array).map(func(x: Variant) -> Dictionary: return Sheet.line_of(str(x)))
	word = str(f.get("word", ""))
	tiles = f.get("tiles", [])
	wrong = (f.get("wrong", []) as Array).map(func(x): return int(x))
	how = str(f.get("how", ""))
	_set_look(int(f.get("look", 0)))
	if "%d%s" % [turn, phase] != was:
		_phase_t = 0.0
		_hover = -1
		if phase == "pick":
			_in = 0.0
			cue.emit("page", -3.0, 1.0)
	_ink = []
	_todo = []
	_pen = {"qing": -1, "mei": -1}
	for s in f.get("ink", []):
		_ink.append(Sheet.line_of(str(s)))
	if phase == "show":
		cue.emit("stamp" if how == "got" else "act_chat", -2.0, 1.0)
		buzz.emit(120)


func _msg(d: Dictionary) -> void:
	if d.has("ink"):
		var r := str(d.get("r", other()))
		var first := int(d.get("n", 0)) == 1
		for p in Sheet.decode(str(d.ink)):
			_todo.append({"r": r, "p": p, "n": first})
			first = false
	elif d.has("up"):
		_todo.append({"r": str(d.get("r", other())), "up": true})
	elif d.has("wrong"):
		var i := int(d.wrong)
		if not wrong.has(i):
			wrong.append(i)
		_miss_i = i
		_miss_t = _t
		cue.emit("miss", 0.0, 1.0)
		buzz.emit(50)
	elif d.has("caught"):
		caught = str(d.caught)
		_caught_t = 0.0
		look = int(d.get("look", 0))  # 规则上已经接着抄题了；人还瞪着，粉笔头落了地才转回去
		_lift()
		cue.emit("xingmu", 0.0, 1.0)
		buzz.emit(220)
	elif d.has("look"):
		_set_look(int(d.look))


func _set_look(v: int) -> void:
	if v == look:
		return
	look = v
	_look_t = 0.0
	if back != null:
		(back as Room).look_up(v)
	if v == 1:
		cue.emit("pass", -2.0, 0.8)
	elif v == 2:
		cue.emit("shake", -4.0, 0.9)
		buzz.emit(60)


# ----------------------------------------------------------------------
# 手指头
# ----------------------------------------------------------------------

func _press(at: Vector2) -> void:
	if phase == "pick":
		if _mine():
			for i in picks.size():
				if _pick_rect(i).grow(10.0).has_point(at):
					said.emit({"pick": i})
					cue.emit("tap", 0.0, 1.0)
					return
		return
	if phase != "draw":
		return
	if not _mine():
		for i in tiles.size():
			if _tile_rect(i).grow(6.0).has_point(at) and not wrong.has(i):
				said.emit({"guess": i})
				cue.emit("tap", 0.0, 1.1)
				return
	elif _phase_t > TELL_AFTER and _tell_rect().has_point(at):
		said.emit({"tell": 1})
		return
	if _page().has_point(at):
		_fresh = true
		_last = Vector2(-99, -99)
		_pen[my_role] = -1
		_dot(at)


func _drag(at: Vector2) -> void:
	if phase == "draw" and _fresh_or_down():
		_dot(at)


func _fresh_or_down() -> bool:
	return _fresh or int(_pen[my_role]) >= 0


func _release(_at: Vector2) -> void:
	if phase == "draw" and _fresh_or_down():
		_flush()
		said.emit({"up": 1})
	_lift()


func _lift() -> void:
	_pen[my_role] = -1
	_fresh = false
	_out = ""


func _dot(at: Vector2) -> void:
	var p := _to_page(at)
	p = p.clamp(Vector2(6, 6), PAGE - Vector2(6, 6))
	if p.distance_to(_last) < STEP:
		return
	_last = p
	if int(_pen[my_role]) < 0:
		_ink.append({"r": my_role, "pts": PackedVector2Array()})
		_pen[my_role] = _ink.size() - 1
	var pts: PackedVector2Array = _ink[_pen[my_role]].pts
	pts.append(p)
	_ink[_pen[my_role]] = {"r": my_role, "pts": pts}
	_nib[my_role] = p
	_out += Sheet.encode(p)
	if _out.length() >= CHUNK * 4:
		_flush()


func _flush() -> void:
	if _out == "":
		return
	said.emit({"ink": _out, "n": 1 if _fresh else 0})
	_fresh = false
	_out = ""
	_since_send = 0.0


# ----------------------------------------------------------------------
# 每一帧
# ----------------------------------------------------------------------

func _scene_tick(delta: float) -> void:
	_phase_t += delta
	_look_t += delta
	_in = minf(1.0, _in + delta / 0.45)
	_look_k = move_toward(_look_k, 1.0 if look == 2 or _caught_t >= 0.0 else 0.0, delta * 7.0)
	_shake = maxf(0.0, _shake - delta * 2.4)
	if back != null and _mood != _mate_mood():
		_mood = _mate_mood()
		(back as Room).mood(_mood)
	if look == 0 and _caught_t < 0.0:
		_write += delta * 0.055
	if _caught_t >= 0.0:
		var was := _caught_t
		_caught_t += delta
		if was < 0.42 and _caught_t >= 0.42:
			_shake = 1.0
			if back != null:
				back.shake = 1.0
			cue.emit("act_knock", 2.0, 1.2)
		if was < 0.95 and _caught_t >= 0.95 and back != null:
			back.close_on = null  # 镜头退回来，看旁边那个憋着笑
		if _caught_t > 2.6:
			_caught_t = -1.0
			if back != null:
				(back as Room).look_up(look)
	_since_send += delta
	if _since_send >= SEND_EVERY:
		_flush()
		_since_send = 0.0
	# 对方的笔：排着的点匀着往外放，不一截一截地蹦
	var n := ceili(_todo.size() * minf(1.0, delta / 0.13))
	for k in n:
		_play(_todo.pop_front())
	_hover = -1
	var mouse := get_local_mouse_position()
	if not DisplayServer.is_touchscreen_available():
		for i in (picks.size() if phase == "pick" else tiles.size()):
			if (_pick_rect(i) if phase == "pick" else _tile_rect(i)).has_point(mouse):
				_hover = i


func _play(d: Dictionary) -> void:
	var r := str(d.r)
	if d.has("up"):
		_pen[r] = -1
		return
	if d.n or int(_pen[r]) < 0 or int(_pen[r]) >= _ink.size():
		_ink.append({"r": r, "pts": PackedVector2Array()})
		_pen[r] = _ink.size() - 1
	var pts: PackedVector2Array = _ink[_pen[r]].pts
	pts.append(d.p)
	_ink[_pen[r]] = {"r": r, "pts": pts}
	_nib[r] = d.p


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _scene_draw() -> void:
	var ci := get_canvas_item()
	var jolt := Vector2(sin(_t * 91.0), cos(_t * 77.0)) * 12.0 * _shake
	draw_set_transform(jolt)
	if back != null:
		_draw_page(ci)
		_draw_left()
		_draw_tiles()
		_draw_say(back.on_screen(back.who.teacher.position + Vector3(0.0, 1.95, 0.0)))
		_draw_chalk_shot()
		draw_set_transform(Vector2.ZERO)
		_draw_banner()
		return
	_draw_board()
	_draw_teacher(_teacher_at())
	_draw_heads()
	# 课桌
	draw_rect(Rect2(-40, 372, size.x + 80, size.y - 330), DESK)
	draw_rect(Rect2(-40, 372, size.x + 80, 12), DESK_DARK)
	for i in 9:
		var y := 430.0 + i * 76.0
		var pts := PackedVector2Array()
		for k in 13:
			pts.append(Vector2(-20.0 + k * (size.x + 40.0) / 12.0, y + sin(k * 1.7 + i * 2.3) * 7.0))
		draw_polyline(pts, Color(DESK_DARK, 0.35), 3.0, true)
	draw_line(Vector2(size.x / 2.0 - 40.0, 384), Vector2(size.x / 2.0 - 40.0, size.y), Color(DESK_DARK, 0.85), 5.0)  # 三八线
	_draw_page(ci)
	_draw_left()
	_draw_tiles()
	_draw_chalk_shot()
	draw_set_transform(Vector2.ZERO)
	_draw_banner()


func _draw_board() -> void:
	draw_rect(Rect2(-40, -40, size.x + 80, 420), P.PAPER_DARK)
	var r := Rect2(120, 26, size.x - 240, 288)
	draw_rect(r.grow(12.0), DESK_DARK)
	draw_rect(r, BOARD)
	# 抄的题：一行一行的粉笔道，抄满了擦掉重来
	var cols := int((r.size.x - 120.0) / 46.0)
	var total := cols * 4
	var upto := fposmod(_write * total * 0.22, float(total))
	for i in total:
		if i > upto:
			break
		var at := r.position + Vector2(60.0 + (i % cols) * 46.0, 44.0 + (i / cols) * 62.0)
		if (i * 7) % 11 == 3:
			continue
		var g := (i * 37) % 5
		var c := Color(CHALK, 0.62)
		if g == 0 or g == 3:
			draw_line(at + Vector2(0, 4), at + Vector2(26, 2), c, 3.5)
			draw_line(at + Vector2(13, -8), at + Vector2(12, 24), c, 3.5)
		if g == 1 or g == 3:
			draw_line(at + Vector2(2, 22), at + Vector2(26, 23), c, 3.5)
		if g == 2:
			draw_rect(Rect2(at + Vector2(2, -4), Vector2(22, 26)), c, false, 3.5)
			draw_line(at + Vector2(2, 9), at + Vector2(24, 9), c, 3.0)
		if g == 4:
			draw_line(at + Vector2(14, -6), at + Vector2(0, 24), c, 3.5)
			draw_line(at + Vector2(14, -2), at + Vector2(27, 24), c, 3.5)
	draw_rect(Rect2(r.position.x, r.end.y + 12, r.size.x, 12), DESK_DARK.darkened(0.25))


## 老师：背影抄题，粉笔停了脖子先动，再整个人转过来
func _draw_teacher(at: Vector2) -> void:
	var k := _look_k
	var coat := P.OVERLAP
	var skin := Color("#F0CFAE")
	var hair := P.INK
	var turn_x := 1.0 - 0.18 * sin(k * PI)
	draw_set_transform(at, 0.0, Vector2(turn_x, 1.0))
	# 身子
	var body := PackedVector2Array([Vector2(-92, 60), Vector2(-84, -58), Vector2(-46, -86), Vector2(46, -86), Vector2(84, -58), Vector2(92, 60)])
	Paper.fill(get_canvas_item(), body, coat)
	Paper.stroke(get_canvas_item(), body, P.INK, 4.0, false, 2.0)
	if k > 0.5:  # 正面：领子、扣子、抱着胳膊
		Paper.fill(get_canvas_item(), PackedVector2Array([Vector2(-26, -86), Vector2(0, -48), Vector2(26, -86)]), P.PAPER_HI)
		draw_line(Vector2(0, -48), Vector2(0, 50), P.INK, 3.0)
		var arm := PackedVector2Array([Vector2(-88, -30), Vector2(-60, 14), Vector2(40, 4), Vector2(64, -10)])
		draw_polyline(arm, P.INK, 40.0, true)
		draw_polyline(arm, coat.lightened(0.12), 32.0, true)
		draw_circle(Vector2(62, -10), 15, skin, true, -1.0, true)
	else:  # 背面：一只手在黑板上写
		var busy := sin(_t * 17.0) * 9.0 if look == 0 else 0.0
		var hand := Vector2(112, -168 + busy) if look == 0 else Vector2(118, -96)
		draw_polyline(PackedVector2Array([Vector2(66, -52), Vector2(122, -92), hand]), P.INK, 38.0, true)
		draw_polyline(PackedVector2Array([Vector2(66, -52), Vector2(122, -92), hand]), coat.lightened(0.12), 30.0, true)
		draw_circle(hand, 15, skin, true, -1.0, true)
		draw_line(hand, hand + Vector2(8, -20), CHALK, 7.0)
	# 头
	var nod := Vector2(6.0 if look == 1 else 0.0, -128 + (4.0 if look == 1 else 0.0))
	draw_circle(nod + Vector2(0, -46), 26, hair, true, -1.0, true)  # 发髻
	draw_circle(nod, 52, hair, true, -1.0, true)
	if k > 0.5:
		draw_circle(nod + Vector2(0, 8), 44, skin, true, -1.0, true)
		Paper.fill(get_canvas_item(), PackedVector2Array([nod + Vector2(-46, 2), nod + Vector2(-34, -34), nod + Vector2(8, -40), nod + Vector2(-12, -14)]), hair)
		Paper.fill(get_canvas_item(), PackedVector2Array([nod + Vector2(46, 2), nod + Vector2(34, -34), nod + Vector2(0, -40), nod + Vector2(12, -14)]), hair)
		for s in [-1.0, 1.0]:
			var e := nod + Vector2(19.0 * s, 8)
			draw_circle(e, 15, Color(P.PAPER_HI, 0.95), true, -1.0, true)
			draw_arc(e, 15, 0, TAU, 28, P.INK, 4.0, true)
			var dart := sin(_look_t * 5.0) * 6.0
			draw_circle(e + Vector2(dart, 2), 5, P.INK, true, -1.0, true)
			draw_line(e + Vector2(-13 * s, -25), e + Vector2(12 * s, -17), P.INK, 5.0)
		draw_line(nod + Vector2(-4, 8), nod + Vector2(4, 8), P.INK, 4.0)
		draw_line(nod + Vector2(-11, 35), nod + Vector2(11, 33), P.INK, 4.5)
	elif look == 1:  # 脖子先动：露出半边眼镜腿
		draw_circle(nod + Vector2(38, 10), 13, skin, true, -1.0, true)
		draw_line(nod + Vector2(30, 6), nod + Vector2(54, 4), P.INK, 4.0)
	draw_set_transform(Vector2.ZERO)
	if k > 0.5:  # 两道目光，来回扫
		var eye := at + Vector2(0, -118)
		var aim := size.x * 0.5 + sin(_look_t * 2.6) * size.x * 0.3
		var beam := PackedVector2Array([eye + Vector2(-20, 0), eye + Vector2(20, 0), Vector2(aim + 330, size.y), Vector2(aim - 330, size.y)])
		draw_colored_polygon(beam, Color(P.LAMP, 0.16 * k))
	_draw_say(at + Vector2(0, -128))


func _teacher_at() -> Vector2:
	return Vector2(size.x * 0.5 + 330.0 * sin(_write * 5.0), 330.0)


## 老师说的。at 是她的脸在屏幕上哪儿
func _draw_say(at: Vector2) -> void:
	if look == 1:  # 粉笔停了
		draw_string_outline(P.serif(), at + Vector2(96, -8), "……", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, 14, P.INK)
		draw_string(P.serif(), at + Vector2(96, -8), "……", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, CHALK)
	elif _look_k > 0.6 or (_caught_t >= 0.0 and _caught_t < 2.4):
		var say := LOOK_LINE if _caught_t < 0.0 else "%s！" % who(caught)
		var fw := P.display()
		var w := fw.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		if _caught_t >= 0.0 or _look_t > 0.35:
			var b := Rect2(Vector2(at.x + 110.0, maxf(at.y - 52.0, 16.0)), Vector2(w + 56.0, 74))
			Paper.sheet(get_canvas_item(), b, P.PAPER_HI, P.INK, P.SHADE)
			draw_string(fw, b.position + Vector2(28, 51), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, P.INK)


## 前排的后脑勺：平时晃着，老师一转过来全低下去
func _draw_heads() -> void:
	var n := int(size.x / 212.0)
	for i in n:
		var x := (i + 0.5) * size.x / n + sin(i * 4.1) * 22.0
		if absf(x - size.x * 0.5) < 60.0:
			x += 90.0
		var bob := sin(_t * (1.1 + 0.23 * (i % 4)) + i * 1.9) * 5.0
		var y := 352.0 + bob + 34.0 * _look_k + (10.0 if look == 1 else 0.0)
		var c := P.INK.lightened(0.05 * (i % 3))
		draw_circle(Vector2(x, y + 74), 74, [P.QING, P.PAPER_HI, P.MEI, P.INK_SOFT][(i * 7) % 4].darkened(0.12), true, -1.0, true)
		draw_circle(Vector2(x, y), 42, c, true, -1.0, true)
		if i % 3 == 1:  # 两条小辫
			draw_circle(Vector2(x - 46, y + 12), 14, c, true, -1.0, true)
			draw_circle(Vector2(x + 46, y + 12), 14, c, true, -1.0, true)
			draw_circle(Vector2(x - 36, y + 6), 6, P.MEI, true, -1.0, true)
			draw_circle(Vector2(x + 36, y + 6), 6, P.MEI, true, -1.0, true)


func _draw_page(ci: RID) -> void:
	var r := _page()
	Paper.sheet(ci, r, P.PAPER_HI, P.INK, Color(P.INK, 0.28), Vector2(10, 14), 3.5)
	var k := r.size.x / PAGE.x
	for i in range(1, 16):  # 作业本上撕下来的：横格，红边线
		var y := r.position.y + i * r.size.y / 16.0
		draw_line(Vector2(r.position.x + 5, y), Vector2(r.end.x - 5, y), Color(P.QING, 0.2), 2.0)
	draw_line(Vector2(r.position.x + 74 * k, r.position.y + 5), Vector2(r.position.x + 74 * k, r.end.y - 5), Color(P.MEI, 0.32), 2.5)
	_draw_old(r)
	Sheet.draw_ink(self, _ink, r)
	if phase == "draw":
		for role in [other(), my_role]:
			if role == my_role and not _mine() and int(_pen[role]) < 0 and not _down:
				continue
			_pencil(r.position + (_nib[role] as Vector2) * k, P.role_color(role), int(_pen[role]) >= 0)
	if phase == "pick":
		_draw_picks(r)
	elif phase == "show":
		var got_it := how == "got"
		_seal(r.position + Vector2(r.size.x * 0.5, r.size.y - 74.0), word, P.role_color(by), _phase_t - 0.1, 88, -0.05)
		_seal(r.position + Vector2(r.size.x - 116.0, 86.0), "猜着了" if got_it else "说漏了", P.OVERLAP if got_it else P.INK_MID, _phase_t - 0.45, 54, 0.12)


## 纸背面透出来的印子：淡，比笔道粗，画的时候一呼一吸地显一显
func _draw_old(r: Rect2) -> void:
	if _old.is_empty():
		return
	var a := 0.20 + 0.05 * sin(_t * 1.7) if phase == "draw" else 0.28
	Sheet.draw_ghost(self, _old, r, Color(P.OVERLAP, a * clampf(_phase_t / 0.8, 0.0, 1.0)))


func _pencil(tip: Vector2, color: Color, on: bool) -> void:
	var lift := Vector2.ZERO if on else Vector2(10.0 + sin(_t * 2.1) * 4.0, -16.0 + cos(_t * 1.7) * 5.0)
	var jig := sin(_t * 40.0) * 0.05 if on else 0.0
	draw_set_transform(tip + lift, 0.62 + jig)
	var ci := get_canvas_item()
	Paper.fill(ci, PackedVector2Array([Vector2(0, 0), Vector2(-15, -40), Vector2(15, -40)]), Color("#F0D3A5"))
	Paper.fill(ci, PackedVector2Array([Vector2(0, 0), Vector2(-5.5, -14), Vector2(5.5, -14)]), color)
	Paper.fill(ci, PackedVector2Array([Vector2(-15, -40), Vector2(15, -40), Vector2(15, -208), Vector2(-15, -208)]), color)
	draw_line(Vector2(-4, -42), Vector2(-4, -206), Color(P.PAPER_HI, 0.35), 5.0)
	draw_rect(Rect2(-15, -224, 30, 18), P.PAPER_DARK)
	Paper.fill(ci, PackedVector2Array([Vector2(-15, -224), Vector2(15, -224), Vector2(12, -246), Vector2(-12, -246)]), Color("#F3A6A0"))
	Paper.stroke(ci, PackedVector2Array([Vector2(0, 0), Vector2(-15, -40), Vector2(-15, -224), Vector2(-12, -246), Vector2(12, -246), Vector2(15, -224), Vector2(15, -40)]), P.INK, 3.0, true, 4.0)
	draw_set_transform(Vector2.ZERO)


func _draw_picks(r: Rect2) -> void:
	if not _mine():
		var s := "%s在想画什么" % who(by) + ".".repeat(1 + int(_t * 2.0) % 3)
		var f := P.font()
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H).x
		draw_string(f, Vector2(r.get_center().x - w / 2.0, r.get_center().y + 10.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H, P.INK_MID)
		return
	var f2 := P.font()
	var ask := "挑一个，画给%s猜" % who(other())
	var w2 := f2.get_string_size(ask, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H).x
	draw_string(f2, Vector2(r.get_center().x - w2 / 2.0, r.position.y + 170.0), ask, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H, P.INK_MID)
	for i in picks.size():
		var pr := _pick_rect(i)
		var on := i == _hover
		pr.position.y += sin(_t * 1.6 + i * 1.3) * 5.0 - (8.0 if on else 0.0)
		_slip(pr, str(picks[i]), 52, P.role_color(my_role) if on else P.PAPER_HI, P.PAPER_HI if on else P.INK, P.role_color(my_role))
		if i == mark:
			var s := "上辈子画的这个"
			var w3 := f2.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
			draw_string(f2, Vector2(pr.get_center().x - w3 / 2.0, pr.end.y + 48.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.OVERLAP)


## 一张小纸片，字居中；放不下就缩一档
func _slip(r: Rect2, s: String, fs: int, face: Color, ink: Color, under: Color) -> void:
	Paper.sheet(get_canvas_item(), r, face, P.INK, under, Vector2(6, 7), 3.2)
	var f := P.serif() if fs >= P.FS_TITLE else P.display()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	while w > r.size.x - 24.0 and fs > P.FS_CAPTION:
		fs -= 2
		w = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(r.get_center().x - w / 2.0, r.get_center().y + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## 左边：现在谁画、画的是什么（只有画的人看得见）
func _draw_left() -> void:
	if not got:
		return
	var x := _left()
	var c := P.role_color(by)
	var wide := 330.0
	var card := Rect2(Vector2(x, 706), Vector2(wide, 236))
	if phase == "pick":
		card.size.y = 150.0
	Paper.sheet(get_canvas_item(), card, P.PAPER_HI, P.INK, c, Vector2(7, 8), 3.4)
	var f := P.display()
	draw_string(f, card.position + Vector2(28, 60), "第%s张" % ["一", "二"][clampi(turn, 0, 1)], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_SOFT)
	draw_string(f, card.position + Vector2(28, 114), "你画" if _mine() else "%s画，你猜" % who(by), HORIZONTAL_ALIGNMENT_LEFT, wide - 50.0, P.FS_H, c)
	if phase == "pick":
		return
	if word != "":
		var sf := P.serif()
		var fs := 76
		while sf.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > wide - 56.0:
			fs -= 4
		draw_string(sf, card.position + Vector2(28, 212), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.INK)
	else:
		draw_multiline_string(P.font(), card.position + Vector2(28, 164), "看着像什么，点右边。\n你也能往纸上添两笔。", HORIZONTAL_ALIGNMENT_LEFT, wide - 50.0, P.FS_LABEL, -1, P.INK_MID)
	# 老师一停笔：手先停住
	if look > 0:
		var warn := _tell_rect()
		Paper.slab(get_canvas_item(), warn, P.INK)
		draw_string(f, warn.position + Vector2(30, 60), "粉笔停了" if look == 1 else "手别动！", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, P.LAMP)
	elif _mine() and phase == "draw" and _phase_t > TELL_AFTER:
		_slip(_tell_rect(), "凑过去告诉 TA", P.FS_BODY, P.PAPER_HI, P.INK_MID, P.SHADE)


func _draw_tiles() -> void:
	if phase == "pick" or tiles.is_empty():
		return
	var f := P.display()
	var ask := "%s在猜是哪个" % who(other()) if _mine() else "这画的是……"
	var tag := Rect2(_tile_rect(0).position + Vector2(0, -72), Vector2(minf(408.0, f.get_string_size(ask, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x + 44.0), 54))
	Paper.slab(get_canvas_item(), tag, P.role_color(other() if _mine() else my_role))
	draw_string(f, tag.position + Vector2(22, 37), ask, HORIZONTAL_ALIGNMENT_LEFT, 370, P.FS_LABEL, P.PAPER_HI)
	for i in tiles.size():
		var r := _tile_rect(i)
		var gone := wrong.has(i)
		var just := _t - _miss_t if i == _miss_i else 9.0
		if just < 0.4:
			r.position.x += sin(just * 60.0) * 10.0 * (1.0 - just / 0.4)
		var right: bool = word != "" and str(tiles[i]) == word
		var on: bool = i == _hover and not _mine() and phase == "draw" and not gone
		var face := P.PAPER_HI
		var ink := P.INK
		var under := P.SHADE
		if gone:
			face = P.PAPER_DARK
			ink = P.INK_SOFT
		elif on or (right and phase == "show"):
			face = P.role_color(my_role) if on else P.role_color(by)
			ink = P.PAPER_HI
		elif right:
			under = P.role_color(by)
		_slip(r, str(tiles[i]), P.FS_H, face, ink, under)
		if gone:
			draw_line(r.position + Vector2(14, r.size.y * 0.62), r.end - Vector2(14, r.size.y * 0.62), P.role_color(other() if _mine() else my_role), 6.0, true)
	if _t - _miss_t < 1.5 and _miss_i >= 0:  # 猜的是什么，两边都看得见
		var s := "%s？不是。" % str(tiles[_miss_i])
		_seal(_page().get_center() + Vector2(0, -40), s, P.INK_MID, _t - _miss_t, 60, 0.05)


## 粉笔头：从老师手里飞过来，砸在那支笔上
func _draw_chalk_shot() -> void:
	if _caught_t < 0.0:
		return
	var r := _page()
	var to := r.position + (_nib.get(caught, PAGE / 2.0) as Vector2) * r.size.x / PAGE.x
	var from: Vector2 = back.on_screen(back.who.teacher.position + Vector3(0.25, 1.5, 0.0)) if back != null else _teacher_at() + Vector2(60, -140)
	if _caught_t < 0.42:
		var k := _caught_t / 0.42
		var p := from.lerp(to, k) + Vector2(0, -160.0 * sin(k * PI))
		draw_set_transform(p, _caught_t * 30.0)
		draw_rect(Rect2(-13, -6, 26, 12), CHALK)
		draw_rect(Rect2(-13, -6, 26, 12), P.INK, false, 2.5)
		draw_set_transform(Vector2.ZERO)
	elif _caught_t < 1.5:
		var k2 := (_caught_t - 0.42) / 1.08
		for i in 12:
			var a := i * TAU / 12.0 + 0.2
			var d := 30.0 + 120.0 * ease(k2, 0.3) * (0.7 + 0.3 * sin(i * 5.0))
			draw_circle(to + Vector2.from_angle(a) * d, 12.0 * (1.0 - k2), Color(CHALK, 1.0 - k2), true, -1.0, true)
			draw_arc(to + Vector2.from_angle(a) * d, 12.0 * (1.0 - k2), 0, TAU, 16, Color(P.INK, 0.5 * (1.0 - k2)), 2.0, true)


func _draw_banner() -> void:
	if ending == "caught" and over_t < 9.0:
		_seal(size / 2.0, "没收！", P.MEI, over_t, 150)
	elif phase == "show" and turn == 0 and _phase_t > 2.0:
		_banner("换%s画" % ("你" if other() == by else who(other())), P.role_color("mei" if by == "qing" else "qing"), 0.35)


# ----------------------------------------------------------------------
# 结算卡：两张纸条并排钉着
# ----------------------------------------------------------------------

static func result(box: Container, keep: Dictionary, names: Dictionary, mark: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	for s in keep.get("sheets", []):
		row.add_child(Sheet.new(s, str(names.get(str(s.by), "TA")) + str(mark.get(str(s.by), "")), int(keep.get("caught", 0)) > 0))
