extends VBoxContainer
## 戏单只读服务器开给两人的菜单。搭档把另一道工序做完时，就在手里这张纸上换戏、落款。
const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const ActionText := preload("res://scripts/ui/action_text.gd")
const SPOT := "roof_stage"
var _signature := ""


static func note(age: int, open: Array, alone: bool) -> String:
	if age < 18:
		if open.has("puppet_cut") and open.has("puppet_voice"):
			return "剪纸驴、练唱腔，一人一样，隔几天也算。自己全包也行。十八岁前，傍晚来开锣。"
		if open.has("puppet_voice"):
			return "纸驴剪好了，就差一副好嗓子。谁来练都成。十八岁前，傍晚来开锣。"
		if open.has("puppet_cut"):
			return "唱腔练熟了，就差一头纸驴。谁来剪都成。十八岁前，傍晚来开锣。"
		if open.has("puppet_show"):
			return "纸驴、唱腔都齐了。十八岁前，傍晚亲自唱一场，往后才好接戏。"
		return "你唱过头一场了。十八岁以后，再来挑是接堂会，还是留下教孩子。"
	if age < 60:
		if open.has("puppet_paid"):
			return "堂会跟带徒弟抢一个晚上。各人只能挑一样，一挑就是几十年。"
		if open.has("puppet_gig") or open.has("puppet_teach"):
			return "六十岁以后再上楼来。那张床单还在，头一场的戏还记得吗？"
		if open.has("puppet_finish"):
			return "小时候的戏没演成。六十岁以后，还有机会把这一场补上。"
		if open.has("puppet_return"):
			return "小时候 TA 唱过这出戏。等到六十岁，你也能来唱一回。"
	elif open.has("puppet_return"):
		return "轮到你一个人唱了。布后头那把椅子，还是搁在原处。" if alone else "想再搭一回台，得赶在同一段里演，两个钟得对得上。错过了就再约。"
	elif open.has("puppet_finish"):
		return "收拾旧箱子，翻出小时候没排完的戏。台下的小板凳已经摆好了。"
	elif not (open.has("puppet_cut") and open.has("puppet_voice")):
		return "戏唱完了。还有人往台上递汽水瓶盖。"
	return "拿一张床单当幕，伸两只手进去，影子就是戏。"


func refresh(main: Node, recent: Array) -> void:
	var w: Node = main.world
	var spot: Dictionary = w.nearest_spot()
	if str(spot.get("id", "")) != SPOT:
		main._close_modal()
		return
	var me: String = main.my_role
	var mine: Array = w.unlocks.get(me, [])
	var theirs: Array = w.unlocks.get(main._other(), [])
	var left: float = main.dock.time_left(main.last_world.get("actors", {}).get(me, {}))
	var alone: bool = main.last_world.get("actors", {}).get(main._other()) == null
	var sig := str([w.age, w.slot, mine, theirs, alone, left, recent])
	if sig == _signature:
		return
	_signature = sig
	main._clear(self)
	add_theme_constant_override("separation", P.SP_M)
	var cols: Array = main._columns(self, 1.0, 1.1, 64)
	var left_col: VBoxContainer = cols[0]
	var right_col: VBoxContainer = cols[1]
	left_col.add_theme_constant_override("separation", P.SP_S)
	right_col.add_theme_constant_override("separation", P.SP_S)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", P.SP_M)
	left_col.add_child(head)
	Kit.chip(head, "河畔里 · 楼顶", P.MEI)
	Kit.label(head, "凭瓶盖入场", P.FS_LABEL, P.INK_MID).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.label(left_col, "小毛驴倒着走", P.FS_HERO, P.OVERLAP)
	Kit.rule(left_col)
	Kit.label(left_col, note(w.age, mine, alone), P.FS_BODY, P.INK)
	for role in ["qing", "mei"]:
		var ids: Array = w.unlocks.get(role, [])
		var part := "还没上台"
		if ids.has("puppet_gig"):
			part = "跑堂会"
		elif ids.has("puppet_teach"):
			part = "带徒弟"
		elif ids.has("puppet_paid"):
			part = "唱过头一场"
		elif w.age < 18 and ids.has("puppet_show"):
			part = "等着开锣"
		elif ids.has("puppet_finish"):
			part = "戏没排完"
		elif w.age >= 60 and not ids.has("puppet_return") and not (ids.has("puppet_cut") and ids.has("puppet_voice")):
			part = "唱过了"
		elif ids.has("puppet_show"):
			part = "没赶上头一场"
		if main.last_world.get("actors", {}).get(role) == null:
			part = "留着座儿"
		Kit.label(left_col, "%s　·　%s" % [str(main.names.get(role, role)), part], P.FS_LABEL, P.role_color(role))

	Kit.label(right_col, "这会儿能做的", P.FS_H, P.INK)
	for a in w.actions_of(spot):
		var aid := str(a.id)
		var trial := aid == "puppet_try"
		var title := "伸手比只兔子" if trial else str(a.label)
		var desc := "顺手的事" if trial else " · ".join(ActionText.act_cost(a, left, main.dock.needs_factor(a)))
		var blocked := bool(a.get("_late", false))
		if blocked:
			desc = ActionText.late_text(a)
		elif a.has("puppet") and left < float(a.minutes):
			desc = "余下的时间不够，下一段再来"
			blocked = true
		elif a.has("puppet"):
			desc += " · " + str(a.puppet.hint)
		var b := Kit.button(right_col, title + "\n" + desc, _choose.bind(main, aid))
		Kit.make_option(b)
		b.add_theme_font_size_override("font_size", P.FS_LABEL)
		b.disabled = blocked
	if not recent.is_empty():
		Kit.rule(self, P.HAIR)
		for entry in recent:
			var r := str(entry.puppet.role)
			var who := str(entry.puppet.get("memory", main.names.get(r, "")))
			Kit.label(self, "%d 岁 · %s　%s" % [int(entry.age), who, str(entry.text)], P.FS_LABEL, P.OVERLAP)
	main._quiet(self, "收起戏单", main._close_modal)


func _choose(main: Node, aid: String) -> void:
	if main.net == null or not main.modal.visible:
		return
	main._close_modal()
	main.net.act(SPOT, true, aid)
