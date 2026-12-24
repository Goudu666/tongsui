extends "res://scripts/duet/duo_stage.gd"
## 双人戏「认座位」（十六七岁，考试前一晚停了电）：一个打手电，一个拿着准考证往里走，找着了换过来。规则在 server/src/duo_torch.ts。
## 打手电的：手指头按着就是光照哪儿，底下桌角的号只有自己看得清；点一下桌子就念出来。还能往对方脸上晃。
## 找座位的：准考证只有自己看得见，听够两个号就算得出在哪儿，点一张桌子就往那儿走；没照着的地方得摸黑。

const Room := preload("res://scripts/duet/torch_class.gd")

const N := 12
const COLS := 4
const LIT := 0.75              ## 离光心这么近算照着（和服务器一样）
const SEND_EVERY := 0.09
const TAP := 0.30              ## 按下去这么快就抬起来，算点了一下
const SAY := 1.7               ## 喊出来的那句挂多久
const CARD := Vector2(470, 172)
const CUTS := 2                ## 头几回晃脸切过去看，往后不切了（别拦着人走路）
const NIGHT := Color("#14132A")
const EYES := Color("#B9F58C")
const BEAM := Color("#FFE9B0")
const SEALS := {"guide": "跟着猫走", "read": "坐下试了试", "bump": "哐当", "cat": "喵——", "dazzle": "别晃了！"}

var phase := "find"
var turn := 0
var holder := "qing"
var beam := Vector2(1.5, -0.6)
var on := false
var at := -1
var to := -1
var nos := {}                  ## 桌子 -> 号（打手电的有全份，找座位的只有念过、走到过的）
var said_nos: Array = []       ## 念出来过、走到过的桌子
var card := ""                 ## 准考证上的号

var _arrive := 0.0
var _go_secs := 1.0
var _since := 0.0
var _unsent := false
var _down_t := 0.0
var _down_at := -1
var _face_t := -9.0
var _faces := 0
var _cat_t := -9.0
var _cat_i := -1
var _cat_to := -1              ## 上一世来过的：猫不跑，领着去的那张桌子
var _bump_t := -9.0
var _bump := false
var _phase_t := 0.0
var _say := {}                 ## 谁 -> [哪句, 什么时候说的]
var _read_n := 0
var _read_t := {}


func _make_set() -> DuoSet:
	return Room.new(my_role, other(), season)


func _set_up() -> void:
	var w := back as Room
	w.place("me" if _mine() else "ta")
	w.beam = beam
	w.on = on
	w.put(at)
	if _cat_to >= 0:
		w.cat_at(_cat_to)
	if phase == "sit":
		w.sit(at)


## 这会儿是不是我打手电
func _mine() -> bool:
	return holder == my_role


func _walker() -> String:
	return "mei" if holder == "qing" else "qing"


func _lit(i: int) -> bool:
	return on and beam.distance_to(Vector2(i % COLS, i / COLS)) < LIT


# ----------------------------------------------------------------------
# 服务器来的
# ----------------------------------------------------------------------

func _full(f: Dictionary) -> void:
	var was := [phase, turn]
	phase = str(f.get("phase", "find"))
	turn = int(f.get("turn", 0))
	holder = str(f.get("holder", lead))
	_set_beam(f.get("beam"), f.get("on", false))
	at = int(f.get("at", -1))
	to = int(f.get("to", -1))
	nos = {}
	var got_nos := _dict(f.get("nos"))
	for k: String in got_nos:
		nos[int(k)] = str(got_nos[k])
	said_nos = (f.get("said", []) as Array).map(func(x: Variant) -> int: return int(x))
	card = str(f.get("card", ""))
	_cat_to = int(f.get("cat", -1)) if again else -1
	if back != null and again and phase == "find":
		(back as Room).cat_at(_cat_to)
	_arrive = float(f.get("left", 0.0))
	if was != [phase, turn]:
		_phase_t = 0.0
		if phase == "sit":
			cue.emit("stamp", -3.0, 1.0)
			buzz.emit(120)
		else:
			_say.clear()
			_read_n = 0
			cue.emit("pass", -2.0, 1.0)
	if back == null:
		return
	var w := back as Room
	if phase == "sit":
		w.sit(at)
	elif was != [phase, turn] or w.holder != ("me" if _mine() else "ta"):
		_set_up()
	if to >= 0 and _arrive > 0.0:
		w.go(to, _arrive, false, at)


func _set_beam(b: Variant, p_on: Variant) -> void:
	if b is Array and b.size() == 2:
		beam = Vector2(float(b[0]), float(b[1])) / 100.0
	if p_on is bool:
		if on != p_on:
			cue.emit("tap", -8.0, 1.8)
		on = p_on
	if back != null:
		(back as Room).beam = beam
		(back as Room).on = on


func _msg(d: Dictionary) -> void:
	if d.has("beam") or d.has("on"):
		_set_beam(d.get("beam"), d.get("on"))
	elif d.has("read"):
		var i := int(d.read)
		_hear(i, str(d.no))
		_say[holder] = [str(d.no) + "！", _t]
		_read_n += 1
		cue.emit("act_chat", -3.0, 1.1)
	elif d.has("face"):
		_faces += 1
		_face_t = _t
		_say[_walker()] = [["晃眼睛！", "别晃！", "哎呀你！", "还晃！"][mini(_faces - 1, 3)], _t]
		cue.emit("shake", -4.0, 1.7)
		if not _mine():
			buzz.emit(120)
		if back != null:
			(back as Room).flash(_faces <= CUTS)
	elif d.has("go"):
		to = int(d.go)
		_go_secs = float(d.secs)
		_arrive = _go_secs
		_bump = bool(d.bump)
		if _bump:
			_bump_t = _t + maxf(0.0, _go_secs - 1.3) * 0.5
		cue.emit("tap", -6.0, 0.7)
		if back != null:
			(back as Room).go(to, _go_secs, _bump, at)
	elif d.has("at"):
		at = int(d.at)
		to = -1
		_hear(at, str(d.no))
		_say[_walker()] = ["%s，不是这张" % str(d.no), _t]
		cue.emit("miss", -4.0, 1.0)
	elif d.has("to"):   # 认得他们：看了一眼，跳到该坐的那张桌子上去了
		_cat_i = int(d.cat)
		_cat_to = int(d.to)
		_cat_t = _t
		_say[holder] = ["是你呀", _t]
		_say[_walker()] = ["又是它！", _t]
		cue.emit("act_chat", 0.0, 1.6)
		buzz.emit(60)
		if back != null:
			(back as Room).cat(_cat_i, _cat_to)
	elif d.has("cat"):
		_cat_i = int(d.cat)
		_cat_t = _t
		_say["qing"] = ["啊！！", _t]
		_say["mei"] = ["妈呀！！", _t]
		cue.emit("shake", 2.0, 1.3)
		buzz.emit(300)
		if back != null:
			(back as Room).cat(_cat_i)


func _hear(i: int, no: String) -> void:
	nos[i] = no
	_read_t[i] = _t
	if not said_nos.has(i):
		said_nos.append(i)


# ----------------------------------------------------------------------
# 手指头
# ----------------------------------------------------------------------

func _busy() -> bool:   # 切过去看脸的那一下，桌子不在画面里
	return phase != "find" or back != null and (back as Room).on_face > 0.0 and _faces <= CUTS


func _face_btn() -> Rect2:
	var side := Kit.safe_sides(self)
	return Rect2(size.x - side.y - 400.0, size.y - 220.0, 340, 150)


## 桌子在屏幕上哪儿（桌面当中）
func desk_at(i: int) -> Vector2:
	if back != null:
		return back.on_screen(Room.desk(i))
	return Vector2(size.x * (0.17 + 0.22 * (i % COLS)), size.y * (0.74 - 0.19 * (i / COLS)))


## 点在哪张桌子上（离得最近的那张，太远不算）
func _desk_under(p: Vector2) -> int:
	var best := -1
	var far := 1.0
	for i in N:
		var d := p - desk_at(i)
		var k := Vector2(d.x / 190.0, d.y / 80.0).length()
		if k < far:
			far = k
			best = i
	return best


func _beam_under(p: Vector2) -> Vector2:
	if back != null:
		return (back as Room).beam_from(p)
	return Vector2((p.x / size.x - 0.17) / 0.22, (0.74 - p.y / size.y) / 0.19).clamp(Vector2(-0.8, -1.2), Vector2(3.8, 3.0))


func _press(p: Vector2) -> void:
	if _busy():
		return
	if not _mine():
		var i := _desk_under(p)
		if i >= 0 and to < 0 and i != at:
			said.emit({"go": i})
		return
	if _face_btn().grow(20.0).has_point(p):
		if on and _t - _face_t > 1.7:
			said.emit({"face": 1})
		_down_at = -2
		return
	_down_t = _t
	_down_at = _desk_under(p)
	_aim(_beam_under(p))


func _drag(p: Vector2) -> void:
	if _mine() and _down_at != -2 and not _busy():
		_aim(_beam_under(p))


## 点一下桌子：光过去，顺嘴念出来
func _release(p: Vector2) -> void:
	if not _mine() or _down_at == -2 or _busy():
		return
	var i := _desk_under(p)
	if _t - _down_t < TAP and i >= 0 and i == _down_at:
		_aim(Vector2(i % COLS, i / COLS))
		said.emit(_beam_body({"read": i}))
		_unsent = false


func _aim(b: Vector2) -> void:
	_set_beam([b.x * 100.0, b.y * 100.0], true)
	_unsent = true


func _beam_body(more := {}) -> Dictionary:
	var body := {"beam": [roundi(beam.x * 100.0), roundi(beam.y * 100.0)]}
	body.merge(more)
	return body


func _scene_tick(delta: float) -> void:
	_phase_t += delta
	_since += delta
	_arrive = maxf(0.0, _arrive - delta)
	if _bump and _t > _bump_t:
		_bump = false
		cue.emit("act_knock", 3.0, 0.6)
		buzz.emit(160)
	if _unsent and _since >= SEND_EVERY and _mine() and phase == "find":
		_since = 0.0
		_unsent = false
		said.emit(_beam_body())


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _scene_draw() -> void:
	if back == null:
		_draw_wait()
	elif (back as Room).blink > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, minf(1.0, (back as Room).blink * 1.6)))
	if not both_ready():
		return
	if phase == "find" and ending == "":
		if not _busy():
			_draw_tags()
			if _mine():
				_draw_face_btn()
		if not _mine():
			_draw_card(Vector2(size.x / 2.0, size.y - 128.0), 1.0)
	elif phase == "sit" and ending == "":
		_draw_card(Vector2(size.x / 2.0, size.y - 128.0), 1.0)
		if _phase_t > 0.35:
			_seal(Vector2(size.x / 2.0 + 330.0, size.y - 128.0), "是这张", P.MEI, _phase_t - 0.35, 72)
	if _cat_to >= 0 and phase == "find" and ending == "" and not _busy() and _t - _cat_t > 1.0:
		_draw_cat_mark()
	_draw_says()
	_draw_words()


## 猫蹲在哪张桌子上：黑地里两点绿光，一圈一圈的
func _draw_cat_mark() -> void:
	var c := desk_at(_cat_to) + Vector2(0, -64.0)
	var k := fmod(_t * 0.7, 1.0)
	draw_arc(c, 34.0 + 54.0 * k, 0.0, TAU, 48, Color(EYES, 0.8 * (1.0 - k)), 5.0, true)
	if back != null:
		return
	Paper.fill(get_canvas_item(), PackedVector2Array([c + Vector2(-30, 34), c + Vector2(-30, -14), c + Vector2(-22, -40), c + Vector2(-8, -22), c + Vector2(8, -22), c + Vector2(22, -40), c + Vector2(30, -14), c + Vector2(30, 34)]), P.INK)
	for x: float in [-12.0, 12.0]:
		draw_circle(c + Vector2(x, -4), 6.0, EYES, true, -1.0, true)


## 桌角的号。打手电的照着哪张就看得清哪张；找座位的只看得见有个号，看不清
func _draw_tags() -> void:
	var f := P.display()
	for i in N:
		var known := said_nos.has(i)
		var lit := _lit(i)
		if not known and not lit:
			continue
		var s: String = str(nos.get(i, "？")) if known or _mine() else "？"
		var fresh := clampf(1.0 - (_t - float(_read_t.get(i, -9.0))) / 0.35, 0.0, 1.0)
		var fs := int((46 if lit and _mine() else 38) * (1.0 + 0.35 * fresh))
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 36.0
		var r := Rect2(desk_at(i) - Vector2(w / 2.0, 34.0), Vector2(w, fs + 22.0))
		var paper: Color = P.PAPER_HI if lit else P.PAPER_HI.darkened(0.28)
		Paper.sheet(get_canvas_item(), r, paper, P.INK, P.role_color(holder) if known else Color(P.INK, 0.4), Vector2(4, 5), 3.0)
		draw_string(f, Vector2(r.position.x + 18.0, r.get_center().y + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.INK)
	if to >= 0 and _mine() == false:  # 往哪儿走
		var c := desk_at(to)
		draw_arc(c, 64.0, _t * 3.0, _t * 3.0 + TAU * 0.7, 40, P.role_color(my_role), 8.0, true)


## 准考证：只有找座位的看得见；坐下以后两个人一块儿看
func _draw_card(c: Vector2, _k: float) -> void:
	paint_card(self, c - CARD / 2.0, who(_walker()), card, P.role_color(_walker()))


static func paint_card(on_ctl: Control, at_px: Vector2, name_s: String, no: String, col: Color) -> void:
	Paper.sheet(on_ctl.get_canvas_item(), Rect2(at_px, CARD), P.PAPER_HI, P.INK, col, Vector2(7, 9), 4.0)
	on_ctl.draw_string(P.serif(), at_px + Vector2(30, 58), "准考证", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, col)
	Kit.text(on_ctl, at_px + Vector2(180, 54), name_s, P.FS_LABEL, P.INK_MID)
	on_ctl.draw_line(at_px + Vector2(30, 76), at_px + Vector2(CARD.x - 30, 76), Color(P.INK, 0.3), 3.0)
	on_ctl.draw_string(P.display(), at_px + Vector2(30, 148), "座位  " + no, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, P.INK)


## 结算卡上头：两张准考证并排夹着
static func result(box: Container, keep: Dictionary, p_names: Dictionary) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(CARD.x * 2.0 + 90.0, CARD.y + 40.0)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var no := _dict(keep.get("no"))
	c.draw.connect(func() -> void:
		var x := 10.0
		for r in ["qing", "mei"]:
			c.draw_set_transform(Vector2(x, 26.0 if r == "qing" else 14.0), 0.018 if r == "mei" else -0.018)
			paint_card(c, Vector2.ZERO, str(p_names.get(r, "")), str(no.get(r, "")), P.role_color(r))
			c.draw_set_transform(Vector2.ZERO)
			x += CARD.x + 60.0)
	box.add_child(c)


func _draw_face_btn() -> void:
	var r := _face_btn()
	var ready := on and _t - _face_t > 1.7
	Paper.sheet(get_canvas_item(), r, P.role_color(my_role) if ready else Color(P.INK, 0.7), P.PAPER_HI, Color(P.INK, 0.5), Vector2(6, 9) if ready else Vector2(2, 3), 4.0)
	var f := P.display()
	var s := "晃%s一下" % who(_walker())
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	draw_string(f, r.get_center() + Vector2(-tw / 2.0, 17.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(P.PAPER_HI, 1.0 if ready else 0.5))


func _head_at(r: String) -> Vector2:
	if back != null:
		var f: Node3D = (back as Room).who["me" if r == my_role else "ta"]
		return back.on_screen(f.global_position + Vector3(0.0, 1.95 if f.loop != "sit" else 1.55, 0.0))
	return Vector2(size.x * (0.5 if r == holder else 0.14), size.y * 0.2) if r == holder or at < 0 else desk_at(at) - Vector2(0, 90)


## 喊出来的话：贴在谁脑袋边上
func _draw_says() -> void:
	var f := P.serif()
	for r: String in _say:
		var k := _t - float(_say[r][1])
		if k > SAY or r == holder and phase == "find" and _busy():
			continue
		var s := str(_say[r][0])
		var fs := int(64 * (1.0 + 0.5 * pow(1.0 - clampf(k / 0.14, 0.0, 1.0), 2.0)))
		var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := _head_at(r) + (Vector2(70.0, 70.0) if r == holder else Vector2(-tw - 30.0, -26.0))
		p = p.clamp(Vector2(40, 190), size - Vector2(tw + 40.0, 280))
		draw_set_transform(p + (Vector2(sin(_t * 51.0), cos(_t * 43.0)) * 4.0 if k < 0.5 else Vector2.ZERO), -0.04 if r == holder else 0.04)
		var a := clampf((SAY - k) / 0.3, 0.0, 1.0)
		draw_string_outline(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 20, Color(P.PAPER_HI, a))
		draw_string(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.role_color(r), a))
		draw_set_transform(Vector2.ZERO)


func _draw_words() -> void:
	if ending != "":
		_seal(size * Vector2(0.5, 0.42), str(SEALS.get(ending, "")), P.OVERLAP if ending == "read" else P.MEI, over_t, 130)
		return
	if phase != "find" or _busy():
		return
	var y := 0.085
	if _phase_t < 2.6 and turn == 1:
		_banner("换过来，%s打手电" % ("你" if _mine() else who(holder)), P.OVERLAP, y)
	elif _cat_to >= 0 and to < 0:
		_banner("猫蹲在哪张上，就照哪张" if _mine() else "跟着猫走，点它蹲的那张", P.OVERLAP, y)
	elif _mine():
		if _cat_to >= 0:
			_banner("给%s照着路" % who(other()), P.INK, y)
		elif _read_n == 0:
			_banner("点一张桌子，照着念给%s听" % who(other()), P.INK, y)
		elif _read_n == 1:
			_banner("再念一张", P.INK, y)
		elif to < 0:
			_banner("给%s照着路" % who(other()), P.INK, y)
	elif to >= 0:
		if _t > _bump_t and _t - _bump_t < 1.6:
			_banner("黑地里撞着椅子了", P.MEI, y)
	elif said_nos.size() == 0:
		_banner("让%s念两个号给你听" % who(other()), P.INK, y)
	elif said_nos.size() == 1:
		_banner("号挨着排：一列往前数，下一列往回数", P.INK, y)
	else:
		_banner("算出来了就点那张桌子", P.INK, y)


# ---- 平的（机器扛不住 3D 的时候）：从上往下看的一间教室 ----

func _draw_flat() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	draw_rect(Rect2(size.x * 0.28, size.y * 0.16, size.x * 0.44, 26.0), Color("#24473F"))
	if on or phase == "sit":
		var c := Vector2(size.x * (0.17 + 0.22 * beam.x), size.y * (0.74 - 0.19 * beam.y))
		if phase == "sit":
			c = desk_at(at)
		var from := Vector2(size.x * 0.5, size.y * 0.22)
		var n := (c - from).orthogonal().normalized() * 150.0
		draw_colored_polygon(PackedVector2Array([from, c + n, c - n]), Color(BEAM, 0.10))
		draw_circle(c, 190.0, Color(BEAM, 0.30), true, -1.0, true)
	for i in N:
		var p := desk_at(i)
		var lit := _lit(i) or phase == "sit" and i == at
		draw_rect(Rect2(p - Vector2(125, 34), Vector2(250, 68)), Color("#B98A54") if lit else Color("#3A3350"))
		for x: float in [-62.0, 62.0]:
			draw_rect(Rect2(p + Vector2(x - 34.0, 46), Vector2(68, 26)), Color("#8F6A40") if lit else Color("#2C2742"))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.22), 34.0, P.role_color(holder), true, -1.0, true)
	var a := Vector2(size.x * 0.06, size.y * 0.86) if at < 0 else desk_at(at) + Vector2(-150, 10)
	if to >= 0:
		a = a.lerp(desk_at(to) + Vector2(-150, 10), 1.0 - clampf(_arrive / maxf(_go_secs, 0.1), 0.0, 1.0))
	draw_circle(a, 34.0, P.role_color(_walker()), true, -1.0, true)
