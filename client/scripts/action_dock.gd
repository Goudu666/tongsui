extends RefCounted
## 河畔里底下那排按钮说什么、按下去做什么：大的行动按钮（走近一个点位写在这儿能做什么）、上头一排点位菜单、
## 左边的「就这么过」和「做到点」，还有「天还亮着就去睡要按两下」。
## 按钮本身（action_btn、slot_btn、fill_btn、menu_box 和上面的字）是 main.gd 的 _build_layers 搭的、_layout_hud 摆的，还挂在 main 上：
## 引导、截图脚本都直接拿 main.action_btn。这里只管每一帧往上写什么字、灰不灰，和按下去给服务器发什么。
## 字怎么写在 action_text.gd（不带状态的 static 函数）；规则在服务器（world.ts），这里不结算。
## 照 legacy_ui.gd 的老办法：ActionDock.new(self)，碰 main 的东西写 m.xxx。
## 它要读河畔里（world/）的点位和时段，ui/ 不许引用 world/（server/test/boundary.test.mjs），所以和 main.gd 一样放在 scripts/ 顶层。
##
## main.gd 在这几处调进来：
##   _process              → show_spot_action（每帧：站在哪个点位，按钮上写什么）
##   _build_layers         → on_action_pressed / on_slot_pressed / on_fill_pressed（三个按钮的 pressed）
##   _layout_hud、_process → place_slot_btn
##   _refresh_hud 等       → slot_state / ready_of / time_left / needs_factor

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const WorldView := preload("res://scripts/world/world_view.gd")
const Money := preload("res://scripts/ui/money.gd")
const PuppetBill := preload("res://scripts/ui/puppet_bill.gd")
const ActionText := preload("res://scripts/ui/action_text.gd")

var m: Node  ## main.gd
var _menu_pick: Dictionary = {}  ## spot id -> 菜单上点中的那件事的 id（这一段里记着；换了段就回到头一件）
var _menu_sig := ""          ## 现在摆着的那排牌子是哪个点位、哪几件、点中哪件：一样就不重摆
var _menu_slot := -1
var _action_look := ""  ## 行动按钮现在是哪一身：go 主按钮、grey 灰纸、mine 白纸小一号（空：还没设过）
const MENU_WITH_WAYS := 6   ## 摆着怎么上班的那排，连别的事一共最多摆几块（早点铺的菜单长，再多就出屏）
const SLEEP_EARLY_BEFORE := 3  ## 傍晚以前睡下算「早」：要按两下
var _sleep_armed_at := -1


func _init(main: Node) -> void:
	m = main


## 这一段我这边的状态："preview" 离线逛逛 / "playing" 正在过 / "decided" 定了还能改 / "busy" 定了撤不回 / "full" 一件一件做满了 / "open" 还没定
func slot_state() -> String:
	if m.offline_preview:
		return "preview"
	if bool(m.last_world.get("playing", false)):
		return "playing"
	if not ready_of(m.my_role):
		return "open"
	var me: Dictionary = m._dict(m._dict(m.last_world.get("actors")).get(m.my_role))
	if me.get("act") == null and not bool(me.get("sleep", false)) and time_left(me) < 20.0:
		return "full"
	var fr: Variant = me.get("fr")
	if (me.get("act") != null or bool(me.get("sleep", false))) and fr != null and int(fr) < int(m.last_world.get("slot", 0)):
		return "busy"
	return "decided"


func ready_of(role: String) -> bool:
	return bool(m._dict(m.last_world.get("ready")).get(role, false))


## 我这一段定了什么：「这一段：念书」/「这一段歇着」/「睡下了」
func decided_text() -> String:
	var a = m.world.me()
	if a == null:
		return ""
	if a.asleep:
		return "睡下了"
	if a.action_label != "":
		return a.action_label + ("，和 TA 一起" if a.together else "")
	return "这一段歇着"


## 行动按钮：mode 是按下去做什么（act / cancel / ""），sub 是底下那行小字。
## dim 是按不动；quiet 是照样按得动、只是不催人按（还太小、一个人去不了的地方），两样都画成灰纸
func set_action(mode: String, title: String, sub: String, dim: bool, quiet := false) -> void:
	m.action_btn.set_meta("mode", mode)
	m.action_title.text = title
	m.action_sub.text = sub
	m.action_sub.visible = sub != ""
	m.action_btn.disabled = dim
	# 纸和字的颜色跟着灰不灰走。只在变的时候设：同一个颜色再设一遍也会触发主题变更和重排，这里每帧都跑
	var grey := dim or quiet
	var look := "mine" if mode == "mine" else ("grey" if grey else "go")
	if _action_look != look:
		_action_look = look
		Kit.make_primary(m.action_btn)
		if look == "mine":
			for st in ["normal", "hover", "pressed", "hover_pressed"]:
				m.action_btn.remove_theme_stylebox_override(st)
		elif grey:
			for st in ["normal", "hover", "pressed", "hover_pressed"]:
				m.action_btn.add_theme_stylebox_override(st, m.action_btn.get_theme_stylebox("disabled"))
		m.action_title.add_theme_color_override("font_color", P.INK if look == "mine" else (P.INK_MID if grey else P.PAPER_HI))
		m.action_title.add_theme_font_size_override("font_size", P.FS_H - 6 if look == "mine" else P.FS_H + 2)
		m.action_sub.add_theme_color_override("font_color", P.INK_MID if grey or look == "mine" else Color(P.PAPER_HI, 0.78))
		m._layout_hud()  # 「我来」小一号
	if look == "mine":
		m.action_glyph.set_look("play", P.PAPER_HI, Kit.accent)
	else:
		m.action_glyph.set_look("pause" if dim else "play", P.INK_MID if grey else P.INK, P.HAIR if grey else P.PAPER_HI)
	m.action_btn.visible = true


## 还没定的时候：走近一个点位，按钮上写在这儿能做什么、花多久、累多少、长什么；站在门口、楼梯口，按钮是「下楼」「去海河边」
## 正经事按一下是「做一回」：自己的钟往前拨这件事的时长，当场结算（服务器 worldActOnce）。旁边的「做到点」把这一段剩下的都押上
func show_spot_action() -> void:
	var spot: Dictionary = m.world.nearest_spot()
	var ex: Dictionary = m.world.nearest_exit()
	var me = m.world.me()
	if not ex.is_empty() and (spot.is_empty() or absf(float(ex.at[0]) - me.position.x) < absf(float(spot.at[0]) - me.position.x)):
		m.action_btn.set_meta("exit", str(ex.id))
		var to: Dictionary = m.world.scenes.get(str(ex.to), {})
		var sub := ActionText.exit_cost(ex, to, str(m.world.scene.get("id", "")))
		var young := WorldView.too_young(to, m.world.age)
		if young:
			sub = "还太小，一个人去不了" if m.world.age < 18 else "还不到常去的时候"
		set_action("exit", str(ex.label), sub, false, young)
		return
	if spot.is_empty():
		m.action_btn.visible = false
		return
	if _menu_slot != m.world.slot:
		_menu_slot = m.world.slot
		_menu_pick.clear()
	var menu: Array = m.world.actions_of(spot) if _menu_ok() else []
	var want := str(_menu_pick.get(str(spot.id), ""))
	if want == "":
		# 没点过：TA 正在这儿做菜单上的哪一件，就先摆那一件（一按就是搭伴）
		for a in menu:
			if not bool(a.get("duty", false)) and (m.world.partner_doing(spot, a) or _partner_did_here(spot, a)):
				want = str(a.id)
				break
	if want == "" and head_off(m.world.action_of(spot)):
		# 原来那几件这会儿都不在钟点上：先摆菜单上现在就能做的那件
		for a in menu:
			if not bool(a.get("_late", false)) and not bool(a.get("duty", false)) and not bool(a.get("sleep", false)):
				want = str(a.id)
				break
	var mine: Dictionary = m._dict(m._dict(m.last_world.get("actors")).get(m.my_role))
	var off := menu.filter(func(a): return quick_off(m.last_world, m.my_role, a)).map(func(a): return a.id)
	if want == "" and quick_off(m.last_world, m.my_role, m.world.action_of(spot)):
		# 顺手的那件这一段做过了、还不饿：先摆菜单上还能做的
		for a in menu:
			if not bool(a.get("_late", false)) and not bool(a.get("duty", false)) and not bool(a.get("sleep", false)) and not a.id in off:
				want = str(a.id)
				break
	var act: Dictionary = m.world.action_of(spot, want)
	_show_menu(spot, menu, act, off)
	var cost: Array = []
	var left := time_left(mine)
	var plain := not bool(act.get("sleep", false)) and not bool(act.get("duty", false)) and not bool(act.get("quick", false))
	var idle := false  # 摆着，这会儿做了也没用：灰的
	if bool(act.get("sleep", false)):
		# 一睁眼就站在床边：大按钮写着「睡觉」，头一回玩的人一按，这一天就没了。天还亮着就说清楚，按两下才睡
		cost.append("睡到明天" if m.world.slot >= SLEEP_EARLY_BEFORE else ("再按一下，今天就过完了" if _sleep_armed() else "天还亮着，今天就过完了"))
	elif bool(act.get("duty", false)):
		cost = ActionText.duty_cost(act)
	elif bool(act.get("quick", false)):
		cost.append(quick_no(m.last_world, m.my_role, act))
		idle = cost[0] != "顺手的事"
	else:
		cost = ActionText.act_cost(act, left, needs_factor(act))
	# 上课（content/skills.yaml）：学费、上到第几回摆在最前头；学到手能让关口哪条线低几分跟在后头
	var lr: Variant = act.get("_learn")
	if lr is Array:
		cost.push_front(WorldView.learn_text(lr, float(m._dict(m.last_world.get("money")).get(m.my_role, 0))))
		var gain := ActionText.learn_gain(m._dict(m._dict(m.last_world.get("goals")).get(m.my_role)), str(act.get("learns", "")), m._dict(m._dict(m._dict(m.last_world.get("skills")).get(m.my_role)).get("use")))
		if gain != "":
			cost.insert(1, gain)  # 紧跟在学费后头：按钮上那一行摆不下会截尾巴，最要紧的放前面
	if int(act.get("money", 0)) < 0:
		cost.append(Money.cost(-float(act.money)))
	if str(act.get("id", "")) == "puppet_try":
		cost = ["打开戏单 · 看还能演哪一出"]
	elif act.has("puppet"):
		cost.push_front(str(act.puppet.hint))
	if str(act.get("id", "")) == "letter":
		if _apart():
			cost.append("明天早上到 TA 手里")
		else:  # 服务器不收（world.ts：两个人在同一片）。照样写「明天到」、按了才说不行，人会一直按
			cost = ["TA 就在跟前，用不着写信"]
			idle = true
	# TA 这一段也在这儿做同一件事：现在去做就是搭伴，两个人都长得快
	if m.world.partner_doing(spot, act) or _partner_did_here(spot, act):
		cost.append("和 TA 搭伴")
	elif plain and m.world.goal_stat(act) != "":
		cost.append("冲关口")
	m.action_btn.set_meta("spot", spot.id)
	m.action_btn.set_meta("act", str(act.get("id", "")))
	m.action_btn.set_meta("first", str(m.world.head_of(spot).get("id", "")))
	if bool(act.get("_late", false)):
		cost = [ActionText.late_text(act)]
		idle = false
	var spent := plain and not mine.is_empty() and left <= 0.0
	if spent:
		cost = ["这一段的时间用完了" if float(mine.get("sp", 0)) > 0.0 else "路上把这一段花掉了"]
	if not spent and act.has("puppet") and left < float(act.minutes) and not bool(act.get("_late", false)):
		spent = true
		cost = ["时间不够，下一段再来"]
	spent = spent or idle
	if m.offline_preview:
		cost = ["回标题，开始一生后能做"]
	set_action("act", str(act.get("label", "")), ActionText.fit_parts(P.font(), cost, P.FS_CAPTION, _action_sub_room()), m.offline_preview or spent or bool(act.get("_late", false)),
		bool(act.get("sleep", false)) and m.world.slot < SLEEP_EARLY_BEFORE and not _sleep_armed())  # 天还亮着的「睡觉」灰着摆（照样能按）：一睁眼满屏最亮的一块不该是它
	# 剩的时间够做不止一回：旁边给一个「做到点」
	if plain and not act.has("puppet") and not spent and not m.offline_preview and left > float(act.get("minutes", 60)) + 5.0:
		m.fill_title.text = "做到 %s" % P.clock(float(WorldView.SLOTS[m.world.slot][1]))
		var fill_label := str(act.get("label", ""))
		m.fill_sub.text = ("一直" + fill_label) if fill_label.length() <= 5 else fill_label  # 「陪孩子写作业」再加「一直」就放不下了
		m.fill_btn.set_meta("spot", spot.id)
		m.fill_btn.set_meta("act", str(act.get("id", "")))
		m.fill_btn.set_meta("first", str(m.action_btn.get_meta("first", "")))
		m.fill_btn.visible = not bool(act.get("_late", false))


## 顺手的事底下那行小字：这一段做过了、还不饿的，服务器不收（world.ts 的 worldCanAct），照实写上，别让人一直按
static func quick_no(world: Dictionary, role: String, act: Dictionary) -> String:
	var done: Variant = world.get("quick")
	if done is Array and done.has("%s:%s" % [role, str(act.get("id", ""))]):
		return "刚做过，等下一段"
	var eats: Variant = act.get("needs")
	var needs: Variant = world.get("needs")
	if eats is Dictionary and float(eats.get("hunger", 0)) > 0.0 and needs is Dictionary and needs.get(role) is Dictionary and float(needs[role].get("hunger", 0)) > 90.0:
		return "还不饿"
	return "顺手的事"


## 是件顺手的事，这会儿按了也白按
static func quick_off(world: Dictionary, role: String, act: Dictionary) -> bool:
	return bool(act.get("quick", false)) and quick_no(world, role, act) != "顺手的事"


## 两个人是不是分在两片（一个在外地、一个在河畔里）：看各自今晚回哪张床，和服务器 post.ts 的 postApart 一样
func _apart() -> bool:
	var far := []
	for role in [m.my_role, m._other()]:
		var bed := str(m._dict(m._dict(m.last_world.get("tracks")).get(role)).get("bed", ""))
		for sp in m.content.get("map", {}).get("spots", []):
			if str(sp.get("id", "")) == bed:
				far.append(m.world.scenes.get(str(sp.get("scene", "")), {}).get("far", false) == true)
				break
	return far.size() < 2 or far[0] != far[1]  # 旧服务器不发 bed：说不准，照旧让他按


## 行动按钮底下那行小字能摆多宽（按钮宽 − 左边的留白 − 右边的圆钮）
func _action_sub_room() -> float:
	return m.ACTION_SIZE.x - 36.0 - 112.0 - 4.0


## 这一段我还剩多少分钟（服务器 worldTimeLeft：一段的长度 × slotUse，扣掉路上的和一件一件做掉的）
func time_left(me: Dictionary) -> float:
	if me.is_empty():
		return 0.0
	var use := float(m._dict(m._dict(m.content.get("rules")).get("daily")).get("slotUse", 1.0))
	return m.slot_left(me, m.world.slot, use) - float(me.get("sp", 0))


## 一回累多少：一段做满 K 回，需求按 1 + (K − 1) × needsUse 回算，摊到每一回上（同 world.ts 的 worldNeedsFactor）
func needs_factor(act: Dictionary) -> float:
	var daily: Dictionary = m._dict(m._dict(m.content.get("rules")).get("daily"))
	var u := float(daily.get("needsUse", 1.0))
	var span := float(int(WorldView.SLOTS[m.world.slot][1]) - int(WorldView.SLOTS[m.world.slot][0])) * float(daily.get("slotUse", 1.0))
	var mins := float(act.get("minutes", 60))
	if span <= 0.0 or mins <= 0.0:
		return 1.0
	return minf(1.0, u + (1.0 - u) * mins / span)


## TA 这一段刚在这个点一回一回地做过这件事（WORLD 的 did），我现在过去时间多半对得上
func _partner_did_here(spot: Dictionary, act: Dictionary) -> bool:
	var other: Dictionary = m._dict(m._dict(m.last_world.get("actors")).get(m._other()))
	var did: Dictionary = m._dict(other.get("did"))
	if did.is_empty() or str(did.get("a", "")) != str(act.get("id", "")) or float(other.get("sp", 0)) <= 0.0:
		return false
	return Vector2(float(other.get("x", 0)), float(other.get("y", 0))).distance_to(Vector2(float(spot.at[0]), float(spot.at[1]))) < 120.0


## 「就这么过」贴在最左边：中间有「做到点」就让开。旁边没有事做、大按钮没出来的时候，它自己靠到右下角去
func place_slot_btn() -> void:
	var right: float = m.action_btn.offset_right
	if m.fill_btn.visible:
		right = m.fill_btn.offset_left - m.DOCK_GAP
	elif m.action_btn.visible:
		right = m.action_btn.offset_left - m.DOCK_GAP
	if m.slot_btn.offset_right != right:
		# 走过一个点位，大按钮冒出来，它往左让：滑过去，别跳
		if m.slot_btn.visible and absf(m.slot_btn.offset_right - right) > 2.0:
			right = lerpf(m.slot_btn.offset_right, right, minf(1.0, m.get_process_delta_time() * 16.0))
		m.slot_btn.offset_right = right
		m.slot_btn.offset_left = right - m.SLOT_SIZE.x
		m.slot_btn.offset_bottom = m.action_btn.offset_bottom
		m.slot_btn.offset_top = m.action_btn.offset_top
		m._place_banner()


## 菜单只在服务器认得 ACT 的 action 时摆（协议 8）；网页单机版跑的是同一份规则
func _menu_ok() -> bool:
	return m.menu_always or (m.net != null and m.net.server_has_menu())


## 按钮上记着的那件事：是菜单头一件就不带（和旧服务器一样），点了别的才带上
func _menu_act(b: Button) -> String:
	if not _menu_ok() or not b.has_meta("act"):
		return ""
	var id := str(b.get_meta("act"))
	return "" if id == str(b.get_meta("first", "")) else id


## 头一件这会儿做不了（没有，或者不在钟点上）。没写 _late 就是现在能做：
## 原来拿 true 兜底，头一件是「出摊」的人站在早点铺跟前，大按钮写的是「买套煎饼果子」，班上不成
static func head_off(head: Dictionary) -> bool:
	return head.is_empty() or bool(head.get("_late", false))


## 牌子上摆哪几件。睡觉、上学不摆（大按钮自己写着）；上班那天能挑怎么上的（duty 带着另外两种过法），
## 照常和那两种排在最前头，不在钟点上的让开，免得一排摆不下。
## 上学上班还没到点：只留一张灰的，写着几点开始，这会儿先做别的
static func menu_picks(menu: Array) -> Array:
	var ways := menu.any(func(a): return bool(a.get("duty", false)) and bool(a.get("menu", false)) and not bool(a.get("_late", false)))
	var picks: Array = []
	for a in menu:
		if bool(a.get("duty", false)) and bool(a.get("_late", false)):
			if not bool(a.get("menu", false)):
				picks.append(a)
			continue
		if bool(a.get("sleep", false)) or (bool(a.get("duty", false)) and not ways) or (ways and bool(a.get("_late", false))):
			continue
		picks.append(a)
	return picks.slice(0, MENU_WITH_WAYS) if ways else picks


## 一排小牌子：这个点位能做的几件事。只有一件就不摆；摆着的和上一帧一样就不重摆
## off：摆着也做不了的顺手事（id），和不在钟点上的一样灰着
func _show_menu(spot: Dictionary, menu: Array, act: Dictionary, off: Array) -> void:
	var picks := menu_picks(menu)
	if picks.size() < 2:
		m.menu_box.visible = false
		return
	var sig := "%s|%s" % [str(spot.id), str(act.get("id", ""))]
	for a in picks:
		sig += "|%s%s%s" % [str(a.id), "~" if bool(a.get("_late", false)) or a.id in off else "", WorldView.learn_chip(a._learn) if a.get("_learn") is Array else ""]
	m.menu_box.visible = true
	if sig == _menu_sig:
		return
	_menu_sig = sig
	for ch in m.menu_box.get_children():
		ch.queue_free()
	for a in picks:
		# 上课的牌子后面跟着上到第几回（没报名的跟着学费）
		var tail := WorldView.learn_chip(a._learn) if a.get("_learn") is Array else (" " + P.clock(float(a._from)) if a.has("_from") else "")
		var b := ActionText.menu_chip(str(a.label) + tail, str(a.id) == str(act.get("id", "")), bool(a.get("_late", false)) or a.id in off)
		var sid := str(spot.id)
		var aid := str(a.id)
		b.pressed.connect(func():
			_menu_pick[sid] = aid
			_menu_sig = ""
		)
		m.menu_box.add_child(b)


func on_fill_pressed() -> void:
	if m.net != null and not m.offline_preview and m.fill_btn.has_meta("spot"):
		m.net.act(str(m.fill_btn.get_meta("spot")), false, _menu_act(m.fill_btn))


## 照着心思过（ui/focus_ui.gd）：人自己在走、在做，底下只留一颗小一号的「我来」。白纸，随时能按，不催
func show_auto(sub: String) -> void:
	m.fill_btn.visible = false
	m.menu_box.visible = false
	m.slot_btn.visible = false
	set_action("mine", "我来", sub, false)


## TA 定了没有，「就这么过」底下怎么说。没什么好说的是空的
func pass_note() -> String:
	# 一个人过：对门是电脑，日子停着等你（菜单上也这么写），不催
	var alone: bool = m.solo_line or (m.net != null and m.net.is_local())
	# 对门走了：服务器把空着的那一头算作定了（worldReady），这里不能跟着写「TA 定了」
	var gone: bool = m.partner_gone(m._dict(m.last_world.get("actors")), m.my_role, m._other())
	var due: String = "" if alone or gone else m.waits.slot_mine_text()
	if due != "" or gone or not ready_of(m._other()):
		return due
	return ("" if m.world.free_walk else "TA 定了，不急") if alone else "TA 定了，在等你"


## 「就这么过」：这一段不做正经事。TA 已经定了的话写一句，别让人干等。
## 在城里不摆：左下角那颗「接着过」管着（pursuit/free_ui.gd），两颗名字不一样的按钮分不清
func set_slot_btn() -> void:
	if m.world.free_walk or m.offline_preview or m.world.me() == null or not m.world.me().visible:
		m.slot_btn.visible = false
		return
	m.slot_glyph.kind = "play" if m.focus.lent() else "pause"
	m.slot_glyph.queue_redraw()
	if m.focus.lent():  # 定了心思，这一段是自己要回来的：交回去，人接着照着过
		m.slot_title.text = "接着照过"
		m.slot_sub.text = "交给它去过"
		m.slot_btn.visible = true
		return
	m.slot_title.text = "就这么过"
	var note := pass_note()
	m.slot_sub.text = note if note != "" else "这一段歇着"
	m.slot_btn.visible = true


func on_action_pressed() -> void:
	if m.offline_preview and str(m.action_btn.get_meta("mode", "")) == "exit":
		m.world.walk_through(str(m.action_btn.get_meta("exit")))  # 不联网也能楼上楼下、街上河边逛
		return
	if m.net == null or m.offline_preview:
		return
	match str(m.action_btn.get_meta("mode", "")):
		"act":
			if m.action_btn.has_meta("spot"):
				var sp := str(m.action_btn.get_meta("spot"))
				if sp == PuppetBill.SPOT and str(m.action_btn.get_meta("act", "")) == "puppet_try" and _menu_ok():
					m._open_modal(m.MODAL_WIDE)
					var bill := PuppetBill.new()
					bill.name = "PuppetBill"
					m.modal_body.add_child(bill)
					bill.refresh(m, m._puppet_recent)
					return
				if _sleep_early(sp) and not _sleep_armed():
					_sleep_armed_at = Time.get_ticks_msec()
					m._toast("还早呢。真要睡，再按一下")
					return
				_sleep_armed_at = -1
				var act := _menu_act(m.action_btn)
				if _is_bed(sp) and m.knocks.before_sleep(func(): m.net.act(sp, true, act)):
					return
				m.net.act(sp, true, act)  # 正经事做一回；睡觉、上学、顺手的事服务器照旧
		"mine":
			m.focus.take()
		"cancel":
			m.net.cancel_slot()
		"exit":
			if m.action_btn.has_meta("exit"):
				m.world.begin_exit()
				m.net.exit(str(m.action_btn.get_meta("exit")))


## 这个点位现在是不是「天还亮着就去睡」
func _sleep_early(spot_id: String) -> bool:
	return m.world != null and m.world.slot < SLEEP_EARLY_BEFORE and _is_bed(spot_id)


func _is_bed(spot_id: String) -> bool:
	if m.world == null:
		return false
	for sp in m.world.map.spots:
		if str(sp.id) == spot_id:
			return bool(m.world.action_of(sp).get("sleep", false))
	return false


## 按过一下「睡觉」，四秒内再按就真睡
func _sleep_armed() -> bool:
	return _sleep_armed_at >= 0 and Time.get_ticks_msec() - _sleep_armed_at < 4000


func on_slot_pressed() -> void:
	if m.net == null or m.offline_preview:
		return
	if m.focus.lent():
		m.focus.give_back()
	elif m.world != null and m.world.slot == 4 and m.knocks.before_sleep(m.net.pass_slot):
		return
	else:
		m.net.pass_slot()
