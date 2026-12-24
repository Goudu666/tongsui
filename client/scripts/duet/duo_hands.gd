extends "res://scripts/duet/duo_stage.gd"
## 双人戏「头一回牵手」（二十来岁，夜里沿着河往回走）：一人管一只手。规则在 server/src/duo_hands.ts。
## 手指头按住往中间挪，手就伸过去；走到亮的灯底下得收回来；挨住了都别动，就牵上了。牵着的时候手指头动一动是捏一下。
## 屏幕上字很少：顶上一条路（前头那盏灯还有多远），底下一句现在该干什么，别的都在画面里。

const Walk := preload("res://scripts/duet/hands_walk.gd")
const Strip := preload("res://scripts/duet/hands_strip.gd")

const FULL := 420.0            ## 手指头挪这么远，手伸到正当中
const REACH := 1.6             ## 手最远伸到哪儿（和服务器一样）
const SAFE := 0.45
const MEET := 1.9
const BACK := 0.4              ## 松开以后一秒收回来多少（和服务器一样）
const SEND_EVERY := 0.09
const SQUEEZE_PX := 44.0       ## 牵着的时候手指头动这么远算捏一下
const SQUEEZE_REST := 0.55
const NIGHT := Color("#151A33")
const WARM := Color("#FFCF8A")

static var photo: ImageTexture = null  ## 牵上以后拍的那一张：结算卡上贴着

var phase := "walk"
var at := {"qing": 0.0, "mei": 0.0}
var down := {"qing": false, "mei": false}
var lit := false
var next_in := 0.0             ## 离下一回变亮、变黑还有几秒
var touched := false
var held := 0.0
var door := false

var _goal := 0.0               ## 对方的手要去的地方（消息一格一格来，匀着走过去）
var _grip_x := 0.0
var _grip_r := 0.0
var _grip := false             ## 手指头这会儿牵着自己那只手（弹开以后得重新按）
var _sent := -1.0
var _since := 0.0
var _beat := 0.0
var _shy := ""
var _shy_t := -9.0
var _touch_t := -9.0
var _blown_t := -9.0           ## 上一世牵过的：走到底下谁也没缩，那盏灯自己灭了
var _hold_t := -9.0
var _door_t := -9.0
var _sq := {"qing": -9.0, "mei": -9.0}
var _sq_x := Vector2.ZERO
var _squeezed := false         ## 捏过了：那句提示不用再写
var _glanced := false
var _shot := false


func _make_set() -> DuoSet:
	photo = null
	return Walk.new(my_role, other(), season)


func _set_up() -> void:
	_push()
	if phase == "hold":
		(back as Walk).take()


func _nearness() -> float:
	return clampf((float(at.qing) + float(at.mei)) / MEET, 0.0, 1.0)


# ----------------------------------------------------------------------
# 服务器来的
# ----------------------------------------------------------------------

func _full(f: Dictionary) -> void:
	var was := phase
	phase = str(f.get("phase", "walk"))
	for r in ["qing", "mei"]:
		at[r] = float(_dict(f.get("at")).get(r, 0)) / 100.0
		down[r] = bool(_dict(f.get("down")).get(r, false))
	_goal = at[other()]
	lit = bool(f.get("lit", false))
	next_in = float(f.get("next", 0.0))
	touched = bool(f.get("touched", false))
	held = float(f.get("held", 0.0))
	door = bool(f.get("door", false))
	if phase == "hold" and was != "hold":
		_hold_t = _t
		_sq_x = get_local_mouse_position()
		cue.emit("stamp", -4.0, 0.8)
		buzz.emit(180)
		if back != null:
			(back as Walk).take()
		if not _down:  # 牵上的那一下手指头正好抬着：老老实实告诉服务器，缓一会儿还能按回来
			down[my_role] = false
			said.emit({"down": false})


func _msg(d: Dictionary) -> void:
	if d.has("next"):
		next_in = float(d.next)
	if d.has("lit"):
		lit = int(d.lit) == 1
		if d.has("blown"):
			touched = true
			_blown_t = _t
			cue.emit("miss", -1.0, 0.7)
			buzz.emit(60)
			if back != null:
				(back as Walk).pop()
		else:
			cue.emit("tap", -8.0, 1.4 if lit else 0.8)
		if back != null and not lit:
			(back as Walk).mood("walk")
	elif d.has("shy"):
		_shy = str(d.shy)
		_shy_t = _t
		_let(_shy)
		at[_shy] = 0.0
		cue.emit("shake", -4.0, 1.2)
		if _shy == my_role:
			buzz.emit(90)
		if back != null:
			(back as Walk).mood("shy", "me" if _shy == my_role else "ta")
	elif d.has("touch"):
		touched = true
		_touch_t = _t
		for r in ["qing", "mei"]:
			_let(r)
			at[r] = 0.5
		_goal = 0.5
		cue.emit("pass", 0.0, 1.5)
		buzz.emit(140)
		if back != null:
			(back as Walk).mood("touch")
	elif d.has("squeeze"):
		var r := str(d.squeeze)
		_sq[r] = _t
		if back != null:
			(back as Walk).pulse = 1.0
			if r != my_role:
				(back as Walk).mood("glance")
		if r != my_role:
			cue.emit("tap", 0.0, 0.7)
			buzz.emit(70)
	elif d.has("door"):
		door = true
		_door_t = _t
		cue.emit("pass", -3.0, 0.9)
	elif d.has("r"):
		var r := str(d.r)
		down[r] = bool(d.get("down", false))
		if not d.has("p"):
			_goal = minf(_goal, at[r]) if r != my_role else _goal
		elif r == my_role:  # 服务器替我伸着呢
			if not _grip:
				at[r] = float(d.p) / 100.0
		else:
			_goal = float(d.p) / 100.0


func _let(r: String) -> void:
	down[r] = false
	if r == my_role:
		_grip = false
	else:
		_goal = 0.0


func _over(how: String) -> void:
	cue.emit("page" if how == "past" else "act_chat", -3.0, 0.9)


# ----------------------------------------------------------------------
# 手指头
# ----------------------------------------------------------------------

func _press(p: Vector2) -> void:
	if phase == "hold":
		down[my_role] = true
		_sq_x = p
		said.emit({"down": true})
		return
	_grip = true
	_grip_x = p.x
	_grip_r = at[my_role]
	_sent = -1.0


func _drag(p: Vector2) -> void:
	if phase == "hold":
		if p.distance_to(_sq_x) > SQUEEZE_PX and _t - float(_sq[my_role]) > SQUEEZE_REST and _t - _hold_t > 0.8:
			_sq_x = p
			_sq[my_role] = _t
			_squeezed = true
			said.emit({"down": true, "squeeze": 1})
		return
	if _grip:
		at[my_role] = clampf(_grip_r + (p.x - _grip_x) / FULL, 0.0, REACH)


func _release(_p: Vector2) -> void:
	_grip = false
	down[my_role] = false
	said.emit({"down": false})


# ----------------------------------------------------------------------
# 每一帧
# ----------------------------------------------------------------------

func _scene_tick(delta: float) -> void:
	if not both_ready():
		return
	next_in = maxf(0.0, next_in - delta)
	_since += delta
	var o := other()
	if phase == "walk":
		if not down[o] and not auto[o]:
			_goal = maxf(0.0, _goal - BACK * delta)
		at[o] = lerpf(at[o], _goal, 1.0 - exp(-14.0 * delta))
		if not _grip and not auto[my_role]:
			at[my_role] = maxf(0.0, float(at[my_role]) - BACK * delta)
		if _grip and _since >= SEND_EVERY and absf(float(at[my_role]) - _sent) > 0.004:
			_since = 0.0
			_sent = at[my_role]
			said.emit({"p": roundi(_sent * 100.0)})
	else:
		if ending == "":
			held += delta
		if back != null and not _glanced and _t - _hold_t > 4.5:
			_glanced = true
			(back as Walk).mood("glance", "ta")
		if not _shot and _t - _hold_t > 6.5:
			_shot = true
			_snap()
	# 心跳：越近越快，手里也跟着震
	_beat += delta * lerpf(0.9, 2.1, 1.0 if phase == "hold" else _nearness())
	if _beat >= 1.0:
		_beat = 0.0
		if ending == "" and _nearness() > 0.45 and (phase == "walk" or _t - _hold_t < 5.0):
			buzz.emit(18)
	_push()


func _push() -> void:
	if back == null:
		return
	var w := back as Walk
	w.reach.me = at[my_role]
	w.reach.ta = at[other()]
	w.lit = lit
	w.dying = again and phase == "walk"


## 拍一张：结算卡上贴着
func _snap() -> void:
	if back == null:
		return
	(back as Walk).mood("glance")
	await get_tree().create_timer(0.5).timeout
	if back == null or not is_inside_tree():
		return
	await RenderingServer.frame_post_draw
	if back == null:
		return
	var im: Image = back.vp.get_texture().get_image()
	if im == null or im.is_empty():
		return
	var h := mini(im.get_height(), int(im.get_width() * 9.0 / 16.0))
	var w := int(h * 16.0 / 9.0)
	im = im.get_region(Rect2i((im.get_width() - w) / 2, (im.get_height() - h) / 2, w, h))
	im.resize(720, 405, Image.INTERPOLATE_LANCZOS)
	photo = ImageTexture.create_from_image(im)


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _scene_draw() -> void:
	if back == null:
		_draw_wait()
	elif (back as Walk).blink > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, minf(1.0, (back as Walk).blink * 1.6)))
	_draw_glow()
	if not both_ready():
		return
	if phase == "walk":
		_draw_road()
		_draw_finger()
	_draw_squeeze()
	_draw_words()


## 四边：黑的时候压暗，手越近越泛红，跟着心跳一涨一落
func _draw_glow() -> void:
	var near := 1.0 if phase == "hold" else _nearness()
	var thump := exp(-_beat * 5.0)
	var lamp: float = (back as Walk)._lit_k if back != null else float(lit)
	var dark := 0.0 if phase == "hold" else 1.0 - lamp
	if dark > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, 0.34 * dark))
		_edge(Color(NIGHT, 0.6 * dark), 0.42)
	if phase == "walk" and lamp > 0.0:  # 头顶那盏灯罩下来的一锥光
		var top := Vector2(size.x * 0.5, -80.0)
		for i in 7:
			var w := size.x * (0.16 + 0.055 * i)
			var warm := Color(WARM, 0.034 * lamp)
			draw_polygon(PackedVector2Array([top - Vector2(60, 0), top + Vector2(60, 0), Vector2(top.x + w, size.y), Vector2(top.x - w, size.y)]), PackedColorArray([warm, warm, Color(WARM, 0.0), Color(WARM, 0.0)]))
	if near > 0.35 and ending == "":
		_edge(Color(P.MEI, (near - 0.35) * (0.22 + 0.30 * thump)), 0.22)


func _edge(c: Color, deep: float) -> void:
	var clear := Color(c, 0.0)
	var a := Vector2(size.x * deep, size.y * deep)
	var inn := [Vector2(a.x, a.y), Vector2(size.x - a.x, a.y), size - a, Vector2(a.x, size.y - a.y)]
	var out := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	for i in 4:
		var k := (i + 1) % 4
		draw_polygon(PackedVector2Array([out[i], out[k], inn[k], inn[i]]), PackedColorArray([c, c, clear, clear]))


## 顶上一条路：两个点是你们俩，前头那盏灯照着钟往这边来
func _draw_road() -> void:
	var y := 118.0
	var cx := size.x * 0.36
	var ci := get_canvas_item()
	var w := size.x * 0.40
	Paper.stroke(ci, PackedVector2Array([Vector2(cx - 90.0, y), Vector2(cx + w, y)]), Color(P.PAPER_HI, 0.55), 5.0, false, 3.0)
	var px := w / 7.5  # 一秒走多宽
	var lamp := cx + (next_in * px if not lit else -(2.6 - next_in) * 18.0)
	if lamp < cx + w:
		var on := 1.0 if lit else 0.55
		if again:   # 要坏的灯：一闪一闪的
			on *= Walk.flicker(_t)
		if lit:
			draw_circle(Vector2(lamp, y - 40.0), 74.0 + 5.0 * sin(_t * 9.0), Color(WARM, 0.25 * on), true, -1.0, true)
		draw_line(Vector2(lamp, y), Vector2(lamp, y - 52.0), P.PAPER_HI, 6.0)
		draw_circle(Vector2(lamp, y - 58.0), 17.0, Color(WARM, on), true, -1.0, true)
	for r in ["qing", "mei"]:
		var s := -1.0 if r == my_role else 1.0
		draw_circle(Vector2(cx + s * lerpf(17.0, 11.0, _nearness()), y), 13.0, P.PAPER_HI, true, -1.0, true)
		draw_circle(Vector2(cx + s * lerpf(17.0, 11.0, _nearness()), y), 9.5, P.role_color(r), true, -1.0, true)


## 自己那只手上一个圈：没按着的时候一呼一吸，告诉你从这儿按
func _draw_finger() -> void:
	if back == null or _grip or auto[my_role] or lit and not again:
		return
	var hand: Vector2 = back.on_screen(((back as Walk)._me.hand_to if (back as Walk)._me.hand_to != null else (back as Walk).meet()) as Vector3)
	var k := fmod(_t * 0.8, 1.0)
	draw_arc(hand, 34.0 + 46.0 * k, 0.0, TAU, 48, Color(P.PAPER_HI, 1.0 - k), 5.0, true)
	draw_circle(hand, 15.0, P.role_color(my_role), true, -1.0, true)
	for i in 3:
		var x := hand.x + 62.0 + i * 30.0 + 8.0 * sin(_t * 5.0 - i)
		draw_polyline(PackedVector2Array([Vector2(x, hand.y - 16.0), Vector2(x + 15.0, hand.y), Vector2(x, hand.y + 16.0)]), Color(P.PAPER_HI, 0.9 - i * 0.22), 6.0, true)


## 捏一下：从两只手那儿荡开一圈，谁捏的谁的颜色
func _draw_squeeze() -> void:
	if phase != "hold":
		return
	var c := size * Vector2(0.5, 0.72)
	if back != null:
		c = back.on_screen((back as Walk).meet())
	for r in ["qing", "mei"]:
		var k := (_t - float(_sq[r])) / 0.7
		if k < 1.0:
			draw_arc(c, 30.0 + 150.0 * ease(k, 0.4), 0.0, TAU, 72, Color(P.role_color(r), 1.0 - k), 16.0 * (1.0 - k) + 2.0, true)


func _draw_words() -> void:
	if ending != "":
		return
	var y := 0.90
	if phase == "hold":
		var k := _t - _hold_t
		if _t - _door_t < 2.6:
			_banner("到楼门口了", P.OVERLAP, y)
		elif not down[my_role] and not auto[my_role] and k > 0.3:
			_banner("手要滑开了，按住", P.MEI, y)
		elif k < 2.6:
			_banner("牵上了", P.MEI, y, P.FS_TITLE)
		elif not _squeezed and not door:
			_banner("手指头动一动，捏%s一下" % who(other()), P.INK, y)
		return
	if _t - _shy_t < 1.4:
		_banner("灯一照，%s的手缩回去了" % ("你" if _shy == my_role else who(_shy)), P.OVERLAP, y)
	elif _t - _touch_t < 1.6:
		_banner("手背蹭了一下", P.MEI, y)
	elif _t - _blown_t < 1.6 and not lit:
		_banner("灯灭了", P.MEI, y)
	elif lit and again:
		_banner("灯要灭了，都别缩手", P.MEI, y)
	elif lit:
		_banner("走到亮处了，手收着", P.OVERLAP, y)
	elif touched and float(at.qing) + float(at.mei) >= MEET:
		_banner("挨着了，别动", P.MEI, y)
	elif float(at[my_role]) > SAFE and next_in < 1.4:
		_banner("前头那盏一闪一闪的" if again else "前头那盏是亮的", P.OVERLAP, y)
	elif not _grip:
		_banner("按住，往%s那边挪" % who(other()), P.INK, y)


# ---- 平的（机器扛不住 3D 的时候）：夜里的河堤，两个背影，两只手 ----

func _draw_flat() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	var ground := size.y * 0.72
	draw_rect(Rect2(0, ground, size.x, size.y - ground), NIGHT.lightened(0.12))
	draw_line(Vector2(0, ground), Vector2(size.x, ground), NIGHT.lightened(0.3), 6.0)
	for i in 7:
		var x := fposmod(i * 330.0 - _t * 60.0, size.x + 330.0) - 160.0
		draw_line(Vector2(x, ground), Vector2(x, ground - 420.0), NIGHT.lightened(0.22), 12.0)
	var mid := size.x / 2.0
	if lit or phase == "hold":
		draw_circle(Vector2(mid, ground - 180.0), 460.0, Color(WARM, 0.16 * (Walk.flicker(_t) if again and phase == "walk" else 1.0)), true, -1.0, true)
	var bob := sin(_t * 5.0) * 6.0
	var meet := Vector2(mid, ground - 40.0 + bob)
	for r in ["qing", "mei"]:
		var s := -1.0 if r == my_role else 1.0
		var c: Color = P.role_color(r)
		var o := Vector2(mid + s * 190.0, ground + 220.0 + bob * s)
		Paper.fill(get_canvas_item(), PackedVector2Array([o + Vector2(-92, 60), o + Vector2(-88, -330), o + Vector2(-52, -372), o + Vector2(52, -372), o + Vector2(88, -330), o + Vector2(92, 60)]), c.darkened(0.25))
		draw_circle(o + Vector2(0, -440), 66.0, P.INK, true, -1.0, true)
		var k: float = 1.0 if phase == "hold" else float(at[r])
		var hand := meet + Vector2(s * lerpf(96.0, 6.0, k), lerpf(40.0, 0.0, minf(k, 1.0)))
		var arm := PackedVector2Array([o + Vector2(-s * 78.0, -320.0), o + Vector2(-s * 92.0, -190.0), hand])
		draw_polyline(arm, P.INK, 50.0, true)
		draw_polyline(arm, c.darkened(0.1), 42.0, true)
		draw_circle(hand, 25.0, Color("#F0CFAE"), true, -1.0, true)


# ----------------------------------------------------------------------
# 结算卡
# ----------------------------------------------------------------------

static func result(box: Container, keep: Dictionary, names: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	row.add_child(Strip.new(keep, names, photo))
