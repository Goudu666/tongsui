extends RefCounted
## 一天收工的小结卡（服务器 lifeEndDay 的 "day" 条）：今天的时间花在了哪、长了多少、朝下一道关挪了几分、照这样还要几个日子。
## 是「再过一天」的钩子：玩家合上这一页的时候，心里要有一个数（还差 5 分，还剩 3 个日子）。
## 只管摆内容，弹窗、信、按钮由 main.gd 的 _on_log_entries 摆。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const GoalPanel := preload("res://scripts/ui/goal_panel.gd")
const Money := preload("res://scripts/ui/money.gd")
const Wish := preload("res://scripts/ui/wish_card.gd")

const DAY_FROM := 390.0   ## 06:30
const DAY_TO := 1320.0    ## 22:00
const SLOT_EDGES := [480.0, 720.0, 930.0, 1110.0]
const SLOT_NAMES := ["早上", "上午", "下午", "傍晚", "晚上"]
## 照今天这样要的日子比剩下的多出这么多倍，就是这一回多半够不着了（不再说「得再加把劲」）
const OUT_OF_REACH := 2


## 往 parent 里摆：今天的一条时间、长了什么、下一道关
## goal_parent：下一道关摆在哪（宽卡右栏）；不给就接着摆在 parent 里
## gains_parent：长了什么、兜里多了多少摆在哪（有相片的那天跟在相片底下）；不给也接着摆
static func build(parent: Container, e: Dictionary, me: String, other: String, names: Dictionary, goal_parent: Container = null, gains_parent: Container = null) -> void:
	var spent: Dictionary = _d(e.get("spent"))
	var mine: Array = spent.get(me, []) if spent.get(me) is Array else []
	var theirs: Array = spent.get(other, []) if spent.get(other) is Array else []
	if not mine.is_empty() or not theirs.is_empty():
		var strip := DayStrip.new()
		strip.mine = mine
		strip.theirs = theirs
		strip.my_color = P.role_color(me)
		strip.their_color = P.role_color(other)
		strip.their_name = str(names.get(other, "TA"))
		strip.custom_minimum_size = Vector2(0, 150 if not theirs.is_empty() else 112)
		parent.add_child(strip)
		var busy := 0.0
		var tg := 0.0
		for s in mine:
			busy += float(s.t) - float(s.f)
			if bool(s.get("tg", false)):
				tg += float(s.t) - float(s.f)
		var line := "今天花在正经事上 %s" % _hours(busy)
		if tg > 0.0:
			line += "，和 TA 一起 %s" % _hours(tg)
		Kit.label(parent, line + "。", P.FS_LABEL, P.INK_MID)
	var miss := _d(_d(e.get("missed")).get(me))
	if not miss.is_empty():
		Kit.label(parent, str(miss.get("t", "")), P.FS_BODY - 2, P.INK)
		Kit.label(parent, missed_text(float(miss.get("v", 0.0))), P.FS_CAPTION, P.INK_MID)
	var grew := gains_text(_d(_d(e.get("gains")).get(me)))
	var g: Dictionary = _d(_d(e.get("goal")).get(me))
	# 兜里净多了多少（服务器的 money）。下一道关正好是攒钱、今天又往上挪了，那条线上已经写着「今天 +7200 块」，这里不说第二遍
	var net := float(_d(e.get("money")).get(me, 0.0))
	var on_bar := str(g.get("unit", "")) == "块" and int(g.get("have", 0)) > int(g.get("have0", 0))
	var cash := "" if on_bar else cash_text(net)
	var into: Container = gains_parent if gains_parent != null else parent
	if grew != "":
		var row := Grew.new()
		row.gains = _d(_d(e.get("gains")).get(me))
		row.color = P.role_color(me)
		into.add_child(row)
	elif cash == "" or net < 0.0:
		Kit.label(into, "这一天没长什么，日子照样过去。", P.FS_BODY - 2, P.INK)
	if cash != "":
		# 上了一天班什么也没长：进账就是这一页的正文；别的时候是底下一行小字
		var lead := grew == "" and net > 0.0
		Kit.label(into, cash, P.FS_BODY - 2 if lead else P.FS_LABEL, P.INK if lead else P.INK_MID)
	var gp: Container = goal_parent if goal_parent != null else parent
	if not g.is_empty():
		if goal_parent == null and gains_parent == null:
			Kit.rule(parent, P.HAIR)
		goal_block(gp, g, P.role_color(me))
	var tg2: Dictionary = _d(_d(e.get("goal")).get(other))
	if not tg2.is_empty():
		Kit.label(gp, "%s：%s" % [str(names.get(other, "TA")), goal_line(tg2)], P.FS_CAPTION, P.INK_MID)


## 今天没碰上：亲近淡了多少（服务器的 missed，server/src/missed.ts）。不到一整点的按一点说
static func missed_text(v: float) -> String:
	return "没走动，亲近淡了 %d。" % maxi(1, roundi(v))


## 下一道关：哪条线、今天从几分挪到几分、还差几分、照这样还要几个日子
static func goal_block(parent: Container, g: Dictionary, color: Color) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	parent.add_child(head)
	Kit.chip(head, str(g.get("title", "")), color, P.FS_LABEL)
	var when := Kit.label(head, "趁还走得动" if bool(g.get("wish", false)) else countdown(int(g.get("turns", 0))), P.FS_LABEL, P.INK_MID)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar := GoalBar.new()
	bar.have0 = float(g.get("have0", 0))
	bar.have = float(g.get("have", 0))
	bar.need = float(g.get("need", 1))
	bar.unit = str(g.get("unit", "分"))
	bar.label = str(g.get("line", ""))
	bar.color = color
	bar.custom_minimum_size = Vector2(0, 96)
	parent.add_child(bar)
	var crossed: Array = g.get("crossed", []) if g.get("crossed") is Array else []
	if not crossed.is_empty():
		Kit.label(parent, crossed_text(g), P.FS_BODY - 2, P.OVERLAP)
	Kit.label(parent, pace_text(g), P.FS_LABEL, color.darkened(0.2) if not bool(g.get("ok", false)) else P.INK)
	var sk := skill_line(g)
	if sk != "":
		Kit.label(parent, sk, P.FS_LABEL, P.INK_MID)


## 今天新够上的线（服务器 DayGoal.crossed）。心愿不叫「够上」，叫「了了」
static func crossed_text(g: Dictionary) -> String:
	var crossed: Array = g.get("crossed", []) if g.get("crossed") is Array else []
	if crossed.is_empty():
		return ""
	return ("今天了了：%s。" if bool(g.get("wish", false)) else "今天够上了：%s。") % "、".join(crossed)


## 本事那一句（服务器 DayGoal.need0 / sk）：今天学到手一样、线低了；或者哪样还没到手的本事挪得动这条线。没有是空的
static func skill_line(g: Dictionary) -> String:
	var unit := str(g.get("unit", "分"))
	if g.has("need0") and int(g.need0) > int(g.get("need", 0)):
		return "今天学到手一样本事，这条线低了 %s。" % Money.amount(int(g.need0) - int(g.get("need", 0)), unit)
	if bool(g.get("ok", false)):
		return ""
	var hint := GoalPanel.skill_text({"sk": g.get("sk"), "unit": unit})
	return ("这条线，%s。" % hint) if hint != "" else ""


## 照这样还要几个日子，来不来得及。纯文字，单测好测
static func pace_text(g: Dictionary) -> String:
	if bool(g.get("wish", false)):
		return Wish.day_text(g)  # 心愿没有期限：不说来不来得及
	var turns := int(g.get("turns", 0))
	var short := Money.amount(int(g.get("need", 0)) - int(g.get("have", 0)), str(g.get("unit", "分")))
	if bool(g.get("ok", false)):
		return "这条线已经够着了。还想往上够，就看还剩的日子。" if turns > 0 else "这条线够着了。"
	if turns <= 0:
		return "还差 %s，明天就是那一天了。" % short  # 没有日子了：分数线看的是考场上的发挥，不说够不够得着
	if not g.has("pace"):
		return "还差 %s。今天没往上挪，还剩 %d 个日子。" % [short, turns]
	var pace := int(g.pace)
	if pace <= turns:
		return "还差 %s。照今天这样，再过 %d 个日子就够上了，来得及。" % [short, pace]
	# 一天顶多挪出今天的两倍（今天只押了一两段、明天歇着能整天押上）：要的比这还多，就别说「加把劲」了，
	# 照实说这一回多半够不着，指一条近一点、够得着的（服务器的 alt，world.ts → worldDayAlt）
	if pace > turns * OUT_OF_REACH:
		return "还差 %s。照今天这样要 %d 个日子，只剩 %d 个，这一回多半够不着了。%s" % [short, pace, turns, alt_text(_d(g.get("alt")))]
	return "还差 %s。照今天这样要 %d 个日子，可只剩 %d 个了，得再加把劲。" % [short, pace, turns]


## 「这一回多半够不着了」后面那半句：近一点、够得着的那条线（没有就让人自己看纸带）
static func alt_text(alt: Dictionary) -> String:
	if alt.is_empty():
		return "看看纸带上近一点的线。"
	if bool(alt.get("ok", false)):
		return "「%s」已经够着了，先守住它。" % str(alt.get("line", ""))
	return "近一点的是「%s」，还差 %s。" % [str(alt.get("line", "")), Money.amount(int(alt.get("need", 0)) - int(alt.get("have", 0)), str(alt.get("unit", "分")))]


## TA 那边一行字
static func goal_line(g: Dictionary) -> String:
	if bool(g.get("wish", false)):
		return Wish.day_line(g)
	var unit := str(g.get("unit", "分"))
	if bool(g.get("ok", false)):
		return "%s，%s已经够着了" % [str(g.get("title", "")), str(g.get("line", ""))]
	var moved := int(g.get("have", 0)) - int(g.get("have0", 0))
	var short := Money.amount(int(g.get("need", 0)) - int(g.get("have", 0)), unit)
	return "离%s「%s」还差 %s%s" % [str(g.get("title", "")), str(g.get("line", "")), short, ("，今天 %s" % moved_text(moved, unit)) if moved > 0 else ""]


## 今天挪了多少：分照旧「+3」，钱带单位「+7200 块」
static func moved_text(moved: int, unit: String) -> String:
	return Money.signed_text(moved) if unit == "块" else "+%d" % moved


static func countdown(turns: int) -> String:
	if turns <= 0:
		return "明天就是那一天"
	return "还剩 %d 个日子" % turns


## 这一天兜里净多了（少了）多少，一句话。成年以后一个日子顶一年，说「这一年」（docs/MONEY.md）；不到一毛的不提
static func cash_text(net: float, by_year := Money.grown) -> String:
	if absf(net) < 0.05:
		return ""
	if by_year:
		return ("这一年攒下 %s。" if net > 0.0 else "这一年往外花了 %s。") % Money.text(net, true)
	if absf(net) < 0.5:
		return ""
	return ("今天兜里多了 %s。" if net > 0.0 else "今天花了 %s。") % Money.text(net, false)


## 一天下来长了多少（百分制，不到 1 分的写「一点」）
static func gains_text(gains: Dictionary) -> String:
	var parts: Array = []
	for k in ["body", "mind", "charm"]:
		var v := float(gains.get(k, 0.0)) * 10.0
		if v >= 0.95:
			parts.append("%s +%d" % [P.STAT_NAME[k], int(round(v))])
		elif v >= 0.15:
			parts.append("%s 一点" % P.STAT_NAME[k])
	return "　".join(parts)


static func _hours(mins: float) -> String:
	var half := int(round(mins / 30.0))
	if half % 2 == 0:
		return "%d 个钟头" % (half / 2)
	return ("%d 个半钟头" % (half / 2)) if half > 1 else "半个钟头"


static func _d(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 今天的相片（day_snap.gd）：带白边、歪一点点，显影一样慢慢出来
class Print extends Control:
	const EDGE := 16.0
	const TILT := -1.6
	var tex: Texture2D
	var _t := 0.0

	func _init(p_tex: Texture2D) -> void:
		tex = p_tex
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(560, 372)
		resized.connect(func() -> void: custom_minimum_size.y = (size.x - 28.0 - EDGE * 2.0) * tex.get_height() / tex.get_width() + EDGE * 2.0 + 40.0)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > 0.9:
			set_process(false)

	func _draw() -> void:
		var card := Vector2(size.x - 28.0, size.y - 40.0)
		var base := Transform2D(deg_to_rad(TILT), Vector2(size.x / 2.0, size.y / 2.0 + 6.0))
		draw_set_transform_matrix(base)
		var r := Rect2(-card / 2.0, card)
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, Color(P.INK, 0.2), Vector2(6, 8), 3.0, 3.0)
		var pic := r.grow(-EDGE)
		draw_texture_rect(tex, pic, false)
		var blank := 1.0 - clampf((_t - 0.1) / 0.7, 0.0, 1.0)
		if blank > 0.0:
			draw_rect(pic, Color(P.PAPER_HI, blank))
		draw_rect(pic, Color(P.INK, 0.8), false, 1.8)
		Paper.tape(self, Vector2(0, r.position.y + 2.0), 140.0, base)
		draw_set_transform(Vector2.ZERO)


## 今天的一条时间：06:30 到 22:00，五段的分界画短线，做了事的地方是色块（搭伴是叠印色），上面写做了什么。对门的在底下细一条
class DayStrip extends Control:
	var mine: Array = []
	var theirs: Array = []
	var my_color := P.QING
	var their_color := P.MEI
	var their_name := "TA"

	func _x(m: float) -> float:
		return clampf((m - DAY_FROM) / (DAY_TO - DAY_FROM), 0.0, 1.0) * size.x

	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > 0.8:
			set_process(false)

	## 课程表上的一横条，从早到晚一格接一格涂上去
	func _draw() -> void:
		var f := P.display()
		var ci := get_canvas_item()
		var top := 34.0
		var h := 58.0
		Kit.trough(self, Rect2(0, top, size.x, h))
		var words: Array = []  ## 横条上的字最后写：一整天「上学」正好压在段与段的竖线上，先写就被划一道
		var i := 0
		for s in mine:
			var k := clampf((_t - 0.1 - i * 0.05) / 0.12, 0.0, 1.0)
			i += 1
			if k <= 0.0:
				continue
			var r := Rect2(_x(float(s.f)) + 2.0, top + 4.0, maxf(3.0, _x(float(s.t)) - _x(float(s.f)) - 4.0), h - 8.0)
			var c: Color = P.MEI if bool(s.get("tg", false)) and my_color == P.QING else (P.QING if bool(s.get("tg", false)) else my_color)
			Paper.slab(ci, r.grow((1.0 - k) * 14.0), my_color)
			if bool(s.get("tg", false)):  # 和 TA 一起：下半截是对门的颜色
				Paper.slab(ci, Rect2(r.position + Vector2(0, r.size.y * 0.62), Vector2(r.size.x, r.size.y * 0.38)), c)
			var label := str(s.get("l", ""))
			var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
			if w + 16.0 < r.size.x:
				words.append([Vector2(r.position.x + (r.size.x - w) / 2.0, top + h / 2.0 + 10.0), label, w])
		for e in SLOT_EDGES:
			var x := _x(e)
			var cut := words.any(func(wd): return x > wd[0].x - 8.0 and x < wd[0].x + wd[2] + 8.0)
			draw_line(Vector2(x, top + 2.0), Vector2(x, top + (12.0 if cut else h - 2.0)), P.INK, 2.0)
			if cut:
				draw_line(Vector2(x, top + h - 12.0), Vector2(x, top + h - 2.0), P.INK, 2.0)
		for wd in words:
			draw_string(f, wd[0], wd[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, P.PAPER_HI)
		Kit.trough_edge(self, Rect2(0, top, size.x, h))
		# 段名写在每一段的中间，上面一行
		var edges: Array = [DAY_FROM] + SLOT_EDGES + [DAY_TO]
		for n in SLOT_NAMES.size():
			var mid := (_x(edges[n]) + _x(edges[n + 1])) / 2.0
			var nw := f.get_string_size(SLOT_NAMES[n], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
			draw_string(f, Vector2(mid - nw / 2.0, 24.0), SLOT_NAMES[n], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.INK_MID)
		if theirs.is_empty():
			return
		var t2 := top + h + 10.0
		var h2 := 16.0
		Paper.slab(ci, Rect2(0, t2, size.x, h2), P.PAPER_DARK)
		for s in theirs:
			Paper.slab(ci, Rect2(_x(float(s.f)), t2, maxf(2.0, _x(float(s.t)) - _x(float(s.f))), h2), their_color)
		draw_string(f, Vector2(0, t2 + h2 + 28.0), their_name, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, their_color)


## 这一天长了什么：一项一片，大数字往外蹦；不到一分的写「一点」
class Grew extends Control:
	var gains: Dictionary = {}
	var color := P.QING
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 92)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > 1.0:
			set_process(false)

	## 牌子上的字连成一句（单测对这个）
	func words() -> String:
		var out: Array = []
		for k in ["body", "mind", "charm"]:
			var v := float(gains.get(k, 0.0)) * 10.0
			if v >= 0.15:
				out.append("%s %s" % [P.STAT_NAME[k], "+%d" % int(round(v)) if v >= 0.95 else "一点"])
		return "，".join(out)

	func _draw() -> void:
		var f := P.display()
		var x := 8.0
		var i := 0
		for k in ["body", "mind", "charm"]:
			var v := float(gains.get(k, 0.0)) * 10.0
			if v < 0.15:
				continue
			var pop := clampf((_t - 0.35 - i * 0.09) / 0.14, 0.0, 1.0)
			i += 1
			var big := v >= 0.95
			var num := "+%d" % int(round(v)) if big else "一点"
			var nf: Font = P.num() if big else f
			var ns := 72 if big else 38
			var nw := nf.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x
			var name := str(P.STAT_NAME[k])
			var tw := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			var w := tw + nw + 52.0
			if pop > 0.0:
				var o := (1.0 - pop) * 16.0
				Paper.sheet(get_canvas_item(), Rect2(x, 10.0, w, 70.0).grow(o), color if big else P.PAPER_HI, P.INK, P.SHADE, Vector2(3, 5), 2.6)
				var ink := P.PAPER_HI if big else P.INK_MID
				draw_string(f, Vector2(x + 20.0, 57.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, ink)
				draw_string(nf, Vector2(x + tw + 34.0, 72.0 if big else 58.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, ink)
			x += w + 24.0


## 一条线：从今天早上的分到现在的分（今天挪的那一截用实色），线的位置画一道竖杠写着要几分
class GoalBar extends Control:
	var have0 := 0.0
	var have := 0.0
	var need := 1.0
	var unit := "分"
	var label := ""
	var color := P.QING

	func _draw() -> void:
		var f := P.font()
		var ci := get_canvas_item()
		var top := 44.0
		var h := 26.0
		# 刻度从 0 到线再往上留两成：够着了也看得出多出来多少
		var top_v := maxf(need * 1.2, have * 1.05)
		var xs := func(v: float) -> float: return clampf(v / maxf(top_v, 1.0), 0.0, 1.0) * size.x
		Kit.trough(self, Rect2(0, top, size.x, h))
		Paper.slab(ci, Rect2(1, top + 1.0, maxf(1.0, xs.call(have) - 1.0), h - 2.0), color)
		if have > have0:  # 今天挪的那一截：灯黄，这一页唯一的黄
			Paper.slab(ci, Rect2(xs.call(have0), top + 1.0, maxf(3.0, xs.call(have) - xs.call(have0)), h - 2.0), P.LAMP)
		Kit.trough_edge(self, Rect2(0, top, size.x, h))
		var lx: float = xs.call(need)
		draw_line(Vector2(lx, top - 10.0), Vector2(lx, top + h + 6.0), P.MEI if have < need else P.INK, 6.0, true)
		var moved := int(have) - int(have0)
		var have_s := Money.text(have) if unit == "块" else (("%d 回" % int(have)) if unit == "回" else "%d%s" % [int(have), unit])
		var moved_s: String = Money.signed_text(moved) if unit == "块" else "+%d" % moved
		var head := "%s　%s%s" % [label, have_s, ("（今天 %s）" % moved_s) if moved > 0 else ""]
		# 这一行右边没别的东西：给满整宽（原来只给四分之三，「一口气背完一首长诗　21分（今天 +1）」的右括号被切掉）
		draw_string(f, Vector2(0, 28.0), head, HORIZONTAL_ALIGNMENT_LEFT, size.x, P.FS_LABEL + 2, P.INK)
		var need_s := ("%d 回" % int(need)) if unit == "回" else "线 %s" % (Money.text(need) if unit == "块" else str(int(need)))
		var nw := f.get_string_size(need_s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
		draw_string(f, Vector2(clampf(lx - nw / 2.0, 0.0, size.x - nw), top + h + 30.0), need_s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.INK_MID)
