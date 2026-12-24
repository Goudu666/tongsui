extends Control
## 「拼一片天」（样机，docs/SIDE.md）：两台手机挨着放，两个人的指尖在缝上碰一下，两块屏接成一整片夜空。
## 手指一甩是一颗流星，飞过缝到 TA 那台；TA 按住、甩回来，一来一回越来越亮。没接住的留在天上当一颗星。
## 然后一人一半连一只风筝：线拖到边上，TA 从 TA 那边接着拖。连成了，风筝就停在缝上，一人牵一根线。
##
## 没有规则要服务器判：服务器只把一边的话转给另一边（room_side.ts）。该在同一刻发生的事都带着「共同的钟」上的时刻，
## 两台机器各自照着演（side_table.gd 的 Clock）。位置一律用桌面的格子说，谁的屏大谁的屏小都对得上。
## 一台机器上看两半的演示、录像：side_pair.gd。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Table := preload("res://scripts/duet/side_table.gd")
const SideSet := preload("res://scripts/duet/side_set.gd")

signal said(body: Dictionary)          ## 要转给对方的一句
signal cue(cue_name: String, db: float, pitch: float)
signal buzz(ms: int)
signal covered(on: bool)               ## 背后的实景盖住了整个屏
signal left                            ## 不玩了

const HOLD := 0.30             ## 两个指尖一起按住多久算碰上了
const LEAD := 0.35             ## 说好「再过这么久一起开」：够消息走一趟
const POUR := 105.0            ## 天从指尖漫开，每秒多少格
const PAN := 27.0              ## 没碰上的时候，镜头往自己这边挪多少格：自己躺在画面当中
const REACH_IN := 13.0         ## 手指离流星多近算按住了，格
const NEAR_STAR := 8.0         ## 手指离一颗星多近算搭上了
const PULSE := 0.4             ## 多久报一回钟
const QUICK := 0.083           ## 两个人都到了、还没碰指尖的时候报得勤：对钟要挑最快的那一条，条数越多挑得越准（不取整十分之一秒，好碰上服务器那一跳的各个时候）
const BUSY := 0.12             ## 手指动着的时候多久报一回位置
const FLASH := 0.5
const AWAY := 6.0              ## 多久没听见对方，就当 TA 走开了
const MOUSE := 99              ## 鼠标当第几根手指
const GOLD := Color("#FFD98A")
const NIGHT := Color("#0B1030")

## 风筝：哪几颗星、谁和谁连。0 到 3 是风筝身子，两颗在左边、两颗在右边
const STARS := [
	Vector2(-23.0, 52.0), Vector2(15.0, 60.5), Vector2(38.0, 43.0), Vector2(-13.0, 34.0),
	Vector2(-38.0, 38.5), Vector2(-62.0, 46.0), Vector2(-92.0, 40.0),
	Vector2(62.0, 50.5), Vector2(88.0, 43.0), Vector2(116.0, 51.0),
]
const LINES := [[0, 1], [1, 2], [2, 3], [3, 0], [0, 2], [1, 3], [3, 4], [4, 5], [5, 6], [2, 7], [7, 8], [8, 9]]
const NOTES := [1.0, 1.125, 1.265, 1.5, 1.687, 2.0, 2.25, 2.53, 3.0]   ## 五声音阶：连上一段高一个音

var my_role := "qing"
var names: Dictionary = {}
var table := Table.new()
var clock := Table.Clock.new()
var skew := 0.0                ## 测试用：假装这台机器的钟不准
var hand := -1.0               ## 出图、录像用：钟由外头拨（秒），-1 是真的钟
var mm_known := Vector2.ZERO   ## 系统说这块屏多大（毫米），不知道是零
var quiet := false             ## 不写字（出图）
var still_set := false         ## 出图：实景自己不走，外头一帧一帧推

var phase := "wait"            ## wait 等 TA 进来 → seam 碰指尖 → sky 一片天
var here := false              ## TA 在不在
var apart := false             ## 不在一块儿：不拼，天照样通着
var _apart_by := {}
var mine := {"e": 0, "y": 0.0, "t": -1.0}    ## 我按着哪条边：-1 左 1 右 0 没按
var theirs := {"e": 0, "y": 0.0, "t": -1.0}
var join_at := -1.0            ## 共同的钟上，什么时候接上的
var left_role := "qing"

var lining := false            ## 正在对线
var _line_grab := -1
var fallen: Array = []         ## 天上的流星：{id, at, p, v, n, by}
var held := {}                 ## 手指 -> 按住的那颗：{n, by, p}
var ta_held := {}              ## TA 按着的：{n, p, at}
var settled: Array = []        ## 没接住、留下来的：[Vector2, 几个来回]
var trips := 0                 ## 最长一回接了几个来回
var _next := 1
var _fingers := {}             ## 手指 -> {p, path: [[t, 格子]], star, spark}
var ta_finger: Variant = null
var _ta_seen := -99.0

var kite_on := -1.0            ## 风筝的星什么时候亮的
var linked := {}               ## 第几条线 -> 什么时候连上的
var kite_at := -1.0            ## 什么时候连成的
var sparks: Array = []         ## 拖到边上、等对面接的：{star, y, by, at}
var wrong: Array = []          ## 连岔了的，亮一下就没：[a, b, 什么时候]
var ties: Array = []           ## 风筝成了以后随便连的：[点, 点]
var shower := -1.0
var snap_at := -1.0
var half: Texture2D            ## 我这半张

var _t := 0.0
var _said_t := -9.0
var _finger_t := -9.0
var _heard := -1.0
var _gone := -1.0
var _came := -1.0              ## TA 什么时候进来的
var _pan := PAN
var _far := false
var back: SideSet
var _set_todo: SideSet
var _lights: Control           ## 发亮的都画在这一层，叠加
var _words: Control
var _soft: GradientTexture2D
var _btn := {}                 ## 按钮的名字 -> 这一帧画在哪儿
var _strewn := PackedVector2Array()
var _hint := ""
var _hint_t := 0.0
var _shot_t := -9.0


func _init(p_role := "qing", p_names := {}) -> void:
	my_role = p_role
	names = p_names
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_soft = GradientTexture2D.new()
	_soft.width = 128
	_soft.height = 128
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.10), Color(1, 1, 1, 0)])
	_soft.gradient = g
	var rng := RandomNumberGenerator.new()
	rng.seed = 814
	for i in 320:
		_strewn.append(Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(24.0, 90.0)))


func other() -> String:
	return "mei" if my_role == "qing" else "qing"


func who(role: String) -> String:
	return str(names.get(role, P.ROLE_NAME.get(role, "TA")))


func _ready() -> void:
	table.side = -1 if my_role == "qing" else 1
	left_role = "qing"
	_lights = Control.new()
	_lights.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = add
	_lights.draw.connect(_draw_lights)
	add_child(_lights)
	_words = Control.new()
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.draw.connect(_draw_words)
	add_child(_words)
	resized.connect(_measure)
	_measure()
	if SideSet.ok():
		_set_todo = SideSet.new(left_role, "mei" if left_role == "qing" else "qing")
	_say({"hi": 1})


func _exit_tree() -> void:
	if _set_todo != null:
		_set_todo.free()
		_set_todo = null


## 屏多大：系统报的毫米数不准（安卓上 Godot 给的是「显示大小」设的那一档，不是真尺寸），先凑合用，对线的时候改过来
func _measure() -> void:
	if size.x < 16.0:
		return
	if join_at >= 0.0:
		table.scale_to(size)
		return
	table.size = size
	var tall := mm_known.y if mm_known.y > 30.0 else Table.MM_DEFAULT
	table.ppm = size.y / tall
	table.fit()


# ----------------------------------------------------------------------
# 钟和消息
# ----------------------------------------------------------------------

func my_clock() -> float:
	return (hand if hand >= 0.0 else Time.get_ticks_usec() / 1000000.0) + skew


## 两台机器共同的钟：就用小满那台的
func now() -> float:
	return my_clock() if my_role == "qing" else my_clock() + clock.offset


func _say(body: Dictionary) -> void:
	body.t = snappedf(my_clock(), 0.0001)
	if clock.best < INF:
		body.b = snappedf(clock.best, 0.0001)
	_said_t = _t
	said.emit(body)


static func _xy(v: Variant) -> Vector2:
	return Vector2(float(v[0]), float(v[1])) if v is Array and v.size() >= 2 else Vector2.ZERO


static func _pack(v: Vector2) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01)]


func on_msg(d: Dictionary) -> void:
	if d.has("bye"):
		if here:
			here = false
			_gone = _t
		return
	if d.has("t"):
		clock.hear(float(d.t), my_clock(), d.get("b"))
	_heard = _t
	if d.has("mm"):
		table.ta_mm = _xy(d.mm)
	if not here:
		here = true
		_came = _t
		_gone = -1.0
		if phase == "wait":
			phase = "seam"
			cue.emit("page", -6.0, 1.0)
		_say({"hi": 1, "mm": _pack(table.mm())})
	if d.has("apart"):
		_apart_by[other()] = bool(d.apart)
		_try_apart()
	if d.has("e"):
		var was: int = theirs.e
		theirs = {"e": int(d.e), "y": float(d.get("y", 0.0)), "t": _t}
		if theirs.e != 0 and was == 0:
			cue.emit("tap", -8.0, 1.2)
	if d.has("join"):
		_join(float(d.join), float(d.yl), float(d.yr), str(d.left), bool(d.get("far", false)))
	if d.has("lined"):
		lining = false
	if d.has("f"):
		ta_finger = _xy(d.f) if d.f is Array else null
		_ta_seen = _t
		if not ta_held.is_empty() and ta_finger is Vector2:
			ta_held.p = ta_finger
	if d.has("fling"):
		ta_held = {}
		_add_star(int(d.fling), _xy(d.p), _xy(d.v), float(d.at), int(d.n), other())
	if d.has("got"):
		for m: Dictionary in fallen:
			if m.id == int(d.got) and m.by == str(d.of):
				fallen.erase(m)
				break
		ta_held = {"n": int(d.n), "p": _xy(d.p), "at": now()}
		_count(int(d.n))
		cue.emit("bead", -10.0, NOTES[mini(int(d.n), NOTES.size() - 1)])
	if d.has("kite") and kite_on < 0.0:
		kite_on = float(d.kite)
	if d.has("spark"):
		sparks.append({"star": int(d.spark), "y": float(d.y), "by": other(), "at": now(), "free": _xy(d.free) if d.has("free") else null})
		cue.emit("bead", -8.0, 0.75)
		buzz.emit(18)
	if d.has("took"):
		_drop_spark(int(d.took), my_role)
	if d.has("link"):
		_link(int(d.link[0]), int(d.link[1]), float(d.at), false)
	if d.has("tie"):
		ties.append([_xy(d.tie[0]), _xy(d.tie[1])])
	if d.has("snap"):
		_snap_soon(float(d.snap))


# ----------------------------------------------------------------------
# 碰指尖
# ----------------------------------------------------------------------

func _edge_press(e: int, y_mm: float) -> void:
	mine = {"e": e, "y": y_mm, "t": _t}
	_say({"e": e, "y": snappedf(y_mm, 0.1), "mm": _pack(table.mm())})


## 两边都按着、一个左边一个右边，够了工夫：左边那台说一声什么时候开
func _try_join() -> void:
	if join_at >= 0.0 or mine.e != 1 or theirs.e != -1 or not clock.good:
		return
	if _t - maxf(mine.t, theirs.t) < HOLD:
		return
	var at := now() + LEAD
	_say({"join": at, "yl": mine.y, "yr": theirs.y, "left": my_role, "far": false})
	_join(at, mine.y, theirs.y, my_role, false)


## 不在一块儿：两边都说了才算。小满那台说什么时候开
func _try_apart() -> void:
	if join_at >= 0.0 or not (_apart_by.get("qing", false) and _apart_by.get("mei", false)) or my_role != "qing" or not clock.good:
		return
	var at := now() + LEAD
	_say({"join": at, "yl": table.mm().y / 2.0, "yr": table.ta_mm.y / 2.0, "left": "qing", "far": true})
	_join(at, table.mm().y / 2.0, table.ta_mm.y / 2.0, "qing", true)


func _join(at: float, yl: float, yr: float, left_is: String, far: bool) -> void:
	if join_at >= 0.0:
		return
	join_at = at
	phase = "sky"
	apart = far
	lining = not far
	left_role = left_is
	table.side = -1 if left_role == my_role else 1
	table.gap = Table.APART if far else Table.GAP_MM
	table.touch_mm = yl if table.side < 0 else yr
	table.ta_touch = yr if table.side < 0 else yl
	table.fit()
	if back != null:
		back.arrange(left_role)
	cue.emit("gate_open", -4.0, 1.0)
	buzz.emit(60)


## 指尖碰上的那一点，在桌面上多高
func seam_y() -> float:
	return table.to_table(Vector2(0.0, size.y - table.touch_mm * table.ppm)).y


# ----------------------------------------------------------------------
# 流星
# ----------------------------------------------------------------------

func _add_star(id: int, p: Vector2, v: Vector2, at: float, n: int, by: String) -> void:
	fallen.append({"id": id, "p": p, "v": v, "at": at, "n": n, "by": by})
	_count(n)
	cue.emit("gate_rush", -14.0, 1.25 + 0.06 * mini(n, 8))


func _count(n: int) -> void:
	if n > trips:
		trips = n
		if n == 6:                      # 接了六个来回：一阵流星雨
			shower = now()
			cue.emit("gate_glow", -4.0, 1.0)


func _where(m: Dictionary, at := -1.0) -> Vector2:
	return Table.fly(m.p, m.v, (at if at >= 0.0 else now()) - float(m.at))


func _wide() -> float:
	return minf(absf(table.far_edge()), table.mm().x / table.unit) - 10.0


## 手指底下有没有流星、有没有停下来的星
func _grab(i: int, at: Vector2, near := REACH_IN) -> bool:
	var best := {}
	for m: Dictionary in fallen:
		var d := _where(m).distance_to(at)
		if d < near:
			near = d
			best = m
	if best.is_empty():
		return false
	fallen.erase(best)
	var n: int = best.n + (1 if best.by == other() else 0)
	held[i] = {"n": n, "p": at}
	_say({"got": best.id, "of": best.by, "n": n, "p": _pack(at)})
	_count(n)
	cue.emit("bead", -4.0, NOTES[mini(n, NOTES.size() - 1)])
	buzz.emit(22)
	return true


func _fling(at: Vector2, vel: Vector2, n: int) -> void:
	var v := Table.throw(at, vel, _wide())
	var t := now()
	var id := _next
	_next += 1
	_say({"fling": id, "p": _pack(at), "v": _pack(v), "at": snappedf(t, 0.0001), "n": n})
	_add_star(id, _xy(_pack(at)), _xy(_pack(v)), snappedf(t, 0.0001), n, my_role)


# ----------------------------------------------------------------------
# 风筝
# ----------------------------------------------------------------------

func _star_near(at: Vector2, r := NEAR_STAR) -> int:
	var best := -1
	if kite_on < 0.0 or kite_at >= 0.0:
		return best
	for i in STARS.size():
		var d := (STARS[i] as Vector2).distance_to(at)
		if d < r:
			r = d
			best = i
	return best


static func line_of(a: int, b: int) -> int:
	for i in LINES.size():
		if a in LINES[i] and b in LINES[i] and a != b:
			return i
	return -1


func _link(a: int, b: int, at: float, say := true) -> void:
	var i := line_of(a, b)
	if i < 0:
		if a != b:
			wrong.append([a, b, at])
	elif not linked.has(i):
		linked[i] = at
		cue.emit("bead", -3.0, NOTES[mini(linked.size() - 1, NOTES.size() - 1)])
		buzz.emit(25)
		if linked.size() == LINES.size() and kite_at < 0.0:
			kite_at = at + 0.6
			sparks.clear()
			shower = kite_at + 1.6
			cue.emit("gate_top", -3.0, 1.0)
	else:
		return
	if say:
		_say({"link": [a, b], "at": snappedf(at, 0.0001)})


func _drop_spark(star: int, by: String) -> void:
	for s: Dictionary in sparks:
		if s.star == star and s.by == by:
			sparks.erase(s)
			return


## 风筝这会儿在哪儿：连成以后离开那几颗星，在缝上慢慢地来回
func kite_pose(at: float) -> Transform2D:
	var t := maxf(at - kite_at, 0.0)
	var k := smoothstep(0.0, 2.5, t)
	var c := Vector2(5.0, 47.5)
	var drift := Vector2(13.0 * sin(t * 0.42) - 5.0, 2.2 * sin(t * 0.84 + 0.6) + 1.0) * k
	var lean := (0.10 * sin(t * 0.42 + 0.9) + 0.03 * sin(t * 2.3)) * k
	var small := lerpf(1.0, 0.74, k)           # 飞起来，离人远一点，线才看得见
	return Transform2D(lean, Vector2(small, small), 0.0, c + drift + Vector2(0.0, 5.5 * k)) * Transform2D(0.0, -c)


# ----------------------------------------------------------------------
# 手指头：每一根按下、挪、抬起，at 是这块屏上的像素（一台机器上看两半的时候由 side_pair.gd 送进来）
# ----------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if feed(self, event, _fingers.has(MOUSE)):
		accept_event()


## 触屏的每根手指、电脑上的鼠标，都变成 press / drag / release。触屏自带的假鼠标不算
static func feed(to: Control, event: InputEvent, mouse_down: bool) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			to.press(event.index, event.position)
		else:
			to.release(event.index, event.position)
	elif event is InputEventScreenDrag:
		to.drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed:
			to.press(MOUSE, event.position)
		else:
			to.release(MOUSE, event.position)
	elif event is InputEventMouseMotion and mouse_down and event.device != InputEvent.DEVICE_ID_EMULATION:
		to.drag(MOUSE, event.position)
	else:
		return false
	return true


func press(i: int, at: Vector2) -> void:
	for k: String in _btn:
		if (_btn[k] as Rect2).grow(14.0).has_point(at):
			_tap(k)
			return
	if phase == "seam":
		var e := 1 if at.x > size.x * 0.84 else (-1 if at.x < size.x * 0.16 else 0)
		if e != 0 and here:
			_fingers[i] = {"edge": true}
			_edge_press(e, (size.y - at.y) / table.ppm)
			cue.emit("tap", -4.0, 0.9)
			buzz.emit(15)
		return
	if phase != "sky" or _since_join() < 0.6 or snap_at >= 0.0:
		return
	var u := table.to_table(at)
	if lining:
		for l in 2:
			var y := table.to_px(Vector2(table.edge(), _line_y(l))).y
			if absf(at.y - y) < 60.0:
				_line_grab = l
				_fingers[i] = {"line": true}
				return
	var f := {"p": u, "path": [[_t, u]], "star": -1, "deep": true, "tie": null}
	_fingers[i] = f
	var end := _spark_near(u)          # TA 拖到边上的那一头
	if not end.is_empty():
		f.star = end.star
		f.from = end.free if end.free is Vector2 else STARS[maxi(int(end.star), 0)]
		f.tie = end.free
		f.got = end                    # 拿起来了，还没离开边：这会儿松手，它还在原地
		f.deep = false
		sparks.erase(end)
		cue.emit("bead", -6.0, 1.0)
		return
	var star := _star_near(u)          # 流星正好从风筝的星边上过：手指离谁近算谁
	if _grab(i, u, (STARS[star] as Vector2).distance_to(u) if star >= 0 else REACH_IN):
		return
	if star >= 0:
		f.star = star
		f.from = STARS[star]
		cue.emit("bead", -8.0, 0.75)
	elif kite_at >= 0.0:
		var p: Variant = _free_star(u)
		if p is Vector2:
			f.star = 99
			f.from = p
			f.tie = p


func _spark_near(u: Vector2) -> Dictionary:
	var best := {}
	var r := 17.0
	for s: Dictionary in sparks:
		var d := Vector2(table.edge(), s.y).distance_to(u)
		if s.by == other() and d < r:
			r = d
			best = s
	return best


func drag(i: int, at: Vector2) -> void:
	if not _fingers.has(i):
		return
	var f: Dictionary = _fingers[i]
	if f.has("edge"):
		return
	if f.has("line"):
		table.drag_line(_line_y(_line_grab), _line_y(1 - _line_grab), at.y)
		return
	var u := table.to_table(at)
	f.p = u
	f.path.append([_t, u])
	while f.path.size() > 2 and _t - float(f.path[0][0]) > 0.09:
		f.path.pop_front()
	if held.has(i):
		held[i].p = u
		return
	if int(f.star) >= 0:
		_drag_line_star(i, f, u)
	else:
		_grab(i, u)


func _drag_line_star(i: int, f: Dictionary, u: Vector2) -> void:
	if absf(u.x - table.edge()) > 7.0:
		f.deep = true                          # 离开过边，再回到边上才算递过去
	if f.has("got") and (absf(u.x - table.edge()) > 6.0 or _star_near(u) >= 0):
		f.erase("got")
		_say({"took": f.star})
	if f.tie is Vector2:                       # 风筝成了以后，随便连
		var p: Variant = _free_star(u)
		if p is Vector2 and (p as Vector2).distance_to(f.from) > 6.0:
			ties.append([f.from, p])
			_say({"tie": [_pack(f.from), _pack(p)]})
			cue.emit("bead", -6.0, NOTES[ties.size() % NOTES.size()])
			f.from = p
			f.tie = p
			return
	else:
		var b := _star_near(u)
		if b >= 0 and b != int(f.star):
			_link(int(f.star), b, now())
			f.star = b
			f.from = STARS[b]
			f.deep = false
			return
	if f.deep and absf(u.x - table.edge()) < 3.5:         # 拖到缝上了：交给 TA
		_hand_over(f, u)
		_fingers.erase(i)


func _hand_over(f: Dictionary, u: Vector2) -> void:
	_drop_spark(int(f.star), my_role)
	var s := {"star": int(f.star), "y": u.y, "by": my_role, "at": now(), "free": f.tie}
	sparks.append(s)
	var body := {"spark": s.star, "y": snappedf(u.y, 0.01)}
	if f.tie is Vector2:
		body.free = _pack(f.tie)
	_say(body)
	cue.emit("bead", -6.0, 0.85)
	buzz.emit(18)


func release(i: int, at: Vector2) -> void:
	if not _fingers.has(i):
		return
	var f: Dictionary = _fingers[i]
	_fingers.erase(i)
	if f.has("edge"):
		mine = {"e": 0, "y": 0.0, "t": _t}
		_say({"e": 0})
		return
	if f.has("line"):
		_line_grab = -1
		return
	var u := table.to_table(at)
	var vel := Vector2.ZERO
	var a: Array = f.path[0]
	if _t - float(a[0]) > 0.012:
		vel = (u - (a[1] as Vector2)) / (_t - float(a[0]))
	if held.has(i):
		_fling(u, vel, int(held[i].n))
		held.erase(i)
	elif f.has("got"):
		f.got.at = now()
		sparks.append(f.got)
	elif int(f.star) >= 0:
		if f.deep and absf(u.x - table.edge()) < 9.0:
			_hand_over(f, u)
	elif vel.length() > 55.0:
		_fling(u, vel, 0)


## 停在天上的、随手能连的星：没接住的流星，加上几颗亮的
func _free_star(u: Vector2) -> Variant:
	var best: Variant = null
	var r := NEAR_STAR
	for s: Array in settled:
		var d := (s[0] as Vector2).distance_to(u)
		if d < r:
			r = d
			best = s[0]
	for i in range(0, 60, 3):
		var p := _strewn[i]
		if p.y > 34.0 and p.y < 64.0 and p.distance_to(u) < r:
			r = p.distance_to(u)
			best = p
	return best


func _tap(k: String) -> void:
	cue.emit("tap", -4.0, 1.0)
	match k:
		"back":
			_say({"bye": 1})
			left.emit()
		"apart":
			_apart_by[my_role] = true
			_say({"apart": true, "mm": _pack(table.mm())})
			_try_apart()
		"lined":
			lining = false
			_say({"lined": 1})
		"snap":
			var at := now() + LEAD
			_say({"snap": snappedf(at, 0.0001)})
			_snap_soon(at)


func _snap_soon(at: float) -> void:
	if snap_at < 0.0:
		snap_at = at
		lining = false


# ----------------------------------------------------------------------
# 每一帧
# ----------------------------------------------------------------------

func _since_join() -> float:
	return now() - join_at if join_at >= 0.0 else -1.0


func _line_y(l: int) -> float:
	return 14.0 if l == 0 else 54.0


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_t += delta
	if _set_todo != null:
		_raise_set()
	if _t - _said_t > (QUICK if here and (phase == "seam" or _t - _came < 6.0) else PULSE):
		_say({} if here else {"hi": 1})
	if here and _t - _heard > AWAY:
		here = false
		_gone = _t
	if phase == "seam":
		_try_join()
		_try_apart()
	if phase == "sky":
		_sky_tick()
	_send_finger()
	_push_set(delta)
	queue_redraw()
	_lights.queue_redraw()
	_words.queue_redraw()


func _sky_tick() -> void:
	var t := now()
	for m: Dictionary in fallen.duplicate():
		if t - float(m.at) > Table.REST:
			fallen.erase(m)
			settled.append([Table.fly(m.p, m.v, 99.0), m.n])
			if settled.size() > 40:
				settled.pop_front()
	sparks = sparks.filter(func(s: Dictionary) -> bool: return t - float(s.at) < 14.0)
	wrong = wrong.filter(func(w: Array) -> bool: return t - float(w[2]) < 1.2)
	# 扔着玩了一会儿，风筝的星才亮：左边那台说
	if kite_on < 0.0 and left_role == my_role and not lining and (trips >= 3 or _since_join() > 26.0) and (shower < 0.0 or t - shower > 7.0):
		kite_on = t + LEAD
		_say({"kite": snappedf(kite_on, 0.0001)})
	if snap_at >= 0.0 and t >= snap_at and half == null:
		half = ImageTexture.new()
		_take_half()


func _send_finger() -> void:
	if phase != "sky" or _t - _finger_t < BUSY:
		return
	var p: Variant = null
	for i: int in _fingers:
		if _fingers[i].has("p"):
			p = _fingers[i].p
	if p is Vector2:
		_say({"f": _pack(p)})
		_finger_t = _t
		_far = true
	elif _far:
		_far = false
		_say({"f": 0})
		_finger_t = _t


func _raise_set() -> void:
	if not SideSet.ready_figs(_set_todo.shot.get("figs", [])):
		return
	back = _set_todo
	_set_todo = null
	back.show_behind_parent = true
	add_child(back)
	move_child(back, 0)
	back.gave_up.connect(func() -> void:
		back.queue_free()
		back = null
		covered.emit(false))
	back.arrange(left_role)
	back.me = my_role
	covered.emit(true)
	_push_set(0.0)


## 天漫到多远了：没碰上的时候是负的
func pour() -> float:
	return clampf(_since_join() * POUR, -20.0, 420.0) if join_at >= 0.0 and _since_join() > 0.0 else -20.0


func _push_set(_delta: float) -> void:
	# 指尖一碰，镜头从自己身上平着挪到缝边上，两块屏这才成了一扇窗
	var s := _since_join()
	_pan = PAN * (1.0 - smoothstep(0.0, 1.3, s)) if join_at >= 0.0 else PAN
	if back == null:
		return
	var w := table.window()
	w.position.x -= table.side * _pan
	back.window = w
	back.clock = fposmod(now(), 3600.0)
	back.open_at = Vector2(-table.side * _pan, seam_y())
	back.open_r = pour()
	var p := 0.0
	if shower >= 0.0:
		p = maxf(p, exp(-maxf(now() - shower - 1.0, 0.0) * 0.5) * smoothstep(0.0, 0.8, now() - shower))
	if kite_at >= 0.0:
		p = maxf(p, smoothstep(0.0, 0.5, now() - kite_at) * (0.25 + 0.75 * exp(-maxf(now() - kite_at - 0.5, 0.0) * 0.8)))
	back.party = p
	back.alone = _pan > 0.5
	for r: String in ["qing", "mei"]:
		var at: Variant = _points(r)
		var n := "left" if r == left_role else "right"
		if at is Vector2:
			back.point_at[n] = at
		else:
			back.point_at.erase(n)
	var shine: Variant = _shine()
	back.shine(shine)


## 他这会儿指着哪儿：自己的手指、TA 的手指；风筝上了天，两个人都牵着线
func _points(r: String) -> Variant:
	if kite_at >= 0.0 and now() > kite_at + 0.4:
		return kite_pose(now()) * Vector2(-4.0 if r == left_role else 14.0, 47.0)
	if r == my_role:
		for i: int in _fingers:
			if _fingers[i].has("p"):
				return _fingers[i].p
	elif ta_finger is Vector2 and _t - _ta_seen < 1.0:
		return ta_finger
	for m: Dictionary in fallen:
		if m.by == r and now() - float(m.at) < 0.8:
			return _where(m)
	return null


## 最亮的那颗流星在哪儿：从人头上过的时候，脸上亮一下
func _shine() -> Variant:
	var best: Variant = null
	var k := 0.0
	for m: Dictionary in fallen:
		var a := 1.0 - clampf((now() - float(m.at)) / 1.8, 0.0, 1.0)
		if a > k:
			k = a
			best = Vector3(_where(m).x, _where(m).y, k * (0.7 + 0.12 * mini(int(m.n), 6)))
	for i: int in held:
		var p: Vector2 = held[i].p
		best = Vector3(p.x, p.y, 0.9)
	return best


func _take_half() -> void:
	await get_tree().process_frame
	var img: Image
	var v := get_viewport()
	quiet = true
	_words.queue_redraw()
	await RenderingServer.frame_post_draw
	img = v.get_texture().get_image()
	quiet = false
	if img == null or img.is_empty():
		return
	half = ImageTexture.create_from_image(img)
	_shot_t = _t
	cue.emit("act_photo", -2.0, 1.0)
	DirAccess.make_dir_recursive_absolute("user://side")
	img.save_png("user://side/half_%s.png" % my_role)


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _px(u: Vector2) -> Vector2:
	return table.to_px(u + Vector2(table.side * _pan, 0.0))


func tint_at(x: float) -> Color:
	var l: Color = P.role_color(left_role).lerp(Color("#8CF0E4") if left_role == "qing" else Color("#FF9DB2"), 0.45)
	var r_role := "mei" if left_role == "qing" else "qing"
	var r: Color = P.role_color(r_role).lerp(Color("#8CF0E4") if r_role == "qing" else Color("#FF9DB2"), 0.45)
	return l.lerp(r, smoothstep(-60.0, 60.0, x)).lerp(GOLD, exp(-x * x / 700.0) * 0.8)


func _glow(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect(_soft, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


## 剪出来的四角星
func _cross(c: CanvasItem, at: Vector2, r: float, col: Color, turn := 0.0) -> void:
	var pts := PackedVector2Array()
	for k in 8:
		var a := turn + k * PI / 4.0
		pts.append(at + Vector2.from_angle(a) * (r if k % 2 == 0 else r * 0.24))
	c.draw_colored_polygon(pts, col)


func _draw() -> void:
	if back == null:
		_draw_flat()
	if kite_at >= 0.0:
		_draw_kite()


func _draw_lights() -> void:
	var c := _lights
	var g := table.ppu
	if phase == "seam":
		_draw_edges(c)
	if phase != "sky" or snap_at >= 0.0 and half != null and half.get_size().x > 0:
		return
	var t := now()
	var s := _since_join()
	if s > 0.0 and s < 1.6:                    # 指尖碰上的那一点
		var k := 1.0 - s / 1.6
		var at := table.to_px(Vector2(table.edge(), seam_y()))   # 贴着真的那条边，不跟着镜头挪
		_glow(c, at, g * (16.0 + 46.0 * (1.0 - k)), Color(GOLD, 0.95 * k * k))
	for a: Array in settled:
		var p := _px(a[0])
		var tw := 0.8 + 0.2 * sin(t * 2.0 + (a[0] as Vector2).x)
		_glow(c, p, g * 4.5, Color(tint_at((a[0] as Vector2).x), 0.55 * tw))
		_cross(c, p, g * (1.5 + 0.12 * mini(int(a[1]), 8)), Color(1, 1, 1, tw))
	if shower >= 0.0 and t > shower and t - shower < 7.0:
		_draw_shower(c, t - shower)
	for m: Dictionary in fallen:
		_draw_meteor(c, m, t)
	for i: int in held:
		_draw_held(c, held[i].p, int(held[i].n), t)
	if not ta_held.is_empty() and ta_finger is Vector2:
		_draw_held(c, ta_held.p, int(ta_held.n), t)
	_draw_lines(c, t)


## 流星：头上一团光，后头一条越来越细的尾巴。接过几个来回，尾巴就多几股颜色
func _draw_meteor(c: CanvasItem, m: Dictionary, t: float) -> void:
	var age := t - float(m.at)
	if age < 0.0:
		return
	var g := table.ppu
	var n: int = mini(int(m.n), 8)
	var fade := 1.0 - smoothstep(1.4, Table.REST, age) * 0.6
	var head := _where(m, t)
	var tail := 0.30 + 0.05 * n
	var pts: Array = []
	for k in 15:
		var u := float(k) / 14.0
		var back_t := age - tail * u
		if back_t < 0.0:
			break
		pts.append(Table.fly(m.p, m.v, back_t))
	_draw_tail(c, pts, g * (1.4 + 0.13 * n), 0.6 * fade, false)
	_draw_tail(c, pts, g * (0.55 + 0.05 * n), 0.95 * fade, true)
	if n >= 2 and pts.size() > 3:               # 接过来回的，尾巴边上撒着火星
		for k in n * 3:
			var u := fposmod(k * 0.381 + t * 1.7, 1.0)
			var q: Vector2 = pts[mini(int(u * (pts.size() - 1)), pts.size() - 1)]
			var off := Vector2(sin(k * 7.3 + t * 3.0), cos(k * 4.1 + t * 2.0)) * (0.8 + 2.6 * u)
			_cross(c, _px(q + off), g * 0.55 * (1.0 - u * 0.6), Color(GOLD, (1.0 - u) * fade))
	var p := _px(head)
	_glow(c, p, g * (9.0 + 1.3 * n) * fade, Color(tint_at(head.x), 0.85 * fade))
	_cross(c, p, g * (2.5 + 0.22 * n), Color(1, 1, 0.96, fade), age * 2.0)


## 一条越来越细、越来越淡的尾巴：整条是一张面，接头看不出来
func _draw_tail(c: CanvasItem, pts: Array, wide: float, alpha: float, white: bool) -> void:
	if pts.size() < 2 or _px(pts[0]).distance_to(_px(pts[-1])) < 4.0:
		return
	for k in pts.size() - 1:
		var quad := PackedVector2Array()
		var cols := PackedColorArray()
		for e: Array in [[k, 1.0], [k + 1, 1.0], [k + 1, -1.0], [k, -1.0]]:
			var i: int = e[0]
			var u := i / 14.0
			var dir := (_px(pts[maxi(i - 1, 0)]) - _px(pts[mini(i + 1, pts.size() - 1)])).normalized()
			quad.append(_px(pts[i]) + dir.orthogonal() * wide * (1.0 - u) * float(e[1]))
			cols.append(Color(Color(1, 1, 0.94) if white else tint_at((pts[i] as Vector2).x), alpha * (1.0 - u)))
		if quad[0].distance_to(quad[1]) > 0.5:
			c.draw_primitive(quad, cols, PackedVector2Array())


func _draw_held(c: CanvasItem, u: Vector2, n: int, t: float) -> void:
	var g := table.ppu
	var p := _px(u)
	_glow(c, p, g * (15.0 + 1.5 * n + sin(t * 9.0)), Color(tint_at(u.x), 0.95))
	for k in 5 + n:
		var a := t * (2.4 + 0.2 * n) + k * TAU / (5 + n)
		_cross(c, p + Vector2.from_angle(a) * g * (5.6 + sin(t * 5.0 + k) * 0.7), g * 0.8, GOLD, a)
	_cross(c, p, g * 3.4, Color.WHITE, t)


func _draw_shower(c: CanvasItem, s: float) -> void:
	var g := table.ppu
	for k in 34:
		var born := fposmod(k * 0.6180339, 1.0) * 4.6
		var u := (s - born) / 0.95
		if u <= 0.0 or u >= 1.0:
			continue
		var from := Vector2(-150.0 + fposmod(k * 0.7548777, 1.0) * 270.0, 58.0 + fposmod(k * 0.5698403, 1.0) * 16.0)
		var dir := Vector2(0.86, -0.42) * (60.0 + 40.0 * fposmod(k * 0.33, 1.0))
		var a := from + dir * u
		var b := from + dir * maxf(u - 0.24, 0.0)
		var k2 := sin(u * PI)
		c.draw_line(_px(b), _px(a), Color(tint_at(a.x), 0.5 * k2), g * 1.0, true)
		c.draw_line(_px(b.lerp(a, 0.5)), _px(a), Color(1, 1, 0.95, 0.95 * k2), g * 0.45, true)
		_glow(c, _px(a), g * 4.5, Color(tint_at(a.x), 0.7 * k2))


func _draw_lines(c: CanvasItem, t: float) -> void:
	var g := table.ppu
	var out := smoothstep(0.0, 1.0, t - kite_at) if kite_at >= 0.0 else 0.0
	if kite_on >= 0.0 and t > kite_on and out < 1.0:
		var show_k := smoothstep(0.0, 1.2, t - kite_on) * (1.0 - out)
		for i in LINES.size():
			var a: Vector2 = STARS[LINES[i][0]]
			var b: Vector2 = STARS[LINES[i][1]]
			if linked.has(i):
				var k := clampf((t - float(linked[i])) / 0.25, 0.0, 1.0)
				var hot := exp(-maxf(t - float(linked[i]), 0.0) * 2.5)
				var mid := a.lerp(b, 0.5)
				c.draw_line(_px(mid.lerp(a, k)), _px(mid.lerp(b, k)), Color(tint_at(mid.x), (0.35 + 0.5 * hot) * show_k), g * 2.4, true)
				c.draw_line(_px(mid.lerp(a, k)), _px(mid.lerp(b, k)), Color(1, 1, 0.92, 0.95 * show_k), g * 0.6, true)
			else:
				var long := a.distance_to(b)
				for d in int(long / 3.2):
					var p := a.lerp(b, (d + 0.5) * 3.2 / long)
					c.draw_circle(_px(p), g * 0.26, Color(1, 1, 1, 0.34 * show_k), true, -1.0, true)
		for i in STARS.size():
			var p: Vector2 = STARS[i]
			var beat := 0.75 + 0.25 * sin(t * 3.0 - i * 0.7)
			_glow(c, _px(p), g * 7.5, Color(tint_at(p.x), 0.8 * beat * show_k))
			_cross(c, _px(p), g * 2.9, Color(1, 1, 0.95, show_k))
	for tie: Array in ties:
		c.draw_line(_px(tie[0]), _px(tie[1]), Color(tint_at((tie[0] as Vector2).x), 0.35), g * 1.6, true)
		c.draw_line(_px(tie[0]), _px(tie[1]), Color(1, 1, 0.94, 0.8), g * 0.4, true)
	for w: Array in wrong:
		var k := 1.0 - (t - float(w[2])) / 1.2
		c.draw_line(_px(STARS[w[0]]), _px(STARS[w[1]]), Color(1, 1, 1, 0.5 * k), g * 0.4, true)
	for i: int in _fingers:                     # 手指头拽着的那根线
		var f: Dictionary = _fingers[i]
		if f.has("star") and int(f.star) >= 0:
			_draw_thread(c, f.from, f.p, t)
	if ta_finger is Vector2 and _t - _ta_seen < 0.6 and ta_held.is_empty():
		_glow(c, _px(ta_finger), g * 6.0, Color(P.role_color(other()), 0.5))
	for s: Dictionary in sparks:                # 拽到缝上、等对面接的那一头
		var from: Vector2 = s.free if s.free is Vector2 else STARS[maxi(int(s.star), 0)]
		var at := Vector2((table.edge() if s.by == other() else table.edge()), s.y)
		if s.by == my_role:
			_draw_thread(c, from, at, t)
		var beat := 0.5 + 0.5 * sin(t * 7.0)
		_glow(c, _px(at), g * (9.0 + 4.0 * beat), Color(GOLD, 0.95))
		_cross(c, _px(at), g * (2.2 + 0.8 * beat), Color.WHITE)
		if s.by == other():
			for r in 2:
				var u := fposmod(t * 0.9 + r * 0.5, 1.0)
				c.draw_arc(_px(at), g * (4.0 + 13.0 * u), 0.0, TAU, 40, Color(GOLD, 0.7 * (1.0 - u)), g * 0.35, true)


func _draw_thread(c: CanvasItem, a: Vector2, b: Vector2, t: float) -> void:
	var g := table.ppu
	c.draw_line(_px(a), _px(b), Color(GOLD, 0.35 + 0.1 * sin(t * 12.0)), g * 2.0, true)
	c.draw_line(_px(a), _px(b), Color(1, 1, 0.94, 0.95), g * 0.5, true)


## 碰指尖那一步：挨着的那条边在亮，手指按下去的地方聚成一团
func _draw_edges(c: CanvasItem) -> void:
	var g := table.ppu
	var breathe := 0.5 + 0.5 * sin(_t * 2.6)
	for e: int in [-1, 1]:
		var x := size.x if e > 0 else 0.0
		var want: bool = (e == (1 if my_role == "qing" else -1)) if mine.e == 0 and theirs.e == 0 else (mine.e == e or theirs.e == -e)
		if not want:
			continue
		var col: Color = P.role_color(my_role).lerp(Color.WHITE, 0.25)
		for k in 14:
			var y := size.y * (k + 0.5) / 14.0
			_glow(c, Vector2(x, y), g * (11.0 + 4.0 * breathe), Color(col, 0.22 + 0.20 * breathe))
		c.draw_line(Vector2(x, 0.0), Vector2(x, size.y), Color(col, 0.5 + 0.5 * breathe), g * 1.1)
		if mine.e == e:
			var at := Vector2(x, size.y - float(mine.y) * table.ppm)
			_glow(c, at, g * 24.0, Color(GOLD, 0.95))
			_cross(c, at, g * (5.0 + breathe), Color.WHITE, _t)
		if theirs.e == -e:                      # TA 的指尖就在边那头
			var at := Vector2(x, size.y - float(theirs.y) * table.ppm)
			for r in 3:
				var u := fposmod(_t * 0.7 + r / 3.0, 1.0)
				c.draw_arc(at, g * (5.0 + 24.0 * u), 0.0, TAU, 48, Color(P.role_color(other()).lerp(Color.WHITE, 0.3), 0.8 * (1.0 - u)), g * 0.5, true)


## 纸风筝：左一半印青，右一半印梅（谁在左边印谁的颜色），两根线，一人牵一根
func _draw_kite() -> void:
	var t := now()
	var k := smoothstep(0.0, 0.8, t - kite_at)
	if k <= 0.0:
		return
	var g := table.ppu
	var x := kite_pose(t)
	var at := func(p: Vector2) -> Vector2: return _px(x * p)
	var w: Vector2 = STARS[0]
	var n: Vector2 = STARS[1]
	var e: Vector2 = STARS[2]
	var s: Vector2 = STARS[3]
	var mid := w.lerp(e, 0.46)
	var a: Color = P.role_color(left_role)
	var b: Color = P.role_color("mei" if left_role == "qing" else "qing")
	# 线：从风筝肚子上分出来两根，垂到两个人手里
	for i in 2:
		var from: Vector2 = x * mid
		var to := hand_of("left" if i == 0 else "right")
		var pts := PackedVector2Array()
		for q in 25:
			var u := q / 24.0
			var p := from.lerp(to, u)
			p.y -= sin(u * PI) * from.distance_to(to) * 0.10
			p.x += sin(u * PI + t * 1.1) * 0.8
			pts.append(_px(p))
		draw_polyline(pts, Color(P.INK, 0.6 * k), g * 0.8, true)
		draw_polyline(pts, Color(P.PAPER_HI, k), maxf(g * 0.36, 2.0), true)
	# 尾巴：两条纸带，后一节晚一点到
	for row: Array in [[3, 4, 5, 6, a], [2, 7, 8, 9, b]]:
		var pts := PackedVector2Array()
		var path := [STARS[row[0]], STARS[row[1]], STARS[row[2]], STARS[row[3]]]
		for q in 40:
			var u := q / 39.0 * 2.999
			var i := int(u)
			var p: Vector2 = (path[i] as Vector2).cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)], path[mini(i + 2, 3)], u - i)
			var late: Vector2 = kite_pose(t - 0.28 * u) * p
			late.y += sin(t * 2.4 - u * 2.6) * 1.5 * u * k
			pts.append(_px(late))
		draw_polyline(pts, Color(P.INK, 0.9 * k), g * 1.7, true)
		draw_polyline(pts, Color((row[4] as Color).lerp(P.PAPER_HI, 0.25), k), g * 1.15, true)
		for q: int in [12, 20, 28, 36]:
			var p := pts[q]
			var d := (pts[q] - pts[q - 1]).normalized() * g
			var o := d.orthogonal()
			for sg: float in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([p, p + (d * 0.9 + o * 2.2) * sg, p + (-d * 0.9 + o * 2.2) * sg]), Color(P.PAPER_HI, k))
	# 身子
	for face: Array in [[w, n, mid, a, 0.10], [n, e, mid, b, 0.10], [e, s, mid, b, -0.16], [s, w, mid, a, -0.16]]:
		var col: Color = (face[3] as Color)
		col = col.lightened(float(face[4])) if float(face[4]) > 0.0 else col.darkened(-float(face[4]))
		draw_colored_polygon(PackedVector2Array([at.call(face[0]), at.call(face[1]), at.call(face[2])]), Color(col, k))
	for ring: Array in [[0.80, 0.70]]:          # 里头一圈白纸
		var o := PackedVector2Array()
		for p: Vector2 in [w, n, e, s, w]:
			o.append(at.call(mid.lerp(p, ring[0])))
		draw_polyline(o, Color(P.PAPER_HI, 0.92 * k), g * 0.8, true)
	draw_line(at.call(w), at.call(e), Color(P.INK, k), g * 0.5, true)
	draw_line(at.call(n), at.call(s), Color(P.INK, k), g * 0.5, true)
	var edge := PackedVector2Array([at.call(w), at.call(n), at.call(e), at.call(s), at.call(w), at.call(n)])
	draw_polyline(edge, Color(P.INK, k), g * 0.9, true)
	for eye: Vector2 in [mid.lerp(n, 0.42).lerp(w, 0.22), mid.lerp(n, 0.42).lerp(e, 0.22)]:   # 沙燕那样的两只眼睛
		draw_circle(at.call(eye), g * 2.5, Color(P.PAPER_HI, k), true, -1.0, true)
		draw_circle(at.call(eye), g * 1.25, Color(P.INK, k), true, -1.0, true)


## 这个人举着的那只手，在桌面上哪儿
func hand_of(n: String) -> Vector2:
	if back != null:
		return back.hand_on_glass(n)
	return Vector2(-17.0 if n == "left" else 17.0, 31.0)


# ---- 字 ----

func hint() -> String:
	if _gone >= 0.0 and not here and phase != "wait":
		return "%s走开了" % who(other())
	match phase:
		"wait":
			return "等%s也点开……" % who(other())
		"seam":
			if _apart_by.get(my_role, false):
				return "跟%s说一声，也点「不在一块儿」" % who(other())
			if _apart_by.get(other(), false):
				return "%s说你们不在一块儿。真不在，你也点一下" % who(other())
			if mine.e != 0 and mine.e == theirs.e:
				return "一个按左边，一个按右边"
			if mine.e != 0:
				return "按住别动，等%s的指尖" % who(other())
			if theirs.e != 0:
				return "%s按着呢，你按这边" % who(other())
			return "两台手机挨着放，指尖在缝上碰一下"
	if snap_at >= 0.0:
		return "另外半张在%s那儿" % who(other()) if now() > snap_at + FLASH else ""
	if _since_join() < 1.6:
		return ""
	if lining:
		return "两根线要是断开了，拖到对上"
	if kite_at >= 0.0:
		return "一人牵一根" if now() - kite_at < 9.0 else "星星随便连，流星随便扔"
	if kite_on >= 0.0 and now() > kite_on:
		for s: Dictionary in sparks:
			if s.by == other():
				return "%s递过来了，接着拖" % who(other())
			return "递过去了，等%s接" % who(other())
		return "连一只风筝。够不着的，拖到缝上递过去"
	if not ta_held.is_empty() or trips > 0:
		return "%d 个来回" % trips if trips > 0 else ""
	for m: Dictionary in fallen:
		if m.by == other():
			return "按住它，甩回去"
	return "往%s那边甩一颗" % who(other())


func _draw_words() -> void:
	_btn = {}
	if quiet:
		return
	var c := _words
	var safe := Kit.safe_sides(self)
	if snap_at >= 0.0 and half != null and half.get_size().x > 8.0:
		_draw_half(c)
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, clampf(1.0 - (_t - _shot_t) / FLASH, 0.0, 1.0)))
	if lining and _since_join() > 1.4:
		_draw_threads(c)
	var s := hint()
	if s != _hint:
		_hint = s
		_hint_t = _t
	# 天上的字看过就收：往上缩回去。要等人的那几句一直留着
	var up := smoothstep(6.0, 6.6, _t - _hint_t) if phase == "sky" and here and not lining and snap_at < 0.0 else 0.0
	var out_left := table.side < 0 or phase != "sky"
	var y := lerpf(56.0, -120.0, up)
	if s != "" and up < 1.0:
		var f := P.display()
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H).x + 60.0
		var x := safe.x + 40.0 if out_left else size.x - safe.y - 40.0 - w
		var r := Rect2(Vector2(x, y), Vector2(w, 76.0))
		Paper.sheet(c.get_canvas_item(), r, P.PAPER_HI, P.INK, P.role_color(my_role), Vector2(5, 6), 3.0)
		c.draw_string(f, r.position + Vector2(30.0, 52.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H, P.INK)
	# 按钮排在下沿靠外的那一头，不挡缝
	var row: Array = [["back", "回去"]]
	if phase == "seam" and here and not _apart_by.get(my_role, false):
		row.append(["apart", "不在一块儿"])
	if lining and _since_join() > 1.4:
		row.append(["lined", "对上了"])
	if phase == "sky" and kite_at >= 0.0 and now() > kite_at + 3.0 and snap_at < 0.0:
		row.append(["snap", "留下这一晚"])
	var bx := safe.x + 40.0
	if not out_left:
		row.reverse()
		bx = size.x - safe.y - 40.0
		for b: Array in row:
			bx -= _btn_w(b[1]) + 20.0
		bx += 20.0
	for b: Array in row:
		var w := _btn_w(b[1])
		var r := Rect2(Vector2(bx, size.y - 116.0), Vector2(w, 76.0))
		_btn[b[0]] = r
		var main: bool = b[0] != "back" and b[0] != "apart"
		Paper.sheet(c.get_canvas_item(), r, P.INK if main else P.PAPER_HI, P.INK, P.role_color(my_role) if main else Color(0, 0, 0, 0), Vector2(5, 6), 3.0)
		c.draw_string(P.display(), r.position + Vector2(28.0, 50.0), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_BODY, P.PAPER_HI if main else P.INK)
		bx += w + 20.0


func _btn_w(s: String) -> float:
	return P.display().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_BODY).x + 56.0


## 对线：横穿两块屏的两根风筝线
func _draw_threads(c: CanvasItem) -> void:
	for l in 2:
		var far := table.edge() + table.side * 74.0
		var a := _px(Vector2(table.edge(), _line_y(l)))
		var b := _px(Vector2(far, _line_y(l)))
		c.draw_line(a, b, P.INK, 9.0, true)
		c.draw_line(a, b, P.PAPER_HI, 4.0, true)
		var knob := _px(Vector2(table.edge() + table.side * 16.0, _line_y(l)))
		c.draw_circle(knob, 25.0, P.INK, true, -1.0, true)
		c.draw_circle(knob, 20.0, P.PAPER_HI if _line_grab != l else P.LAMP, true, -1.0, true)
		for sg: float in [-1.0, 1.0]:
			c.draw_colored_polygon(PackedVector2Array([knob + Vector2(-8, 5 * sg), knob + Vector2(8, 5 * sg), knob + Vector2(0, 14 * sg)]), P.INK)


## 我这半张：靠缝的那条边是撕开的，正好和 TA 那半张对得上
func _draw_half(c: CanvasItem) -> void:
	var k := smoothstep(0.0, 0.6, now() - snap_at - 0.25)
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(P.INK, 0.72 * k))
	var h := size.y * 0.66
	var w := h * size.x / size.y
	var rim := 26.0
	var inner := size.x - table.side * 0.0 if table.side < 0 else 0.0
	var x0 := inner - w - 70.0 if table.side < 0 else inner + 70.0
	var top := (size.y - h) / 2.0 - 16.0
	var paper := PackedVector2Array()
	var pic := PackedVector2Array()
	var uv := PackedVector2Array()
	var out_x := x0 - rim if table.side < 0 else x0 + w + rim
	var torn := x0 + w if table.side < 0 else x0
	paper.append(Vector2(out_x, top - rim))
	pic.append(Vector2(x0 if table.side < 0 else x0 + w, top))
	uv.append(Vector2(0.0 if table.side < 0 else 1.0, 0.0))
	for i in 27:
		var u := i / 26.0
		var bite := (sin(i * 2.39) * 9.0 + sin(i * 5.13) * 6.0)
		paper.append(Vector2(torn + bite - table.side * 7.0, lerpf(top - rim, top + h + rim * 2.6, u)))
		pic.append(Vector2(torn + bite, lerpf(top, top + h, u)))
		uv.append(Vector2((torn + bite - x0) / w, u))
	paper.append(Vector2(out_x, top + h + rim * 2.6))
	pic.append(Vector2(x0 if table.side < 0 else x0 + w, top + h))
	uv.append(Vector2(0.0 if table.side < 0 else 1.0, 1.0))
	c.draw_set_transform(Vector2(0.0, (1.0 - k) * size.y * 0.3))
	c.draw_colored_polygon(paper, Color(P.PAPER_HI, k))
	c.draw_colored_polygon(pic, Color(1, 1, 1, k), uv, half)
	c.draw_set_transform(Vector2.ZERO)


## 画不动实景的机器：天、楼、两个人都是剪影，玩法一样
func _draw_flat() -> void:
	var g := table.ppu
	for i in 24:
		var u := i / 24.0
		draw_rect(Rect2(0.0, size.y * u, size.x, size.y / 24.0 + 1.0), Color("#080D2A").lerp(Color("#33336B"), pow(u, 1.6)))
	var open := pour()
	for i in 120:
		var x := -180.0 + i * 3.0
		var p := Vector2(x, 43.0 + x * 0.115 + sin(x * 0.05) * 3.0 + sin(i * 2.4) * 4.5)
		var on := 0.16 + 0.84 * (1.0 - smoothstep(open - 16.0, maxf(open, -15.9), p.distance_to(Vector2(0.0, 33.0))))
		_glow(self, _px(p), g * (17.0 + 9.0 * sin(i * 1.7)), Color(tint_at(x), 0.20 * on))
	for i in _strewn.size():
		var big := i % 9 == 0
		var a := 0.55 + 0.45 * sin(now() * (0.7 + fmod(i * 0.37, 1.3)) + i)
		if big:
			_cross(self, _px(_strewn[i]), g * 1.1, Color(1, 1, 0.96, 0.5 + 0.5 * a))
		else:
			draw_circle(_px(_strewn[i]), g * 0.22, Color(1, 1, 1, 0.35 + 0.4 * a), true, -1.0, true)
	for i in 26:
		var x := -200.0 + i * 16.0
		var tall := 27.0 + 9.0 * fposmod(sin(i * 12.9) * 43.7, 1.0)
		var a := _px(Vector2(x, tall))
		draw_rect(Rect2(a, Vector2(g * 13.0, size.y - a.y)), Color("#1B1B44"))
		for q in 3:
			if fposmod(sin(i * 7.7 + q * 3.1) * 91.0, 1.0) > 0.45:
				draw_rect(Rect2(_px(Vector2(x + 2.0 + q * 3.4, tall - 4.0 - q % 2 * 4.0)), Vector2(g * 1.4, g * 1.8)), Color(P.LAMP, 0.75))
	var floor_px := _px(Vector2(0.0, 5.0)).y
	draw_rect(Rect2(0.0, floor_px, size.x, size.y - floor_px), P.INK)
	for n: String in ["left", "right"]:
		var sg := -1.0 if n == "left" else 1.0
		if _pan > 0.5 and (n == "left") != (table.side < 0):
			continue
		var role := left_role if n == "left" else ("mei" if left_role == "qing" else "qing")
		_draw_lying(sg, role, hand_of(n))


## 躺着的一个人，剪影：头在缝这一头，一条腿支着（小满）、裙子铺着（阿蘅），一只手举着
func _draw_lying(sg: float, role: String, hand_at: Vector2) -> void:
	var g := table.ppu
	var cloth: Color = P.role_color(role).lerp(NIGHT, 0.45)
	var skin := Color("#C98F86").lerp(NIGHT, 0.25)
	var hair := Color("#0A0B1C")
	var limb := func(pts: Array, w: float, col: Color) -> void:      # 圆头圆关节的一条
		for i in pts.size():
			draw_circle(_px(Vector2(sg * pts[i].x, pts[i].y)), g * w * 0.5, col, true, -1.0, true)
			if i > 0:
				draw_line(_px(Vector2(sg * pts[i - 1].x, pts[i - 1].y)), _px(Vector2(sg * pts[i].x, pts[i].y)), col, g * w, true)
	if role == "qing":
		limb.call([Vector2(38, 10), Vector2(51, 21), Vector2(60, 7.5)], 4.6, skin.darkened(0.2))
		limb.call([Vector2(38, 10), Vector2(49, 22), Vector2(64, 20.5)], 4.6, skin)
		limb.call([Vector2(37, 10), Vector2(47, 20)], 7.0, hair.lightened(0.08))
	else:
		limb.call([Vector2(44, 9), Vector2(66, 8.5)], 4.2, skin)
		var hem := PackedVector2Array()
		for q: Vector2 in [Vector2(32, 13.5), Vector2(54, 15), Vector2(56, 5.4), Vector2(32, 5.4)]:
			hem.append(_px(Vector2(sg * q.x, q.y)))
		draw_colored_polygon(hem, cloth.darkened(0.25))
	limb.call([Vector2(21, 10), Vector2(36, 9.6)], 8.6, cloth)
	limb.call([Vector2(21, 12), Vector2(sg * hand_at.x, hand_at.y)], 2.5, skin)
	limb.call([Vector2(21, 12), Vector2(20, 16)], 3.4, cloth)
	limb.call([Vector2(9.5, 10.6), Vector2(11, 10.8)], 11.0, hair)
	limb.call([Vector2(12.4, 12.0), Vector2(12.8, 11.4)], 7.0, skin)
	limb.call([Vector2(14.6, 14.0)], 1.7, skin)
	if role == "mei":
		limb.call([Vector2(5.2, 13.5), Vector2(6.4, 15.4)], 2.6, P.role_color(role))
