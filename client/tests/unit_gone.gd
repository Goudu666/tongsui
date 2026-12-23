extends SceneTree
## 人走了以后（ui/after_me.gd，不需要服务器）：godot --headless --path client -s res://tests/unit_gone.gd
## 真机 12-23：自己先走了，还对着自己家的空屋子干等 TA 过完，中间弹自己的「养成了一个习惯」「心里又冒出一桩」；离世就一行字一个「……」。
## 用真的主场景：我走 → 离世那一页（不是弹窗）→ 揭开以后镜头跟着 TA、我的牌子按钮都收起来、来的条目只写字幕；TA 走 → 我照常过；两个都走 → 直接放一生。

const AfterMe := preload("res://scripts/ui/after_me.gd")
const LifeScroll := preload("res://scripts/ui/life_scroll.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func person(who: String, alive: bool, age: Variant = null) -> Dictionary:
	return {"name": who, "alive": alive, "diedAtAge": age, "needs": {"hunger": 80, "energy": 80, "mood": 60}, "flags": []}


func snapshot(phase: String, qing: bool, mei: bool) -> Dictionary:
	var actor := func(x: float) -> Dictionary: return {"x": x, "y": 520.0, "act": null, "spot": null, "sleep": false, "seq": 0}
	return {"names": {"qing": "小满", "mei": "阿蘅"}, "you": "qing", "online": {"qing": true, "mei": true}, "solo": true, "protocols": {}, "lifelineId": "t",
		"life": {"phase": phase, "turn": 74, "log": [], "bond": {"close": 40, "sync": 30}, "cohort": {"id": "c92"},
			"memories": [{"title": "头一段", "turn": 3, "age": 4, "vivid": 1}, {"title": "忘了的", "turn": 9, "age": 9, "vivid": 0}, {"title": "柳树底下", "turn": 72, "age": 70, "vivid": 3}],
			"persons": {"qing": person("小满", qing, null if qing else 75), "mei": person("阿蘅", mei, null if mei else 75)},
			"world": {"minute": 390, "slot": 0, "rest": true, "event": null, "actors": {"qing": actor.call(800.0) if qing else null, "mei": actor.call(1500.0) if mei else null}}}}


func entry(kind: String, more: Dictionary) -> Dictionary:
	var e := {"turn": 74, "age": 75, "label": "75 岁那几年", "kind": kind, "text": "", "minute": 390, "events": {}, "choices": {}, "shadow": []}
	e.merge(more, true)
	return e


func words(page: Array) -> String:
	return "\n".join(page.map(func(x): return str(x[0])))


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var names := {"qing": "小满", "mei": "阿蘅"}

	# 讣告说的是谁：新服务器写明，老服务器拿名字对
	check(AfterMe.who({"gone": "mei", "text": "阿蘅在 75 岁那年离开了。"}, names) == "mei", "gone 写明了就用它")
	check(AfterMe.who({"text": "小满 在 75 岁那年离开了。"}, names) == "qing", "老服务器的一条拿名字对")

	# 那一页上的字
	var snap := snapshot("life", false, true)
	var mine := words(AfterMe.page("qing", "qing", 75, snap.life, names, main.content))
	check(mine.contains("1992 到 2067") and mine.contains("小满") and mine.contains("「柳树底下」"), "我走的那一页：生卒、名字、最后一段回忆：" + mine)
	check(mine.contains("阿蘅还有几年"), "告诉我接下来看什么")
	check(words(AfterMe.page("mei", "qing", 75, snap.life, names, main.content)).contains("你一个人过"), "TA 走的那一页")
	check(AfterMe.shared(snap.life) == ["柳树底下", "头一段"], "记不清的不提，新的在前")

	# 我走了：不弹窗，自己的小结、心愿、习惯都不弹
	main._on_snapshot(snapshot("life", true, true))
	await process_frame
	check(not main.after.on, "两个人都在：照常")
	main._on_log_entries({"entries": [entry("day", {"text": "这一天过去了。"}), entry("death", {"text": "小满在 75 岁那年离开了。", "gone": "qing"}),
		entry("wish", {"text": "桥走完了。", "wish": {"role": "qing", "id": "x", "title": "把桥画下来", "count": [1, 3]}})]})
	check(not main.modal.visible, "离世那天不再弹小结、心愿")
	check(main._gone == "qing", "离世那一页排上了")
	main._on_snapshot(snapshot("life", false, true))
	check(main.after.on, "我不在、TA 还在：跟着 TA")
	main._process(1.0)
	main._process(1.0)
	check(main.fx.era_up(), "离世那一页弹出来了")
	check(main._gone == "", "只弹一回")
	check(main.world.watching == "mei" and main.world.eye() == main.world.actors.mei, "镜头跟着 TA")
	check(not main.action_btn.visible and not main.goal_panel.visible and not main.stat_strip.visible and main.hud.needs.is_empty(), "我的按钮、纸带、四根条都收起来")
	check(not main.world.controllable, "不能走动了")
	main._on_log_entries({"entries": [entry("wish", {"text": "画完了。", "wish": {"role": "mei", "id": "y", "title": "把桥画下来", "count": [1, 3]}}), entry("day", {"text": "这一天过去了。阿蘅睡得踏踏实实。"})]})
	check(not main.modal.visible, "TA 的日子也不弹卡")
	check(main.after._queue.has("阿蘅了了一桩心愿：把桥画下来。") and main.after._queue.has("这一天过去了。阿蘅睡得踏踏实实。"), "写成字幕：%s" % [main.after._queue])
	var before: int = main.after._queue.size()
	main._toast("TA 那边好像遇到了一件事……")
	check(main.after._queue.size() >= mini(3, before), "提示也走字幕，不叠小纸条")

	# 两个人都走了：没弹的那一页不要了，跟着 TA 的那一摊收起来
	main._gone = "mei"
	main.after.begin()
	var done := snapshot("ended", false, false)
	done.life["ending"] = {"pair": "", "lives": {}}
	main._on_snapshot(done)
	check(main._gone == "" and not main.after.on, "走完了：直接放一生")

	# TA 走了我还在：照常过，不跟镜头
	main.after.reset()
	check(not AfterMe.watching(snapshot("life", true, false).life, "qing"), "TA 先走：我照常过")

	# 名字后头那一格：汉字名字不留
	check(LifeScroll.name_in("那 {name} 一上午", "小满") == "那 小满一上午", "汉字名字后头不空格")
	check(LifeScroll.name_in("{name} 一上午", "Tom") == "Tom 一上午", "字母名字空一格")
	if fails == 0:
		print("✓ 人走了以后：离世那一页 / 我先走就跟着 TA、只写字幕 / TA 先走我照常过 / 都走了直接放一生")
	quit(1 if fails > 0 else 0)
