extends RefCounted
## 投胎页：两张出生证（我的在左、对门的在右）、同一年生的年代、头一道关够不够得着、重新投胎和「就这样，出生吧」。
## 抽什么是服务器定的（server/src/sim.ts 的 lifeRoll），这里只画；老物件那几块归 legacy_ui.gd，年代那句归 era.gd。
## 部件用 main.gd 的 _label / _button / _columns……，所以拿着 main（m）。照 legacy_ui.gd 的老办法：RollPage.new(self)。
##
## main.gd 在这几处调进来：
##   net.roll_state        → on_roll_state（只是换了老物件就原地改，不整页重画）
##   _on_snapshot          → show（快照说现在在投胎）

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const GoalRow := preload("res://scripts/ui/goal_row.gd")
const Era := preload("res://scripts/ui/era.gd")

var m: Node  ## main.gd
var _roll_sig := ""             ## 投胎页上我这张出生证上回画成什么样：只有它变了才把页脚滚进来


func _init(main: Node) -> void:
	m = main


func on_roll_state(data: Dictionary) -> void:
	# 只是谁换了手里的老物件：原地改那几行，不整页重画（不然页面会跳回顶上，出生证也会再落一回）
	var same: bool = m._page_id == "roll" and m.legacy.same_cards(m.life.get("rolls"), data.rolls)
	m.life.rolls = data.rolls
	if data.get("cohort") is Dictionary:
		same = same and Era.cohort_lines(data.cohort) == Era.cohort_lines(m.life.get("cohort"))
		m.life.cohort = data.cohort
	if str(m.life.get("phase", "")) != "roll":
		return
	if same:
		m.legacy.refresh_roll()
	else:
		show_roll()


func show_roll() -> void:
	# TA 重抽、TA 定下来也会整页重画：那时候别把正在看上面出生证的人拽到底，滚回原处
	var keep := -1
	if m._page_id == "roll" and m.body != null:
		var was: ScrollContainer = m._scroll_of(m.body)
		if was != null:
			keep = was.scroll_vertical
	m._show_screen("roll")
	var mine: Dictionary = m.life.rolls[m.my_role]
	var theirs: Dictionary = m.life.rolls[m._other()]
	# 对门：我的出生证在左，TA 的在右
	var cols: Array = m._columns(m.body, 1.25, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	m.legacy.roll_head(left)
	_cohort_head(left)
	var card := _roll_card(left, m.my_role, mine, true)
	_drop_in(card)  # 每抽一次，新卡片"啪"地落下来
	m._label(right, "对门是", 40, P.INK_SOFT)
	_roll_card(right, m._other(), theirs, false)
	m.legacy.their_offer(right)
	m._label(right, "TA 已经定下来了" if bool(theirs.confirmed) else "TA 还在犹豫", 30, P.INK_SOFT)
	m._status(right)
	_gate_preview(right, mine, theirs)
	# 第二世起，我面前摆着的老物件在两栏下面通栏排开，定下来的按钮跟到它下面；头一世按钮就在出生证下面
	m.legacy.my_offer(m.body)
	var foot: Container = left
	if m.legacy.has_offer():
		foot = m._columns(m.body, 1.25, 1.0)[0]  # 和出生证一样宽，对齐在我这一边
	var last: Control
	if bool(mine.confirmed):
		last = m._label(foot, "就这样了。等 TA 也定下来……", 36, P.INK_SOFT)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 30)
		foot.add_child(row)
		var b: Button = m._button(row, "重新投胎 · 剩 %d 次" % int(mine.rerollsLeft), func(): m.net.reroll())
		b.disabled = int(mine.rerollsLeft) <= 0
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		m._primary(row, "就这样，出生吧", func(): m.net.confirm_roll())
		last = row
	# 横屏界面高 1080（几乎所有手机），这页装不下：「就这样，出生吧」掉在折叠线下面，
	# 每重抽一次、点完出生整页重画又滚回顶上。我这张变了（头一回画、我重抽、我定下来）就把最底下这一行滚进来
	var sig := var_to_str(mine)
	if keep < 0 or sig != _roll_sig:
		_roll_sig = sig
		m._scroll_into_view(last)
	else:
		m._scroll_back(m.body, keep)
	# 这台手机上头一回投胎：先翻几张墨卡说说这辈子怎么过（ui/guide.gd 的 INTRO；看过就不再放，菜单里「怎么玩」能再看）
	if int(m.life.get("life", 1)) <= 1 and not bool(mine.confirmed):
		m.guide.intro()


## 这一世两个人生在哪个年代（服务器 life.cohort）：同一年生，一个名字、一句小字。老服务器不发就不写
func _cohort_head(parent: Container) -> void:
	var lines := Era.cohort_lines(m.life.get("cohort"))
	if lines.is_empty():
		return
	var row := HBoxContainer.new()
	row.name = "Cohort"
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)
	Kit.chip(row, "同一年生", P.OVERLAP, 28)
	var nl: Label = m._label(row, str(lines[0]), 44, P.INK)
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lines.size() > 1:
		m._label(parent, str(lines[1]), 28, P.INK_SOFT)


## 投胎页右下：这一把抽出来的本事，头一道关（六岁上小学）上够不够得着。抽卡的好坏一眼就有了着落，
## 落地以后 HUD 上那条纸带接着说的就是这几条线。实心点是我，空心点是 TA
func _gate_preview(parent: Container, mine: Dictionary, theirs: Dictionary) -> void:
	var gate: Dictionary = {}
	for id in m.events_by_id:
		var ev: Dictionary = m.events_by_id[id]
		if str(ev.get("kind", "")) != "milestone" or ev.get("age") == null:
			continue
		var lined := false
		for o in ev.get("options", []):
			if o is Dictionary and o.get("min") != null and not o.has("requires"):
				lined = true
		if lined and (gate.is_empty() or int(ev.age) < int(gate.age)):
			gate = ev
	if gate.is_empty():
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	parent.add_child(head)
	Kit.chip(head, "头一道关", P.INK, 26)
	var t: Label = m._label(head, "%d 岁 · %s" % [int(gate.age), str(gate.get("title", ""))], 30)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mine_c := P.role_color(m.my_role)
	var their_c := P.role_color(m._other())
	for o in gate.get("options", []):
		if not o is Dictionary or o.get("min") == null or o.has("requires"):
			continue
		var w: Dictionary = o.score if o.get("score") is Dictionary else m._dict(gate.get("score"))
		var keys: Array = []
		for k in w:
			if not k in ["body", "mind", "charm", "luck"]:
				keys = []
				break
			keys.append(P.STAT_NAME[k])
		if keys.is_empty():
			continue
		var need := int(floor(float(o.min) * 10.0 + 0.001))
		var have := _roll_points(mine, w)
		var short_text := str(o.get("text", "")).split("，")[0]
		var line := {"id": str(o.id), "text": short_text, "by": "和".join(keys), "unit": "分", "have": have, "need": need, "ok": have >= need}
		parent.add_child(GoalRow.new(line, float(_roll_points(theirs, w)), mine_c, their_c, true))


## 投胎时的四项（0~10 的整数）按关口的权重折成百分制
func _roll_points(r: Dictionary, w: Dictionary) -> int:
	var st: Dictionary = m._dict(r.get("stats"))
	var total := 0.0
	for k in w:
		total += float(w[k]) * float(st.get(k, 0))
	return int(floor(total * 10.0 + 0.001))


## 卡片从上面一点落到它本来的位置。等容器排好版再动：位置是相对它自己该在的地方算的，
## 不然会把卡片挪到页面最顶上，盖住页头
func _drop_in(card: Control) -> void:
	card.modulate.a = 0.0
	await m.get_tree().process_frame
	if not is_instance_valid(card) or not card.is_inside_tree():
		return
	var y0 := card.position.y
	var box := card.get_parent() as Container
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.2)
	tw.tween_method(func(v: float): card.position.y = y0 + v, -28.0, 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func(): box.queue_sort())  # 落的时候版面要是又变了，最后按容器的摆


## 一张"出生证"：色条上是名字和人家，下面是家境、天赋（盖的章）、四项属性
func _roll_card(parent: Container, role: String, r: Dictionary, full: bool) -> Control:
	var fam: Dictionary = m.families.get(r.familyId, {})
	var tal: Dictionary = m.talents.get(r.talentId, {})
	var color := P.role_color(role)
	var card := Kit.card(color, 44.0 if full else 34.0, true, 12.0 if full else 9.0)
	parent.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22 if full else 14)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	col.add_child(head)
	Kit.chip(head, str(m.names.get(role, P.ROLE_NAME[role])), color, 40 if full else 30)
	var fam_label: Label = m._label(head, str(fam.get("name", r.familyId)), 50 if full else 36)
	fam_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m._label(col, "%s · 零花钱 %d 块" % [P.WEALTH_NAME[int(fam.get("wealth", 1))], int(fam.get("money", 0))], 30, P.INK_SOFT)
	m.legacy.house_line(col, r)
	if full:
		m._label(col, str(fam.get("desc", "")), 36)
		Kit.rule(col, Color(P.INK, 0.25))
	# 天赋：一枚梅红的章
	var stamp := HBoxContainer.new()
	stamp.add_theme_constant_override("separation", 20)
	col.add_child(stamp)
	var seal := Label.new()
	seal.text = str(tal.get("name", r.talentId))
	seal.add_theme_font_size_override("font_size", 34 if full else 28)
	seal.add_theme_color_override("font_color", P.MEI)
	var seal_box := StyleBoxFlat.new()
	seal_box.bg_color = Color(P.MEI, 0.08)
	seal_box.border_color = P.MEI
	seal_box.set_border_width_all(3)
	seal_box.set_corner_radius_all(4)
	seal_box.content_margin_left = 16
	seal_box.content_margin_right = 16
	seal_box.content_margin_top = 6
	seal_box.content_margin_bottom = 8
	seal.add_theme_stylebox_override("normal", seal_box)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.rotation = -0.035
	stamp.add_child(seal)
	if full:
		var tal_desc: Label = m._label(stamp, str(tal.get("desc", "")), 30, P.INK_SOFT)
		tal_desc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(Kit.StatDots.new(r.stats, color, not full))
	return card
