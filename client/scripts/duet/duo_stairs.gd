extends "res://scripts/duet/duo_stage.gd"
## 双人戏「下楼」（七十来岁，三层楼梯）：一个扶着，一个靠着，从头到底不换手。规则在 server/src/duo_stairs.ts。
## 手指头按着：扶着的是把胳膊伸给 TA，靠着的是搭上去；按着往下划，下一级。
## 点一下：靠着的拍一下手，楼道灯就亮；歇着的时候，扶着的点一下是给 TA 捶腿。到了缓台往上划，坐下歇会儿。
## 膝盖疼不疼，只有靠着的那个看得见；扶着的只看得见 TA 皱没皱眉头。

const Well := preload("res://scripts/duet/stairs_well.gd")

const SWIPE := 100.0           ## 往下（往上）划这么远算一下
const TAP := 0.28              ## 这么快就抬起来、没怎么动，算点一下
const SEALS := {"swap": "换过来走的", "one": "一口气", "rest": "到楼下了", "fast": "走慢点", "wall": "搭上了"}

var phase := "down"
var arm := "qing"
var n := {"qing": 0, "mei": 0}
var on := {"qing": false, "mei": false}
var sit := false
var flight := 6
var all := 18
var rests: Array = []
var light := 1.0               ## 灯还亮几成
var ache := 0.12               ## 靠着的：膝盖真有多疼；扶着的：皱眉头的几档

var swapped := false           ## 上一世下过的：最后一层换过来扶了

var _from := Vector2.ZERO
var _press_t := -9.0
var _moved := false
var _armed := true
var _phase_t := 0.0
var _say := []                 ## [哪句, 什么时候, 谁]
var _mem := {}                 ## 歇着的时候说起的那件：{title, age, at}
var _mem_t := -9.0
var _clap_t := -9.0
var _rub_t := -9.0
var _sore_t := -9.0
var _step_t := -9.0
var _stepped := 0              ## 我下了几级：头几级才教
var _asked := false
var _swap_t := -9.0


func _make_set() -> DuoSet:
	return Well.new(my_role, season)


func _set_up() -> void:
	_feed()
	(back as Well).snap()


func _feed() -> void:
	if back == null:
		return
	var w := back as Well
	w.arm = arm
	w.n = n
	w.on = on
	w.flight = flight
	w.light = light
	w.ache = ache if my_role != arm else ache * 0.9
	w.sit = sit
	w.outside = phase == "out"


func mine() -> bool:
	return my_role == arm


func leaner() -> String:
	return "mei" if arm == "qing" else "qing"


# ----------------------------------------------------------------------
# 服务器来的
# ----------------------------------------------------------------------

func _full(f: Dictionary) -> void:
	var was := phase
	phase = str(f.get("phase", "down"))
	arm = str(f.get("arm", lead))
	var turned: bool = bool(f.get("swapped", false)) and not swapped
	swapped = bool(f.get("swapped", false))
	flight = int(f.get("flight", flight))
	all = int(f.get("all", all))
	sit = bool(f.get("sit", false))
	rests = f.get("rests", [])
	for r in ["qing", "mei"]:
		n[r] = int(_dict(f.get("n")).get(r, 0))
		on[r] = bool(_dict(f.get("on")).get(r, false))
	_nums(f.get("s"))
	if sit and not rests.is_empty():
		_mem = rests[-1]
		_mem_t = _t
	if phase != was:
		_phase_t = 0.0
		_say.clear()
		cue.emit("page", -5.0, 1.1)
	if turned and got and int(n.qing) == flight * 2:
		_say = ["来，换我扶你", _t, arm]
		_swap_t = _t
		_stepped = 0
		cue.emit("pass", 0.0, 1.1)
		buzz.emit(120)
	if back != null:
		_feed()


func _nums(s: Variant) -> void:
	if s is Array and s.size() == 2:
		light = float(s[0]) / 100.0
		ache = float(s[1]) / 100.0


func _msg(d: Dictionary) -> void:
	if d.has("s"):
		_nums(d.s)
	elif d.has("on"):
		on[str(d.r)] = bool(d.on)
		if bool(d.on):
			buzz.emit(30)
	elif d.has("n"):
		var r := str(d.r)
		n[r] = int(d.n)
		_step_t = _t
		cue.emit("tap", -7.0, 0.62 if r == arm else 0.74)
		if r == my_role:
			_stepped += 1
		if bool(d.get("jerk", false)):
			if back != null:
				(back as Well).yank = 1.0
			cue.emit("shake", -8.0, 0.8)
			buzz.emit(140 if not mine() else 60)
			_say = [["哎，慢点儿", "你等等我", "慢点，慢点"][int(d.n) % 3], _t, leaner()]
		elif bool(d.get("wall", false)):
			_say = [["我自己行", "不用扶"][int(d.n) % 2], _t, leaner()] if on[arm] else ["胳膊呢？", _t, leaner()]
		elif r == arm and not mine():
			buzz.emit(30)
	elif d.has("clap"):
		light = 1.0
		_clap_t = _t
		cue.emit("act_knock", -5.0, 1.5)
	elif d.has("rub"):
		_rub_t = _t
		cue.emit("tap", -9.0, 0.5)
		if back != null:
			(back as Well).rub = 1.0
		if not mine():
			buzz.emit(40)
	elif d.has("sore"):
		_sore_t = _t
		buzz.emit(160)
	elif d.has("rest"):
		sit = true
		_mem = _dict(d.rest)
		_mem_t = _t
		rests.append(_mem)
		_say = ["歇会儿" if str(d.by) != arm else "坐会儿吧", _t, str(d.by)]
		cue.emit("page", -8.0, 0.8)
	elif d.has("up"):
		sit = false
		_say = ["走吧", _t, leaner()]
		cue.emit("tap", -8.0, 0.9)


# ----------------------------------------------------------------------
# 手指头
# ----------------------------------------------------------------------

func _press(p: Vector2) -> void:
	if phase != "down":
		return
	if _can_swap() and _swap_rect().grow(14.0).has_point(p):
		said.emit({"swap": 1})
		return
	_from = p
	_press_t = _t
	_moved = false
	_armed = true
	on[my_role] = true
	said.emit({"on": true})


func _drag(p: Vector2) -> void:
	if phase != "down" or not on[my_role]:
		return
	var far := p.y - _from.y
	if absf(far) > SWIPE * 0.35:
		_moved = true
	if _armed and far > SWIPE:
		_armed = false
		_from = p
		said.emit({"step": 1})
	elif _armed and far < -SWIPE and _can_rest():
		_armed = false
		_from = p
		said.emit({"rest": 1})
	elif not _armed and p.y < _from.y - SWIPE * 0.3:    # 手指头往回抬一点，就能再划下一级
		_from = p
		_armed = true
	elif not _armed and p.y > _from.y:
		_from = p


func _release(_p: Vector2) -> void:
	if not on[my_role]:
		return
	on[my_role] = false
	said.emit({"on": false})
	if not _moved and _t - _press_t < TAP and (not mine() or sit):
		said.emit({"tap": 1})


func landing() -> bool:
	return n.qing == n.mei and int(n.qing) > 0 and int(n.qing) < all and int(n.qing) % flight == 0


func _can_rest() -> bool:
	return landing() and not sit and (rests.is_empty() or int((rests[-1] as Dictionary).get("at", 0)) != int(n.qing))


## 上一世下过的，第二个缓台上：能换过来了（还没换过）
func _may_swap() -> bool:
	return again and not swapped and landing() and int(n.qing) == flight * 2


## 靠着的那个坐着的时候，摆「换我扶你」
func _can_swap() -> bool:
	return sit and not mine() and _may_swap() and phase == "down" and ending == ""


func _swap_rect() -> Rect2:
	return Rect2(Vector2(size.x - Kit.safe_sides(self).y - 480.0, size.y * 0.60), Vector2(400, 150))


func _scene_tick(delta: float) -> void:
	_phase_t += delta
	if phase == "down" and both_ready():
		light = maxf(0.0, light - delta / 9.0)
	_feed()


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _scene_draw() -> void:
	if back == null:
		_draw_wait()
	if not both_ready():
		return
	_draw_ladder()
	if ending != "":
		_seal(size * Vector2(0.76, 0.30), str(SEALS.get(ending, "")), P.MEI if ending == "fast" else P.OVERLAP, over_t, 124)
		return
	if phase == "out":
		_line("外头太阳正好", size.y * 0.86, clampf(_phase_t / 0.6, 0.0, 1.0), 64)
		return
	if not mine():
		_draw_knee()
	_draw_clap()
	if sit:
		_draw_memory()
	if _can_swap():
		_draw_swap()
	_draw_say()
	_draw_words()


func _draw_swap() -> void:
	var r := _swap_rect()
	r.position.y -= 6.0 * absf(sin(_t * 3.0))
	Paper.sheet(get_canvas_item(), r, P.role_color(my_role), P.PAPER_HI, Color(P.INK, 0.5), Vector2(6, 9), 4.0)
	var f := P.display()
	var w := f.get_string_size("换我扶你", HORIZONTAL_ALIGNMENT_LEFT, -1, 62).x
	draw_string(f, r.get_center() + Vector2(-w / 2.0, 22.0), "换我扶你", HORIZONTAL_ALIGNMENT_LEFT, -1, 62, P.PAPER_HI)


## 左边一道小楼梯：三跑，两个人各走到第几级
func _draw_ladder() -> void:
	var side := Kit.safe_sides(self)
	var o := Vector2(side.x + 56.0, 70.0)
	var w := 17.0
	var h := 13.0
	Paper.slab(get_canvas_item(), Rect2(o - Vector2(24, 34), Vector2(w * flight + 76.0, h * all + 104.0)), P.PAPER_HI)
	for k in 3:
		var pts := PackedVector2Array()
		var flip := k % 2 == 1
		for i in flight + 1:
			var x := w * (flight - i if flip else i) + 12.0
			var y := h * (k * flight + i) + k * 14.0
			if i > 0:
				pts.append(o + Vector2(x, y - h))
			pts.append(o + Vector2(x, y))
		draw_polyline(pts, P.INK, 4.0, true)
	for r: String in [arm, leaner()]:
		draw_circle(_on_ladder(int(n[r]), o, w, h) + Vector2(5.0 if r == arm else -9.0, -9), 9.0, P.role_color(r), true, -1.0, true)
	for m: Dictionary in rests:
		var p := _on_ladder(int(m.get("at", 0)), o, w, h)
		draw_arc(p + Vector2(0, -9), 17.0, 0.0, TAU, 24, P.OVERLAP, 4.0, true)


func _on_ladder(k: int, o: Vector2, w: float, h: float) -> Vector2:
	var f := clampi((k - 1) / flight, 0, 2)
	var i := k - f * flight
	return o + Vector2(w * (flight - i if f % 2 == 1 else i) + 12.0, h * k + f * 14.0)


## 靠着的那个自己看得见的：膝盖，一圈一圈往外疼
func _draw_knee() -> void:
	var side := Kit.safe_sides(self)
	var c := Vector2(size.x - side.y - 150.0, 150.0)
	var hot: Color = P.PAPER_DARK.lerp(P.MEI, clampf(ache * 1.15, 0.0, 1.0))
	draw_circle(c, 82.0, P.PAPER_HI, true, -1.0, true)
	draw_arc(c, 82.0, 0.0, TAU, 48, P.INK, 5.0, true)
	for i in 3:
		var u := fmod(_t * (0.5 + ache) + i / 3.0, 1.0)
		if ache > 0.3:
			draw_arc(c, 26.0 + 46.0 * u, 0.0, TAU, 40, Color(P.MEI, (1.0 - u) * ache), 6.0, true)
	draw_polyline(PackedVector2Array([c + Vector2(-34, -50), c + Vector2(8, -2), c + Vector2(-16, 54)]), P.INK, 24.0, true)
	draw_circle(c + Vector2(8, -2), 20.0, hot, true, -1.0, true)
	var s := "不疼" if ache < 0.25 else ("有点儿疼" if ache < 0.5 else ("疼" if ache < 0.8 else "迈不动了"))
	Paper.slab(get_canvas_item(), Rect2(c + Vector2(-90, 92), Vector2(180, 54)), P.MEI if ache > 0.8 else P.PAPER_HI)
	var f := P.font()
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
	draw_string(f, c + Vector2(-tw / 2.0, 130), s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.PAPER_HI if ache > 0.8 else P.INK)


## 拍了一下手：从手上往外一圈
func _draw_clap() -> void:
	var k := (_t - _clap_t) / 0.5
	if k < 0.0 or k > 1.0:
		return
	var at := _head_at(leaner()) + Vector2(40, 190)
	for i in 9:
		var d := Vector2.from_angle(TAU * i / 9.0 + 0.3)
		draw_line(at + d * (40.0 + 50.0 * k), at + d * (66.0 + 80.0 * k), Color(P.PAPER_HI, 1.0 - k), 9.0, true)


## 坐下来说起的那件事：贴着靠着的那个，一张小纸
func _draw_memory() -> void:
	var title := str(_mem.get("title", ""))
	var k := clampf((_t - _mem_t - 0.9) / 0.4, 0.0, 1.0)
	if k <= 0.0:
		return
	var f := P.serif()
	var top := "%d 岁那年" % int(_mem.get("age", 0)) if title != "" else "什么也没说"
	var body := title if title != "" else "坐一会儿"
	var w := maxf(f.get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, -1, 76).x, 260.0) + 110.0
	# 靠右边、膝盖那张表底下：坐着的两个人在正中，别压着脸
	var at := Vector2(size.x - w - 60.0 - Kit.safe_sides(self).y, size.y * 0.33 + 40.0 * (1.0 - ease(k, 0.3)))
	draw_set_transform(at, -0.02, Vector2.ONE)
	Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, Vector2(w, 220)), Color(P.PAPER_HI, k), Color(P.INK, k), Color(P.role_color(leaner()), k), Vector2(8, 9), 4.0)
	draw_string(P.font(), Vector2(52, 74), top, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, Color(P.INK_MID, k))
	draw_string(f, Vector2(52, 162), body, HORIZONTAL_ALIGNMENT_LEFT, -1, 76, Color(P.INK, k))
	draw_set_transform(Vector2.ZERO)


func _head_at(r: String) -> Vector2:
	if back != null:
		return back.on_screen(((back as Well).who[r] as Node3D).global_position + Vector3(0.0, 2.05, 0.0))
	var u := float(int(n[r]) % flight) / flight
	return size * Vector2(0.36 + 0.3 * u, 0.34 + 0.24 * u)


func _draw_say() -> void:
	if _say.size() != 3 or _t - float(_say[1]) > 2.2:
		return
	var k := _t - float(_say[1])
	var s := str(_say[0])
	var r := str(_say[2])
	var f := P.serif()
	var fs := int(58 * (1.0 + 0.3 * pow(1.0 - clampf(k / 0.14, 0.0, 1.0), 2.0)))
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := (_head_at(r) + Vector2(-tw - 60.0 if r == leaner() else 60.0, -30.0)).clamp(Vector2(260, 160), size - Vector2(tw + 40.0, 300))
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 20, P.PAPER_HI)
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.role_color(r))


func _line(s: String, y: float, k: float, fs: int) -> void:
	var f := P.serif()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2((size.x - w) / 2.0, y)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 20, Color(P.PAPER_HI, k))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.INK, k))


## 底下那条「现在该干什么」：[哪句, 底色, 箭头朝哪（1 下 -1 上 0 没有）]
func words() -> Array:
	var ta := who(other())
	var dark := light <= 0.0
	if _t - _swap_t < 2.6:
		return ["最后六级，换%s扶%s" % (["你", ta] if mine() else [ta, "你"]), P.OVERLAP, 0]
	if sit and _may_swap() and not mine():
		return ["歇好了就站起来，换你扶%s" % ta, P.OVERLAP, 0]
	if sit:
		if mine():
			return ["点一下，给%s捶捶腿" % ta, P.OVERLAP, 0]
		return ["缓过来了就往下划，起身" if ache < 0.2 else "坐着，膝盖慢慢就不疼了", P.OVERLAP if ache < 0.2 else P.INK, 1 if ache < 0.2 else 0]
	if dark:
		return ["灯灭了，等%s拍一下手" % ta, P.INK, 0] if mine() else ["灯灭了。点一下，拍拍手", P.MEI, 0]
	if _can_rest() and (_may_swap() or (ache > 0.45 if not mine() else ache >= 0.5)):
		return ["往上划，让%s坐会儿" % ta if mine() else "往上划，坐下歇会儿", P.OVERLAP, -1]
	if not on[my_role]:
		return ["按住，把胳膊伸给%s" % ta if mine() else "按住，搭着%s的胳膊" % ta, P.role_color(my_role), 0]
	if mine():
		if int(n[arm]) > int(n[leaner()]):
			return ["站住，等%s下来" % ta, P.INK, 0]
		return ["按着往下划，先下一级", P.role_color(my_role), 1]
	if ache >= 0.99:
		return ["疼得迈不动，站一会儿", P.MEI, 0]
	if int(n[arm]) > int(n[leaner()]):
		return ["%s在下头站稳了，往下划" % ta, P.role_color(my_role), 1]
	return ["搭着，等%s先下" % ta, P.INK, 0]


func _draw_words() -> void:
	var w := words()
	_banner(str(w[0]), w[1], 0.90)
	if int(w[2]) != 0:
		var d := float(w[2])
		var u := fmod(_t * 0.9, 1.0)
		var c := Vector2(size.x * 0.5, size.y * 0.76 + d * (u * 80.0 - 40.0))
		for i in 3:
			var y := c + Vector2(0.0, d * (i * 34.0 - 34.0))
			draw_polyline(PackedVector2Array([y + Vector2(-30, -14 * d), y + Vector2(0, 14 * d), y + Vector2(30, -14 * d)]), Color(P.PAPER_HI, sin(u * PI)), 11.0, true)


## 结算卡上头：三层楼梯，在哪一层歇的、说起了哪一件
static func result(box: Container, keep: Dictionary, p_names: Dictionary) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(980, 136)   # 压得矮：上头还有选的和正文，「嗯」得留在一屏里
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var f := P.font()
		var r_arm := str(keep.get("arm", "qing"))
		var r_b := "mei" if r_arm == "qing" else "qing"
		var steps := int(keep.get("all", 18))
		var fl := int(keep.get("flight", 6))
		var pts := PackedVector2Array()
		var x := 60.0
		var y := 30.0
		var lands := {}
		pts.append(Vector2(10, y))
		pts.append(Vector2(x, y))
		for i in steps:
			y += 4.8
			pts.append(Vector2(x, y))
			x += 20.0 if (i + 1) % fl != 0 else 190.0
			pts.append(Vector2(x, y))
			if (i + 1) % fl == 0:
				lands[i + 1] = Vector2(x - 180.0, y)
		c.draw_polyline(pts, P.INK, 5.0, true)
		for m: Dictionary in keep.get("rests", []):
			var at: Vector2 = lands.get(int(m.get("at", 0)), Vector2.ZERO)
			var title := str(m.get("title", ""))
			c.draw_circle(at + Vector2(14, -14), 10.0, P.role_color(r_b), true, -1.0, true)
			c.draw_circle(at + Vector2(37, -14), 10.0, P.role_color(r_arm), true, -1.0, true)
			Kit.text(c, at + Vector2(58, -7), "%d 岁 · %s" % [int(m.get("age", 0)), title] if title != "" else "坐了会儿", P.FS_LABEL, P.INK)
		var bits: Array = ["%s扶着%s" % [p_names.get(r_arm, ""), p_names.get(r_b, "")]]
		if bool(keep.get("swap", false)):
			bits.append("最后六级换过来")
		if int(keep.get("rubs", 0)) > 0:
			bits.append("捶了 %d 下腿" % int(keep.rubs))
		if int(keep.get("claps", 0)) > 0:
			bits.append("拍亮了 %d 回灯" % int(keep.claps))
		var s := " · ".join(bits)
		c.draw_string(f, Vector2(10, 130), s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_MID))
	box.add_child(c)


# ---- 平的（机器扛不住 3D 的时候） ----

func _draw_flat() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#D8CBAE").lerp(P.INK, 0.0 if light > 0.0 or phase == "out" else 0.55))
	var w := size.x * 0.09
	var h := size.y * 0.055
	var o := Vector2(size.x * 0.20, size.y * 0.42)
	var k0 := clampi((maxi(int(n.qing), int(n.mei)) - 1) / flight, 0, 2) * flight
	var poly := PackedVector2Array([Vector2(0, o.y), o])
	for i in flight:
		poly.append(o + Vector2(w * i, h * (i + 1)))
		poly.append(o + Vector2(w * (i + 1), h * (i + 1)))
	poly.append_array([Vector2(size.x, o.y + h * flight), Vector2(size.x, size.y), Vector2(0, size.y)])
	draw_colored_polygon(poly, Color("#8A8378"))
	for r: String in [arm, leaner()]:
		var i := int(n[r]) - k0
		var at := o + Vector2(w * (i - 0.5) + (30.0 if r == arm else -30.0), h * i)
		draw_line(at, at + Vector2(0, -150), P.role_color(r), 54.0, true)
		draw_circle(at + Vector2(0, -205), 40.0, P.role_color(r).lightened(0.25), true, -1.0, true)
