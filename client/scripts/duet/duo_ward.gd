extends "res://scripts/duet/duo_stage.gd"
## 双人戏「后半夜」（五十来岁，两个人在病房外头守着）：手指头按着就是醒着，松了就合上眼靠过去。规则在 server/src/duo_ward.ts。
## 按着往对方那边划一下：醒着的递一杯热水，睡着的把衣服给 TA 盖上。自己困了，眼皮自己往下掉；睡着了眼前是黑的，只听得见。
## 护士出来那一趟，睡着的那个不知道说了什么：得问。

const Hall := preload("res://scripts/duet/ward_hall.gd")

const SWIPE := 130.0           ## 往对方那边划这么远算递过去
const CUP_REST := 4.0
const SAY := 2.6
const FROM_H := 1.0            ## 从夜里一点守到五点半
const TO_H := 5.5
const DARK := Color("#0D0E1A")
const SEALS := {"owed": "换过来守", "both": "天亮了", "lean": "胳膊麻了", "turns": "轮着守的", "blanket": "谁盖的？"}

var phase := "night"
var night := 0.0               ## 过了几成
var night_secs := 42.0
var tired := {"qing": 0.3, "mei": 0.3}
var asleep := {"qing": false, "mei": false}
var coat := {"qing": false, "mei": false}
var cups := {"qing": 0, "mei": 0}
var heard := false
var came := false
var blanket := false
var naps := {}
var owed := ""                 ## 上一世守了一宿的那个：这回先困

var _on := false               ## 我按着
var _from := Vector2.ZERO
var _armed := true
var _lid := 0.0                ## 眼皮掉下来几成
var _give_t := -9.0
var _sleep_t := {"qing": -9.0, "mei": -9.0}
var _wake_t := -9.0
var _say := []                 ## [哪句, 什么时候, 贴谁, 颜色]
var _sense := []               ## 睡着的时候觉出来的：[哪句, 什么时候]
var _phase_t := 0.0
var _gave := false             ## 递过一回了，不用再教


func _make_set() -> DuoSet:
	return Hall.new(my_role, season)


func _set_up() -> void:
	_feed()
	for r in ["qing", "mei"]:
		if coat[r]:
			(back as Hall).cover(r)
	if phase == "dawn":
		(back as Hall).daybreak(blanket)


func _feed() -> void:
	if back == null:
		return
	var h := back as Hall
	h.asleep = asleep
	h.tired = tired
	h.night = night


## 对方在屏幕哪边：小满坐左边，阿蘅坐右边
func _toward() -> float:
	return 1.0 if my_role == "qing" else -1.0


# ----------------------------------------------------------------------
# 服务器来的
# ----------------------------------------------------------------------

func _full(f: Dictionary) -> void:
	var was := phase
	phase = str(f.get("phase", "night"))
	night_secs = float(f.get("night", night_secs))
	_nums(f.get("s"))
	for r in ["qing", "mei"]:
		asleep[r] = bool(_dict(f.get("asleep")).get(r, false))
		coat[r] = bool(_dict(f.get("coat")).get(r, false))
		cups[r] = int(_dict(f.get("cups")).get(r, 0))
	heard = bool(f.get("heard", false))
	came = bool(f.get("came", false))
	blanket = bool(f.get("blanket", false))
	naps = _dict(f.get("naps"))
	owed = str(f.get("owed", ""))
	if phase != was:
		_phase_t = 0.0
		_say.clear()
		_sense.clear()
		cue.emit("page", -6.0, 0.8)
	if back != null:
		_set_up()


func _nums(s: Variant) -> void:
	if s is Array and s.size() == 3:
		night = float(s[0]) / 100.0
		tired[my_role] = float(s[1]) / 100.0
		tired[other()] = float(s[2]) / 100.0


func _msg(d: Dictionary) -> void:
	if d.has("s"):
		_nums(d.s)
	elif d.has("asleep"):
		var r := str(d.r)
		asleep[r] = bool(d.asleep)
		if asleep[r]:
			_sleep_t[r] = _t
			if r == my_role:
				_on = false
			elif not asleep[my_role]:
				cue.emit("tap", -12.0, 0.6)
				buzz.emit(60)     # 肩膀上沉了一下
		elif r == my_role:
			_wake_t = _t
			_sense.clear()
			cue.emit("tap", -10.0, 0.8)
	elif d.has("coat"):
		var to := str(d.coat)
		coat[to] = true
		cue.emit("page", -8.0, 0.7)
		if back != null:
			(back as Hall).cover(to)
		if to == my_role:
			_sense = ["肩膀上沉了一下，暖和了。", _t]
			buzz.emit(60)
	elif d.has("cup"):
		var by := str(d.r)
		cups[by] = int(d.cup)
		cue.emit("act_water", -8.0, 1.0)
		if by == my_role:
			_gave = true
		else:
			buzz.emit(50)
			_say = [["喝口热的", "再喝一口", "给"][int(d.cup) % 3], _t, by]
		if back != null:
			(back as Hall).give_cup("mei" if by == "qing" else "qing")
	elif d.has("hush"):   # 睡着的时候护士来过
		_sense = ["有人在边上小声说话，听不清。", _t]
	elif d.has("nurse"):
		heard = true
		came = true
		_say = ["烧退了，睡稳了", _t, "nurse"]
		cue.emit("act_knock", -8.0, 1.4)
		buzz.emit(80)
		if back != null:
			(back as Hall).door = 1.0


# ----------------------------------------------------------------------
# 手指头
# ----------------------------------------------------------------------

func _press(p: Vector2) -> void:
	if phase != "night" or asleep[my_role] and _t - float(_sleep_t[my_role]) < 1.2:
		return
	_on = true
	_from = p
	_armed = true
	said.emit({"on": true})


func _drag(p: Vector2) -> void:
	if not _on or phase != "night":
		return
	var far := (p.x - _from.x) * _toward()
	if far < SWIPE * 0.4:
		_armed = true
	if far < 0.0:
		_from = p
	if _armed and far > SWIPE and not asleep[my_role] and _can_give():
		_armed = false
		_from = p
		_give_t = _t
		said.emit({"give": 1})


func _release(_p: Vector2) -> void:
	if _on:
		_on = false
		said.emit({"on": false})


func _can_give() -> bool:
	if asleep[other()]:
		return not coat[other()]
	return _t - _give_t > CUP_REST


func _scene_tick(delta: float) -> void:
	_phase_t += delta
	if phase == "night" and both_ready():
		night = minf(1.0, night + delta / night_secs)
		if not asleep[my_role]:
			tired[my_role] = minf(1.0, float(tired[my_role]) + delta / 17.0)
	var want := 0.0
	if phase == "night" and ending == "":
		if asleep[my_role]:
			want = 1.0
		else:
			var k := clampf((float(tired[my_role]) - 0.45) / 0.55, 0.0, 1.0)
			want = k * k * (0.50 + 0.10 * sin(_t * 1.7))
			if not _on and opened:
				want = maxf(want, 0.42)
	_lid = lerpf(_lid, want, 1.0 - exp(-(3.0 if want > _lid else 9.0) * delta))
	_feed()


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _scene_draw() -> void:
	if back == null:
		_draw_wait()
	if not both_ready():
		return
	_draw_lids()
	_draw_clock()
	if ending != "":
		_seal(size * Vector2(0.80, 0.26), str(SEALS.get(ending, "")), P.OVERLAP, over_t, 120)
		return
	if phase == "dawn":
		_draw_dawn()
		return
	if asleep[my_role]:
		_draw_sleep()
	else:
		_draw_say()
		_draw_words()


## 眼皮：上下两道弧往中间合
func _draw_lids() -> void:
	if _lid < 0.01:
		return
	var h := size.y * 0.5 * _lid * 1.12
	var bow := size.y * 0.16 * (1.0 - _lid)
	for up: bool in [true, false]:
		var pts := PackedVector2Array()
		for i in 25:
			var u := i / 24.0
			var y := h - bow * sin(u * PI) + (24.0 if _lid < 0.98 else 0.0) * -sin(u * PI)
			y = maxf(y, 1.0 + 3.0 * absf(u - 0.5))
			pts.append(Vector2(size.x * u, y if up else size.y - y))
		var edge := pts.duplicate()
		pts.append(Vector2(size.x, -20.0 if up else size.y + 20.0))
		pts.append(Vector2(0.0, -20.0 if up else size.y + 20.0))
		if h > 2.0:
			draw_colored_polygon(pts, DARK)
			draw_polyline(edge, Color(DARK, 0.5), 26.0, true)


## 墙上的钟：几点了
func _hour() -> String:
	var h := lerpf(FROM_H, TO_H, night)
	var n: String = ["零", "一", "两", "三", "四", "五", "六"][int(h)]
	var q := int(fmod(h, 1.0) * 4.0)
	return "夜里%s点%s" % [n, ["", "一刻", "半", "三刻"][q]] if h < 5.0 else "清早五点%s" % ["", "一刻", "半", "三刻"][q]


func _draw_clock() -> void:
	var side := Kit.safe_sides(self)
	var c := Vector2(side.x + 120.0, 120.0)
	var pale: bool = asleep[my_role] and phase == "night"
	var ink := Color(P.PAPER_HI, 0.35) if pale else P.INK
	if not pale:
		draw_circle(c, 58.0, P.PAPER_HI, true, -1.0, true)
	draw_arc(c, 58.0, 0.0, TAU, 48, ink, 6.0, true)
	var h := lerpf(FROM_H, TO_H, night)
	draw_line(c, c + Vector2.from_angle(h / 12.0 * TAU - PI / 2.0) * 28.0, ink, 8.0, true)
	draw_line(c, c + Vector2.from_angle(fmod(h, 1.0) * TAU - PI / 2.0) * 44.0, ink, 5.0, true)
	if not pale:
		Paper.slab(get_canvas_item(), Rect2(c + Vector2(66, -26), Vector2(210, 54)), P.PAPER_HI)
		Kit.text(self, c + Vector2(84, 12), _hour(), P.FS_LABEL, P.INK)


## 睡着了：黑的，一圈一圈的呼吸；外头的动静只觉得出来
func _draw_sleep() -> void:
	var a := clampf((_lid - 0.8) / 0.2, 0.0, 1.0)
	var c := size * Vector2(0.5, 0.5)
	for r in ["qing", "mei"]:
		if r != my_role and not asleep[r]:
			continue
		var u := fmod(_t * 0.28 + (0.0 if r == my_role else 0.5), 1.0)
		var at := c + Vector2((-1.0 if r == "qing" else 1.0) * 90.0 if asleep[other()] else 0.0, 0.0)
		draw_arc(at, 60.0 + 190.0 * u, 0.0, TAU, 64, Color(P.role_color(r), 0.55 * a * (1.0 - u)), 6.0, true)
		draw_circle(at, 26.0 + 10.0 * sin(u * PI), Color(P.role_color(r), 0.8 * a), true, -1.0, true)
	var s := "睡着了"
	if _sense.size() == 2 and _t - float(_sense[1]) < 4.5:
		s = str(_sense[0])
	elif _t - float(_sleep_t[my_role]) > 6.0:
		s = "按住，就醒了"
	var f := P.serif()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
	draw_string(f, c + Vector2(-w / 2.0, 330.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(P.PAPER_HI, 0.85 * a))


func _draw_say() -> void:
	if _say.size() != 3:
		return
	var k := _t - float(_say[1])
	if k > SAY + (1.2 if str(_say[2]) == "nurse" else 0.0):
		return
	var who_said := str(_say[2])
	var s := str(_say[0])
	var f := P.serif()
	var fs := int(56 * (1.0 + 0.3 * pow(1.0 - clampf(k / 0.14, 0.0, 1.0), 2.0)))
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := size * Vector2(0.80, 0.34)
	var col := P.OVERLAP
	if who_said != "nurse":
		col = P.role_color(who_said)
		p = _head_at(who_said) + Vector2(-tw - 120.0 if who_said == "qing" else 120.0, -10.0)
	p = p.clamp(Vector2(40, 250), size - Vector2(tw + 40.0, 300))
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 20, P.PAPER_HI)
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	if who_said == "nurse":
		Paper.slab(get_canvas_item(), Rect2(p + Vector2(-8, 14), Vector2(260, 46)), P.PAPER_HI)
		Kit.text(self, p + Vector2(8, 46), "护士探出头来说的", P.FS_LABEL, P.INK)


func _head_at(r: String) -> Vector2:
	if back != null:
		return back.on_screen(((back as Hall).who[r] as Node3D).global_position + Vector3(0.0, 1.55, 0.0))
	return size * Vector2(0.42 if r == "qing" else 0.58, 0.45)


func _draw_words() -> void:
	var y := 0.90
	var ta := who(other())
	if owed != "" and _phase_t < 7.0 and not asleep[other()]:
		_banner("上辈子是你守的。困了就睡，这回有%s" % ta if owed == my_role else "上辈子%s守了一宿。这回你来守" % ta, P.OVERLAP, 0.10)
	if not _on:
		_banner("手指头按着，就是醒着", P.INK, y)
	elif asleep[other()] and not coat[other()]:
		_banner("%s睡着了。往%s那边划一下，把衣服给 TA 盖上" % [ta, "右" if _toward() > 0.0 else "左"], P.OVERLAP, y)
		_draw_arrow()
	elif asleep[other()]:
		if _t - float(_sleep_t[other()]) < 9.0:
			_banner("别动，让%s睡会儿" % ta, P.INK, y)
	elif float(tired[other()]) > 0.6 and _can_give():
		_banner("%s困了。往%s那边划一下，递杯热水" % [ta, "右" if _toward() > 0.0 else "左"], P.OVERLAP, y)
		_draw_arrow()
	elif float(tired[my_role]) > 0.75:
		_banner("撑不住就松手，靠着%s睡会儿" % ta, P.INK, y)


func _draw_arrow() -> void:
	var d := _toward()
	var c := size * Vector2(0.5, 0.79) + Vector2(d * (fmod(_t * 0.9, 1.0) * 90.0 - 45.0), 0.0)
	var a := sin(fmod(_t * 0.9, 1.0) * PI)
	for i in 3:
		var x := c + Vector2(d * (i * 34.0 - 34.0), 0.0)
		draw_polyline(PackedVector2Array([x + Vector2(-14 * d, -28), x + Vector2(14 * d, 0), x + Vector2(-14 * d, 28)]), Color(P.PAPER_HI, a), 11.0, true)


## 天亮了：睡着的时候有过什么，这会儿才知道
func _draw_dawn() -> void:
	var lines: Array = []
	if blanket:
		lines.append("身上多了一条毯子")
	elif coat[my_role] and not _slept(my_role).is_empty():
		lines.append("身上盖着%s的衣服" % who(other()))
	elif coat[other()]:
		lines.append("胳膊麻了，没敢动")
	if came and not heard:
		lines.append("夜里护士来过，说了什么，得问%s" % who(other()) if not blanket else "夜里护士来过没有，谁也不知道")
	if lines.is_empty():
		lines.append("天亮了")
	var f := P.serif()
	for i in lines.size():
		var k := clampf((_phase_t - 0.8 - i * 1.3) / 0.5, 0.0, 1.0)
		var w := f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
		var p := Vector2((size.x - w) / 2.0, size.y * (0.83 + 0.08 * i))
		draw_string_outline(f, p, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 58, 20, Color(P.PAPER_HI, k))
		draw_string(f, p, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 58, Color(P.INK, k))


func _slept(r: String) -> Array:
	return naps.get(r, [])


## 结算卡上头：这一夜，两个人各睡了哪几段
static func result(box: Container, keep: Dictionary, p_names: Dictionary) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(980, 250)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var x0 := 150.0
		var w := 800.0
		var total := maxf(1.0, float(keep.get("night", 42)) * 10.0)
		var f := P.font()
		for h in [1, 2, 3, 4, 5]:
			var x: float = x0 + w * (h - FROM_H) / (TO_H - FROM_H)
			c.draw_line(Vector2(x, 40), Vector2(x, 200), Color(P.INK, 0.14), 3.0)
			c.draw_string(f, Vector2(x - 24.0, 28), "%d 点" % h, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.INK_SOFT)
		var i := 0
		for r in ["qing", "mei"]:
			var y := 56.0 + 78.0 * i
			i += 1
			Kit.text(c, Vector2(10, y + 38), str(p_names.get(r, "")), P.FS_LABEL, P.INK_MID)
			Paper.fill(c.get_canvas_item(), Paper.outline(Rect2(x0, y, w, 54), 3.0), P.role_color(r))
			for n: Array in _dict(keep.get("naps")).get(r, []):
				var a := x0 + w * float(n[0]) / total
				var b := x0 + w * float(n[1]) / total
				c.draw_rect(Rect2(a, y + 4.0, b - a, 46.0), P.INK)
				if b - a > 60.0:
					c.draw_string(f, Vector2((a + b) / 2.0 - 14.0, y + 38.0), "睡", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.PAPER_HI)
		var nx := x0 + w * float(keep.get("nurse", 0)) / total
		c.draw_line(Vector2(nx, 48), Vector2(nx, 204), P.MEI, 5.0)
		var n_heard: Array = keep.get("heard", [])
		var s := "护士来过，没人听见" if n_heard.is_empty() else ("护士来过，都听见了" if n_heard.size() == 2 else "护士来过，只有%s听见了" % str(p_names.get(n_heard[0], "")))
		var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
		c.draw_string(f, Vector2(clampf(nx - tw / 2.0, 0.0, 980.0 - tw), 240), s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.MEI))
	box.add_child(c)


# ---- 平的（机器扛不住 3D 的时候） ----

func _draw_flat() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#3B4A52").lerp(Color("#C9B79A"), clampf(night - 0.75, 0.0, 0.25) * 4.0 if phase == "night" else 1.0))
	draw_rect(Rect2(0, size.y * 0.52, size.x, size.y * 0.2), Color("#5F8478"))
	draw_rect(Rect2(size.x * 0.28, size.y * 0.72, size.x * 0.44, 26), Color("#8A6238"))
	for r in ["qing", "mei"]:
		var o := "mei" if r == "qing" else "qing"
		var x: float = size.x * (0.43 if r == "qing" else 0.57)
		var to := 1.0 if r == "qing" else -1.0
		var tip := 0.24 * to if asleep[r] else 0.0
		draw_set_transform(Vector2(x, size.y * 0.72), tip)
		draw_colored_polygon(PackedVector2Array([Vector2(-105, 0), Vector2(-95, -190), Vector2(-50, -230), Vector2(50, -230), Vector2(95, -190), Vector2(105, 0)]), P.role_color(r))
		draw_circle(Vector2(0, -290), 62.0, P.role_color(r).lerp(P.PAPER_HI, 0.5), true, -1.0, true)
		if coat[r]:
			draw_rect(Rect2(-110, -170, 220, 170), P.role_color(o).darkened(0.2))
		draw_set_transform(Vector2.ZERO)
