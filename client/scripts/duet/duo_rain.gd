extends "res://scripts/duet/duo_stage.gd"
## 双人戏「共一把伞」（三十来岁，下班赶上大雨）：一个举伞，一个看路，走到半道换手。规则在 server/src/duo_rain.ts。
## 举伞的：手指头左右挪，伞就往谁那边偏；自己偏过去多少，自己这边就淋多少。汽车过来往马路那边挡一下。
## 看路的：左右躲水坑；觉得伞太往自己这边偏，点一下推回去。两个人都点「不打了」，收了伞就跑。
## 路上只看得见自己湿了多少，到了檐下才看见对方。

const Street := preload("res://scripts/duet/rain_walk.gd")

const SEND_EVERY := 0.09
const RUN_FROM := 4.0          ## 走出多远以后能说不打了（和服务器一样）
const NUDGE_REST := 2.5
const SAY := 1.7
const WARN := 3.2              ## 前头还有几米就提醒
const SPLASH := 0.75
const NIGHT := Color("#252A4A")
const WATER := Color("#BFD2F2")
const TURN_REST := 0.8         ## 转一回伞隔多久（和服务器一样）
const SEALS := {"patch": "漏了一路", "tilt": "说是风大", "half": "一人湿一边", "splash": "一个没落下", "run": "不打了！"}

var phase := "walk"
var turn := 0
var holder := "qing"
var pos := 0.0
var pace := 0.82
var leg := 14.0
var lane := 1
var tilt := 0.0                ## 举伞的手上给的
var lean := 0.0                ## 伞实际偏到哪儿（加上推的、风吹的）
var wet := 0.0                 ## 自己湿了多少
var both_wet := {}             ## 到了檐下才有
var way: Array = []
var run := {"qing": false, "mei": false}

var leak := ""                 ## 上一世打过的那把旧伞：补丁这会儿漏在谁肩上（空的是不漏）
var _turn_t := -9.0
var _turned := false           ## 我转过了，不用再教

var _pos_shown := 0.0
var _since := 0.0
var _unsent := false
var _nudge_t := -9.0
var _gust_t := -9.0
var _gust := 0.0
var _wind := 0.16              ## 雨往哪边斜
var _splash_t := -9.0
var _splash_hit := true
var _splash_car := false
var _warned := -1
var _phase_t := 0.0
var _say := {}
var _drops := PackedVector3Array()
var _dragged := false
var _step_n := 0


func _init(p_role: String, p_names: Dictionary, p_title: String, p_text: String) -> void:
	super(p_role, p_names, p_title, p_text)
	for i in 240:
		_drops.append(Vector3(randf(), randf(), randf_range(0.55, 1.0)))


func _make_set() -> DuoSet:
	return Street.new(my_role, season)


func _set_up() -> void:
	var w := back as Street
	w.lay(way)
	_feed()


func _feed() -> void:
	if back == null:
		return
	var w := back as Street
	w.holder = holder
	w.pos = _pos_shown
	w.pace = pace
	w.lane = lane
	w.lean = lean
	if w.phase != phase:
		w.phase = phase
		w.door_t = 0.0


func _mine() -> bool:
	return holder == my_role


func _guide() -> String:
	return "mei" if holder == "qing" else "qing"


## 哪一边：小满走马路那边（-1，画面左），阿蘅走铺子那边（1，画面右）
static func _side(r: String) -> float:
	return -1.0 if r == "qing" else 1.0


# ----------------------------------------------------------------------
# 服务器来的
# ----------------------------------------------------------------------

func _full(f: Dictionary) -> void:
	var was := phase
	phase = str(f.get("phase", "walk"))
	turn = int(f.get("turn", 0))
	holder = str(f.get("holder", lead))
	leg = float(f.get("leg", leg))
	pace = float(f.get("pace", pace))
	lane = int(f.get("lane", 1))
	tilt = float(f.get("tilt", 0)) / 100.0
	way = f.get("way", [])
	leak = str(f.get("leak", ""))
	for r in ["qing", "mei"]:
		run[r] = bool(_dict(f.get("run")).get(r, false))
	_nums(f.get("s"))
	_pos_shown = pos
	both_wet = _dict(f.get("wet"))
	if was != phase:
		_phase_t = 0.0
		_say.clear()
		match phase:
			"swap":
				cue.emit("pass", -2.0, 1.0)
			"walk":
				cue.emit("tap", -4.0, 0.9)
			"run":
				_say = {"qing": ["跑！", _t], "mei": ["跑啊！", _t]}
				cue.emit("shake", 0.0, 1.2)
				buzz.emit(200)
			"door":
				cue.emit("page", -4.0, 0.8)
	if back != null:
		if (back as Street)._puddles.is_empty():
			(back as Street).lay(way)
		(back as Street).wet = {"qing": float(both_wet.get("qing", 0)) / 100.0, "mei": float(both_wet.get("mei", 0)) / 100.0}
		_feed()


func _nums(s: Variant) -> void:
	if s is Array and s.size() == 3:
		pos = float(s[0]) / 100.0
		lean = float(s[1]) / 100.0
		wet = float(s[2]) / 100.0


func _msg(d: Dictionary) -> void:
	if d.has("s"):
		_nums(d.s)
	elif d.has("tilt"):
		tilt = float(d.tilt) / 100.0
	elif d.has("lane"):
		lane = int(d.lane)
		_step_n += 1
		cue.emit("tap", -9.0, 0.6)
	elif d.has("leak"):
		leak = str(d.leak)
		_turn_t = _t
		cue.emit("page", -4.0, 1.4)
		if leak == str(d.r):   # 转到自己这边来的，对面说一句
			_say["mei" if leak == "qing" else "qing"] = [["又转回去干嘛", "你那边漏了"][_step_n % 2], _t]
		if leak == my_role:
			buzz.emit(60)
		if back != null:
			(back as Street).spin(1.0 if leak == "mei" else -1.0)
	elif d.has("nudge"):
		_nudge_t = _t
		_say[str(d.r)] = [["你淋着呢", "往你那边点", "我这儿够了"][_step_n % 3], _t]
		cue.emit("act_chat", -5.0, 1.1)
		if _mine():
			buzz.emit(80)
		if back != null:
			(back as Street).pushed = 1.0
	elif d.has("run"):
		run[str(d.r)] = bool(d.run)
		cue.emit("tap", -4.0, 1.3)
	elif d.has("gust"):
		_gust = float(d.gust)
		_gust_t = _t
		cue.emit("shake", -4.0, 0.6)
		if _mine():
			buzz.emit(120)
	elif d.has("puddle"):
		_splashed(true, false)
		_say[_guide()] = [["哎，没看见", "又一个……", "鞋里进水了"][_step_n % 3], _t]
	elif d.has("car"):
		_splashed(bool(d.hit), true)
		if not d.hit:
			_say[_guide()] = ["挡住了！", _t]


func _splashed(hit: bool, car: bool) -> void:
	_splash_t = _t
	_splash_hit = hit
	_splash_car = car
	cue.emit("act_wash" if car else "act_wade", 3.0 if hit else -4.0, 1.3 if car else 1.0)
	if hit:
		buzz.emit(140)
		if back != null:
			(back as Street).hop = 1.0
			(back as Street).shake = 0.8 if car else 0.3


# ----------------------------------------------------------------------
# 手指头
# ----------------------------------------------------------------------

func _can_run() -> bool:
	return phase == "walk" and pos >= RUN_FROM


func _run_btn() -> Rect2:
	var side := Kit.safe_sides(self)
	return Rect2(size.x - side.y - 430.0, 56, 370, 104)


## 看路的三个钮：左一步、右一步、推伞
func _btn(which: String) -> Rect2:
	var side := Kit.safe_sides(self)
	match which:
		"left":
			return Rect2(side.x + 60.0, size.y - 240.0, 300, 180)
		"right":
			return Rect2(size.x - side.y - 360.0, size.y - 240.0, 300, 180)
	return Rect2(size.x - side.y - 360.0, size.y - 440.0, 300, 150)


func _press(p: Vector2) -> void:
	if phase != "walk":
		return
	if _can_run() and _run_btn().grow(12.0).has_point(p):
		said.emit({"run": not run[my_role]})
		return
	if _mine() and leak != "" and _btn("push").grow(12.0).has_point(p):
		if _t - _turn_t > TURN_REST:
			_turn_t = _t
			_turned = true
			said.emit({"turn": 1})
		return
	if _mine():
		_dragged = true
		_tilt_to(p)
	elif _btn("push").grow(12.0).has_point(p):
		if _t - _nudge_t > NUDGE_REST:
			said.emit({"nudge": 1})
	elif p.y > size.y * 0.3:  # 左半边往左（马路那边）让一步，右半边往右
		said.emit({"step": 1 if p.x < size.x / 2.0 else -1})


func _drag(p: Vector2) -> void:
	if _mine() and _dragged and phase == "walk":
		_tilt_to(p)


func _release(_p: Vector2) -> void:
	_dragged = false


func _pair_x() -> float:
	return back.on_screen((back as Street).middle()).x if back != null else size.x / 2.0


func _tilt_to(p: Vector2) -> void:
	var was := tilt
	tilt = clampf((p.x - _pair_x()) / (size.x * 0.22), -1.0, 1.0)
	lean = clampf(lean + tilt - was, -1.0, 1.0)  # 手上先动起来，准数等服务器报
	_unsent = true


func _scene_tick(delta: float) -> void:
	_phase_t += delta
	_since += delta
	if phase == "walk" and both_ready():
		pos += pace * delta
	elif phase == "run":
		pos += 3.0 * delta
	_pos_shown = lerpf(_pos_shown, pos, 1.0 - exp(-7.0 * delta))
	var blow := clampf(1.0 - (_t - _gust_t) / 1.7, 0.0, 1.0)
	_wind = lerpf(_wind, 0.12 + _gust * 0.75 * blow, 1.0 - exp(-7.0 * delta))
	var i := _next()
	if i >= 0 and i != _warned and way[i].get("car") == true and float(way[i].x) / 100.0 - pos < WARN:
		_warned = i
		cue.emit("act_knock", -4.0, 2.0)
		if back != null:
			(back as Street).drive((float(way[i].x) / 100.0 - pos) / pace)
	if _unsent and _since >= SEND_EVERY and _mine() and phase == "walk":
		_since = 0.0
		_unsent = false
		said.emit({"tilt": roundi(tilt * 100.0)})
	_feed()


## 前头下一样东西
func _next() -> int:
	for i in way.size():
		if float(way[i].x) / 100.0 > pos:
			return i
	return -1


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _scene_draw() -> void:
	if back == null:
		_draw_wait()
	_draw_rain()
	if not both_ready():
		return
	_draw_splash()
	if ending != "":
		if phase != "run":
			_draw_marks()
		_seal(size * Vector2(0.5, 0.80), str(SEALS.get(ending, "")), P.OVERLAP if ending == "half" else P.MEI, over_t, 130)
		return
	if phase == "door":
		_draw_marks()
		return
	if phase == "walk" and leak != "":
		_draw_leak()
	if phase == "walk":
		_draw_wet()
		if _mine():
			_draw_grip()
			if leak != "":
				_big_btn(_btn("push"), "转一转", _t - _turn_t > TURN_REST, P.OVERLAP if leak != my_role else P.INK, 50)
		else:
			_draw_steps()
		if _can_run():
			_draw_run()
	_draw_says()
	_draw_words()


## 伞上那块补丁，水顺着往下滴，滴在谁肩上
func _draw_leak() -> void:
	var s := _side(leak)
	var top := _head_at(leak) + Vector2(s * 84.0, -76.0)
	var shoulder := _head_at(leak) + Vector2(s * 78.0, 128.0)
	draw_set_transform(top, 0.14 * s)
	draw_rect(Rect2(-24, -20, 48, 40), P.MEI)
	draw_rect(Rect2(-24, -20, 48, 40), P.INK, false, 4.0)
	for i in 4:   # 针脚
		draw_line(Vector2(-17 + i * 11.0, -26), Vector2(-17 + i * 11.0, -15), P.PAPER_HI, 4.0)
	draw_set_transform(Vector2.ZERO)
	for i in 5:
		var u := fmod(_t * 1.7 + i * 0.2, 1.0)
		var at := top.lerp(shoulder, u * u) + Vector2(0, 18)
		draw_line(at, at + Vector2(0, 16.0 + 22.0 * u), Color(WATER, 0.95), 7.0, true)
	var k := fmod(_t * 1.7, 1.0)
	for a: float in [-2.5, -1.9, -1.2, -0.6]:
		draw_line(shoulder + Vector2.from_angle(a) * (12.0 + 30.0 * k), shoulder + Vector2.from_angle(a) * (22.0 + 44.0 * k), Color(WATER, 1.0 - k), 6.0, true)


## 满屏的雨脚；风来了一齐斜过去
func _draw_rain() -> void:
	var lines := PackedVector2Array()
	var near := PackedVector2Array()
	var thin := phase == "door"
	for i in _drops.size():
		if thin and i % 3:
			continue
		var d := _drops[i]
		var y := fposmod(d.y + _t * (1.5 + d.z), 1.15) - 0.1
		var x := fposmod(d.x - y * _wind * 0.6, 1.0)
		var at := Vector2(x * size.x, y * size.y)
		var go := Vector2(-_wind, 1.0) * (46.0 + 70.0 * d.z)
		if d.z > 0.88:
			near.append_array([at, at + go * 1.5])
		else:
			lines.append_array([at, at + go])
	draw_multiline(lines, Color(WATER, 0.42), 2.5)
	if not near.is_empty():
		draw_multiline(near, Color(WATER, 0.5), 5.0)


## 溅起来的水：汽车是从左边横着泼过来的一片，水坑是脚底下往上一圈
func _draw_splash() -> void:
	var k := (_t - _splash_t) / SPLASH
	if k > 1.0:
		return
	var a := 1.0 - k * k
	var feet := back.on_screen((back as Street).middle()) if back != null else Vector2(size.x / 2.0, size.y * 0.8)
	for i in 26:
		var h := fposmod(sin(i * 91.7) * 437.5, 1.0)
		var h2 := fposmod(sin(i * 37.1) * 911.3, 1.0)
		var from: Vector2
		var v: Vector2
		if _splash_car:
			from = Vector2(feet.x - size.x * 0.20, feet.y - 20.0)
			v = Vector2(0.10 + 0.34 * h, -(0.35 + 0.75 * h2)) * size.y * (1.0 if _splash_hit else 0.72)
			if not _splash_hit:
				v.x *= 0.45
		else:
			from = feet + Vector2((h - 0.5) * 120.0, 0.0)
			v = Vector2((h - 0.5) * 0.9, -(0.18 + 0.30 * h2)) * size.y
		var p := from + v * k + Vector2(0, 1.0) * size.y * 0.62 * k * k
		var r := (10.0 + 20.0 * h2) * (1.0 - 0.5 * k)
		var dir := (v + Vector2(0, 1.24) * size.y * k).normalized()
		var n := dir.orthogonal() * r * 0.5
		draw_colored_polygon(PackedVector2Array([p + dir * r, p + n, p - dir * r * 2.2, p - n]), Color(WATER, 0.9 * a))


## 自己湿成什么样：一个肩膀，水从外头那边洇进来
func _draw_wet() -> void:
	var side := Kit.safe_sides(self)
	var at := Vector2(side.x + 60.0, 60.0)
	Paper.sheet(get_canvas_item(), Rect2(at, Vector2(300, 190)), P.PAPER_HI, P.INK, P.role_color(my_role), Vector2(6, 8), 4.0)
	paint_soak(self, at + Vector2(95, 172), 0.62, wet, _side(my_role), P.role_color(my_role))
	Kit.text(self, at + Vector2(178, 70), "你", P.FS_LABEL, P.INK_MID)
	draw_string(P.display(), at + Vector2(176, 138), "%d%%" % roundi(wet * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 52, P.INK if wet < 0.5 else Color("#3E63A8"))


## 一个上半身的影子（脚底当中在 at），湿了 k（0~1），从 side 那边（-1 左 1 右）洇进来
static func paint_soak(on: Control, at: Vector2, z: float, k: float, side: float, col: Color) -> void:
	var body := PackedVector2Array()
	for p: Vector2 in [Vector2(-104, 0), Vector2(-108, -70), Vector2(-92, -112), Vector2(-46, -132), Vector2(-22, -142), Vector2(-22, -158), Vector2(22, -158), Vector2(22, -142), Vector2(46, -132), Vector2(92, -112), Vector2(108, -70), Vector2(104, 0)]:
		body.append(at + p * z)
	var head := PackedVector2Array()
	for i in 24:
		head.append(at + (Vector2(0, -204) + Vector2(cos(TAU * i / 24.0) * 46.0, sin(TAU * i / 24.0) * 54.0)) * z)
	var edge := lerpf(-116.0, 116.0, clampf(k, 0.0, 1.0))
	var water := PackedVector2Array()
	for i in 9:   # 边线从里往外量：side 那边先湿
		var y := -262.0 + 266.0 * i / 8.0
		water.append(at + Vector2(side * (-edge - 9.0 * sin(i * 1.9 + k * 7.0)), y) * z)
	water.append(at + Vector2(side * 124.0, 4.0) * z)
	water.append(at + Vector2(side * 124.0, -262.0) * z)
	for shape: PackedVector2Array in [body, head]:
		on.draw_colored_polygon(shape, col.lerp(P.PAPER_HI, 0.45))
		if k > 0.02:
			for part: PackedVector2Array in Geometry2D.intersect_polygons(shape, water):
				if Geometry2D.triangulate_polygon(part).is_empty():      # 刚洇进来，细成一条线，画不成面
					continue
				on.draw_colored_polygon(part, Color("#4C6FB2"))
		var line := shape.duplicate()
		line.append(shape[0])
		on.draw_polyline(line, P.INK, 4.0, true)


## 举伞的：脚底下一道弧，标着伞这会儿偏在哪儿，两头写着偏过去谁不淋
func _draw_grip() -> void:
	var c := Vector2(_pair_x(), size.y - 96.0)
	var w := size.x * 0.22
	Paper.slab(get_canvas_item(), Rect2(c - Vector2(w + 40.0, 34.0), Vector2(w * 2.0 + 80.0, 68.0)), Color(P.INK, 0.82))
	draw_line(c - Vector2(w, 0), c + Vector2(w, 0), Color(P.PAPER_HI, 0.5), 5.0)
	for r in ["qing", "mei"]:
		var x := c.x + _side(r) * w
		var s := "多给%s" % ("自己" if r == my_role else who(r))
		var tw := P.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
		Kit.text(self, Vector2(x - tw / 2.0, c.y - 56.0), s, P.FS_LABEL, P.PAPER_HI)
		draw_circle(Vector2(x, c.y), 13.0, P.role_color(r), true, -1.0, true)
	var at := c + Vector2(lean * w, 0)
	draw_circle(at, 46.0, P.PAPER_HI, true, -1.0, true)
	draw_arc(at, 46.0, 0.0, TAU, 40, P.INK, 5.0, true)
	_umbrella(at + Vector2(0, 8), 34.0, lean * 0.5, P.role_color(my_role))


func _umbrella(at: Vector2, r: float, tilt_by: float, col: Color) -> void:
	draw_set_transform(at, tilt_by)
	var top := PackedVector2Array()
	for i in 17:
		top.append(Vector2(cos(PI + PI * i / 16.0), sin(PI + PI * i / 16.0) * 0.85) * r)
	draw_colored_polygon(top, col)
	draw_line(Vector2(0, -r * 0.8), Vector2(0, r * 0.62), P.INK, 5.0)
	draw_arc(Vector2(-r * 0.16, r * 0.62), r * 0.16, 0.0, PI, 8, P.INK, 5.0)
	draw_set_transform(Vector2.ZERO)


func _big_btn(r: Rect2, s: String, on: bool, col: Color, fs := 46) -> void:
	Paper.sheet(get_canvas_item(), r, col if on else Color(P.INK, 0.7), P.PAPER_HI, Color(P.INK, 0.5), Vector2(6, 9) if on else Vector2(2, 3), 4.0)
	var f := P.display()
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, r.get_center() + Vector2(-tw / 2.0, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.PAPER_HI, 1.0 if on else 0.5))


func _draw_steps() -> void:
	var col := P.role_color(my_role)
	for w: String in ["left", "right"]:
		var r := _btn(w)
		var on := lane < 2 if w == "left" else lane > 0
		_big_btn(r, "", on, col)
		var c := r.get_center() + Vector2(0, -20)
		var d := -1.0 if w == "left" else 1.0
		var ink := Color(P.PAPER_HI, 1.0 if on else 0.45)
		draw_line(c - Vector2(46 * d, 0), c + Vector2(40 * d, 0), ink, 14.0)
		draw_polyline(PackedVector2Array([c + Vector2(12 * d, -34), c + Vector2(48 * d, 0), c + Vector2(12 * d, 34)]), ink, 14.0, true)
		var s := "往马路边" if w == "left" else "往铺子边"
		var tw := P.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
		draw_string(P.font(), Vector2(r.get_center().x - tw / 2.0, r.end.y - 24.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, ink)
	_big_btn(_btn("push"), "伞推回去", _t - _nudge_t > NUDGE_REST, P.OVERLAP, 44)


func _draw_run() -> void:
	var r := _run_btn()
	if run[my_role]:
		_big_btn(r, "等%s点头" % who(other()), false, P.INK, 42)
	else:
		var hot: bool = run[other()]
		if hot:
			r.position += Vector2(sin(_t * 31.0), cos(_t * 27.0)) * 3.0
		_big_btn(r, "不打了，跑！", true, P.MEI if hot else P.INK, 46)


func _head_at(r: String) -> Vector2:
	if back != null:
		return back.on_screen(((back as Street).who[r] as Node3D).global_position + Vector3(0.0, 2.05, 0.0))
	return Vector2(size.x * (0.5 + 0.08 * _side(r)), size.y * 0.42)


func _draw_says() -> void:
	var f := P.serif()
	if run[other()] and not run[my_role]:
		_say[other()] = ["不打了，跑吧！", _t]
	for r: String in _say:
		var k := _t - float(_say[r][1])
		if k > SAY:
			continue
		var s := str(_say[r][0])
		var fs := int(60 * (1.0 + 0.5 * pow(1.0 - clampf(k / 0.14, 0.0, 1.0), 2.0)))
		var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := _head_at(r) + (Vector2(130.0, 60.0) if r == "mei" else Vector2(-tw - 130.0, 60.0))
		p = p.clamp(Vector2(40, 330), size - Vector2(tw + 40.0, 480))
		draw_set_transform(p, 0.04 * _side(r))
		var a := clampf((SAY - k) / 0.3, 0.0, 1.0)
		draw_string_outline(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 20, Color(P.PAPER_HI, a))
		draw_string(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.role_color(r), a))
		draw_set_transform(Vector2.ZERO)


## 到了檐下：各人湿成什么样，贴在各人边上
func _draw_marks() -> void:
	if both_wet.is_empty() or _phase_t < 0.8:
		return
	var k := ease(clampf((_phase_t - 0.8) / 0.35, 0.0, 1.0), 0.3)
	for r in ["qing", "mei"]:
		var x := size.x * (0.5 + 0.36 * _side(r)) - 170.0
		var at := Vector2(x, size.y * 0.30 + (1.0 - k) * 80.0)
		Paper.sheet(get_canvas_item(), Rect2(at, Vector2(340, 330)), Color(P.PAPER_HI, k), P.INK, P.role_color(r), Vector2(7, 9), 4.0)
		if k > 0.6:
			var v := float(both_wet.get(r, 0)) / 100.0
			paint_soak(self, at + Vector2(170, 262), 0.88, v * clampf((_phase_t - 1.1) / 0.8, 0.0, 1.0), _side(r), P.role_color(r))
			var s := "%s  %s" % [who(r), _wet_word(v)]
			var tw := P.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
			Kit.text(self, at + Vector2(170 - tw / 2.0, 308), s, P.FS_LABEL, P.INK)


static func _wet_word(v: float) -> String:
	if v >= 0.95:
		return "湿透了"
	return "湿了大半边" if v > 0.6 else ("湿了一边" if v > 0.25 else "没怎么湿")


## 结算卡上头：两个肩膀，各湿成什么样
static func result(box: Container, keep: Dictionary, p_names: Dictionary) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(620, 290)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := _dict(keep.get("wet"))
	c.draw.connect(func() -> void:
		for r in ["qing", "mei"]:
			var v := float(w.get(r, 0)) / 100.0
			var x := 310.0 + 105.0 * _side(r)
			paint_soak(c, Vector2(x, 244), 0.92, v, _side(r), P.role_color(r))
			var s := "%s  %s" % [str(p_names.get(r, "")), _wet_word(v)]
			var tw := P.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
			Kit.text(c, Vector2(x + _side(r) * 30.0 - tw / 2.0, 284), s, P.FS_LABEL, P.INK_MID))
	box.add_child(c)


func _draw_words() -> void:
	var y := 0.085
	if phase == "swap":
		_banner("换手，%s来举" % (who(other()) if _mine() else "你"), P.OVERLAP, y)
		return
	if phase == "run":
		return
	var i := _next()
	var near := i >= 0 and float(way[i].x) / 100.0 - pos < WARN
	if _t - _gust_t < 1.2:
		_banner("起风了，扶住！" if _mine() else "起风了！", P.OVERLAP, y)
	elif near and way[i].get("car") == true:
		_banner("来车了，伞往马路那边挡" if _mine() else "来车了！", P.MEI, y)
	elif near and not _mine() and _in_way(way[i]):
		_banner("前头有水坑", P.INK, y)
	elif leak != "" and _mine() and not _turned and _phase_t > 1.2:
		_banner("补丁漏在你这边，%s淋不着" % who(other()) if leak == my_role else "补丁漏在%s肩上。伞转一转，漏到自己这边" % who(leak), P.OVERLAP, y)
	elif leak == my_role and not _mine() and _phase_t < 6.0:
		_banner("补丁漏在你肩上，叫%s转一转" % who(holder), P.OVERLAP, y)
	elif _phase_t < 4.5:
		_banner("你举伞：手指头左右挪" if _mine() else "你看路：带着两个人躲水坑", P.INK, y)


func _in_way(w: Dictionary) -> bool:
	for l: Variant in w.get("at", []):
		if int(l) == lane:
			return true
	return false


# ---- 平的（机器扛不住 3D 的时候）：从前头看的一条街，水坑往下来 ----

func _lane_x(l: int, y: float) -> float:
	return size.x / 2.0 + (1 - l) * size.x * lerpf(0.05, 0.15, y)


func _draw_flat() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	var far := size.y * 0.30
	draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.42, far), Vector2(size.x * 0.58, far), Vector2(size.x * 0.80, size.y), Vector2(size.x * 0.20, size.y)]), Color("#5A5470"))
	draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.58, far), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(size.x * 0.80, size.y)]), Color("#6E4A45"))
	for w: Dictionary in way:
		var ahead := float(w.x) / 100.0 - _pos_shown
		if ahead < -1.0 or ahead > 8.0 or w.get("car") == true:
			continue
		var y := 1.0 - (ahead + 1.0) / 9.0
		for l: Variant in w.get("at", []):
			draw_set_transform(Vector2(_lane_x(int(l), y), lerpf(far, size.y * 0.9, y)), 0.0, Vector2(1.0, 0.36))
			draw_circle(Vector2.ZERO, lerpf(20.0, 110.0, y), Color("#8FA6D8"), true, -1.0, true)
			draw_set_transform(Vector2.ZERO)
	var c := Vector2(_lane_x(lane, 0.85), size.y * 0.72)
	for r in ["qing", "mei"]:
		var v := float(both_wet.get(r, wet * 100.0 if r == my_role else 0.0)) / 100.0
		paint_soak(self, c + Vector2(_side(r) * 100.0, 120.0), 0.85, v, _side(r), P.role_color(r))
	if phase == "walk" or phase == "swap":
		_umbrella(c + Vector2(lean * 90.0, -60.0), 200.0, lean * 0.3, P.role_color(holder))
