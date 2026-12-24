extends Control
## 「一二三」那张卡中间的台子：一样东西，两头各一只手（一个圆）。
## 先攥：点一头，自己的圆落上去。再数：点哪儿都行，一下一下，圆跟着跳；对门的圆也在跳。
## 这里只管画和收手指头，规则都在服务端（server/src/tandem.ts）。状态由 tandem_ui.gd 喂进来。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Things := preload("res://scripts/duet/tandem_things.gd")

signal grip_pressed(end: int)
signal tapped

const HAND_R := 50.0
const BEAT := ["一", "二", "三"]

var def: Dictionary = {}       ## 事件的 tandem：thing / ends / call
var my_role := "qing"
var names: Dictionary = {}

var phase := "grip"
var ends := {"qing": -1, "mei": -1}   ## 谁攥着哪一头（-1：还没攥）
var taps := {"qing": 0, "mei": 0}
var round_no := 1
var tries := 3
var auto := {"qing": false, "mei": false}
var result := ""               ## "" 还在数 / "ok" 齐了 / "apart" 没齐

var _t := 0.0
var _pulse := {"qing": -9.0, "mei": -9.0}  ## 上一下是什么时候点的
var _bump := -9.0              ## 手被弹开的那一下
var _bump_end := 0
var _miss := -9.0              ## 这一回没齐
var _miss_gap := 0
var _done := -9.0              ## 结了
var _land := {"qing": -9.0, "mei": -9.0}   ## 圆落到那一头上的那一下


func _init(p_def: Dictionary, p_role: String, p_names: Dictionary) -> void:
	def = p_def
	my_role = p_role
	names = p_names
	custom_minimum_size = Vector2(0, 436)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func _other(role: String) -> String:
	return "mei" if role == "qing" else "qing"


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## 不等动画，画成停稳的样子（截图和测试用）
func settle() -> void:
	_t += 10.0
	queue_redraw()


# ----------------------------------------------------------------------
# 状态：服务器说的算；自己点的那一下先画上，不等回音
# ----------------------------------------------------------------------

func set_state(t: Dictionary) -> void:
	var was := phase
	phase = str(t.get("phase", "grip"))
	tries = int(t.get("tries", tries))
	var r := int(t.get("round", 1))
	if r != round_no:
		round_no = r
		taps = {"qing": 0, "mei": 0}
	var e: Dictionary = t.get("ends", {})
	var tp: Dictionary = t.get("taps", {})
	var au: Dictionary = t.get("auto", {})
	for role in ["qing", "mei"]:
		var end: Variant = e.get(role)
		set_grip(role, -1 if end == null else int(end))
		# 自己点的那几下服务器可能还没收到：同一回里只往上涨
		taps[role] = maxi(int(taps[role]), int(tp.get(role, 0)))
		auto[role] = au.get(role, false) == true
	if phase == "count" and was != "count":
		taps = {"qing": int(tp.get("qing", 0)), "mei": int(tp.get("mei", 0))}


func set_grip(role: String, end: int) -> void:
	if int(ends[role]) == end:
		return
	ends[role] = end
	if end >= 0:
		_land[role] = _t


## 谁点了第几下：圆跳一下，荡开一圈
func pulse(role: String, n: int) -> void:
	taps[role] = maxi(int(taps[role]), n)
	_pulse[role] = _t


## 我想攥的那头对门攥着了：手弹回来
func bump(end: int) -> void:
	if int(ends[my_role]) == end:
		ends[my_role] = -1
	_bump = _t
	_bump_end = end


## 这一回没齐（gap 毫秒，-1 是有人没数完）：东西歪一下，重新数
func miss(gap: int, next_round: int) -> void:
	_miss = _t
	_miss_gap = gap
	round_no = next_round
	taps = {"qing": 0, "mei": 0}


## 结了：齐了东西起来，没齐东西歪在那儿
func finish(ok: bool) -> void:
	result = "ok" if ok else "apart"
	_done = _t


func my_end() -> int:
	return int(ends[my_role])


func end_free(end: int) -> bool:
	return int(ends[_other(my_role)]) != end


# ----------------------------------------------------------------------
# 手指头
# ----------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_press(event.position)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or result != "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if phase == "count" and k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			tapped.emit()
		elif phase == "grip" and k in [KEY_LEFT, KEY_A]:
			get_viewport().set_input_as_handled()
			grip_pressed.emit(0)
		elif phase == "grip" and k in [KEY_RIGHT, KEY_D]:
			get_viewport().set_input_as_handled()
			grip_pressed.emit(1)


func _press(at: Vector2) -> void:
	if result != "":
		return
	if phase == "grip":
		grip_pressed.emit(0 if at.x < size.x / 2.0 else 1)
	else:
		tapped.emit()


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _span() -> float:
	return minf(size.x * 0.56, 780.0)


func _hand_y() -> float:
	return _ground() - 128.0


func _ground() -> float:
	return size.y - 84.0


func _hand_at(end: int) -> Vector2:
	return Vector2(size.x / 2.0 + (_span() / 2.0) * (-1.0 if end == 0 else 1.0), _hand_y())


## 齐了以后东西起来多高（0~1）
func _lift() -> float:
	if result != "ok":
		return 0.0
	var k := clampf((_t - _done) / 0.5, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	return e + 0.08 * exp(-maxf(_t - _done - 0.5, 0.0) * 6.0) * sin(maxf(_t - _done - 0.5, 0.0) * 16.0)


## 没齐的时候东西歪多少（弧度）
func _tilt() -> float:
	if result == "apart":
		var k := clampf((_t - _done) / 0.35, 0.0, 1.0)
		return 0.13 * k + 0.03 * exp(-(_t - _done) * 5.0) * sin((_t - _done) * 20.0)
	var since := _t - _miss
	if since >= 0.0 and since < 1.2:
		return 0.11 * exp(-since * 3.2) * sin(since * 15.0)
	return 0.0


func _draw() -> void:
	var w := size.x
	var cx := w / 2.0
	var ground := _ground()
	var lift := Things.move(str(def.get("thing", ""))) * _lift()  # 抬的往上，拔河往后，推车往前
	# 地：一条墨线，两头不顶格
	draw_line(Vector2(w * 0.06, ground), Vector2(w * 0.94, ground + 1.0), Color(P.INK, 0.55), 2.0, true)
	# 东西：歪的时候绕着中间转
	var pivot := Vector2(cx, ground - 60.0) + lift
	draw_set_transform(pivot, _tilt(), Vector2.ONE)
	var hl := _hand_at(0) - pivot + lift
	var hr := _hand_at(1) - pivot + lift
	if Things.has(str(def.get("thing", ""))):
		set_meta("tandem_base", Transform2D(_tilt(), pivot))
		Things.draw(self, str(def.thing), hl, hr, 60.0, _lift(), _t)
	else:
		_draw_thing(str(def.get("thing", "")), hl, hr, 60.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 两头
	for end in 2:
		_draw_end(end, lift)
	_draw_caption()


## 一头：空着是一圈虚线，攥住了是那个人的圆；底下是这头的名字和数到第几下
func _draw_end(end: int, lift: Vector2) -> void:
	var f := P.font()
	var at := _hand_at(end) + lift
	var holder := ""
	for role in ["qing", "mei"]:
		if int(ends[role]) == end:
			holder = role
	var label := str((def.get("ends", ["", ""]) as Array)[end])
	if holder == "":
		# 空着：一圈虚线慢慢转，等一只手
		var spin := _t * 0.6
		var a := 0.55 + 0.25 * sin(_t * 3.0)
		draw_circle(at, HAND_R, P.PAPER, true, -1.0, true)
		for i in 12:
			var from := spin + TAU * i / 12.0
			draw_arc(at, HAND_R, from, from + TAU / 24.0, 6, Color(P.INK, a), 3.0, true)
		# 被弹开：对门的圆抖一下已经画在那头了，这里只在空的那头提示
		if phase == "grip" and my_end() < 0:
			Kit.text(self, at + Vector2(-f.get_string_size("点这头", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x / 2.0, 9.0), "点这头", P.FS_CAPTION, P.INK_MID)
	else:
		var color := P.role_color(holder)
		var since := _t - float(_pulse[holder])
		var land := _t - float(_land[holder])
		var pop := 1.0
		if since >= 0.0 and since < 0.6:
			pop += 0.26 * exp(-since * 9.0) * cos(since * 20.0)
		if land >= 0.0 and land < 0.5:
			pop += 0.18 * exp(-land * 10.0) * cos(land * 22.0)
		var shake := Vector2.ZERO
		if _t - _bump < 0.45 and end == _bump_end:
			shake.x = 9.0 * exp(-(_t - _bump) * 8.0) * sin((_t - _bump) * 50.0)
		# 荡开的那一圈
		if since >= 0.0 and since < 0.55:
			var k := since / 0.55
			draw_arc(at, HAND_R + 14.0 + k * 96.0, 0, TAU, 64, Color(color, 0.7 * (1.0 - k)), 5.0 * (1.0 - k) + 1.0, true)
		draw_circle(at + shake, HAND_R * pop, color, true, -1.0, true)
		draw_arc(at + shake + Vector2(-2.5, 1.5), HAND_R * pop, 0, TAU, 64, P.INK, 3.0, true)
		# 圆里写是谁
		var who := "你" if holder == my_role else str(names.get(holder, P.ROLE_NAME[holder]))
		var fs := P.FS_BODY if who.length() <= 2 else P.FS_CAPTION
		var ws := f.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, at + shake + Vector2(-ws / 2.0, fs * 0.36), who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.PAPER)
	# 这头叫什么
	var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
	var ly := _ground() + 44.0
	draw_string(f, Vector2(at.x - lw / 2.0, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_MID)
	# 数到第几下：三个点
	if phase == "count" and holder != "":
		var n := int(taps[holder])
		for i in 3:
			var d := Vector2(at.x + (i - 1) * 34.0, ly + 30.0)
			if i < n:
				draw_circle(d + Vector2(2, 2), 10.0, P.role_color(holder), true, -1.0, true)
				draw_arc(d, 10.0, 0, TAU, 24, P.INK, 2.0, true)
			else:
				draw_arc(d, 10.0, 0, TAU, 24, Color(P.INK_SOFT, 0.8), 1.5, true)


## 台子顶上那一行大字：一 二 三（点到第几下）/ 差了半拍 / 起
func _draw_caption() -> void:
	var f := P.font()
	var cx := size.x / 2.0
	var base := 104.0  # 大字的基线
	if result == "ok":
		var call := str(def.get("call", "起")) + "！"
		var since_done := _t - _done
		var k := clampf(since_done / 0.25, 0.0, 1.0)
		var fs := int(lerpf(150.0, 104.0, 1.0 - pow(1.0 - k, 3.0)))
		var cw := f.get_string_size(call, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# 两边各迸出几道：青的往左，梅的往右
		var burst := clampf(since_done / 0.6, 0.0, 1.0)
		if burst < 1.0:
			for i in 5:
				var ang := deg_to_rad(-50.0 + i * 25.0)
				for side in [-1.0, 1.0]:
					var dir := Vector2(side * cos(ang), sin(ang))
					var from := Vector2(cx + side * (cw / 2.0 + 18.0), base - 38.0) + dir * (20.0 + burst * 70.0)
					draw_line(from, from + dir * (34.0 * (1.0 - burst) + 6.0), Color(P.QING if side < 0.0 else P.MEI, 1.0 - burst), 6.0, true)
		draw_string(f, Vector2(cx - cw / 2.0 + 5.0, base + 5.0), call, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.MEI, 0.55 * k))
		draw_string(f, Vector2(cx - cw / 2.0 - 3.0, base - 2.0), call, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.QING, 0.45 * k))
		draw_string(f, Vector2(cx - cw / 2.0, base), call, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.OVERLAP, k))
		return
	if result == "apart":
		_center(f, "没齐", base - 8.0, 84, P.INK)
		return
	# 第几回
	if phase == "count" and tries > 1:
		var rt := "第 %d 回 · 共 %d 回" % [round_no, tries]
		Kit.text(self, Vector2(size.x - 12.0, 34.0), rt, P.FS_CAPTION, P.INK_SOFT, true)
	var since := _t - _miss
	if since >= 0.0 and since < 1.6:
		var a := clampf(1.6 - since, 0.0, 1.0)
		var say := "有人没数完" if _miss_gap < 0 else "差了半拍"
		_center(f, say, base - 34.0, 72, Color(P.INK, a))
		if _miss_gap >= 0:
			_center(f, "第三下差了 %.2f 秒，再数一回" % (_miss_gap / 1000.0), base + 14.0, P.FS_LABEL, Color(P.INK_MID, a))
		return
	if phase == "grip":
		_center(f, "一人一头", base - 12.0, 76, Color(P.INK, 0.9))
		return
	# 一 二 三：点过的是自己的颜色，该点的那一下在跳，还没到的淡着
	var n := int(taps[my_role])
	var color := P.role_color(my_role)
	var hit := _t - float(_pulse[my_role])
	for i in 3:
		var fs2 := 84
		var c := Color(P.INK_SOFT, 0.45)
		var dy := 0.0
		if i < n:
			c = color
			if i == n - 1 and hit >= 0.0 and hit < 0.5:
				fs2 = int(84.0 * (1.0 + 0.3 * exp(-hit * 9.0) * cos(hit * 20.0)))
		elif i == n:
			c = P.INK
			dy = -5.0 * absf(sin(_t * 3.6))
		var g := str(BEAT[i])
		var gw := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var gx := cx + (i - 1) * 168.0
		draw_string(f, Vector2(gx - gw / 2.0, base + dy), g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, c)
		if i == n:  # 该点的这一下底下垫一道自己的颜色
			draw_line(Vector2(gx - 44.0, base + 22.0), Vector2(gx + 44.0, base + 22.0), color, 6.0, true)


func _center(f: Font, s: String, y: float, fs: int, color: Color) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(size.x / 2.0 - w / 2.0, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


# ----------------------------------------------------------------------
# 中间那样东西。坐标以「地面往上 base 那一点」为原点（歪的时候绕它转）；hl / hr 是两只手。
# 画法和别处一样：亮纸、错开的色块、墨线。只用四个颜色。
# ----------------------------------------------------------------------

func _sheet_box(r: Rect2, block: Color) -> void:
	draw_rect(Rect2(r.position + Vector2(7, 7), r.size), block)
	draw_rect(r, P.PAPER_HI)
	Kit.ink_frame(self, r, 3.0, P.INK, 4.0)


func _arm(from: Vector2, to: Vector2) -> void:
	draw_line(from, to, P.INK, 4.0, true)


func _draw_thing(thing: String, hl: Vector2, hr: Vector2, base: float) -> void:
	var floor_y := base  # 地面在原点下面 base
	var block := Color(P.QING, 0.55).lerp(Color(P.MEI, 0.55), 0.5)
	match thing:
		"basket":
			# 一筐白菜，筐绳兜上来挂在一根杠子上，杠子一人一头
			var top := floor_y - 104.0
			for i in 5:  # 白菜：几个圆头探出筐沿
				var c := Vector2(-88.0 + i * 44.0, top - 12.0 - (10.0 if i % 2 == 0 else 0.0))
				draw_circle(c + Vector2(3, 3), 31.0, Color(P.QING, 0.5), true, -1.0, true)
				draw_circle(c, 31.0, P.PAPER_HI, true, -1.0, true)
				draw_arc(c, 31.0, PI, TAU, 24, P.INK, 3.0, true)
				draw_arc(c + Vector2(0, 6), 18.0, PI * 1.15, PI * 1.85, 12, Color(P.QING, 0.9), 3.0, true)
			var body := PackedVector2Array([Vector2(-122, top), Vector2(122, top), Vector2(96, floor_y), Vector2(-96, floor_y)])
			var shade := PackedVector2Array()
			for p in body:
				shade.append(p + Vector2(7, 7))
			draw_colored_polygon(shade, block)
			draw_colored_polygon(body, P.PAPER_HI)
			body.append(body[0])
			draw_polyline(body, P.INK, 3.0, true)
			for i in 3:  # 筐的编纹
				var y := top + 24.0 + i * 26.0
				var k := (y - top) / (floor_y - top)
				draw_line(Vector2(-122.0 + 26.0 * k, y), Vector2(122.0 - 26.0 * k, y), Color(P.INK, 0.35), 2.0, true)
			# 杠子压在最上头，中间往下坠一点
			var sag := Vector2(0, 14)
			var pts := PackedVector2Array()
			var a0 := hl + Vector2(HAND_R * 0.7, 0)
			var a1 := hr - Vector2(HAND_R * 0.7, 0)
			for i in 21:
				var t := i / 20.0
				pts.append(a0.lerp(a1, t) + sag * (1.0 - pow(2.0 * t - 1.0, 2.0)))
			_arm(Vector2(-110, top + 4.0), Vector2(-36, pts[10].y - 4.0))
			_arm(Vector2(110, top + 4.0), Vector2(36, pts[10].y - 4.0))
			draw_polyline(pts, P.INK, 11.0, true)
			draw_polyline(pts, Color("#B98A5A"), 5.0, true)
		"sheet":
			# 一条被单：两头扯着，中间垂下去；齐了就鼓起来
			var billow := _lift()
			var sag2 := lerpf(34.0, -58.0, billow) + 5.0 * sin(_t * 2.2)
			var up := PackedVector2Array()
			var down := PackedVector2Array()
			for i in 25:
				var t2 := i / 24.0
				var bow := 1.0 - pow(2.0 * t2 - 1.0, 2.0)
				var p2 := hl.lerp(hr, t2) + Vector2(0, sag2 * bow)
				up.append(p2 + Vector2(0, -26))
				down.append(p2 + Vector2(0, 44.0 + 22.0 * bow))
			var poly := PackedVector2Array(up)
			for i in range(down.size() - 1, -1, -1):
				poly.append(down[i])
			var sh := PackedVector2Array()
			for p3 in poly:
				sh.append(p3 + Vector2(8, 8))
			draw_colored_polygon(sh, block)
			draw_colored_polygon(poly, P.PAPER_HI)
			poly.append(poly[0])
			draw_polyline(poly, P.INK, 3.0, true)
			for i in [6, 12, 18]:  # 几道褶
				draw_line(up[i] + Vector2(0, 14), down[i] + Vector2(0, -14), Color(P.INK, 0.3), 2.0, true)
		"desk":
			# 双人课桌：桌面、桌斗、四条腿
			var topy := hl.y - 6.0
			var l := hl.x + HAND_R + 8.0
			var r := hr.x - HAND_R - 8.0
			draw_line(Vector2(l + 30, topy + 20), Vector2(l + 18, floor_y), P.INK, 6.0, true)
			draw_line(Vector2(r - 30, topy + 20), Vector2(r - 18, floor_y), P.INK, 6.0, true)
			draw_line(Vector2(l + 30, floor_y - 44), Vector2(r - 30, floor_y - 44), Color(P.INK, 0.6), 3.0, true)
			_sheet_box(Rect2(l + 44, topy + 22, r - l - 88, 56), block)
			draw_line(Vector2((l + r) / 2.0, topy + 22), Vector2((l + r) / 2.0, topy + 78), P.INK, 2.5, true)
			for i in 4:  # 桌斗里的书脊
				var bx := l + 70.0 + i * 16.0
				draw_line(Vector2(bx, topy + 34), Vector2(bx, topy + 72), Color(P.MEI if i % 2 else P.QING, 0.85), 7.0)
				var bx2 := r - 70.0 - i * 16.0
				draw_line(Vector2(bx2, topy + 38), Vector2(bx2, topy + 72), Color(P.QING if i % 2 else P.MEI, 0.85), 7.0)
			_sheet_box(Rect2(l, topy, r - l, 22), block)
			_arm(hl + Vector2(HAND_R * 0.6, 0), Vector2(l, topy + 11))
			_arm(hr - Vector2(HAND_R * 0.6, 0), Vector2(r, topy + 11))
		"bike":
			# 自行车：两个轮子、三角架、车把在头一头、后架在另一头。B(x, 高)：离地多高
			var bk := 0.84
			var B := func(x: float, up: float) -> Vector2: return Vector2(x * bk, floor_y - up * bk)
			var wr := 82.0
			for c2 in [B.call(-150.0, wr), B.call(150.0, wr)]:
				draw_circle(c2 + Vector2(5, 5), wr * bk, Color(block, 0.5), true, -1.0, true)
				draw_circle(c2, (wr - 9.0) * bk, P.PAPER_HI, true, -1.0, true)
				draw_arc(c2, wr * bk, 0, TAU, 64, P.INK, 5.0, true)
				for i in 8:
					draw_line(c2, c2 + Vector2((wr - 4.0) * bk, 0).rotated(TAU * i / 8.0), Color(P.INK, 0.35), 1.5, true)
				draw_circle(c2, 6.0, P.INK)
			var a: Vector2 = B.call(-150.0, wr)
			var b: Vector2 = B.call(150.0, wr)
			var seat: Vector2 = B.call(52.0, wr + 108.0)
			var head: Vector2 = B.call(-104.0, wr + 118.0)
			var crank: Vector2 = B.call(8.0, wr - 6.0)
			var rack: Vector2 = B.call(202.0, wr + 90.0)
			var bar: Vector2 = B.call(-148.0, wr + 152.0)
			draw_polyline(PackedVector2Array([b, crank, seat, b]), P.INK, 5.0, true)
			draw_polyline(PackedVector2Array([crank, head, seat]), P.INK, 5.0, true)
			draw_line(head, a, P.INK, 5.0, true)
			draw_line(seat + Vector2(-22, -5), seat + Vector2(26, -5), P.INK, 9.0, true)  # 车座
			draw_line(B.call(92.0, wr + 90.0), rack, P.INK, 5.0, true)  # 后架
			draw_line(rack, b, Color(P.INK, 0.7), 3.0, true)
			draw_line(head, B.call(-112.0, wr + 152.0), P.INK, 5.0, true)
			draw_line(bar, B.call(-78.0, wr + 152.0), P.INK, 7.0, true)  # 车把
			var bell: Vector2 = B.call(-86.0, wr + 164.0)
			draw_circle(bell, 10.0, Color(P.MEI, 0.9))  # 车铃
			draw_arc(bell, 10.0, 0, TAU, 20, P.INK, 2.0, true)
			_arm(hl + Vector2(HAND_R * 0.6, 0), bar)
			_arm(hr - Vector2(HAND_R * 0.6, 0), rack)
		"pot":
			# 一盆君子兰：盆、盆沿、一把长叶子、中间一箭花
			var pk := 0.76
			var rim := floor_y - 132.0 * pk
			for i in 9:
				var ang := -PI / 2.0 + (i - 4) * 0.27
				var tip := Vector2(0, rim) + Vector2(cos(ang), sin(ang)) * (150.0 - absf(i - 4) * 8.0) * pk
				var mid := Vector2(0, rim).lerp(tip, 0.55) + Vector2(0, -14)
				draw_polyline(PackedVector2Array([Vector2((i - 4) * 8.0, rim), mid, tip]), P.INK, 15.0, true)
				draw_polyline(PackedVector2Array([Vector2((i - 4) * 8.0, rim), mid, tip]), Color(P.QING, 1.0), 9.0, true)
			draw_line(Vector2(0, rim), Vector2(4, rim - 96), P.INK, 5.0, true)
			for i in 5:
				var fc := Vector2(4, rim - 100) + Vector2(cos(-PI / 2.0 + (i - 2) * 0.5), sin(-PI / 2.0 + (i - 2) * 0.5)) * 20.0
				draw_circle(fc, 11.0, P.MEI, true, -1.0, true)
				draw_arc(fc, 11.0, 0, TAU, 20, P.INK, 2.0, true)
			var pot := PackedVector2Array([Vector2(-96, rim + 22), Vector2(96, rim + 22), Vector2(70, floor_y), Vector2(-70, floor_y)])
			var psh := PackedVector2Array()
			for p4 in pot:
				psh.append(p4 + Vector2(7, 7))
			draw_colored_polygon(psh, block)
			draw_colored_polygon(pot, P.PAPER_HI)
			pot.append(pot[0])
			draw_polyline(pot, P.INK, 3.0, true)
			_sheet_box(Rect2(-110, rim, 220, 24), block)
			_arm(hl + Vector2(HAND_R * 0.6, 0), Vector2(-110, rim + 12))
			_arm(hr - Vector2(HAND_R * 0.6, 0), Vector2(110, rim + 12))
		_:
			# box 和不认识的：一个大纸箱，一道胶带，一个朝上的箭头
			var bt := hl.y - 92.0
			var bl := hl.x + HAND_R + 26.0
			var br := hr.x - HAND_R - 26.0
			_sheet_box(Rect2(bl, bt, br - bl, floor_y - bt), block)
			draw_rect(Rect2((bl + br) / 2.0 - 22.0, bt, 44.0, floor_y - bt), Color(P.INK, 0.12))
			draw_line(Vector2(bl, bt + 46), Vector2(br, bt + 46), Color(P.INK, 0.4), 2.0, true)
			var ar := Vector2(br - 64.0, bt + 120.0)
			draw_line(ar + Vector2(0, 34), ar + Vector2(0, -30), P.INK, 5.0, true)
			draw_polyline(PackedVector2Array([ar + Vector2(-18, -10), ar + Vector2(0, -32), ar + Vector2(18, -10)]), P.INK, 5.0, true)
			_arm(hl + Vector2(HAND_R * 0.6, 0), Vector2(bl, hl.y))
			_arm(hr - Vector2(HAND_R * 0.6, 0), Vector2(br, hr.y))
