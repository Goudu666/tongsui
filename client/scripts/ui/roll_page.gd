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
const BirthPage := preload("res://scripts/ui/birth_page.gd")
const HomeStrip := preload("res://scripts/ui/home_strip.gd")
const Era := preload("res://scripts/ui/era.gd")

var m: Node  ## main.gd
var birth: BirthPage            ## 正盖着的「落在哪家」那一屏；没有是 null
var _born := ""                 ## 上回放的是哪一世、哪两家：一世只放一回
var _roll_sig := ""             ## 投胎页上我这张出生证上回画成什么样：只有它变了才把页脚滚进来


func _init(main: Node) -> void:
	m = main


func on_roll_state(data: Dictionary) -> void:
	# 家境只跟快照来（一落地就定死，重抽不动它）；这一包里没带就接着用快照里那份，不然一重抽户口簿就没了
	var had: Variant = m.life.get("rolls")
	for r in data.rolls:
		if had is Dictionary and had.get(r) is Dictionary and had[r].has("home") and not data.rolls[r].has("home"):
			data.rolls[r]["home"] = had[r].home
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
	m.stage_page("roll", "", "split", "", [], m.PAGE_WIDTH)
	m.body.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.body.add_theme_constant_override("separation", 12)  # 1080 高的屏上从年代到「出生吧」正好一屏，头尾都不切
	var mine: Dictionary = m.life.rolls[m.my_role]
	var theirs: Dictionary = m.life.rolls[m._other()]
	# 顶上通栏：户口簿，两家的家境（定死的）；底下才是能重抽的
	var homes := HomeStrip.of(m.life.rolls, m.names, m.my_role, m._other(), m.content.get("families", []))
	if not homes.is_empty():
		m._gap(m.body, 2)  # 头一行的条子歪着一点，别让滚动区的上沿切着
		_cohort_head(m.body)
		m.body.add_child(HomeStrip.new(homes, keep >= 0))
	# 我的出生证在左，TA 的在右
	var cols: Array = m._columns(m.body, 1.25, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	left.add_theme_constant_override("separation", 16)
	right.add_theme_constant_override("separation", 20)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	left.add_child(head)
	if homes.is_empty():
		_cohort_head(head)
	m.legacy.roll_head(head)
	if head.get_child_count() == 0:
		head.queue_free()
	var card := _roll_card(left, m.my_role, mine, true)
	_drop_in(card)  # 每抽一次，新卡片"啪"地落下来
	var them := HBoxContainer.new()
	them.add_theme_constant_override("separation", 16)
	right.add_child(them)
	Kit.chip(them, "对门是" if homes.is_empty() else "TA 是", P.INK, 30)
	Kit.chip(them, "TA 定下来了" if bool(theirs.confirmed) else "TA 还在犹豫", P.MEI if bool(theirs.confirmed) else P.INK_MID, 28).size_flags_vertical = Control.SIZE_SHRINK_END
	_roll_card(right, m._other(), theirs, false)
	m.legacy.their_offer(right)
	m._status(right)
	var gate_card := Kit.card(P.INK, 26.0, false, 9.0)
	var gate_col := VBoxContainer.new()
	gate_col.add_theme_constant_override("separation", 6)
	gate_card.add_child(gate_col)
	_gate_preview(gate_col, mine, theirs)
	if gate_col.get_child_count() > 0:
		right.add_child(gate_card)
	else:
		gate_card.free()
	# 第二世起，我面前摆着的老物件在两栏下面通栏排开，定下来的按钮跟到它下面；头一世按钮就在出生证下面
	m.legacy.my_offer(m.body)
	var foot: Container = left
	if m.legacy.has_offer():
		foot = m._columns(m.body, 1.25, 1.0)[0]  # 和出生证一样宽，对齐在我这一边
	var last: Control
	if bool(mine.confirmed):
		last = m._label(foot, "就这样了。等 TA 也定下来……", 40)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 30)
		foot.add_child(row)
		var b: Button = m._button(row, "重抽本事 · 剩 %d 次" % int(mine.rerollsLeft), func(): m.net.reroll())
		b.disabled = int(mine.rerollsLeft) <= 0
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		m._primary(row, "就这样，出生吧", func(): m.net.confirm_roll())
		m._gap(foot, 10)  # 按钮底下的影子也要露出来，别让屏幕底边切着
		last = foot.get_child(foot.get_child_count() - 1)
	# 横屏界面高 1080（几乎所有手机），这页装不下：「就这样，出生吧」掉在折叠线下面，
	# 每重抽一次、点完出生整页重画又滚回顶上。我这张变了（头一回画、我重抽、我定下来）就把最底下这一行滚进来
	var sig := var_to_str(mine)
	if keep < 0 or sig != _roll_sig:
		_roll_sig = sig
		m._scroll_into_view(last)
	else:
		m._scroll_back(m.body, keep)
	# 每一世的头一屏是产房（ui/birth_ward.gd）：黑里有人敲了三下，你敲回去。旧服务器没有这一场，头一世还是翻那几张墨卡；
	# 有产房的，墨卡收在菜单「怎么玩」里，规矩在头几天用到的时候一句一句说（ui/guide.gd 的 TIPS）
	if not bool(mine.confirmed) and not m.knocks.open_ward() and not m.life.has("knock") and int(m.life.get("life", 1)) <= 1:
		m.guide.intro()
	if not homes.is_empty() and not bool(mine.confirmed):
		_show_birth(homes)


## 投胎的头一屏：两个人各落在哪等人家（birth_page.gd）。TA 重抽会整页重画投胎页，这一屏盖在外头，不受影响
func _show_birth(homes: Array) -> void:
	var key := var_to_str([m.life.get("life", 1), homes])
	if key == _born:
		return
	_born = key
	if is_instance_valid(birth):
		birth.queue_free()
	birth = BirthPage.new()
	birth.setup(homes, int(m.life.get("life", 1)) > 1)
	birth.hold = func() -> bool: return m.fx.is_busy() or m.knocks.ward != null
	birth.gone = func() -> bool: return m._page_id != "roll" or not m.screen.visible
	birth.sound = m.juice.cue
	birth.burst = m.juice.burst
	if bool(homes[0].home.get("gate", false)) and bool(homes[1].home.get("gate", false)) and m.net != null:
		birth.tell = m.net.send_gate
		if not m.net.gate_pushed.is_connected(_on_gate):
			m.net.gate_pushed.connect(_on_gate)
	m.screen.add_sibling(birth)  # 盖住这一页，压在弹窗和提示条底下


func _on_gate(data: Dictionary) -> void:
	if is_instance_valid(birth):
		birth.ta_push(bool(data.get("on", false)))


## 这一世两个人生在哪个年代（服务器 life.cohort）：同一年生，一个名字、一句小字。老服务器不发就不写
func _cohort_head(parent: Container) -> void:
	var lines := Era.cohort_lines(m.life.get("cohort"))
	if lines.is_empty():
		return
	var row := HBoxContainer.new()
	row.name = "Cohort"
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)
	Kit.chip(row, "同一年生", P.MEI, 28)
	var nl: Label = m._label(row, str(lines[0]), 52, P.INK)
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lines.size() > 1:
		var note: Label = m._label(row if m.life.rolls[m.my_role].get("home") is Dictionary else parent, str(lines[1]), 28, P.INK_SOFT)
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if note.get_parent() == row:  # 和年代写在一行里，挨着
			nl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			nl.autowrap_mode = TextServer.AUTOWRAP_OFF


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


## 出生证拍在桌上：大一圈、歪着，啪地落平。只动画面（offset_transform），不动容器排好的位置
func _drop_in(card: Control) -> void:
	card.modulate.a = 0.0
	card.offset_transform_enabled = true
	card.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	card.offset_transform_rotation = -0.09
	card.offset_transform_scale = Vector2.ONE * 1.18
	await m.get_tree().process_frame
	if not is_instance_valid(card) or not card.is_inside_tree():
		return
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.06)
	tw.tween_property(card, "offset_transform_scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "offset_transform_rotation", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 一张"出生证"：色条上是名字和人家，下面是家境、天赋（盖的章）、四项属性
func _roll_card(parent: Container, role: String, r: Dictionary, full: bool) -> Control:
	var fam: Dictionary = m.families.get(r.familyId, {})
	var tal: Dictionary = m.talents.get(r.talentId, {})
	var color := P.role_color(role)
	var card := Kit.card(color, 36.0 if full else 26.0, false, 14.0 if full else 10.0)
	parent.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16 if full else 10)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	col.add_child(head)
	Kit.chip(head, str(m.names.get(role, P.ROLE_NAME[role])), color, 40 if full else 30)
	var fam_label: Label = m._label(head, str(fam.get("name", r.familyId)), 56 if full else 40)
	fam_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if m._dict(r.get("home")).is_empty():  # 有户口簿那条，家境不在这儿再写一遍
		m._label(col, "%s · 零花钱 %d 块" % [P.WEALTH_NAME[int(fam.get("wealth", 1))], int(fam.get("money", 0))], 30, P.INK_SOFT)
	m.legacy.house_line(col, r)
	if full:
		m._label(col, str(fam.get("desc", "")), 32)
		Kit.rule(col, P.INK, 4.0)
	# 天赋：一枚梅红的章
	var stamp := HBoxContainer.new()
	stamp.add_theme_constant_override("separation", 20)
	col.add_child(stamp)
	var seal := Kit.chip(stamp, str(tal.get("name", r.talentId)), P.MEI, 38 if full else 30)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.offset_transform_enabled = true
	seal.offset_transform_rotation = -0.05
	if full:
		var tal_desc: Label = m._label(stamp, str(tal.get("desc", "")), 30, P.INK_SOFT)
		tal_desc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(Kit.StatDots.new(r.stats, color, not full))
	return card
