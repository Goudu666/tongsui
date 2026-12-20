extends RefCounted
## 拉钩（服务器 server/src/promise.ts，设计说明见 docs/PROMISE.md）在界面上的几样东西：
##   挑钩的那张卡、拉上了 / 兑上了 / 没兑上的那张卡（长卷里 kind "promise" 的条目）、
##   纸带底下那张小签上的字、点开纸带看见的「拉过的钩」、那枚两色叠印的「钩」印。
## 都是不带状态的函数：promise_ui.gd、main.gd、life_scroll.gd 往自己的地方摆。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const NUM := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
const ROW_H := 132.0
const SEAL := 56.0  ## 卡片上那枚印的边长


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _list(v: Variant) -> Array:
	return v if v is Array else []


## 岁数写成汉字：8 → 八，18 → 十八，24 → 二十四，30 → 三十（一百以内）
static func age_text(age: int) -> String:
	if age < 0 or age > 99:
		return str(age)
	if age < 10:
		return NUM[age]
	var tens := age / 10
	var ones := age % 10
	return ("" if tens == 1 else NUM[tens]) + "十" + ("" if ones == 0 else NUM[ones])


## 什么时候看：「三十岁以前」（哪天够上哪天算）/「三十岁那年」（就看那天）
static func due_text(due: int, by: bool) -> String:
	return age_text(due) + ("岁以前" if by else "岁那年")


## WORLD 里这会儿摆着的钩（没有是空的）
static func offer_of(world: Dictionary) -> Dictionary:
	return _dict(_dict(world.get("promise")).get("offer"))


## WORLD 里拉上了还没到岁数的钩
static func open_of(world: Dictionary) -> Array:
	return _list(_dict(world.get("promise")).get("open"))


## 这个人伸的是哪一个（没伸是空串）
static func pick_of(offer: Dictionary, role: String) -> String:
	var v: Variant = _dict(offer.get("pick")).get(role)
	return str(v) if v is String else ""


static func title_of(offer: Dictionary, id: String) -> String:
	for it in _list(offer.get("list")):
		if it is Dictionary and str(it.get("id", "")) == id:
			return str(it.get("title", ""))
	return ""


## 纸带底下那张小签上的字
static func tag_text(offer: Dictionary, me: String, other: String, their_name: String) -> String:
	var mine := pick_of(offer, me)
	var theirs := pick_of(offer, other)
	if theirs != "" and theirs != mine:
		return "%s伸了手" % their_name
	if mine != "":
		return "等%s接" % their_name
	return "拉个钩"


## 还摆几个日子
static func left_text(left: int) -> String:
	return "就今天了" if left <= 1 else "还摆 %d 个日子" % left


## 挑钩那张卡最底下的一句：现在到哪一步了
static func state_text(offer: Dictionary, me: String, other: String, their_name: String) -> String:
	var mine := pick_of(offer, me)
	var theirs := pick_of(offer, other)
	if mine == "" and theirs == "":
		return "谁先伸手都行。不拉也不要紧。"
	if theirs == "":
		return "你伸了手。等%s接。" % their_name
	if mine == "":
		return "%s伸了手：%s。伸同一个，就拉上了。" % [their_name, title_of(offer, theirs)]
	return "两个人伸的不是一个。谁改成对方那个，就拉上了。"


## 对门刚伸了手的那句提示
static func asked_text(offer: Dictionary, other: String, their_name: String) -> String:
	return "%s伸出了小拇指：%s" % [their_name, title_of(offer, pick_of(offer, other))]


static func info(e: Dictionary) -> Dictionary:
	return _dict(e.get("promise"))


## 长卷条目的状态：made 拉上了 / kept 兑上了 / missed 没兑上
static func state(e: Dictionary) -> String:
	return str(info(e).get("state", ""))


## 那张卡的第二行
static func head_text(e: Dictionary) -> String:
	var i := info(e)
	var title := str(i.get("title", ""))
	match str(i.get("state", "")):
		"kept":
			return "兑上了：%s" % title
		"missed":
			return "没兑上：%s" % title
	return "拉了钩：%s" % title


## 那张卡最底下的小字：什么时候拉的、什么时候看
static func foot_text(e: Dictionary) -> String:
	var i := info(e)
	match str(i.get("state", "")):
		"kept", "missed":
			return "%s岁那年拉的钩。" % age_text(int(i.get("made", 0)))
	var due := age_text(int(i.get("due", 0)))
	# 「以前」的钩哪天兑上哪天算，「那年」的钩到了岁数才见分晓
	var when := ("%s岁以前兑上就算数。" if bool(i.get("by", false)) else "到%s岁那年见分晓。") % due
	return when + "兑没兑上，长卷上都记一笔。"


## 对门那头也看得见的一行提示（卡片排不上的时候用）
static func toast_text(e: Dictionary) -> String:
	return head_text(e)


## 那枚印。kept：青、梅两块错开一点，叠出深色的一块，里头一个纸色的「钩」（两色叠印）；
## made：还开着，只有深色的框和字；missed：灰的虚线空框。s 是边长，画在 center 周围
static func draw_seal(c: CanvasItem, center: Vector2, s: float, state_id: String, alpha := 1.0) -> void:
	var r := Rect2(center - Vector2(s, s) / 2.0, Vector2(s, s))
	var fs := int(s * 0.62)
	var f := P.font()
	var w := f.get_string_size("钩", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(center.x - w / 2.0, center.y + fs * 0.36)
	match state_id:
		"kept":
			var d := maxf(2.0, s * 0.07)
			c.draw_rect(Rect2(r.position - Vector2(d, d), r.size), Color(P.QING, 0.9 * alpha))
			c.draw_rect(Rect2(r.position + Vector2(d, d), r.size), Color(P.MEI, 0.9 * alpha))
			c.draw_rect(Rect2(r.position + Vector2(d, d), r.size - Vector2(2.0 * d, 2.0 * d)).grow(d), Color(P.OVERLAP, alpha))
			c.draw_string(f, at, "钩", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.PAPER_HI, alpha))
		"missed":
			var col := Color(P.INK_SOFT, 0.85 * alpha)
			var dash := maxf(4.0, s * 0.16)
			for edge in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
				c.draw_dashed_line(edge[0], edge[1], col, maxf(1.5, s * 0.05), dash)
		_:
			c.draw_rect(r, Color(P.OVERLAP, alpha), false, maxf(2.0, s * 0.07))
			c.draw_string(f, at, "钩", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.OVERLAP, alpha))


## 卡片上摆一枚印（占 SEAL 见方的一块）
static func seal(parent: Node, state_id: String) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(SEAL + 12.0, SEAL + 12.0)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.draw.connect(func(): draw_seal(box, box.size / 2.0, SEAL, state_id))
	parent.add_child(box)
	return box


## 拉上了 / 兑上了 / 没兑上的那张卡
static func build(parent: Container, e: Dictionary) -> void:
	var st := state(e)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	parent.add_child(head)
	Kit.chip(head, "拉钩", P.OVERLAP)
	var when := Kit.label(head, str(e.get("label", "")), 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	parent.add_child(row)
	seal(row, st)
	var title := Kit.label(row, head_text(e), P.FS_BODY, P.INK_MID)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.rule(parent, Color(P.INK, 0.25))
	Kit.label(parent, ("「%s」" if st == "made" else "%s") % str(e.get("text", "")), 44, P.INK)
	Kit.label(parent, foot_text(e), P.FS_LABEL, P.INK_MID)


## 挑钩的那张卡。on_pick(id)：点了哪一个（空串是把手收回去）；on_close：先不拉
static func build_offer(parent: Container, offer: Dictionary, me: String, other: String, their_name: String, on_pick: Callable, on_close: Callable) -> void:
	var mine := pick_of(offer, me)
	var theirs := pick_of(offer, other)
	var my_c := P.role_color(me)
	var their_c := P.role_color(other)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	parent.add_child(head)
	Kit.chip(head, "拉钩", P.OVERLAP)
	var when := Kit.label(head, left_text(int(offer.get("left", 1))), 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.label(parent, "跟%s拉个钩" % their_name, P.FS_TITLE, P.INK)
	Kit.label(parent, "两个人伸同一个才算拉上。到了岁数，兑没兑上都记进长卷。", P.FS_LABEL, P.INK_MID)
	for it in _list(offer.get("list")):
		if not it is Dictionary:
			continue
		var id := str(it.get("id", ""))
		var b := Kit.button(parent, "", on_pick.bind("" if id == mine else id))
		Kit.make_option(b)
		b.custom_minimum_size.y = ROW_H
		b.accessibility_name = str(it.get("title", ""))
		var line := HBoxContainer.new()
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left = 32
		line.offset_right = -28
		line.add_theme_constant_override("separation", 20)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(line)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 2)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(words)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 18)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(top)
		var t := Kit.label(top, str(it.get("title", "")), P.FS_H - 2, P.INK)
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		var say := Kit.label(top, "「%s」" % str(it.get("text", "")), P.FS_LABEL, P.INK_MID)
		say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		say.autowrap_mode = TextServer.AUTOWRAP_OFF
		say.clip_text = true
		var how := Kit.label(words, str(it.get("how", "")), P.FS_CAPTION, P.INK_SOFT)
		how.autowrap_mode = TextServer.AUTOWRAP_OFF
		how.clip_text = true
		for l in [t, say, how]:
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 谁伸了这一个：右头一人一枚小签
		var marks := VBoxContainer.new()
		marks.alignment = BoxContainer.ALIGNMENT_CENTER
		marks.add_theme_constant_override("separation", 6)
		marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(marks)
		if id == mine:
			Kit.chip(marks, "你伸了手", my_c, P.FS_CAPTION).size_flags_horizontal = Control.SIZE_SHRINK_END
		if id == theirs:
			Kit.chip(marks, "%s伸了手" % their_name, their_c, P.FS_CAPTION).size_flags_horizontal = Control.SIZE_SHRINK_END
	Kit.label(parent, state_text(offer, me, other, their_name), P.FS_LABEL, P.OVERLAP)
	var close := Kit.button(parent, "先这样" if mine != "" else "先不拉", on_close)
	Kit.make_quiet(close)


## 点开纸带：拉上了还没到岁数的钩，一个一行。没有就什么都不摆
static func build_open(parent: Container, open: Array) -> void:
	if open.is_empty():
		return
	Kit.rule(parent)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	parent.add_child(head)
	Kit.chip(head, "拉过的钩", P.OVERLAP)
	for it in open:
		if not it is Dictionary:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		parent.add_child(row)
		var t := Kit.label(row, str(it.get("title", "")), P.FS_BODY, P.INK)
		t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		t.autowrap_mode = TextServer.AUTOWRAP_OFF  # 名字不折行：会折行的字在横排里收到最窄，一个字一行
		var how := Kit.label(row, str(it.get("how", "")), 26, P.INK_SOFT)
		how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		how.size_flags_vertical = Control.SIZE_SHRINK_CENTER
