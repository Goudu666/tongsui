extends Control
## 猜拳那一把：两只手从两边伸过来，喊到第三声一块儿亮。这里只管画；谁出了什么、谁赢，都是服务器说的（server/src/talk.ts）。
## 左边永远是我，右边是 TA，和卡片两边站着的人一头。手是一节一节的胶囊拼的，描墨边、底下错一层专色，和整套印刷一个样子。
##   攥着（hold）：选好了的那只点点头，没选好的空着等
##   喊（beat）：剪子、包袱、锤，三下
##   慢了半拍（sly）：一只已经亮了，另一只还攥着
##   亮（show）：赢的往前顶一下，输的缩回去

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")

const HANDS := ["cut", "wrap", "rock"]
const HAND_NAME := {"rock": "锤", "cut": "剪子", "wrap": "包袱"}
const CALL := ["剪子", "包袱", "锤"]
const BEAT := 1.1              ## 喊三声一共多久，和服务器的 FIST_BEAT 一个数
const EDGE := 7.0              ## 墨边多粗（原寸的手）

var me := "qing"
var names: Dictionary = {}
var phase := "hold"
var mine := ""                 ## 我攥着的那一手
var theirs := ""               ## TA 的，亮了才有
var held := false              ## TA 攥好了没有
var late := ""                 ## 谁慢了半拍：me / ta
var win := ""                  ## 赢的那个角色；一样是空的
var tie := false
var round_no := 1

var _t := 0.0
var _since := 0.0              ## 这一步走了多久
var _still := false


func _init(role: String, p_names: Dictionary, tall := 300.0) -> void:
	me = role
	names = p_names
	custom_minimum_size = Vector2(0, tall)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ta() -> String:
	return "mei" if me == "qing" else "qing"


## 服务器那一份里的 fist
func set_state(f: Dictionary) -> void:
	var was := phase + str(round_no)
	phase = str(f.get("phase", "hold"))
	round_no = int(f.get("round", 1))
	mine = _s(f.get("mine"))
	theirs = _s(f.get("ta"))
	held = f.get("held") == true
	late = _s(f.get("late"))
	win = _s(f.get("win"))
	tie = f.get("tie") == true
	if was != phase + str(round_no):
		_since = 0.0
	queue_redraw()


## 结果卡上：两只手亮在那儿，不动了
func set_done(hands: Dictionary, winner: String) -> void:
	phase = "show"
	mine = str(hands.get(me, ""))
	theirs = str(hands.get(_ta(), ""))
	win = winner
	tie = winner == ""
	settle()


## 不等动画（截图、测试、结果卡用）
func settle() -> void:
	_since = 10.0
	_still = true
	set_process(false)
	queue_redraw()


static func _s(v: Variant) -> String:
	return str(v) if v is String else ""


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_since += delta
	queue_redraw()


## 喊到第几声了（0 到 2），没在喊是 -1
func call_no() -> int:
	return clampi(int(_since / BEAT * 3.0), 0, 2) if phase == "beat" else -1


func _draw() -> void:
	var k := minf(size.y / 300.0, size.x / 900.0)
	var mid := Vector2(size.x * 0.5, size.y * 0.5)
	var gap := 222.0 * k
	var bob := 0.0
	if phase == "beat":                            # 三声三下：抬起来，砸下去
		var u := fmod(_since / BEAT * 3.0, 1.0)
		bob = -56.0 * k * sin(PI * u) * (1.0 - 0.35 * u)
	for side in [-1, 1]:
		var mine_side: bool = side < 0
		var role := me if mine_side else _ta()
		var hand := mine if mine_side else theirs
		var lift := bob
		var push := 0.0
		var dim := 1.0
		var shown := hand != "" and (phase == "show" or (phase == "sly" and (late == "ta") == mine_side))
		if phase == "hold":
			var ready := mine != "" if mine_side else held
			dim = 1.0 if ready else 0.4
			lift = (sin(_t * 2.2 + side) * 5.0 if ready else 0.0) * k
			push = -26.0 * k if not ready else 0.0
		elif phase == "sly" and not shown:         # 还攥着的那只，抖
			lift = sin(_t * 38.0) * 5.0 * k
		elif phase == "show" and not tie:
			var e := 1.0 - pow(1.0 - clampf((_since - 0.25) / 0.3, 0.0, 1.0), 3.0)
			push = (34.0 if role == win else -44.0) * k * e
			dim = 1.0 if role == win else lerpf(1.0, 0.62, e)
		var pop := 1.0
		if shown and _since < 0.3:
			pop = 1.0 + 0.24 * (1.0 - _since / 0.3)
		var at := mid + Vector2(side * (gap - push), lift)
		if phase == "show" and role == win and not tie:
			_burst(at, 165.0 * k, P.role_color(role))
		draw_set_transform(at, 0.0, Vector2(-side, 1.0) * k * pop)
		hand_draw(self, hand if shown else "rock", P.role_color(role), dim)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_under(role, hand, mine_side, shown, Vector2(at.x - side * 40.0 * k, size.y - 14.0))
	if phase == "beat":
		_word(CALL[call_no()], mid + Vector2(0, -size.y * 0.3), 72, P.INK, fmod(_since / BEAT * 3.0, 1.0))
	elif phase == "show" and tie:
		_word("一样！", mid + Vector2(0, -size.y * 0.36), 60, P.INK, minf(_since * 3.0, 1.0))
	elif phase == "hold" and round_no > 1:
		_word("第%s把" % ["一", "二", "三", "四", "五"][clampi(round_no - 1, 0, 4)], mid + Vector2(0, -size.y * 0.33), 48, P.INK_MID, 1.0)


## 手底下那一行：谁、攥好了没有
func _under(role: String, hand: String, mine_side: bool, shown: bool, at: Vector2) -> void:
	var who := "你" if mine_side else str(names.get(role, "TA"))
	var say := who
	if shown:
		say = "%s · %s" % [who, HAND_NAME[hand]]
	elif phase == "hold":
		if mine_side:
			say = "%s · 攥着%s" % [who, HAND_NAME[mine]] if mine != "" else "你还没出"
		else:
			say = "%s攥好了" % who if held else "%s还没出" % who
	elif phase == "sly":
		say = "你慢了半拍" if mine_side else "%s慢了半拍" % who
	var f := P.display()
	var fs := P.FS_LABEL
	var w := f.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(at.x - w * 0.5, at.y), say, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.role_color(role))


func _word(s: String, at: Vector2, fs: int, ink: Color, u: float) -> void:
	var f := P.display()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var grow := 1.0 if _still else lerpf(1.5, 1.0, 1.0 - pow(1.0 - clampf(u * 2.5, 0.0, 1.0), 3.0))
	draw_set_transform(at, -0.05, Vector2.ONE * grow)
	draw_string(f, Vector2(-w * 0.5, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 赢的那只后头炸开的一圈尖角
func _burst(at: Vector2, r: float, color: Color) -> void:
	var e := 1.0 - pow(1.0 - clampf((_since - 0.2) / 0.25, 0.0, 1.0), 3.0)
	if e <= 0.0:
		return
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0 + 0.1
		pts.append(at + Vector2.from_angle(a) * r * e * (1.0 if i % 2 == 0 else 0.76))
	draw_colored_polygon(pts, Color(color, 0.2))


# ---------------------------------------------------------------- 一只手：指头朝 +x，手背朝人，拇指在上

static func _parts(hand: String) -> Array:
	# 每一节：[从, 到, 粗]。先画的在底下
	match hand:
		"cut":
			return [[Vector2(20, -20), Vector2(158, -62), 21.0], [Vector2(24, 10), Vector2(166, 24), 21.0],
				[Vector2(4, 6), Vector2(8, 10), 60.0],
				[Vector2(22, 34), Vector2(58, 34), 20.0], [Vector2(10, 58), Vector2(44, 58), 18.0],
				[Vector2(-24, -30), Vector2(50, 12), 21.0]]
		"wrap":
			return [[Vector2(10, -30), Vector2(140, -72), 20.0], [Vector2(20, -8), Vector2(168, -24), 21.0],
				[Vector2(20, 18), Vector2(162, 26), 20.0], [Vector2(8, 40), Vector2(128, 72), 18.0],
				[Vector2(0, -2), Vector2(4, 12), 62.0], [Vector2(-26, -34), Vector2(34, -112), 21.0]]
	return [[Vector2(0, -2), Vector2(4, 6), 64.0],
		[Vector2(14, -42), Vector2(58, -42), 20.0], [Vector2(18, -14), Vector2(66, -14), 21.0],
		[Vector2(18, 15), Vector2(64, 15), 21.0], [Vector2(12, 43), Vector2(52, 43), 19.0],
		[Vector2(-26, -34), Vector2(40, 0), 22.0]]


## 画在 c 当前的变换里：错开一层专色、墨边、白面。dim 小于 1 是退后的那只
static func hand_draw(c: CanvasItem, hand: String, color: Color, dim := 1.0) -> void:
	var parts := _parts(hand)
	var face := P.PAPER_HI
	var ink := P.INK.lerp(P.PAPER_HI, 1.0 - dim)
	var tone := color.lerp(P.PAPER_HI, 1.0 - dim)
	for p in parts:                              # 底下错开的那层专色
		_cap(c, p[0] + Vector2(-9, 11), p[1] + Vector2(-9, 11), p[2] + EDGE * 0.4, tone)
	# 袖口：一截专色的袖子，一道翻边
	var sleeve := Rect2(-250, -54, 190, 112)
	c.draw_rect(sleeve.grow(EDGE), ink)
	c.draw_rect(sleeve, tone)
	for i in 3:
		c.draw_line(Vector2(-226 + i * 44, -54), Vector2(-226 + i * 44, 58), Color(face, 0.35), 5.0)
	c.draw_rect(Rect2(-84, -64, 34, 132).grow(EDGE), ink)
	c.draw_rect(Rect2(-84, -64, 34, 132), face)
	for p in parts:
		_cap(c, p[0], p[1], p[2] + EDGE, ink)
		_cap(c, p[0], p[1], p[2], face)
	# 指根和手背连着的那几处，墨线抹掉
	if hand == "wrap":
		_cap(c, Vector2(-2, 0), Vector2(20, 6), 50.0, face)
	elif hand == "cut":
		_cap(c, Vector2(-8, 4), Vector2(12, -2), 46.0, face)
		var t: Array = parts[5]                   # 拇指压在无名指上：再描一遍
		_cap(c, t[0] + Vector2(24, 14), t[1], t[2] + EDGE, ink)
		_cap(c, t[0], t[1], t[2], face)
	else:
		_cap(c, Vector2(-14, 0), Vector2(-8, 6), 50.0, face)


static func _cap(c: CanvasItem, a: Vector2, b: Vector2, r: float, color: Color) -> void:
	c.draw_circle(a, r, color, true, -1.0, true)
	c.draw_circle(b, r, color, true, -1.0, true)
	c.draw_line(a, b, color, r * 2.0)
