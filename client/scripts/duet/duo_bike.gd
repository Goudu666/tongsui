extends "res://scripts/duet/duo_stage.gd"
## 双人戏「骑车过桥」（十二岁，主线「过桥」）：一个蹬，一个坐后座，桥当中换过来。规则在 server/src/duo_bike.ts。
## 上桥：蹬车的左脚右脚换着踩；后座上的手指头往哪边拖身子就往哪边歪，把车正回来，也能跳下来推。
## 下桥：前头那个捏不捏闸，后头那个照样管平衡，谁都能喊。底下当中那道弧是车歪了多少。

const Ride := preload("res://scripts/duet/bike_ride.gd")

const LEAN_PX := 260.0         ## 手指头拖这么远，身子歪到底
const SEND_EVERY := 0.09
const YELL := 1.5              ## 喊一嗓子多久
const NIGHT := Color("#2A2140")
const HOP := 0.75              ## 飞过那道坎，车离地多久
const SEALS := {"hop": "飞起来了", "fly": "一口气下来的", "brake": "吱——", "push": "推上来的", "dab": "歪歪扭扭", "crash": "哐当！"}

var phase := "up"
var rider := "qing"
var pos := 0.0
var v := 0.0
var tilt := 0.0
var lean := 0.0
var foot := -1                 ## 上一脚是哪只（0 左 1 右）
var off := false
var brake := false
var yell := {"qing": false, "mei": false}
var up_len := 20.0
var down_len := 26.0

var bump := 0.0                ## 上一世骑过的：下桥第几米有道坎（0 是没有，过去了也是 0）

var _to := [0.0, 0.0, 0.0, 0.0]  ## 服务器说的：走了多远、多快、歪多少、后座使多大劲
var _pull := false             ## 手指头正拖着（管平衡）
var _pull_x := 0.0
var _mine_lean := 0.0
var _sent := 99.0
var _since := 0.0
var _held := ""                ## 手指头按在哪个钮上
var _hit := {}                 ## 钮 -> 上回按下去的时候
var _phase_t := 0.0
var _slip_t := -9.0
var _dab_t := -9.0
var _dab := 0
var _crash_t := -1.0
var _hop_t := -9.0             ## 两个人一块儿喊着，车离了地
var _jolt_t := -9.0            ## 没喊齐，颠了一下
var _yell_until := -1.0
var _pushed := false           ## 下来推过了：那句提示不用再写
var _steps := 0


func _make_set() -> DuoSet:
	return Ride.new(my_role, other(), season)


func _set_up() -> void:
	(back as Ride).seat("me" if rider == my_role else "ta")
	_push_state()


func _mine() -> bool:
	return rider == my_role


# ----------------------------------------------------------------------
# 钮放哪儿
# ----------------------------------------------------------------------

func _btn(which: String) -> Rect2:
	var side := Kit.safe_sides(self)
	var y := size.y - 250.0
	match which:
		"left":
			return Rect2(side.x + 70.0, y, 260, 180)
		"right":
			return Rect2(size.x - side.y - 330.0, y, 260, 180)
	return Rect2(size.x / 2.0 - 130.0, y, 260, 180)


## 这会儿摆哪几个钮：[位置, 字, 干什么]
func _buttons() -> Array:
	if phase == "up":
		if _mine():
			return [["left", "左脚", "foot0"], ["right", "右脚", "foot1"]]
		return [["left", "坐回去", "sit"], ["right", "推！", "push"]] if off else [["left", "下来推", "hop"]]
	if phase == "down":
		return [["left", "捏闸", "brake"], ["right", "喊", "yell"]] if _mine() else [["right", "喊", "yell"]]
	return []


# ----------------------------------------------------------------------
# 服务器来的
# ----------------------------------------------------------------------

func _full(f: Dictionary) -> void:
	var was := phase
	phase = str(f.get("phase", "up"))
	rider = str(f.get("rider", rider))
	foot = int(f.get("foot", -1))
	off = bool(f.get("off", false))
	brake = bool(f.get("brake", false))
	up_len = float(f.get("up", up_len))
	down_len = float(f.get("down", down_len))
	bump = float(f.get("bump", 0))
	for r in ["qing", "mei"]:
		yell[r] = bool(_dict(f.get("yell")).get(r, false))
	_nums(f.get("s", [0, 0, 0, 0]))
	pos = _to[0]
	v = _to[1]
	tilt = _to[2]
	if was != phase:
		_phase_t = 0.0
		_held = ""
		_pull = false
		_mine_lean = 0.0
		cue.emit("pass" if phase == "swap" else "page", -2.0, 1.0)
		buzz.emit(60)
		if back != null:
			(back as Ride).cut()
	if back != null:
		(back as Ride).seat("me" if rider == my_role else "ta")


func _nums(s: Variant) -> void:
	if s is Array and s.size() >= 4:
		for i in 4:
			_to[i] = float(s[i]) / 100.0


func _msg(d: Dictionary) -> void:
	var r := str(d.get("r", ""))
	if d.has("s"):
		_nums(d.s)
	elif d.has("foot"):
		if r != my_role or auto[my_role]:
			_stepped(int(d.foot))
		if d.has("slip"):
			_slip_t = _t
			cue.emit("miss", -2.0, 1.2)
			if r == my_role:
				buzz.emit(60)
	elif d.has("off"):
		off = bool(d.off)
		_pushed = _pushed or off
		cue.emit("tap", -2.0, 0.8)
	elif d.has("push"):
		if back != null:
			(back as Ride).pushed = 1.0
		if r != my_role:
			buzz.emit(20)
	elif d.has("brake"):
		brake = bool(d.brake)
		if brake:
			cue.emit("shake", -8.0, 1.8)
	elif d.has("yell"):
		yell[r] = bool(d.yell)
	elif d.has("bump"):
		_bumped(int(d.bump) == 1)
	elif d.has("dab"):
		_dab = int(d.dab)
		_dab_t = _t
		cue.emit("act_knock", -3.0, 0.8)
		buzz.emit(90)
	elif d.has("crash"):
		_crash_t = 0.0
		_dab = 0
		cue.emit("act_knock", 3.0, 0.6)
		cue.emit("shake", 0.0, 0.7)
		buzz.emit(320)
		if back != null:
			(back as Ride).down_t = 0.0
			(back as Ride).shake = 1.0


## 过那道坎：喊齐了，车离了地；没喊齐，哐当一下
func _bumped(hop: bool) -> void:
	bump = 0.0
	if hop:
		_hop_t = _t
		cue.emit("pass", 0.0, 1.7)
		buzz.emit(60)
	else:
		_jolt_t = _t
		cue.emit("act_knock", 1.0, 0.7)
		buzz.emit(200)
	if back != null:
		(back as Ride).bump(HOP if hop else 0.0)


## 那道坎就在眼前了
func _bump_near() -> bool:
	return bump > 0.0 and phase == "down" and pos > bump - 6.0


func _stepped(which: int) -> void:
	foot = which
	_steps += 1
	_hit["foot%d" % which] = _t
	cue.emit("tap", -9.0, 0.7 + 0.12 * which)
	if back != null:
		(back as Ride).step()


# ----------------------------------------------------------------------
# 手指头
# ----------------------------------------------------------------------

func _press(at: Vector2) -> void:
	if _crash_t >= 0.0:
		return
	for b: Array in _buttons():
		if _btn(b[0]).grow(26.0).has_point(at):
			_do(b[2])
			return
	if not _mine() and phase != "swap" and not off:
		_pull = true
		_pull_x = at.x


func _do(what: String) -> void:
	_held = what
	_hit[what] = _t
	match what:
		"foot0", "foot1":
			var f := int(what.right(1))
			said.emit({"foot": f})
			_stepped(f)
		"hop":
			said.emit({"off": true})
		"sit":
			said.emit({"off": false})
		"push":
			said.emit({"push": 1})
			cue.emit("tap", -6.0, 0.6)
		"brake":
			brake = true
			said.emit({"brake": true})
			cue.emit("shake", -8.0, 1.8)
		"yell":
			_yell_until = _t + (YELL * 2.0 if _bump_near() else YELL)
			if not yell[my_role]:
				yell[my_role] = true
				said.emit({"yell": true})
			cue.emit("act_chat", 0.0, 1.4)
			buzz.emit(30)


func _drag(at: Vector2) -> void:
	if _pull:
		_mine_lean = clampf((at.x - _pull_x) / LEAN_PX, -1.0, 1.0)


func _release(_at: Vector2) -> void:
	if _held == "brake" and brake:
		brake = false
		said.emit({"brake": false})
	_held = ""
	if _pull:
		_pull = false
		_mine_lean = 0.0


## 键盘：左右方向键（或者 A、D）踩脚蹬、管平衡，空格是喊、是推
func _input(event: InputEvent) -> void:
	super._input(event)
	if not is_visible_in_tree() or not both_ready() or ending != "" or not event is InputEventKey or event.echo or _crash_t >= 0.0:
		return
	var side := -1.0 if event.keycode in [KEY_LEFT, KEY_A] else (1.0 if event.keycode in [KEY_RIGHT, KEY_D] else 0.0)
	var space: bool = event.keycode == KEY_SPACE
	if side == 0.0 and not space:
		return
	get_viewport().set_input_as_handled()
	if space:
		if event.pressed and phase == "down":
			_do("yell")
		elif event.pressed and phase == "up" and off and not _mine():
			_do("push")
		_held = ""
	elif not _mine():
		_mine_lean = side if event.pressed else 0.0
	elif phase == "up" and event.pressed:
		_do("foot0" if side < 0.0 else "foot1")
		_held = ""


# ----------------------------------------------------------------------
# 每一帧
# ----------------------------------------------------------------------

func _scene_tick(delta: float) -> void:
	_phase_t += delta
	_since += delta
	if _crash_t >= 0.0:
		_crash_t += delta
	var k := 1.0 - exp(-9.0 * delta)
	v = lerpf(v, _to[1], k)
	pos = lerpf(pos + v * delta, _to[0], k * 0.5)
	tilt = lerpf(tilt, _to[2], k)
	if _mine():
		lean = lerpf(lean, _to[3], k)
	else:
		lean = _mine_lean if not auto[my_role] else lerpf(lean, _to[3], k)
		if both_ready() and phase != "swap" and not off and _since >= SEND_EVERY and absf(_mine_lean - _sent) > 0.03:
			_since = 0.0
			_sent = _mine_lean
			said.emit({"lean": roundi(_mine_lean * 100.0)})
	if yell[my_role] and _yell_until > 0.0 and _t > _yell_until:
		_yell_until = -1.0
		yell[my_role] = false
		said.emit({"yell": false})
	_push_state()


func _push_state() -> void:
	if back == null:
		return
	var w := back as Ride
	w.phase = phase
	w.speed = 0.0 if phase == "swap" or _crash_t >= 0.0 or not both_ready() else v
	w.tilt = tilt
	w.lean = lean
	w.off = off
	w.brake = brake
	w.dab = float(_dab) if _t - _dab_t < 1.0 else 0.0
	w.yell.me = yell[my_role] and phase == "down"
	w.yell.ta = yell[other()] and phase == "down"


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _scene_draw() -> void:
	if back == null:
		_draw_wait()
	elif (back as Ride).blink > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, minf(1.0, (back as Ride).blink * 1.5)))
	if not both_ready():
		return
	_draw_wind()
	_draw_bridge()
	if _crash_t < 0.0 and ending == "":
		if phase != "swap" and not off and _t - _hop_t > HOP + 0.35:
			_draw_level()
		_draw_buttons()
	_draw_yells()
	_draw_words()


## 顶上一道弯弯的桥，两个点是车
func _draw_bridge() -> void:
	var w := 620.0
	var o := Vector2((size.x - w) / 2.0, 128.0)
	var arc := func(u: float) -> Vector2: return o + Vector2(w * u, -58.0 * sin(PI * u))
	var pts := PackedVector2Array()
	for i in 31:
		pts.append(arc.call(i / 30.0))
	draw_polyline(pts, Color(P.INK, 0.6), 12.0, true)
	draw_polyline(pts, P.PAPER_HI, 6.0, true)
	for i in 7:
		var a: Vector2 = arc.call(i / 6.0)
		draw_line(a, Vector2(a.x, o.y + 12.0), Color(P.PAPER_HI, 0.8), 4.0)
	if bump > 0.0:   # 那道坎：两个人心里都有数
		var b: Vector2 = arc.call(0.5 + 0.5 * bump / down_len)
		var up := 9.0 * absf(sin(_t * 9.0)) if _bump_near() else 0.0
		Paper.fill(get_canvas_item(), PackedVector2Array([b + Vector2(-24, 5), b + Vector2(0, -26 - up), b + Vector2(24, 5)]), P.PAPER_HI)
		Paper.fill(get_canvas_item(), PackedVector2Array([b + Vector2(-16, 2), b + Vector2(0, -17 - up), b + Vector2(16, 2)]), P.MEI)
	var u := 0.5 * clampf(pos / up_len, 0.0, 1.0) if phase == "up" else (0.5 if phase == "swap" else 0.5 + 0.5 * clampf(pos / down_len, 0.0, 1.0))
	var at: Vector2 = arc.call(u) + Vector2(0, -16.0)
	for r in ["mei" if rider == "qing" else "qing", rider]:
		var c: Vector2 = at + Vector2(10.0 if r == rider else -12.0, 0)
		draw_circle(c, 14.0, P.PAPER_HI, true, -1.0, true)
		draw_circle(c, 10.5, P.role_color(r), true, -1.0, true)


## 车歪了多少：一道弧，一根针；后座上的那个还看得见自己往哪边使劲
func _draw_level() -> void:
	var c := Vector2(size.x / 2.0, size.y + 210.0)
	var r := 400.0
	var hot := absf(tilt) > 0.55
	draw_arc(c, r, -PI / 2.0 - 0.62, -PI / 2.0 + 0.62, 48, Color(P.INK, 0.65), 34.0, true)
	draw_arc(c, r, -PI / 2.0 - 0.16, -PI / 2.0 + 0.16, 24, Color(P.QING, 0.95), 20.0, true)
	for s: float in [-1.0, 1.0]:
		draw_arc(c, r, -PI / 2.0 + s * 0.48, -PI / 2.0 + s * 0.62, 12, Color(P.MEI, 1.0 if hot and tilt * s > 0.0 else 0.6), 20.0, true)
	var a := -PI / 2.0 + clampf(tilt, -1.0, 1.0) * 0.60
	var d := Vector2(cos(a), sin(a))
	draw_line(c + d * (r - 34.0), c + d * (r + 40.0), P.INK, 16.0, true)
	draw_line(c + d * (r - 30.0), c + d * (r + 36.0), P.PAPER_HI, 9.0, true)
	if not _mine():
		var push := clampf(absf(_mine_lean), 0.0, 1.0)
		if push > 0.05:
			var s := signf(_mine_lean)
			for i in 3:
				var x := size.x / 2.0 + s * (90.0 + i * 46.0)
				var y := size.y - 262.0
				draw_polyline(PackedVector2Array([Vector2(x - s * 16.0, y - 26.0), Vector2(x + s * 10.0, y), Vector2(x - s * 16.0, y + 26.0)]), Color(P.PAPER_HI, 1.0 if push > i * 0.33 else 0.25), 11.0, true)
		elif hot:   # 该往哪边歪
			var s := -signf(tilt)
			var x := size.x / 2.0 + s * (110.0 + 14.0 * sin(_t * 12.0))
			var y := size.y - 262.0
			draw_polyline(PackedVector2Array([Vector2(x - s * 22.0, y - 34.0), Vector2(x + s * 14.0, y), Vector2(x - s * 22.0, y + 34.0)]), P.MEI, 14.0, true)


func _draw_buttons() -> void:
	var ci := get_canvas_item()
	for b: Array in _buttons():
		var r := _btn(b[0])
		var what: String = b[2]
		var fresh := clampf((_t - float(_hit.get(what, -9.0))) / 0.18, 0.0, 1.0)
		var down := _held == what or fresh < 1.0
		var next := what == "foot%d" % (1 - foot) if foot >= 0 else what == "foot0"
		var col: Color = P.role_color(my_role) if next or what in ["push", "yell"] else P.INK
		if what == "brake":
			col = P.OVERLAP
		if what == "hop" and v < 0.6 and _phase_t > 3.0:
			col = P.MEI
		r.position.y += 10.0 if down else -5.0 * absf(sin(_t * 6.0)) * float(next)
		Paper.sheet(ci, r, col if not down else col.lightened(0.18), P.PAPER_HI, Color(P.INK, 0.5), Vector2(6, 9) if not down else Vector2(2, 3), 4.0)
		var f := P.display()
		var tw := f.get_string_size(b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x
		draw_string(f, r.get_center() + Vector2(-tw / 2.0, 21.0), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 60, P.PAPER_HI)


## 越滑越快：两边往后飞的道道
func _draw_wind() -> void:
	if phase != "down" or _crash_t >= 0.0:
		return
	var k := clampf((v - 1.2) / 2.2, 0.0, 1.0)
	if k <= 0.0:
		return
	var c := size * Vector2(0.52, 0.45)
	for i in 26:
		var a := i * 2.399 + 0.2
		var u := fmod(_t * (0.9 + 0.5 * k) + i * 0.377, 1.0)
		var d := Vector2(cos(a), sin(a) * 0.62)
		var from := c + d * size.x * lerpf(0.34, 0.72, u)
		draw_line(from, from + d * (60.0 + 190.0 * k), Color(1, 1, 1, 0.42 * k * sin(PI * u)), 3.0 + 3.0 * k, true)


func _head_at(r: String) -> Vector2:
	if back != null:
		var f: Node3D = (back as Ride).who["me" if r == my_role else "ta"]
		return back.on_screen(f.global_position + Vector3(0.0, 2.25, 0.0))
	return size * Vector2(0.5 if r == rider else 0.38, 0.36)


func _draw_yells() -> void:
	if phase != "down" or _crash_t >= 0.0:
		return
	var f := P.serif()
	for r in ["qing", "mei"]:
		if not yell[r]:
			continue
		var fs := int(66 + 26.0 * clampf(v / 3.4, 0.0, 1.0))
		var s := "啊——" if r == rider else "啊啊啊——"
		var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := _head_at(r) + (Vector2(120.0, 40.0) if r == rider else Vector2(-tw - 40.0, -20.0))
		at = at.clamp(Vector2(40, 230), size - Vector2(tw + 40.0, 320))
		draw_set_transform(at + Vector2(sin(_t * 51.0), cos(_t * 43.0)) * 4.0, -0.07 if r == rider else 0.06)
		draw_string_outline(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, P.PAPER_HI)
		draw_string(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.role_color(r))
		draw_set_transform(Vector2.ZERO)


func _draw_words() -> void:
	if ending != "":
		_seal(size * Vector2(0.5, 0.42), str(SEALS.get(ending, "")), P.MEI if ending == "crash" else P.OVERLAP, over_t, 130)
		return
	var y := 0.205   # 压在表盘底下、骑车那个人的头发上头
	if _crash_t >= 0.0:
		return
	if phase == "swap":
		_banner("到桥当中了，换%s蹬" % _next_name(), P.OVERLAP, y)
	elif _t - _hop_t < HOP + 0.35:
		_banner("离地了！", P.OVERLAP, 0.90, P.FS_TITLE)  # 车往上蹿，顶上那儿正是脸
	elif _t - _jolt_t < 1.3:
		_banner("哐当，颠了一下", P.MEI, y)
	elif _bump_near():
		_banner(_bump_words(), P.MEI, y)
	elif _t - _dab_t < 1.1:
		_banner("歪了，脚点了一下地", P.MEI, y)
	elif _t - _slip_t < 0.8 and phase == "up":
		_banner("踩空了", P.MEI, y)
	elif phase == "up" and _mine() and (_steps < 5 or v < 0.35 and not off):
		_banner("左一脚，右一脚", P.INK, y)
	elif phase == "up" and not _mine() and off and _phase_t < 30.0:
		_banner("使劲推", P.INK, y)
	elif phase == "up" and not _mine() and v < 0.6 and _phase_t > 5.0 and not _pushed:
		_banner("%s蹬不动了" % who(rider), P.INK, y)
	elif not _mine() and phase != "swap" and _phase_t < 5.0:
		_banner("车往左歪，你就往右坐", P.INK, y)
	elif phase == "down" and _mine() and _phase_t < 3.5:
		_banner("不用蹬了，往下滑", P.INK, y)


## 快到坎了：差谁没喊
func _bump_words() -> String:
	if yell[my_role] and yell[other()]:
		return "一块儿喊着，别停！"
	return "坎快到了，等%s一块儿喊" % who(other()) if yell[my_role] else "前头就是那道坎，喊！"


## 下一段谁蹬（换人的时候 rider 已经是下一个了）
func _next_name() -> String:
	return "你" if rider == my_role else who(rider)


# ---- 平的（机器扛不住 3D 的时候）：一道坡，一辆车，两个人 ----

func _draw_flat() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	var slope := -0.09 if phase == "up" else (0.0 if phase == "swap" else 0.09)
	var c := Vector2(size.x / 2.0, size.y * 0.66)
	var fly := 150.0 * sin(PI * clampf((_t - _hop_t) / HOP, 0.0, 1.0)) + 26.0 * sin(PI * clampf((_t - _jolt_t) / 0.25, 0.0, 1.0))
	draw_set_transform(c, slope)
	draw_rect(Rect2(-size.x, 0, size.x * 2.0, size.y), NIGHT.lightened(0.14))
	draw_line(Vector2(-size.x, 0), Vector2(size.x, 0), Color(P.PAPER_HI, 0.7), 7.0)
	for i in 9:
		var x := fposmod(i * 280.0 - pos * 230.0, 2520.0) - 1260.0
		draw_line(Vector2(x, 0), Vector2(x + 140.0, -420.0), NIGHT.lightened(0.24), 16.0)
		draw_line(Vector2(x + 140.0, -420.0), Vector2(x + 280.0, 0), NIGHT.lightened(0.24), 16.0)
	if bump > 0.0 and phase == "down":
		var bx := (bump - pos) * 230.0
		Paper.fill(get_canvas_item(), PackedVector2Array([Vector2(bx - 60, 0), Vector2(bx, -26), Vector2(bx + 60, 0)]), Color(P.PAPER_HI, 0.8))
	draw_set_transform(c - Vector2(0, fly), slope + (1.2 if _crash_t >= 0.0 else tilt * 0.35))
	for x: float in [-120.0, 120.0]:
		draw_arc(Vector2(x, -76.0), 72.0, 0, TAU, 48, P.PAPER_HI, 9.0, true)
		for k in 3:
			var d := Vector2.from_angle(pos * 3.0 + k * PI / 3.0) * 68.0
			draw_line(Vector2(x, -76.0) - d, Vector2(x, -76.0) + d, Color(P.PAPER_HI, 0.6), 3.0)
	draw_polyline(PackedVector2Array([Vector2(-120, -76), Vector2(-14, -76), Vector2(80, -190), Vector2(-40, -190), Vector2(-14, -76)]), P.QING, 12.0, true)
	draw_polyline(PackedVector2Array([Vector2(120, -76), Vector2(76, -230), Vector2(40, -240)]), P.QING, 12.0, true)
	for r in ["mei" if rider == "qing" else "qing", rider]:
		var front: bool = r == rider
		var hip := Vector2(-40.0 if front else -126.0, -205.0 if front else -170.0)
		if off and not front:
			hip.x -= 130.0
		var top := hip + Vector2(34.0 if front else lean * 40.0, -130.0)
		var col: Color = P.role_color(r)
		draw_line(hip, top, col, 62.0, true)
		draw_circle(top + Vector2(6, -66), 48.0, Color("#F0CFAE"), true, -1.0, true)
		draw_arc(top + Vector2(6, -66), 40.0, PI, TAU, 24, P.INK, 24.0, true)
		draw_line(top + Vector2(0, 24), Vector2(40, -238) if front else top + Vector2(76, 34), col.lightened(0.15), 24.0, true)
	draw_set_transform(Vector2.ZERO)
