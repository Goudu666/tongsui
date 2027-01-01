extends SceneTree
## 选完以后的几句（ui/drama_ui.gd，不需要服务器）：godot --headless --path client -s res://tests/unit_drama.gd
## 用真的主场景：事情来了先演、演完摆选项卡；选完先演、演完才是结果卡；演着的时候来的（小结、下一件事）排在后头，一样不丢；
## 影子替我选了就不演了；讣告那一页多一句；我不在了，TA 独自过的那件写成字幕。老服务器不带 drama，照旧直接弹卡。

const DramaUi := preload("res://scripts/ui/drama_ui.gd")
const Keepsake := preload("res://scripts/ui/keepsake.gd")
const AfterMe := preload("res://scripts/ui/after_me.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _keepsakes() -> void:
	var pens: Array = (Keepsake.Pen as Script).get_script_method_list().map(func(x): return x.name)
	var recall: Dictionary = main.content.drama.recall
	for name: String in recall:
		if name in ["kept", "kept_note", "slip"] or name.begins_with("left_"):
			for o in recall[name]["as"]:
				var text := str(recall[name]["as"][o])
				check(pens.has("_" + Keepsake.kind_of(text)), "手绢上画得出：" + text)
	main.drama.play("ls_morning", "after", [{"t": "你把手绢一层一层打开。"}, {"t": "一张糖纸，压得平平的。"}, {"t": "底下压着一张纸条。"}, {"t": "「我找的是你家的。」", "v": "qing"}], ["qing"], Callable())
	var seen := [main.drama._sake]
	for i in 3:
		main.drama._next()
		seen.append(main.drama._sake)
	check(seen == ["", "wrapper", "note", ""], "说到哪一样摆哪一样：" + str(seen))
	main.drama.stop()
	main.modal.visible = false
	main.drama.play("s1_door", "after", [{"t": "一张糖纸，压得平平的。"}], ["qing"], Callable())
	check(main.drama._sake == "", "别的戏里没有手绢")
	main.drama.stop()
	main.modal.visible = false


func snapshot() -> Dictionary:
	var person := func(who: String) -> Dictionary: return {"name": who, "alive": true, "diedAtAge": null, "needs": {"hunger": 80, "energy": 80, "mood": 60}, "flags": []}
	var actor := func(x: float) -> Dictionary: return {"x": x, "y": 520.0, "act": null, "spot": null, "sleep": false, "seq": 0}
	return {"names": {"qing": "小满", "mei": "阿蘅"}, "you": "qing", "online": {"qing": true, "mei": true}, "solo": true, "protocols": {}, "lifelineId": "t",
		"life": {"phase": "life", "turn": 5, "log": [], "bond": {"close": 40, "sync": 30}, "cohort": {"id": "c92"}, "memories": [],
			"persons": {"qing": person.call("小满"), "mei": person.call("阿蘅")},
			"world": {"minute": 390, "slot": 0, "rest": false, "event": null, "actors": {"qing": actor.call(800.0), "mei": actor.call(1500.0)}}}}


func event(before: Array) -> Dictionary:
	var out := {"event": {"eventId": "s2_capsule", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "chosen": {"qing": false, "mei": false}, "shadow": []}, "locks": {}}
	if not before.is_empty():
		out["drama"] = {"qing": before, "mei": [{"t": "这是给阿蘅看的"}]}
	return out


func entry(kind: String, more: Dictionary) -> Dictionary:
	var e := {"turn": 5, "age": 8, "label": "8 岁那几年", "kind": kind, "text": "盒子埋下去了。", "minute": 390, "events": {}, "choices": {}, "shadow": []}
	e.merge(more, true)
	return e


func result(after: Array) -> Dictionary:
	var e := entry("mirror", {"events": {"qing": "s2_capsule", "mei": "s2_capsule"}, "choices": {"qing": "letter", "mei": "marble"}, "resonance": false})
	if not after.is_empty():
		e["drama"] = {"qing": after}
	return e


## 点到这一段演完
func through() -> int:
	var n := 0
	while main.drama.on and n < 60:
		main.drama._t = 99.0
		main.drama.tap()
		n += 1
	return n


func buttons() -> Array:
	return main.modal_card.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion())


func status() -> Label:
	return main.modal_body.find_children("Status", "Label", true, false).filter(func(l): return not l.is_queued_for_deletion()).front()


## 线上的老服务器还有这一件（新内容里拿掉了，docs/DRAMA.md 第六节），照它那份内容补一件来试
func _vain() -> void:
	main.events_by_id["ls_morning_wed"] = {"id": "ls_morning_wed", "kind": "solo", "stage": "old", "title": "早上", "text": "桌上还有半盘菜。",
		"options": [{"id": "cook", "text": "先把那半盘菜热了", "effects": {}}, {"id": "sit", "text": "坐一会儿", "effects": {}}]}
	main.content.drama.list["ls_morning_wed"] = {"wait": "不用等了。"}
	var pe := {"eventId": "ls_morning_wed", "kind": "solo", "roles": ["qing"], "choices": {}, "chosen": {"qing": false}, "shadow": []}
	var done := entry("solo", {"events": {"qing": "ls_morning_wed", "mei": null}, "choices": {"qing": "cook", "mei": null}, "text": "", "drama": {"qing": [{"t": "菜热了两回。"}]}})
	main.cards.on_event_started({"event": pe, "locks": {}})
	main.modal.set_meta("chosen", "cook")
	main.cards.pick_shown("cook", "先把那半盘菜热了", false)
	check(status().text == "TA 还在想……", "TA 不在了，卡上照旧写 TA 还在想")
	main._on_log_entries({"entries": [done]})
	check(not main.drama.on and main.reading(), "结果到了也先等着，这会儿来的事排在后头")
	main._on_log_entries({"entries": [entry("day", {"text": "一天过完了。", "day": {}})]})
	check(main._held_logs.size() == 1, "小结排着")
	Engine.time_scale = 6.0  # 再快，机器忙的时候一帧就跨过去了，看不见中间那句
	var said := false
	for i in 9000:
		await process_frame
		if main.drama.on:
			break
		said = said or status().text == "不用等了。"
	Engine.time_scale = 1.0
	check(said and main.drama.on and main.drama.part == "after", "等不来，说一句，接着演")
	through()
	main._held_logs.clear()
	main._close_modal()
	# 影子替我选的：我没按过，不等
	main.cards.on_event_started({"event": pe, "locks": {}})
	main._on_log_entries({"entries": [done.duplicate(true)]})
	check(main.drama.on, "影子替我选的，直接演")
	through()
	main._close_modal()
	# 平常自己的事不等
	check(main.cards.vain_line("t_cabbage") == "", "别的事没有这一句")
	# 走了的那个人看着：先是等，再是 TA 做了什么
	main.after._queue.clear()
	main.after.on_entry(entry("solo", {"events": {"mei": "ls_morning_wed"}, "drama": {"qing": [{"t": "一"}, {"t": "二"}]}}))
	check(main.after._queue.slice(0, 2) == ["一", "二"], "几句字幕按先后来：%s" % [main.after._queue])
	main.after._queue.clear()


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._on_snapshot(snapshot())
	await process_frame

	# 选之前：先演，再摆卡
	main.cards.on_event_started(event([{"t": "「老了是多老？」"}, {"t": "「头发都白了的那种。」"}]))
	check(main.drama.on and main.drama.part == "before", "事情来了先演")
	check(main.modal.visible and not main.modal_center.visible, "演着的时候弹窗算开着，卡片收起来")
	check(str(main.modal.get_meta("waiting_event", "")) == "s2_capsule", "断线回来认得出这件事正摆着")
	main.drama._t = 0.2
	main.drama.tap()
	check(main.drama.on and main.drama._i == 0, "字没出完，点一下只是把字出完")
	check(through() == 2, "两句，一句一下")
	check(not main.drama.on and main.modal_center.visible and buttons().size() >= 5, "演完摆出选项卡")

	# 选完：先演，再揭晓；演着的时候小结和下一件事都来了
	main._on_log_entries({"entries": [result([{"t": "你背过身去写。"}, {"t": "信", "v": "mei"}, {"t": "你敲了三下。", "c": "knock"}])]})
	check(main.drama.on and main.drama.part == "after", "选完再演几句")
	main._on_log_entries({"entries": [entry("day", {"text": "一天过完了。", "day": {}})]})
	main.cards.on_event_started(event([]))
	check(main.drama.on and main._held_logs.size() == 1 and not main._held_event.is_empty(), "演着的时候来的排在后头")
	var shown: String = main.toast_label.text
	main._toast("小满到了公园，在等你。")
	check(main.toast_label.text == shown and main._toast_late != "", "演着的时候小纸条先不出")
	await process_frame
	await process_frame
	check(through() == 3, "三句演完")
	await process_frame
	check(main.toast_label.text == "小满到了公园，在等你。" and main._toast_late == "", "演完了再出")
	check(main.modal.visible and main.modal.has_meta("result") and main._held_logs.size() == 1, "先是结果卡，小结还排着")
	main._close_modal()
	check(main.day_card != null and main._held_logs.is_empty(), "关了结果卡是小结")
	main._close_modal()
	check(main.modal.has_meta("waiting_event") and main._held_event.is_empty(), "再往后是压着的那件事")

	# 影子替我选了：不演了，直接看结果
	main._close_modal()
	main.cards.on_event_started(event([{"t": "头一句"}]))
	main._on_log_entries({"entries": [result([])]})
	check(not main.drama.on and main.modal_center.visible and main.modal.has_meta("result"), "演到一半事情结了，直接看结果")
	main._close_modal()

	# 老服务器：没有 drama，照旧
	main.cards.on_event_started(event([]))
	check(not main.drama.on and buttons().size() >= 5, "不带话的直接弹卡")
	main._close_modal()
	check(DramaUi.lines_for({"drama": null}, "qing").is_empty() and DramaUi.lines_for({"drama": {"mei": [{"t": "x"}]}}, "qing").is_empty(), "没有给我的话就是空的")

	# TA 不在了，头一个早上：选完照旧等 TA，等不来，说一句，再接着演
	await _vain()

	# 手绢包：说到哪一样就摆哪一样，信念起来、演别的就收走；内容里写得出的，都得画得出
	_keepsakes()

	# 上头盖着墨卡（一出生的章首卡就这样）：头一句等着，卡揭开了才开口
	main.fx.era_cards([[["盖着", 40, Color.BLACK]]])
	check(main.fx.is_busy(), "墨卡盖上了")
	main.cards.on_event_started(event([{"t": "头一句"}]))
	for i in 3:
		await process_frame
	check(main.drama.on and main.drama._t == 0.0, "墨卡底下不往外写字")
	main.fx._busy_card = false
	for i in 3:
		await process_frame
	check(main.drama._t > 0.0, "卡揭开了接着写")
	main.drama.finish()
	main._close_modal()

	# 换了一页，戏跟着收
	main.cards.on_event_started(event([{"t": "头一句"}]))
	main.modal.visible = false
	await process_frame
	await process_frame
	check(not main.drama.on and main.modal_center.visible, "弹窗让别处关了，戏也收了")

	# 讣告那一页
	var words := "\n".join(AfterMe.page("mei", "qing", 80, main.life, main.names, main.content, "", [{"t": "三岁那年，从门缝底下推过去一块糖。"}]).map(func(x): return str(x[0])))
	check(words.contains("推过去一块糖"), "离世那一页带着那一句：" + words)

	# 信怎么分行
	var rows := DramaUi.letter_rows("「老了的小满：三岁给你的那块糖是最后一块。我说家里还有一罐，是骗你的。」", ThemeDB.fallback_font, 46, 700.0)
	check(str(rows[0]) == "老了的小满：" and rows.size() >= 2, "称呼单占一行：" + str(rows))
	check(rows.all(func(x): return not "，。：？！".contains(str(x).left(1))), "标点不顶在行头：" + str(rows))

	# 每一句都放得进屏幕：内容里最长的旁白也不用缩到看不清
	print("✓ unit_drama" if fails == 0 else "✗ unit_drama：%d 处" % fails)
	quit(1 if fails > 0 else 0)
