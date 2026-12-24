extends Control
## 下一个人生关口：常驻在河畔里画面上的一条纸带（横屏时在顶上，日历牌和对门的牌之间）。
## 它回答「我今天干这些是为了什么」：下一关是哪个、还有几个日子、离最近的那条线还差多少、对门走到哪了。
##   左边色条：关口的名字和还剩几个日子
##   靠左是我：我的分 / 线，还差多少，和今天的状态（心情、饿、困折出来的效率）
##   中间一把尺：缺口是那条线，实心点是我，空心点是 TA
##   靠右是对门：TA 在同一条线上的分，还差多少；TA 另有一关就写那一关
## 点一下展开全部的线（ui/info_cards.gd → show_goal_detail）。数据来自服务器 WORLD 里的 goals / stats / eff / tracks。

signal pressed

const P := preload("res://scripts/ui/palette.gd")
const Money := preload("res://scripts/ui/money.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Pull := preload("res://scripts/duet/pull_text.gd")
const Wish := preload("res://scripts/ui/wish_card.gd")

var goal: Variant = null        ## 我的 { id, title, age, turns, lines:[{id,text,by,unit,have,need,ok}] }，没有带线的关口了是 null
var their_goal: Variant = null  ## 对门的。两个人的关口可能不一样（一个辍学了、一个去了外地）
var alone := false  ## 对门走了：右边 TA 那一头不留了（原来还写着「不走这条 · 阿蘅」），尺子让出来给我的线
var my_color := P.QING
var their_color := P.MEI
var hush := false          ## 放榜那天，TA 的分先不给看：等 TA 亲口说（duet/tell_ui.gd）
var their_name := "TA"
var eff := 1.0                  ## 现在做事的效率（1.0 上下）
var track := ""                 ## 现在走在哪条路上（上小学 / 机关上班）
var stats: Dictionary = {}      ## 我的属性（0~10），没有关口时显示
var slim := false               ## 收着的样子（hud.gd 的 slim）：只剩关口的名字、差多少、一把尺
var _sig: Array = []
## 「还差几分」跟着动（爽感层，ui/juice.gd）：我的分涨了，先等飘字飞到（LAND 秒），再一格一格拨上去，
## 分数后面挂一个「+3」，那一截纸带闪一下；拨过线的那一下写「够着了」
const LAND := 1.55
var land_in := LAND      ## 这一回等多久（juice.gd 按飘字什么时候落下来设）
var _line_id := ""
var _have := -1.0        ## 正在显示的我的分
var _from := 0.0         ## 这一回从多少开始拨
var _roll_at := 0.0      ## 什么时候开始拨
var _gain := 0.0         ## 这一回涨了几分（小时候一回只有零点几分）
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()
	elif event is InputEventScreenTouch and event.pressed:
		accept_event()
		pressed.emit()


func _process(delta: float) -> void:
	_t += delta
	var line := target_line(goal)
	var animating := false
	if line.is_empty():
		_line_id = ""
	else:
		var real := line_have(line)
		if str(line.id) != _line_id or real < _have - 0.01 or _have < 0.0:
			_line_id = str(line.id)
			_have = real  # 换了一条线、掉了分：直接到位
			_gain = 0.0
		elif real > _have + 0.01 and (_gain == 0.0 or _t > _roll_at + 2.0):
			_from = _have
			_gain = snappedf(real - _have, 0.1)
			_roll_at = _t + land_in
			land_in = LAND
		if _gain != 0.0 and _t >= _roll_at and _have < real:
			_have = minf(real, _from + (real - _from) * clampf((_t - _roll_at) / 0.5, 0.0, 1.0))
		animating = _gain != 0.0 and _t < _roll_at + 1.8
		if not animating and _gain != 0.0:
			_gain = 0.0
			_have = real
			queue_redraw()  # 「+0.9」那一帧拿掉
	var sig := [str(goal), str(their_goal), my_color, eff, track, str(stats), their_name, size, alone, hush, slim]
	if animating or sig != _sig:
		_sig = sig
		queue_redraw()


## 纸带右边留不留对门那一头：太窄（小屏加刘海）就只写我的，对门只剩尺上的空心点；对门走了也不留
static func shows_both(gone: bool, width: float) -> bool:
	return not gone and width >= BAND_W + SIDE * 2.0 + 170.0


## 这条线上我有多少：服务器给了带一位小数的 hx 就用它（攒着的零点几分也让尺上的点挪一挪），没有就是整数 have
static func line_have(line: Dictionary) -> float:
	if line.get("hx") != null:
		return float(line.hx)
	return float(line.get("have", 0))


## 现在最该盯的那条线：还没够着的里面差得最少的；都够着了就是最高的那条
static func target_line(g: Variant) -> Dictionary:
	if not g is Dictionary:
		return {}
	var best: Dictionary = {}
	var best_gap := INF
	for l in g.get("lines", []):
		if bool(l.ok):
			continue
		var gap := (float(l.need) - float(l.have)) / maxf(1.0, float(l.need))
		if gap < best_gap:
			best_gap = gap
			best = l
	if best.is_empty():
		for l in g.get("lines", []):
			if best.is_empty() or float(l.need) > float(best.need):
				best = l
	return best


## 这一关里已经有一条线够着了（盯着的是下一条）
static func has_kept(g: Variant) -> bool:
	if g is Dictionary:
		for l in g.get("lines", []):
			if l is Dictionary and bool(l.get("ok", false)) and int(l.get("short", 0)) <= 0:
				return true
	return false


## 同一条线上对门的数（对门没有这条线返回 -1：TA 过的不是这一关，或者这条路不给 TA 留）
static func their_have(g: Variant, line_id: String) -> float:
	if g is Dictionary:
		for l in g.get("lines", []):
			if str(l.id) == line_id:
				return float(l.have)
	return -1.0


static func their_line(g: Variant, line_id: String) -> Dictionary:
	if g is Dictionary:
		for l in g.get("lines", []):
			if l is Dictionary and str(l.id) == line_id:
				return l
	return {}


## 这条线上最该说的那样本事（服务器 GoalLine.sk）：上到一半的先说，再挑挪得多的。没有是空的
static func skill_pick(line: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var list: Variant = line.get("sk")
	if not list is Array:
		return best
	for h in list:
		if not h is Dictionary:
			continue
		if best.is_empty() or float(h.get("n", 0)) > float(best.get("n", 0)) or (float(h.get("n", 0)) == float(best.get("n", 0)) and int(h.get("d", 0)) < int(best.get("d", 0))):
			best = h
	return best


## 那样本事学到手，这条线挪多少（负数；没有是 0）
static func skill_drop(line: Dictionary) -> float:
	return float(skill_pick(line).get("d", 0))


## 「有驾照的低 4 分 · 你上了 2/4 回」。纯文字，单测好测
static func skill_text(line: Dictionary) -> String:
	var h := skill_pick(line)
	if h.is_empty():
		return ""
	var who := str(h.get("can", "")) if str(h.get("can", "")) != "" else "有" + str(h.get("name", ""))
	var out := "%s的低 %s" % [who, Money.amount(-int(h.get("d", 0)), str(line.get("unit", "分")))]
	var n := float(h.get("n", 0))
	if n > 0.0:
		out += " · 你上了 %s/%d 回" % [str(int(round(n))) if absf(n - round(n)) < 0.05 else "%.1f" % n, int(h.get("times", 0))]
	return out


## 往后用得着的本事（docs/SKILLS.md 第八节「提前说」）：现在就学得了、学成了挪的是后头哪道关的线。
## 纸带上只摆眼前这一道关，成年以后一道关前头只有两三个日子，等它摆出来再去学就晚了。
## page 是 ui/info_cards.gd 的 skills_page()（open 里在学的排前头）；goal_title 是眼前这道关的名字：它认的本事已经写在它那几条线底下，这里不重复。
## age 不到十八不说（小时候的课日子密，按钮上那句就够了）。最多 limit 样：上到一半的排前头，再按那道关的远近
static func soon_list(page: Dictionary, goal_title: String, age: int, limit := 2) -> Array:
	var out: Array = []
	if age < 18:
		return out
	var list: Variant = page.get("open")
	if not list is Array:
		return out
	for o in list:
		if not o is Dictionary:
			continue
		var use := str(o.get("use", ""))
		if use == "" or (goal_title != "" and use.begins_with("「%s」" % goal_title)):
			continue
		out.append(o)
	# 上到一半的先说，再按关口的远近（use_at 小的近）：三十岁的人先看见「成家」认的，再是「七十」认的
	out.sort_custom(func(a, b):
		if (float(a.get("n", 0)) > 0.0) != (float(b.get("n", 0)) > 0.0):
			return float(a.get("n", 0)) > 0.0
		return int(a.get("use_at", 0)) < int(b.get("use_at", 0)))
	return out.slice(0, limit)


## 上到第几回：「上了 2/4 回」，还没去过是「要上 4 回」
static func soon_times(o: Dictionary) -> String:
	var n := float(o.get("n", 0))
	var times := int(o.get("times", 0))
	if n > 0.0:
		return "上了 %s/%d 回" % [str(int(round(n))) if absf(n - round(n)) < 0.05 else "%.1f" % n, times]
	return "要上 %d 回" % times


## 收工页上的一行：「往后：学成驾照，「挑大梁」低 3 分。驾校能学，要上 4 回。」
static func soon_line(o: Dictionary) -> String:
	if o.is_empty():
		return ""
	return "往后：学成%s，%s。%s能学，%s。" % [str(o.get("name", "")), str(o.get("use", "")), str(o.get("where", "")), soon_times(o)]


## 点开纸带的那一栏：一样一行，名字后头跟着挪哪道关、在哪儿学、上到第几回。没有就什么都不摆
static func build_soon(parent: Container, list: Array, color: Color) -> void:
	if list.is_empty():
		return
	Kit.chip(parent, "往后用得着", P.INK)
	for o in list:
		if not o is Dictionary:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		parent.add_child(row)
		var name := Kit.label(row, str(o.get("name", "")), P.FS_BODY, P.INK)
		name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		name.autowrap_mode = TextServer.AUTOWRAP_OFF  # 横排里会折行的字收到最窄，一个字一行
		var how := Kit.label(row, "学成%s · %s，%s" % [str(o.get("use", "")), str(o.get("where", "")), soon_times(o)], P.FS_CAPTION, color.darkened(0.2) if float(o.get("n", 0)) > 0.0 else P.INK_SOFT)
		how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		how.size_flags_vertical = Control.SIZE_SHRINK_CENTER


static func turns_text(turns: int) -> String:
	return "就是今天" if turns <= 0 else "还有 %d 个日子" % turns


## 一把尺：从 lo 到 hi，need 处一个缺口，mine 是实心点，theirs 是空心点（< 0 不画）。
## 分数的尺固定 20~100，钱的尺跟着线走，所以同一个关口里几条线的尺可以上下对齐着看。
static func draw_ruler(c: CanvasItem, at: Vector2, width: float, line: Dictionary, theirs: float, mine_color: Color, theirs_color: Color) -> void:
	var need := float(line.get("need", 0))
	var have := float(line.get("have", 0))
	var lo := 20.0
	var hi := 100.0
	var marks := 8
	if str(line.get("unit", "分")) == "回" and need > 0.0:
		# 心愿（服务器 wish.ts）：要几回尺就几格，旗子插在尽头
		lo = 0.0
		hi = need
		marks = int(need)
	elif str(line.get("unit", "分")) != "分":
		lo = 0.0
		hi = maxf(maxf(need * 1.35, have * 1.1), maxf(theirs * 1.1, 10.0))
	var x := func(v: float) -> float: return at.x + clampf((v - lo) / (hi - lo), 0.0, 1.0) * width
	# 底线和刻度
	c.draw_line(at, at + Vector2(width, 0), Color(P.INK, 0.35), 2.0)
	var step := (hi - lo) / float(marks)
	for i in marks + 1:
		var tx: float = x.call(lo + step * i)
		c.draw_line(Vector2(tx, at.y - 4), Vector2(tx, at.y + 4), Color(P.INK, 0.3), 1.5)
	# 我已经走到的地方：一段实色
	var mx: float = x.call(have)
	c.draw_line(at + Vector2(0, 0), Vector2(mx, at.y), mine_color, 7.0)
	# 那条线：一根墨线，顶上一面小旗
	if need > 0.0:
		var nx: float = x.call(need)
		c.draw_line(Vector2(nx, at.y - 20), Vector2(nx, at.y + 12), P.INK, 3.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(nx, at.y - 20), Vector2(nx + 14, at.y - 14), Vector2(nx, at.y - 8)]), P.INK)
	# 本事挪得动这条线（服务器 GoalLine.sk）：学到手以后线在哪，画一面空心的小旗、一根虚线
	var sd := skill_drop(line)
	if need > 0.0 and sd < 0.0 and not bool(line.get("ok", false)):
		var sx: float = x.call(need + sd)
		c.draw_dashed_line(Vector2(sx, at.y - 18), Vector2(sx, at.y + 10), P.INK, 2.0, 5.0)
		c.draw_polyline(PackedVector2Array([Vector2(sx, at.y - 18), Vector2(sx - 12, at.y - 13), Vector2(sx, at.y - 8)]), P.INK, 2.0, true)
	# 对门：空心点，画在我的下面一层
	if theirs >= 0.0:
		var ox: float = x.call(theirs)
		c.draw_circle(Vector2(ox, at.y), 9.0, P.PAPER, true, -1.0, true)
		c.draw_arc(Vector2(ox, at.y), 9.0, 0, TAU, 24, theirs_color, 3.5, true)
	# 我：实心点，色版错开一点
	c.draw_circle(Vector2(mx + 2, at.y + 2), 10.0, mine_color, true, -1.0, true)
	c.draw_arc(Vector2(mx, at.y), 10.0, 0, TAU, 24, P.INK, 2.5, true)


const BAND_W := 200.0  ## 左边色条：关口名 + 还剩几个日子
const SIDE := 196.0    ## 两头各留给一个人的数


func _draw() -> void:
	var f := P.font()
	var r := Rect2(Vector2.ZERO, size)
	if slim:
		_draw_slim()
		return
	# 一张通知单：左头是关口的名字，竖着一道自己的颜色
	var band := BAND_W
	var ci := get_canvas_item()
	Paper.sheet(ci, r, P.PAPER_HI, P.INK, P.SHADE, Vector2(4, 6), 3.2)
	Paper.slab(ci, Rect2(8, 14, 7, size.y - 28.0), my_color, 3.0)
	Paper.stroke(ci, PackedVector2Array([Vector2(band + 10.0, 14), Vector2(band + 10.0, size.y - 14.0)]), P.INK, 2.2, false, 5.0)
	var top := size.y / 2.0 - 4.0  ## 第一行字的基线
	var low := size.y - 22.0       ## 第二行
	var line := target_line(goal)
	if line.is_empty():
		# 没有非过不可的关了：写现在走的路和三项属性
		Kit.text(self, Vector2(28, top), track if track != "" else "日子", P.FS_H - 8, P.INK, false, band - 34)
		Kit.text(self, Vector2(28, low), "照常过", P.FS_CAPTION, P.INK_MID, false, band - 34)
		var parts: Array = []
		for k in ["body", "mind", "charm"]:
			if stats.has(k):
				parts.append("%s %d" % [P.STAT_NAME[k], int(floor(float(stats[k]) * 10.0 + 0.001))])
		Kit.text(self, Vector2(band + 26, top), "  ·  ".join(parts), P.FS_LABEL + 2, P.INK)
		Kit.text(self, Vector2(band + 26, low), "往后没有非过不可的关了。" + _eff_text(), P.FS_CAPTION, P.INK_MID, false, size.x - band - 60)
		return
	# 孩子的关口标题长一点（「孩子小升初」）：放不下就小一号，最小到 FS_LABEL，别截掉
	var tfs := P.FS_H + 6
	while tfs > P.FS_CAPTION and P.serif().get_string_size(str(goal.title), HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x > band - 34:
		tfs -= 2
	Kit.text(self, Vector2(28, top), str(goal.title), tfs, P.INK, false, band - 34, P.serif())
	# 心愿（服务器 wish.ts）：没有「还有几个日子」，写了了几桩
	var wish := bool(goal.get("wish", false))
	Kit.text(self, Vector2(28, low), Wish.tally(goal) if wish else turns_text(int(goal.turns)), P.FS_CAPTION, P.INK_MID, false, band - 34)
	var unit := str(line.get("unit", "分"))
	var side := SIDE
	var x0 := band + 34.0
	var tx := size.x - 44.0 - side
	var both := shows_both(alone, size.x)
	if not both:
		tx = size.x - 44.0
	# 靠左：我。实心点 + 我的分 / 线
	var dot_y := top - 14.0
	draw_circle(Vector2(x0 + 10, dot_y) + Vector2(2, 2), 9.0, my_color, true, -1.0, true)
	draw_arc(Vector2(x0 + 10, dot_y), 9.0, 0, TAU, 20, P.INK, 2.5, true)
	var have := _have if _line_id == str(line.id) and _have >= 0.0 else line_have(line)
	var k := clampf((_t - _roll_at) / 1.8, 0.0, 1.0) if _gain != 0.0 and _t >= _roll_at else (0.0 if _gain != 0.0 else 1.0)
	if _gain != 0.0 and _t >= _roll_at and k < 1.0:
		# 涨分的那一下：分数底下垫一块自己的颜色，慢慢淡掉
		draw_rect(Rect2(x0 - 8, 10, side - 4.0, size.y - 20.0), Color(my_color, 0.28 * (1.0 - k)))
	# 分数后面跟着攒着的那一位小数（「40.5 / 53 分」，小数小一号）：一回只长零点几分的时候，数也在动
	var tenth := ".%d" % (int(floor(have * 10.0 + 0.001)) % 10) if line.get("hx") != null else ""
	var money := unit == "块"
	if money:
		# 钱（ui/money.gd，成年以后按年写）：两头只写手里有多少「4.53 万」，要多少挪到中间线名后面「要 6.15 万」。
		# 「4.53 万 / 6.15 万」这一头放不下，两个数的单位还可能不一样（9000 块 / 6.15 万）
		var mp: Array = Money.parts(floor(have + 0.001))
		_score(f, x0 + 28.0, top, str(mp[0]), " " + str(mp[1]), side - 34.0)
	else:
		_score(f, x0 + 28.0, top, str(int(floor(have + 0.001))), "%s / %d %s" % [tenth, int(line.need), unit], side - 34.0)
	var lead := 0.0
	if _gain != 0.0 and _t >= _roll_at and k < 1.0:
		# 涨的那一截挂在第二行最前头（第一行右边紧挨着线的名字，放不下）
		var gain_text := ("+%.1f" % _gain) if _gain < 0.95 else ("+%d" % int(round(_gain)))
		lead = Kit.text(self, Vector2(x0, low - k * 6.0), gain_text, P.FS_LABEL, Color(my_color.darkened(0.2), 1.0 - k * k)) + 10.0
	var reached := have >= float(line.need) - 0.001
	var sub := ("都了了" if wish else "够着了") if reached else "还差 %s" % Money.amount(ceil(float(line.need) - have), unit)
	var kept := not reached and not wish and has_kept(goal)
	if kept:
		sub = "有一条够着了"  # 盯的是下一条，可这一关已经稳了：别让人以为自己落下了（差多少看前面的数和中间的尺）
	var pull: Variant = line.get("pull")
	var short := int(line.get("short", 0))  # 线够了、要交的钱还差（服务器 GoalLine.short：坐办公室头一年垫的那一笔）
	if reached and short > 0:
		sub = "线够了，还差 %s" % Money.text(short)
	if (not reached or short > 0) and pull is Dictionary:
		sub = Pull.goal_mine(pull, their_name)  # 到时候对门拉得动：押时间时就知道，不是揭晓时才知道
	var eff_text := _eff_text(" · ")
	if lead + f.get_string_size(sub + eff_text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x > side - 6.0:
		eff_text = ""  # 放不下就只说还差多少
	Kit.text(self, Vector2(x0 + lead, low), sub + eff_text, P.FS_CAPTION, my_color.darkened(0.25) if not reached and not kept else P.INK, false, side - 6.0 - lead)
	# 靠右：对门。空心点 + TA 在这条线上的分
	var theirs := their_have(their_goal if _same_gate() and not hush else null, str(line.id))
	if both:
		Kit.hair(self, Vector2(tx - 18, 16), Vector2(tx - 18, size.y - 16))
		draw_circle(Vector2(tx + 10, dot_y), 9.0, P.PAPER_HI, true, -1.0, true)
		draw_arc(Vector2(tx + 10, dot_y), 9.0, 0, TAU, 20, their_color, 3.5, true)
		var their_wish := Wish.of(their_goal) if wish else {}
		if not their_wish.is_empty():
			# 心愿各是各的：对门那一头写 TA 了了几桩
			var tl := 0
			for l2 in their_wish.get("lines", []):
				tl += 1
			_score(f, tx + 28.0, top, str(int(their_wish.get("done", 0))), " / %d 桩" % tl, side - 34.0)
			Kit.text(self, Vector2(tx, low), "%s 的心愿" % their_name, P.FS_CAPTION, P.INK_MID, false, side - 6.0)
		elif theirs >= 0.0:
			if money:
				var tp2: Array = Money.parts(theirs)
				_score(f, tx + 28.0, top, str(tp2[0]), " " + str(tp2[1]), side - 34.0)
			else:
				_score(f, tx + 28.0, top, str(int(theirs)), " / %d %s" % [int(line.need), unit], side - 34.0)
			var gap := int(ceil(float(line.need) - theirs))
			var their_sub := "%s %s" % [their_name, "够着了" if gap <= 0 else "还差 %s" % Money.amount(gap, unit)]
			if gap > 0 and f.get_string_size(their_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x > side - 6.0:
				their_sub = "还差 %s" % Money.amount(gap, unit)  # 「阿蘅 还差 3.63 万」放不下：这一头本来就是 TA 的，名字让出来
			var tp: Variant = their_line(their_goal, str(line.id)).get("pull")
			if gap > 0 and tp is Dictionary:
				their_sub = Pull.goal_theirs(tp, their_name)
			Kit.text(self, Vector2(tx, low), their_sub, P.FS_CAPTION, their_color.darkened(0.3) if tp is Dictionary and gap > 0 else P.INK_MID, false, side - 6.0)
		elif hush:
			Kit.text(self, Vector2(tx + 28.0, top), "等 TA 说", P.FS_LABEL, P.INK, false, side - 34.0)
			Kit.text(self, Vector2(tx, low), their_name, P.FS_CAPTION, P.INK_MID, false, side - 6.0)
		elif their_goal is Dictionary and not _same_gate():
			Kit.text(self, Vector2(tx + 28.0, top), str(their_goal.title), P.FS_LABEL, P.INK, false, side - 34.0)
			Kit.text(self, Vector2(tx, low), "%s 另有一关" % their_name, P.FS_CAPTION, P.INK_MID, false, side - 6.0)
		else:
			Kit.text(self, Vector2(tx + 28.0, top), "不走这条", P.FS_LABEL, P.INK_MID, false, side - 34.0)
			Kit.text(self, Vector2(tx, low), their_name, P.FS_CAPTION, P.INK_MID, false, side - 6.0)
	# 中间：哪条线、看什么、一把尺
	var rx := x0 + side + 6.0
	var rw := tx - 30.0 - rx
	var name_text := str(line.text)
	var by_text := ("要 %s" % Money.text(float(line.need))) if money else (str(line.by) if wish else "看" + str(line.by))
	Kit.hair(self, Vector2(rx - 16, 16), Vector2(rx - 16, size.y - 16))
	if rw < 230.0:
		# 小屏再加刘海，中间放不下一把尺：只写线的名字，两头的数照样能比
		Kit.text(self, Vector2(rx, top), name_text, P.FS_LABEL, P.INK, false, rw)
		Kit.text(self, Vector2(rx, low), by_text, P.FS_CAPTION, P.INK_MID, false, rw)
	else:
		# 「要 6.15 万」是个数，得留够地方；「看心智和魅力和体魄」放不下就截（线的名字要紧）
		var by_w := f.get_string_size(by_text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
		# 名字差一两个字放不下（「买下一套自己的房」后面跟着「要 6.15 万」）：小一号，别截掉最后那个字
		var name_room := rw - (maxf(90.0, by_w + 12.0) if money else 90.0)
		if wish and f.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x > rw - by_w - 12.0:
			# 心愿的线名就是要去做的那件事，一个字都不能截：放不下就不写去哪儿（点开纸带看得见）
			name_room = rw
			by_text = ""
		var name_fs := P.FS_LABEL if f.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x <= name_room else P.FS_CAPTION
		var name_w := minf(f.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs).x, name_room)
		Kit.text(self, Vector2(rx, top - 6.0), name_text, name_fs, P.INK, false, name_w)
		if by_text != "":
			Kit.text(self, Vector2(rx + name_w + 12, top - 6.0), by_text, P.FS_CAPTION, P.INK_MID, false, rw - name_w - 12.0)
		var shown_line := line.duplicate()
		shown_line["have"] = have
		draw_ruler(self, Vector2(rx + 6, low - 6.0), rw - 12.0, shown_line, their_have(their_goal if not hush else null, str(line.id)), my_color, their_color)
	# 可以点开
	Icons.draw(self, "chevron", Vector2(size.x - 22.0, size.y / 2.0), 22.0, Color(0, 0, 0, 0), P.INK_MID)


## 收着：关口的名字、还差多少、一把小尺，一行写完。涨了分照样跳一下
func _draw_slim() -> void:
	var ci := get_canvas_item()
	Paper.sheet(ci, Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, P.SHADE, Vector2(4, 6), 3.0)
	Paper.slab(ci, Rect2(8, 12, 7, size.y - 24.0), my_color, 3.0)
	var line := target_line(goal)
	var base := size.y / 2.0 + 12.0
	if line.is_empty():
		var tw := Kit.text(self, Vector2(28, base), track if track != "" else "日子", 34, P.INK, false, 220.0, P.serif())
		Kit.text(self, Vector2(28 + tw + 18.0, base - 2.0), "照常过", P.FS_CAPTION, P.INK_MID)
		return
	var x := 28.0 + Kit.text(self, Vector2(28, base), str(goal.title), 34, P.INK, false, 210.0, P.serif()) + 20.0
	var have := _have if _line_id == str(line.id) and _have >= 0.0 else line_have(line)
	var gap := float(line.need) - have
	var word := "够着了" if gap <= 0.001 else ("有一条够着了" if has_kept(goal) and not bool(goal.get("wish", false)) else "差 %s" % Money.amount(ceil(gap), str(line.get("unit", "分"))))
	var landed := _gain != 0.0 and _t >= _roll_at and _t < _roll_at + 1.8
	if landed:
		word = ("+%.1f" % _gain) if _gain < 0.95 else ("+%d" % int(round(_gain)))
	x += Kit.text(self, Vector2(x, base - 1.0), word, P.FS_LABEL, my_color.darkened(0.2) if landed or gap > 0.001 else P.INK, false, -1.0, P.display()) + 26.0
	if size.x - 60.0 - x > 90.0:
		var shown_line := line.duplicate()
		shown_line["have"] = have
		draw_ruler(self, Vector2(x, size.y / 2.0 + 6.0), size.x - 60.0 - x, shown_line, their_have(their_goal if not hush else null, str(line.id)), my_color, their_color)
	Icons.draw(self, "chevron", Vector2(size.x - 22.0, size.y / 2.0), 20.0, Color(0, 0, 0, 0), P.INK_MID)


## 两个人过的是不是同一关
func _same_gate() -> bool:
	return goal is Dictionary and their_goal is Dictionary and str(their_goal.get("id", "")) == str(goal.get("id", ""))


## 「58 / 64 分」：前面的数大，后面的线小。返回整串的宽。
## max_w：这一头最宽这么多。放不下（「100.0 / 93 分」「12.35 万」）大数就小一号，最小到 SCORE_FS_MIN，不压到中间线的名字上
const SCORE_FS := 48
const SCORE_FS_MIN := 30


func _score(f: Font, x: float, y: float, have_text: String, need_text: String, max_w := -1.0) -> float:
	var fs := score_fs(f, have_text, need_text, max_w)
	var hw := Kit.text(self, Vector2(x, y + 2.0), have_text, fs, P.INK, false, -1.0, P.num())
	return hw + Kit.text(self, Vector2(x + hw + 2, y), need_text, P.FS_CAPTION, P.INK_MID)


## 大数用多大的字：整串放得下 max_w 的最大那一号
static func score_fs(f: Font, have_text: String, need_text: String, max_w: float) -> int:
	var fs := SCORE_FS
	var tail := f.get_string_size(need_text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x + 2.0
	while max_w > 0.0 and fs > SCORE_FS_MIN and P.num().get_string_size(have_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + tail > max_w:
		fs -= 2
	return fs


func _eff_text(lead := "") -> String:
	if absf(eff - 1.0) < 0.045:
		return ""
	return "%s状态 ×%.1f" % [lead, eff]
