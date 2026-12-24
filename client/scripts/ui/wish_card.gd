extends RefCounted
## 心愿（服务器 server/src/wish.ts，设计说明见 docs/WISH.md）在界面上的几样东西：
##   发心愿、了了一桩的那张卡（长卷里 kind "wish" 的条目）；纸带、收工页、一生小结上的几句话。
## 只管摆内容和拼字，弹窗和按钮由 main.gd 摆。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")

const NUM := ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九"]


## 「三桩」「两桩」：十以内写汉字（和服务器 wishCount 一个写法）
static func count(n: int) -> String:
	return (NUM[n] if n >= 0 and n < NUM.size() else str(n)) + "桩"


## 这一条是不是说我的
static func mine(e: Dictionary, me: String) -> bool:
	var w: Variant = e.get("wish")
	return w is Dictionary and str(w.get("role", "")) == me


## 这一条是了了一桩（不是头一回发心愿）
static func is_done(e: Dictionary) -> bool:
	var w: Variant = e.get("wish")
	return w is Dictionary and str(w.get("id", "")) != ""


## 纸带左边色条第二行、点开纸带的页眉：「了了 1 / 3 桩」。g 是服务器的 GoalView（wish: true）
static func tally(g: Variant) -> String:
	if not g is Dictionary:
		return ""
	var total := 0
	for l in g.get("lines", []):
		total += 1
	var done := int(g.get("done", 0))
	if total > 0 and done >= total:
		return "%d 桩都了了" % total
	return "了了 %d / %d 桩" % [done, total]


## 对门那一头的 GoalView 里的心愿：TA 的纸带摆的就是心愿，或者挂在 TA 那道关的 wishes 上。没有是空的
static func of(g: Variant) -> Dictionary:
	if not g is Dictionary:
		return {}
	if bool(g.get("wish", false)):
		return g
	var w: Variant = g.get("wishes")
	return w if w is Dictionary else {}


## 收工页上那一句（服务器 DayGoal.wish）：心愿没有「还剩几个日子」，不说来不来得及
static func day_text(g: Dictionary) -> String:
	if bool(g.get("ok", false)):
		return "这一桩了了。"
	var short := int(g.get("need", 0)) - int(g.get("have", 0))
	var moved := int(g.get("have", 0)) - int(g.get("have0", 0))
	if moved > 0:
		return "今天去了一回，还差 %d 回。" % short
	var crossed: Variant = g.get("crossed")
	if crossed is Array and not crossed.is_empty():
		return "接下来是这一桩，还差 %d 回。" % short  # 今天了了别的几桩：不说「没顾上」
	return "还差 %d 回。今天没顾上。" % short


## 收工页上对门那一行
static func day_line(g: Dictionary) -> String:
	if bool(g.get("ok", false)):
		return "心愿「%s」了了" % str(g.get("line", ""))
	return "心愿「%s」还差 %d 回" % [str(g.get("line", "")), int(g.get("need", 0)) - int(g.get("have", 0))]


## 一生小结上的那两行：{ done: [了了的几桩的名字], left: [没了的], regret: 没了的里面挑一桩的那半句 }。
## wishes 是 Person.wishes（[{ id, n, done? }]），defs 是内容里的 wishes.list。内容里没有的心愿（删掉了）不算。
## regret 先挑和对门的那桩（没来得及一块儿做的事最让人记得），没有就是头一桩没了的
static func summary(wishes: Variant, defs: Variant) -> Dictionary:
	var out := {"done": [], "left": [], "regret": ""}
	if not wishes is Array or not defs is Array:
		return out
	var by_id := {}
	for d in defs:
		if d is Dictionary:
			by_id[str(d.get("id", ""))] = d
	var paired := false
	for w in wishes:
		if not w is Dictionary or not by_id.has(str(w.get("id", ""))) or str(w.get("of", "")) != "":  # 替 TA 接过来的那桩算在 TA 头上
			continue
		var d: Dictionary = by_id[str(w.id)]
		if w.get("done") != null:
			out.done.append(str(d.get("title", "")))
			continue
		out.left.append(str(d.get("title", "")))
		var pair := bool(d.get("pair", false))
		if str(out.regret) == "" or (pair and not paired):
			out.regret = str(d.get("left", ""))
			paired = pair
	return out


## 一生小结头一行：「五桩，了了三桩」「三桩都了了」「三桩，都没来得及」。一桩都没有是空串
static func summary_text(sum: Dictionary) -> String:
	var done: int = (sum.get("done", []) as Array).size()
	var total: int = done + (sum.get("left", []) as Array).size()
	if total == 0:
		return ""
	if done == total:
		return "%s都了了" % count(total)
	if done == 0:
		return "%s，都没来得及" % count(total)
	return "%s，了了%s" % [count(total), count(done)]


## 一生小结第二行：没了的那一桩（「那盘棋，到了也没下完」）。都了了是空串
static func summary_note(sum: Dictionary) -> String:
	return str(sum.get("regret", ""))


## 发心愿那张卡的头一句。六十岁那天早上发的写「六十了」；旧存档补发的（六十多了）不写岁数
static func draw_text(age: int, n: int) -> String:
	return ("六十了。" if age == 60 else "") + "心里还搁着%s事。" % count(n)


## 往 parent 里摆那张卡。发心愿：一桩一行（要去做的事 + 这桩是从哪儿来的）；了了一桩：那一句，后面跟着心里又冒出来的那桩
static func build(parent: Container, e: Dictionary, me: String, their_name := "TA") -> void:
	var w: Dictionary = e.get("wish") if e.get("wish") is Dictionary else {}
	var color := P.role_color(me)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	parent.add_child(head)
	Kit.chip(head, "心愿", color)
	var when := Kit.label(head, str(e.get("label", "")), 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fresh: Array = w.get("new") if w.get("new") is Array else []
	if is_done(e):
		var whose := "替%s了了一桩" % their_name if str(w.get("of", "")) != "" else "了了一桩"
		Kit.label(parent, "%s：%s" % [whose, str(w.get("title", ""))], P.FS_BODY, P.INK_MID)
		Kit.rule(parent, Color(P.INK, 0.25))
		Kit.label(parent, str(e.get("text", "")), 44, P.INK)
		var c: Variant = w.get("count")
		if c is Array and c.size() >= 2:
			Kit.label(parent, "心里的事，了了 %d / %d 桩。" % [int(c[0]), int(c[1])], P.FS_LABEL, color.darkened(0.2))
		if not fresh.is_empty():
			Kit.label(parent, "心里又冒出一桩。", P.FS_LABEL, P.INK_MID)
	elif str(w.get("of", "")) != "":
		Kit.label(parent, "%s心里还搁着一桩事。你接过来了。" % their_name, 44, P.INK)
		Kit.rule(parent, Color(P.INK, 0.25))
	else:
		Kit.label(parent, draw_text(int(e.get("age", 0)), fresh.size()), 44, P.INK)
		Kit.rule(parent, Color(P.INK, 0.25))
	for it in fresh:
		if not it is Dictionary:
			continue
		Kit.label(parent, str(it.get("title", "")), P.FS_H, P.INK)
		Kit.label(parent, str(it.get("from", "")), P.FS_LABEL, P.INK_MID)
	if not is_done(e):
		Kit.label(parent, "不是非过不可的关。做一回算一回，纸带上看得见。", P.FS_CAPTION, P.INK_SOFT)
