extends RefCounted
## 行动按钮和点位菜单上的字：一回花多久、累多少、长什么、挣多少（act_cost），学成了哪道关低几分（learn_gain），
## 小字摆不下先拿掉哪一截（fit_parts），不在钟点上写几点才有（late_text），出口去哪、路上多久（exit_cost），
## 和菜单上的一块小牌子（menu_chip）。
## 全是不带状态的 static 函数：数是服务器在 WORLD 里给的，这里只把它写成人话。main.gd 的行动按钮、puppet_bill.gd 的戏单、单测都直接调。
## 口径跟着服务器：act_cost 里的累同 world.ts 的 worldNeedsFactor（倍数由调用的人算好递进来）。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const RisoBox := preload("res://scripts/ui/riso_box.gd")
const Money := preload("res://scripts/ui/money.gd")

const MENU_H := 68.0  ## 点位菜单那排小牌子的高


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 这样本事学到手，眼前这道关（还有挂在 also 上的那一道）哪条线低得最多：「学成了关口的线低 4 分」。挪不动哪条线就是空的
## use 是服务器往后看出来的（skills.use：本事 id → [关口的名字, 低几分, 单位]）：眼前这道关用不上的，写后头最近用得着的那一道，
## 人才能提前几年打算。老服务器不发，只看眼前这一道
static func learn_gain(goal: Dictionary, skill_id: String, use: Dictionary = {}) -> String:
	var u: Variant = use.get(skill_id)
	if u is Array and u.size() >= 3 and int(u[1]) < 0:
		return "学成「%s」低 %d %s" % [str(u[0]), -int(u[1]), str(u[2])]
	var best := 0
	var unit := "分"
	var g: Variant = goal
	while g is Dictionary and not (g as Dictionary).is_empty():
		for l in (g as Dictionary).get("lines", []):
			if not l is Dictionary or not l.get("sk") is Array:
				continue
			for h in l.sk:
				if h is Dictionary and str(h.get("id", "")) == skill_id and int(h.get("d", 0)) < best:
					best = int(h.d)
					unit = str(l.get("unit", "分"))
		g = (g as Dictionary).get("also")
	return "学成「%s」低 %s" % [str(goal.get("title", "关口")), Money.amount(-best, unit)] if best < 0 else ""


## 按钮底下那行小字（「一个钟头 · 精力 -4 · 长体魄、魅力 · 和 TA 搭伴」）摆不下时，不截尾巴——尾巴上是「和 TA 搭伴」「冲关口」，
## 正是拿主意要看的——先拿掉最不耽误事的：精力（左上角那排圆里看得见）、「心情好」、要多久（做完钟自己会拨），再从倒数第二截往前拿。
## 头一截带「学」字的（学费、上到第几回）和最后一截留到最后。拿到只剩一截还摆不下，交给省略号
static func fit_parts(f: Font, parts: Array, fs: int, room: float, sep := " · ") -> String:
	var keep: Array = parts.duplicate()
	var fits := func(list: Array) -> bool:
		return f.get_string_size(sep.join(list), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= room
	while keep.size() > 1 and not fits.call(keep):
		var drop := -1
		for i in keep.size():
			if str(keep[i]).begins_with("精力"):
				drop = i
				break
		if drop < 0:
			drop = keep.find("心情好")
		if drop < 0 and (str(keep[0]).contains("钟头") or str(keep[0]).contains("分钟") or str(keep[0]).contains("刻钟")):
			drop = 0
		if drop < 0:
			drop = keep.size() - 2 if keep.size() > 2 else 1
		keep.remove_at(drop)
	return sep.join(keep)


## 一回正经事的按钮小字：「一个半钟头 · 精力 −10 · 长心智」。left 是这一段还剩的分钟，不够一整回就写只做一截
static func act_cost(act: Dictionary, left: float, needs_factor := 1.0) -> Array:
	var out: Array = []
	var mins := float(act.get("minutes", 60))
	var use := minf(mins, maxf(left, 0.0))
	out.append(duration_text(use) + ("（只够做一截）" if use < mins - 0.5 else ""))
	var en := float(_dict(act.get("needs")).get("energy", 0.0)) * needs_factor * (use / maxf(mins, 1.0))
	if en <= -1.0:
		out.append("精力 %d" % int(round(en)))
	elif en >= 1.0:
		out.append("精力 +%d" % int(round(en)))
	var grow: Array = []
	var stats: Dictionary = _dict(act.get("stats"))
	for k in ["mind", "body", "charm"]:
		if float(stats.get(k, 0.0)) >= 0.2:
			grow.append(P.STAT_NAME[k])
	# 带孩子的事（行动的 kid 字段）：长的是孩子，自己不长
	var kid_grow: Array = []
	var kid: Dictionary = _dict(act.get("kid"))
	for k in ["mind", "body", "charm"]:
		if float(kid.get(k, 0.0)) >= 0.2:
			kid_grow.append(P.STAT_NAME[k])
	if not grow.is_empty():
		out.append("长" + "、".join(grow))
	elif not kid_grow.is_empty():
		out.append("孩子长" + "、".join(kid_grow))
	elif float(_dict(act.get("needs")).get("mood", 0.0)) >= 8.0:
		out.append("心情好")
	if int(act.get("money", 0)) > 0:
		out.append(Money.earn(float(act.money)))
	return out


## 上学、上班的按钮小字：「到 18:00 · 一年挣 7200 块 · 精力 −22」。钱和累是服务器算好的（老服务器不发，只写几点）
static func duty_cost(act: Dictionary) -> Array:
	var out: Array = ["到 %s" % P.clock(float(act.get("until", 930)))]
	if float(act.get("money", 0.0) if act.get("money") != null else 0.0) > 0.0:
		out.append(Money.earn(float(act.money)))
	var en := float(act.get("energy") if act.get("energy") != null else 0.0)
	if en <= -1.0:
		out.append("精力 %d" % int(round(en)))
	return out


## 分钟写成人话：一个钟头 / 一个半钟头 / 两个钟头 / 四十分钟
static func duration_text(mins: float) -> String:
	var m := int(round(mins))
	if m < 60:
		return "%d 分钟" % m
	var h := m / 60
	var r := m % 60
	var num: Array = ["", "一", "两", "三", "四", "五"]
	var hs: String = num[h] if h < num.size() else str(h)
	if r == 0:
		return "%s个钟头" % hs
	if r == 30:
		return "%s个半钟头" % hs
	return "%s个钟头 %d 分钟" % [hs, r]


## 不在钟点上的那件：按钮上写几点开始
static func late_text(act: Dictionary) -> String:
	if act.has("_from"):
		return "还没到点，%s 开始" % P.clock(float(act._from))
	var hours: Variant = _dict(act.get("requires")).get("hours")
	if hours is Array and hours.size() == 2:
		return "%s–%s 才有" % [P.clock(float(hours[0])), P.clock(float(hours[1]))]
	return "现在不是时候"


## 菜单上的一块小牌子（docs/UI.md 的画法）：点中的整片是自己的颜色，别的是白纸墨线；不在钟点上的字淡一档
static func menu_chip(text: String, on: bool, late: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, MENU_H)
	b.add_theme_font_override("font", P.display())
	b.add_theme_font_size_override("font_size", 34)
	for st in ["normal", "hover", "pressed"]:
		var hot: bool = (on and not late) or st != "normal"  # 不在钟点上的，挑中了也是灰的
		var sb := RisoBox.make(P.SHADE, 4.0, 14.0)
		sb.fill = Kit.accent if hot else (P.PAPER_DARK if late else P.PAPER_HI)
		sb.line = 3.0
		sb.content_margin_left = P.SP_M
		sb.content_margin_right = P.SP_M
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(c, (P.INK if on else P.INK_MID) if late else (P.PAPER_HI if on else P.INK))
	for c in ["font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, P.PAPER_HI)
	Kit.lively(b, 1.05, 0.0)
	return b


## 出口按钮底下那行：去哪张图；过桥、坐车的写路上花多久（服务器从这一段里扣，见 world.ts 的 worldExit）
static func exit_cost(ex: Dictionary, to: Dictionary, here: String) -> String:
	var parts: Array = []
	if str(ex.get("id", "")) == "hall_up":
		return "右手边 · 楼顶影戏班"
	var dest := str(to.get("name", ""))
	# 牌子上已经写了去哪（「去公园」）就不在底下再写一遍「去公园」
	if str(ex.get("to", "")) != here and (dest == "" or not str(ex.get("label", "")).contains(dest)):
		parts.append("去" + dest)
	var ride := int(ex.get("ride", 0))
	if ride >= 180:
		parts.append("路上一整段")
	elif ride > 0:
		parts.append("路上 %s" % ("一个钟头" if ride == 60 else "%d 分钟" % ride))
	return " · ".join(parts)
