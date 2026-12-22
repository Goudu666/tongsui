extends SceneTree
## 钱的写法的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_money.gd
## 查 ui/money.gd：小时候论块、成年以后按年写、上万写「万」不进位、几处界面拿它拼出来的句子。
## 两个常数和服务器 server/src/money.ts 对不对得上，由 server/test/money.test.mjs 查。docs/MONEY.md。

const Money := preload("res://scripts/ui/money.gd")
const DayCard := preload("res://scripts/ui/day_card.gd")
const Pull := preload("res://scripts/duet/pull_text.gd")
const GoalPanel := preload("res://scripts/ui/goal_panel.gd")
const GoalRow := preload("res://scripts/ui/goal_row.gd")
const P := preload("res://scripts/ui/palette.gd")
const EventCards := preload("res://scripts/ui/event_cards.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func eq(got: String, want: String, what: String) -> void:
	check(got == want, "%s：要「%s」，得「%s」" % [what, want, got])


func _initialize() -> void:
	# 岁数定写法：十八岁起按年算
	Money.set_age(17)
	check(not Money.grown, "十七岁还论块")
	Money.set_age(18)
	check(Money.grown, "十八岁起按年算")

	# 小时候：原样，整块
	eq(Money.text(3, false), "3 块", "零花钱")
	eq(Money.text(23.4, false), "23 块", "零花钱不写零头")
	eq(Money.held(3.9, false), "3 块", "兜里的只往下截")
	eq(Money.cost(2, false), "2 块", "小时候的花销")
	eq(Money.earn(3, false), "挣 3 块", "小时候的进项")
	eq(Money.pair(12, 20, "块", false), "12 / 20 块", "小时候的线")

	# 成年以后：乘三百。一顿饭、一年工钱、首付
	eq(Money.text(1, true), "300 块", "一天富余一块，一年三百")
	eq(Money.text(24, true), "7200 块", "坐办公室一年")
	eq(Money.text(33, true), "9900 块", "不到一万还写块")
	eq(Money.text(34, true), "1.02 万", "过了一万写万")
	eq(Money.text(200, true), "6 万", "首付：整数不拖小数")
	eq(Money.text(230, true), "6.9 万", "一位小数")
	eq(Money.text(175, true), "5.25 万", "两位小数")
	eq(Money.text(199, true), "5.97 万", "差一点的不进位成 6 万")
	eq(Money.held(199.96, true), "5.99 万", "折子上的只往下截")
	eq(Money.text(1000, true), "30 万", "三十万")
	eq(Money.text(4000, true), "120 万", "上百万")
	eq(Money.text(-2, true), "600 块", "text 不带正负")
	eq(Money.signed_text(-2, true), "−600 块", "减号")
	eq(Money.signed_text(24, true), "+7200 块", "加号")
	eq(Money.cost(2, true), "一年 600 块", "成年以后的花销")
	eq(Money.earn(24, true), "一年挣 7200 块", "成年以后的进项")
	eq(Money.pair(199, 200, "块", true), "5.97 万 / 6 万", "攒钱的线")
	eq(Money.pair(58, 70, "分", true), "58 / 70 分", "分照旧")
	eq(Money.amount(3, "分", true), "3 分", "不是钱的不动")
	eq(Money.amount(3, "块", true), "900 块", "是钱的按年写")

	# 几处界面：收工页、关口选路卡
	Money.set_age(30)
	var g := {"title": "安家", "line": "攒够首付", "unit": "块", "have": 150, "have0": 126, "need": 200, "turns": 2, "pace": 3}
	eq(DayCard.pace_text(g), "还差 1.5 万。照今天这样要 3 个日子，可只剩 2 个了，得再加把劲。", "收工页：还差多少")
	eq(DayCard.goal_line(g), "离安家「攒够首付」还差 1.5 万，今天 +7200 块", "收工页：对门那一行")
	eq(DayCard.moved_text(3, "分"), "+3", "分挪了多少照旧")
	eq(DayCard.cash_text(24), "这一年攒下 7200 块。", "收工页：上了一年班")
	eq(DayCard.cash_text(-2), "这一年往外花了 600 块。", "收工页：只花没挣")
	eq(DayCard.cash_text(-200), "这一年往外花了 6 万。", "收工页：交了首付")
	eq(DayCard.cash_text(0), "", "收工页：没动钱不提")
	eq(DayCard.cash_text(3, false), "今天兜里多了 3 块。", "收工页：小时候论块")
	# 关口上要花的钱：路票上一行「要花」，揭晓卡上一句花了多少、还剩多少（实机：三十岁租房悄悄少了六成积蓄）
	Money.set_age(30)
	eq(EventCards.cost_line(88), "\n要花 2.64 万", "路票：租一间")
	eq(EventCards.cost_line(21), "\n要花 6300 块", "路票：坐办公室先垫的那一笔")
	eq(EventCards.cost_line(0), "", "路票：不花钱不写")
	eq(EventCards.paid_line({"paid": 88, "left": 57}), "花了 2.64 万，存折上还剩 1.71 万。", "揭晓：租一间")
	eq(EventCards.paid_line({"paid": 20, "left": 0}), "花了 6000 块，存折上一分不剩。", "揭晓：掏空了")
	eq(EventCards.paid_line({"paid": 20}), "花了 6000 块。", "揭晓：没带还剩多少就只说花的")
	eq(EventCards.paid_line({"score": 145, "option": "stay"}), "", "揭晓：没花钱不写")
	eq(EventCards.paid_line({"paid": 8, "left": 12}, false), "花了 8 块，兜里还剩 12 块。", "揭晓：十二岁交的那笔论块")
	eq(DayCard.cash_text(-2, false), "今天花了 2 块。", "收工页：小时候买了根冰棍")
	eq(DayCard.cash_text(0.2, false), "", "收工页：小时候几毛钱不提")
	eq(Pull.mine({"gap": 12, "unit": "块"}, "小梅"), "差 3600 块 · 和小梅一起走这条，TA 拉你过去", "选路卡：差多少")
	eq(Pull.theirs({"gap": 12, "unit": "块"}, "小梅"), "小梅差 3600 块 · 你也走这条，替 TA 垫上", "选路卡：对门差多少")
	eq(Pull.mine({"gap": 4, "unit": "分"}, "小梅"), "差 4 分 · 和小梅一起走这条，TA 拉你过去", "选路卡：分照旧")
	Money.set_age(10)
	eq(Pull.goal_mine({"gap": 5, "unit": "块"}, "小梅"), "小梅能垫你 5 块", "小时候垫的是零花钱")

	# 关口纸带两头的大数：放得下用 44 号，「100.0 / 93 分」「12.35 万」放不下就小一号，不压到中间线的名字上
	var f := P.font()
	var room := GoalPanel.SIDE - 34.0
	check(GoalPanel.score_fs(f, "58", " / 64 分", room) == GoalPanel.SCORE_FS, "两位数照旧是大字")
	var fs := GoalPanel.score_fs(f, "100", ".0 / 93 分", room)
	check(fs < GoalPanel.SCORE_FS and fs >= GoalPanel.SCORE_FS_MIN, "「100.0 / 93 分」小一号：%d" % fs)
	check(P.num().get_string_size("100", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + f.get_string_size(".0 / 93 分", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x + 2.0 <= room, "小了以后放得下")
	check(GoalPanel.score_fs(f, "4.53", " 万", room) == GoalPanel.SCORE_FS, "「4.53 万」放得下，不用缩")

	# 点开纸带的那一行：钱的线不写「看积蓄」（右边的数已经说了是钱），线名放不下就小一号，不让小字压上去
	Money.set_age(60)
	var mline := {"id": "care", "text": "请个人来照应", "by": "积蓄", "unit": "块", "have": 371, "need": 180, "ok": true, "era": "空了几户 +20"}
	eq(GoalRow.by_text(mline), "够着了  · 空了几户 +20", "钱的线：不写看积蓄")
	eq(GoalRow.by_text({"text": "考上", "by": "心智", "unit": "分", "have": 50, "need": 70, "ok": false}), "看心智", "分的线照旧")
	eq(GoalRow.by_text({"text": "买房", "by": "积蓄", "unit": "块", "have": 300, "need": 200, "ok": true, "short": 30}), "还差 9000 块", "线够了钱还差")
	eq(GoalRow.by_text({"text": "体魄", "by": "", "unit": "分", "have": 50, "need": 0, "ok": true}), "", "没有线的那几行不写")
	check(GoalRow.name_fs(f, "请个人来照应", 34, 400.0) == 34, "放得下不缩")
	var nfs := GoalRow.name_fs(f, "把攒的钱拿出来，出去走走", 34, 260.0)
	check(nfs < 34 and nfs >= P.FS_CAPTION, "放不下小一号：%d" % nfs)
	check(GoalRow.name_fs(f, "把攒的钱拿出来，出去走走", 34, 10.0) == P.FS_CAPTION, "最小到小字那一号")

	if fails == 0:
		print("✓ 钱的写法：小时候论块 / 成年以后按年 / 上万写万不进位 / 收工页和选路卡的句子 / 纸带上的大数放不下就小一号")
	quit(1 if fails > 0 else 0)
