extends SceneTree
## 习惯在界面上的那几样（不需要服务器）：godot --headless --path client -s res://tests/unit_habit.gd
## 查的是数对不对、格子的状态、收工那句话、飘签、三张票点得出去、长卷和小结认得这类条目。好不好看靠 tools/shots/face.gd --only=habit。

const Card := preload("res://scripts/ui/habit_card.gd")
const Sheet := preload("res://scripts/ui/habit_sheet.gd")
const HabitUi := preload("res://scripts/ui/habit_ui.gd")
const Strip := preload("res://scripts/ui/stat_strip.gd")
const Actor := preload("res://scripts/world/actor.gd")
const LifeSummary := preload("res://scripts/ui/life_summary.gd")
const Op := preload("res://scripts/net/protocol.gd")
const P := preload("res://scripts/ui/palette.gd")


class Net extends RefCounted:
	var lifeline_id := "line"


## 只有小签要问的那几样的主界面
class Host extends Control:
	var my_role := "qing"
	var net := Net.new()
	var life := {"life": 1}
	var world: Node = null


var fails := 0
var picked: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _slot(slots: Array, stat: String, tier: int) -> Dictionary:
	for s in slots:
		if s.stat == stat and s.tier == tier:
			return s
	return {}


func _entry(role: String, id: String, name: String, lv: int) -> Dictionary:
	return {"turn": 12, "age": 8, "label": "8 岁", "kind": "habit", "minute": 400, "events": {"qing": null, "mei": null}, "choices": {"qing": null, "mei": null}, "shadow": [], "resonance": null, "text": "一句话。",
		"habit": {"role": role, "id": id, "name": name, "lv": lv, "does": "走路快 20%"}}


func _initialize() -> void:
	check(Op.HABIT == 35, "消息号和服务器一个数")
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var list: Array = content.habits.list
	for h in list:
		check(Card.MARK.has(str(h.id)), "%s 有一个刻在章上的字" % h.id)
		for i in 3:
			check(Card.amount(str(h.does[i])) != "", "%s 第 %d 档的句子里有数" % [h.id, i + 1])
	check(Card.amount("走路快 20%") == "20%" and Card.amount("一回顶 1.75 回") == "1.75" and Card.amount("没有数") == "", "从句子里取数")
	# 旧服务器没有 habits：都是空的
	check(Card.view_of({}, "qing").is_empty() and Card.view_of({"habits": null}, "qing").is_empty() and Card.offer_of({"got": [], "offer": null}).is_empty(), "没有这一栏就是空的")
	check(Card.choices(content, {"stat": "mind", "tier": 2}).map(func(h): return h.id) == ["calm", "link", "quick"], "一道坎摆三个")
	check(Card.choices(content, {}).is_empty(), "没过坎就不摆")
	# 九格
	var view := {"got": [["legs", 0, 8]], "offer": {"stat": "mind", "tier": 1}}
	var pts := {"body": 78.4, "mind": 61.0, "charm": 54.9}
	var slots := Card.slots(content, view, pts, 11)
	check(slots.size() == 9, "三项各三道坎")
	var b1 := _slot(slots, "body", 1)
	check(b1.state == "got" and b1.years == 3 and b1.left == 7, "养了三年，再有七年：%s" % str(b1))
	check(Card.slot_note(b1, 11) == "养了 3 年 · 再有 7 年更灵", Card.slot_note(b1, 11))
	var b2 := _slot(slots, "body", 2)
	check(b2.state == "wait" and Card.slot_note(b2, 11) == "12 岁起", "分够了岁数没到：%s" % Card.slot_note(b2, 11))
	check(Card.slot_note(b2, 13) == "分够了，过一天再挑", "分和岁数都够，今天已经养成过一个")
	check(_slot(slots, "mind", 1).state == "due", "等着挑的")
	var c1 := _slot(slots, "charm", 1)
	check(c1.state == "far" and c1.gap == 6 and Card.slot_note(c1, 11) == "还差 6 分", "差几分按往下取整的分算：%s" % Card.slot_note(c1, 11))
	var old := _slot(Card.slots(content, {"got": [["legs", 2, 8]], "offer": null}, pts, 60), "body", 1)
	check(old.left == 0 and Card.slot_note(old, 60).ends_with("养到家了"), "养满三十年到头了")
	# 收工那一句：有等着挑的不说；太远的、岁数没到的不说
	check(Card.soon_text(content, view, pts, 11) == "", "有等着挑的就不提了")
	var free := {"got": [["legs", 0, 8], ["ask", 0, 9]], "offer": null}
	check(Card.soon_text(content, free, pts, 11) == "魅力再长 6 分，就能养成一个习惯", Card.soon_text(content, free, pts, 11))
	check(Card.soon_text(content, free, {"body": 78.4, "mind": 61.0, "charm": 30.0}, 11) == "", "还远着就不提")
	check(Card.soon_text(content, {}, pts, 11) == "", "旧服务器不提")
	# 做完一件事的飘签：最多两张，帮得多的在前；认不得的 id 不飘
	check(Card.did_tags(content, {"hb": [["ask", 15], ["dawn", 50], ["nope", 90], ["copy", 0]]}) == [["起得早", "+50%", "hb"], ["爱问人", "+15%", "hb"]], "飘签")
	check(Card.did_tags(content, {"hb": [["copy", 0]]}) == [["取长补短", "管用", "hb"]], "不按成长算的也说一声")
	check(Card.did_tags(content, {}).is_empty(), "没帮上忙不飘")
	# 腿脚快：真的走得快，也在服务器的限速以内（360 × 1.6）
	check(is_equal_approx(Card.walk_factor(content, free), 1.2) and Card.walk_factor(content, {"got": []}) == 1.0, "走路快几成")
	check(Actor.WALK_SPEED * Card.walk_factor(content, {"got": [["legs", 2, 8]]}) < 360.0 * 1.6, "再快也不超服务器的限速")
	var far := []
	for k in [1.0, 1.4]:
		var a := Actor.new()
		a.walk_k = k
		a._path = PackedVector2Array([Vector2(1000, 0)])
		a.advance(1.0)
		far.append(a.position.x)
		a.free()
	check(is_equal_approx(far[1], far[0] * 1.4), "一秒走多远：%s" % str(far))
	# 三张票，点哪张发哪个
	var row := HBoxContainer.new()
	root.add_child(row)
	for h in Card.choices(content, view.offer):
		var t := Sheet.Ticket.new(h, P.QING, "")
		t.pressed.connect(func(): picked.append(str(h.id)))
		row.add_child(t)
	(row.get_child(1) as BaseButton).pressed.emit()
	check(picked == ["ask"], "点中间那张：%s" % str(picked))
	var due := Sheet.Slot.new(_slot(slots, "mind", 1), [], 11, P.QING)
	var shut := Sheet.Slot.new(c1, [], 11, P.QING)
	check(not due.disabled and shut.disabled, "只有等着挑的那一格能点")
	due.free()
	shut.free()
	# 成长账顶上的小格
	var strip := Strip.new()
	strip.fine = pts
	strip.set_habits(content, view)
	check(strip.tiers == {"body": ["got", "wait", "far"], "mind": ["due", "far", "far"], "charm": ["far", "far", "far"]} and strip._due, "小格：%s" % str(strip.tiers))
	strip.set_habits(content, {})
	check(strip.tiers.is_empty() and not strip._due, "旧服务器不画小格")
	strip.free()
	# 长卷、一生小结
	var life := {"log": [_entry("qing", "legs", "腿脚快", 0), _entry("qing", "legs", "腿脚快", 1), _entry("mei", "ask", "爱问人", 0)]}
	check(LifeSummary.habits_of(life, "qing") == ["腿脚快"] and LifeSummary.habits_of(life, "mei") == ["爱问人"], "小结上一样只写一回")
	var ui := HabitUi.new(null)
	check(not ui.tag.visible, "没过坎，小签不露面")
	ui.free()
	# 先不挑：这一档不再自己弹，重开也记得；别的线、别的档照旧；挑成了就擦掉
	HabitUi.set_off("a.1", 1, true)
	check(HabitUi.off("a.1", 1) and not HabitUi.off("a.1", 2) and not HabitUi.off("a.2", 1) and not HabitUi.off("b.1", 1), "先不挑只管这条线、这一世、这一档")
	HabitUi.set_off("a.1", 1, false)
	check(not HabitUi.off("a.1", 1), "挑成了就擦掉")
	var host := Host.new()
	root.add_child(host)
	ui = HabitUi.new(host)
	host.add_child(ui)
	var offer := func(stat: String) -> void:
		ui._offer = {"stat": stat, "tier": 1}
		ui._offered()
	offer.call("body")
	check(ui._wait > 0.0, "头一回过坎：自己递一回")
	HabitUi.set_off("line.1", 1, true)  # 递上来就记下了（open）
	ui._wait = -1.0
	offer.call("mind")
	check(ui._wait < 0.0 and ui._key != "", "先不挑以后，换成另一项也不再弹")
	ui.reset()
	offer.call("body")
	check(ui._wait < 0.0 and ui._key != "", "重开一回也不再弹")
	HabitUi.set_off("line.1", 1, false)
	host.free()
	print("✓ unit_habit" if fails == 0 else "✗ unit_habit：%d 处不对" % fails)
	quit(0 if fails == 0 else 1)
