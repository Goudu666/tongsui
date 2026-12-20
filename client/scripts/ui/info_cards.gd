extends RefCounted
## 河畔里自己点开看的三张卡：「下一道关」（纸带点开：这一关所有的线、两个人各在哪、怎么长得快）、
## 「成长账」（HUD 左边那一条点开：这一阶段的长势）、「本事」（学到手的、现在学得了的、再大些才学得了的）。
## 菜单里那三个按钮（ui/system_menu.gd）也是开这三张。
## 卡里的小部件各有各的脚本：纸带和线 goal_panel.gd、goal_row.gd，成长曲线 juice.gd。
## 都只读服务器给的 WORLD（goals / stats / eff / tracks / skills），这里不算规则。
## 照 legacy_ui.gd 的老办法：InfoCards.new(self)，碰 main 的东西写 m.xxx。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const PromiseCard := preload("res://scripts/ui/promise_card.gd")
const GoalPanel := preload("res://scripts/ui/goal_panel.gd")
const GoalRow := preload("res://scripts/ui/goal_row.gd")
const WishCard := preload("res://scripts/ui/wish_card.gd")
const Pull := preload("res://scripts/duet/pull_text.gd")

var m: Node  ## main.gd


func _init(main: Node) -> void:
	m = main


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 属性按百分制给人看（服务器里是 0~10，关口的线也是这么换的：sim.ts → lifePoints）
static func _points(v: Variant) -> int:
	return int(floor(float(v) * 10.0 + 0.001))


## 点开目标纸带：这一关所有的线，两个人各在哪；下面是三项属性和「怎么长得快」
func show_goal_detail() -> void:
	if m.modal.visible or m.world == null:
		return
	var goals: Dictionary = _dict(m.last_world.get("goals"))
	var mine: Variant = goals.get(m.my_role)
	var theirs: Variant = goals.get(m._other())
	var stats: Dictionary = _dict(m.last_world.get("stats"))
	var my_c := P.role_color(m.my_role)
	var their_c := P.role_color(m._other())
	# 左边是这一关所有的线，右边是三项属性和「怎么长得快」
	m._open_modal(m.MODAL_WIDE)
	var cols: Array = m._columns(m.modal_body, 1.2, 1.0, 64)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	left.add_theme_constant_override("separation", 14)
	right.add_theme_constant_override("separation", 14)
	if mine is Dictionary:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 16)
		left.add_child(head)
		var is_wish := bool(mine.get("wish", false))  # 关口都过完了，纸带上摆的是心愿（服务器 wish.ts）
		Kit.chip(head, "心愿" if is_wish else "下一个关口", my_c)
		var when: Label = m._label(head, WishCard.tally(mine) if is_wish else "%d 岁 · %s" % [int(mine.age), GoalPanel.turns_text(int(mine.turns))], 30, P.INK_SOFT)
		when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		m._label(left, "心里搁着的事" if is_wish else str(mine.title), 64)
		Kit.rule(left)
		for l in mine.lines:
			left.add_child(GoalRow.new(l, -1.0 if is_wish else GoalPanel.their_have(theirs if theirs is Dictionary and theirs.id == mine.id else null, str(l.id)), my_c, their_c))
			if is_wish:
				m._label(left, str(l.get("from", "")), 26, P.INK_SOFT)
				continue
			# 到时候谁能拉谁（考前就摆出来：要不要赌这一条，押时间时就能想）
			var same: Variant = theirs if theirs is Dictionary and theirs.id == mine.id else null
			var tl: Dictionary = GoalPanel.their_line(same, str(l.id))
			if l.get("pull") is Dictionary:
				m._label(left, Pull.mine(l.pull, str(m.names.get(m._other(), P.ROLE_NAME[m._other()]))), 26, my_c.darkened(0.25))
			elif tl.get("pull") is Dictionary:
				m._label(left, Pull.theirs(tl.pull, str(m.names.get(m._other(), P.ROLE_NAME[m._other()]))), 26, their_c.darkened(0.25))
		if theirs is Dictionary and theirs.id != mine.id:
			m._label(left, "%s 要过的是另一关：%s。" % [m._role_text(m._other()), str(theirs.title)], 30, P.INK_SOFT)
		# 关口还在前头的时候，心愿挂在这道关上：摆在关口的线底下
		var wishes := WishCard.of(mine) if not is_wish else {}
		if not wishes.is_empty():
			Kit.rule(left)
			var wh := HBoxContainer.new()
			wh.add_theme_constant_override("separation", 16)
			left.add_child(wh)
			Kit.chip(wh, "心愿", my_c)
			var wt: Label = m._label(wh, WishCard.tally(wishes), 30, P.INK_SOFT)
			wt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			for wl in wishes.get("lines", []):
				left.add_child(GoalRow.new(wl, -1.0, my_c, their_c, true))
	else:
		Kit.chip(left, "往后的日子", my_c)
		m._label(left, "没有非过不可的关了", 56)
	PromiseCard.build_open(left, PromiseCard.open_of(m.last_world))  # 拉上了还没到岁数的钩
	var mine_stats: Dictionary = _dict(stats.get(m.my_role))
	var their_stats: Dictionary = _dict(stats.get(m._other()))
	Kit.chip(right, "现在的本事", P.INK)
	for k in ["body", "mind", "charm"]:
		if not mine_stats.has(k):
			continue
		var row := {"id": k, "text": P.STAT_NAME[k], "by": "", "unit": "分", "have": _points(mine_stats[k]), "need": 0, "ok": true}
		right.add_child(GoalRow.new(row, float(_points(their_stats[k])) if their_stats.has(k) else -1.0, my_c, their_c))
	m._label(right, "实心的点是你，空心的是%s。两个人在同一个地方做同一件事，都长得快一半；心情好的时候学得快，饿着困着学不进去。" % str(m.names.get(m._other(), "TA")), 28, P.INK_SOFT)
	# 往后哪道关认哪样本事、这阵子就能去学（眼前这道关的写在左边它那几条线底下）
	GoalPanel.build_soon(right, skills_soon(), my_c)
	m._gap(right, 6)
	m._primary(right, "知道了", m._close_modal)
	m._gap(m.modal_body, 4)


## 成长账：点开 HUD 左边那一条。这一阶段三项从多少到多少，一路过来的长势
func show_growth() -> void:
	if m.modal.visible or m.offline_preview:
		return
	var report: Control = m.juice.growth_report(m.MODAL_WIDE - 220.0)
	if report == null:
		return
	m._open_modal(m.MODAL_WIDE - 100.0)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	m.modal_body.add_child(head)
	Kit.chip(head, "成长账", P.role_color(m.my_role))
	var sub: Label = m._label(head, "实线是你，细线是 %s。三项平均，百分制" % str(m.names.get(m._other(), "TA")), 28, P.INK_SOFT)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.modal_body.add_child(report)
	m._primary(m.modal_body, "接着过", m._close_modal)
	m._gap(m.modal_body, 4)


## 「本事」那一页要摆的东西（纯数据，单测 unit_day.gd）。content 是整份内容，view 是服务器 WORLD.skills[我]，age 是现在几岁。
## 返回 { got: [{ id, name, can }], open: [{ id, name, where, label, n, times, fee, per, use, use_at }], later: [{ id, name, age, where }] }
## （use_at：学成了挪的那道关在后头排第几近，0 最近；服务器 skills.use 的键是按关口从近到远放的。没有是 -1）
## （fee 是头一回要交的学费，per 是每一回另花的钱，像夜校一回一块）：
##   got    学到手的，按内容表的先后
##   open   现在学得了的（服务器说开着的课）；一样本事几处都教，挑学完一共花得最少的那处（下河不要钱，少年宫一回两块）
##   later  再大一些才学得了的（教它的事里最早的那个岁数还没到）。过了岁数的、外头还没有教的不摆
static func skills_page(content: Dictionary, view: Dictionary, age: int) -> Dictionary:
	var out := {"got": [], "open": [], "later": []}
	var map: Dictionary = content.get("map") if content.get("map") is Dictionary else {}
	var zone_name := {}
	for z in map.get("zones", []):
		zone_name[str(z.get("id", ""))] = "家里" if z.get("owner") != null and str(z.get("owner")) != "" else str(z.get("name", ""))
	var where_of := {}  # 行动 id -> 头一个摆着它的地方叫什么
	for sp in map.get("spots", []):
		for a in sp.get("actions", []):
			if not where_of.has(str(a)):
				where_of[str(a)] = str(zone_name.get(str(sp.get("zone", "")), ""))
	var got: Array = view.get("got") if view.get("got") is Array else []
	var open: Dictionary = view.get("open") if view.get("open") is Dictionary else {}
	var use: Dictionary = view.get("use") if view.get("use") is Dictionary else {}
	var defs: Dictionary = content.get("skills") if content.get("skills") is Dictionary else {}
	for sk in defs.get("list", []):
		var id := str(sk.get("id", ""))
		if got.has(id):
			out.got.append({"id": id, "name": str(sk.get("name", "")), "can": str(sk.get("can", ""))})
			continue
		var best := {}
		var soonest := -1
		var soon_where := ""
		for act in map.get("actions", []):
			if str(act.get("learns", "")) != id or not where_of.has(str(act.get("id", ""))):
				continue
			var aid := str(act.id)
			var lr: Variant = open.get(aid)
			if lr is Array and lr.size() >= 3:
				# 学完一共还要花多少：头一回的学费，加上剩下那几回每回另花的
				var per := maxf(0.0, -float(act.get("money", 0)))
				var total := float(lr[2]) + per * maxf(0.0, float(lr[1]) - float(lr[0]))
				if best.is_empty() or total < float(best.total):
					best = {"total": total,"id": id, "name": str(sk.get("name", "")), "where": str(where_of[aid]), "label": str(act.get("label", "")),
						"n": float(lr[0]), "times": int(lr[1]), "fee": float(lr[2]), "per": per, "use": "", "use_at": -1}
				continue
			var rq: Dictionary = act.get("requires") if act.get("requires") is Dictionary else {}
			var from_age := int(rq.get("minAge", 0))
			if from_age > age and (soonest < 0 or from_age < soonest):
				soonest = from_age
				soon_where = str(where_of[aid])
		if not best.is_empty():
			var u: Variant = use.get(id)
			if u is Array and u.size() >= 3 and int(u[1]) < 0:
				best.use = "「%s」低 %d %s" % [str(u[0]), -int(u[1]), str(u[2])]
				best.use_at = use.keys().find(id)
			out.open.append(best)
		elif soonest >= 0:
			out.later.append({"id": id, "name": str(sk.get("name", "")), "age": soonest, "where": soon_where})
	# 在学的排前头（上了几回的），再是不要钱的，再按学费
	out.open.sort_custom(func(a, b):
		if (a.n > 0.0) != (b.n > 0.0):
			return a.n > 0.0
		return a.fee < b.fee)
	out.later.sort_custom(func(a, b): return a.age < b.age)
	return out


## 「本事」那一页（菜单里点开）：学到手的、现在学得了的（在哪儿、几回、多少钱、学成了哪道关低几分）、再大一些才学得了的。
## 课原来要走到点位上打开菜单才看得见；这一页把它们摆在一张纸上，人才好盘算这几年学什么
## 往后用得着、现在就学得了的本事（GoalPanel.soon_list）：纸带详情摆两样，收工页说一样
func skills_soon(limit := 2) -> Array:
	if m.world == null:
		return []
	var mine: Variant = _dict(m.last_world.get("goals")).get(m.my_role)
	var title := str(mine.get("title", "")) if mine is Dictionary and not bool(mine.get("wish", false)) else ""
	return GoalPanel.soon_list(skills_page(m.content, _dict(_dict(m.last_world.get("skills")).get(m.my_role)), m.world.age), title, m.world.age, limit)


func show_skills() -> void:
	if m.modal.visible or m.world == null:
		return
	var view: Dictionary = _dict(_dict(m.last_world.get("skills")).get(m.my_role))
	var page := skills_page(m.content, view, m.world.age)
	var my_c := P.role_color(m.my_role)
	var money := float(_dict(m.last_world.get("money")).get(m.my_role, 0))
	m._open_modal(m.MODAL_WIDE)
	var cols: Array = m._columns(m.modal_body, 0.8, 1.6, 56)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	left.add_theme_constant_override("separation", 12)
	right.add_theme_constant_override("separation", 12)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	left.add_child(head)
	Kit.chip(head, "本事", my_c)
	var sub: Label = m._label(head, "学到手 %d 样" % page.got.size(), 30, P.INK_SOFT)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if page.got.is_empty():
		m._label(left, "还没有哪样是学到手的。", P.FS_BODY, P.INK_MID)
		m._label(left, "右边是眼下学得了的：走到那个地方，点开菜单就是。", P.FS_LABEL, P.INK_SOFT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for g in page.got:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		left.add_child(row)
		var gn: Label = m._label(row, str(g.name), P.FS_H, P.INK)
		gn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		gn.autowrap_mode = TextServer.AUTOWRAP_OFF
		var can: Label = m._label(row, str(g.can), P.FS_CAPTION, P.INK_SOFT)
		can.size_flags_vertical = Control.SIZE_SHRINK_END
	if not page.later.is_empty():
		Kit.rule(left, Color(P.INK, 0.25))
		m._label(left, "再大一些", P.FS_LABEL, P.INK_SOFT)
		for l in (page.later as Array).slice(0, 5):
			m._label(left, "%d 岁起　%s · %s" % [int(l.age), str(l.name), str(l.where)], P.FS_LABEL, P.INK_MID)

	m._label(right, "眼下学得了的" if not page.open.is_empty() else "眼下没有学得了的", P.FS_LABEL, P.INK_SOFT)
	for o in (page.open as Array).slice(0, 7):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		right.add_child(row)
		var name: Label = m._label(row, str(o.name), P.FS_BODY, P.INK)
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		name.custom_minimum_size.x = 210
		var how: String = m.skills_how(o, money)
		var mid := VBoxContainer.new()
		mid.add_theme_constant_override("separation", 0)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(mid)
		m._label(mid, "%s · %s" % [str(o.where), str(o.label)], P.FS_LABEL, P.INK)
		m._label(mid, how + (" · 学成" + str(o.use) if str(o.use) != "" else ""), P.FS_CAPTION, my_c if float(o.n) > 0.0 else P.INK_SOFT)
	if page.open.size() > 7:
		m._label(right, "还有 %d 样，走到地方点开菜单看" % (page.open.size() - 7), P.FS_CAPTION, P.INK_SOFT)
	m._primary(m.modal_body, "接着过", m._close_modal)
	m._gap(m.modal_body, 4)
