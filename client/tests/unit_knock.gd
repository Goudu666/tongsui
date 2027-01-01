extends SceneTree
## 「敲三下」界面的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_knock.gd
## 真的主场景 + 一个只记账的假联机层：定暗号、随时敲、对门敲过来、主线里自己动手的那一项、最后一回。
## 规则在服务端（server/test/knock.test.mjs），这里只查界面发了什么、摆了什么。

const Op := preload("res://scripts/net/protocol.gd")
const KnockUi := preload("res://scripts/duet/knock_ui.gd")
const Mark := preload("res://scripts/duet/knock_mark.gd")
const LifeScroll := preload("res://scripts/ui/life_scroll.gd")
const RHYTHM := [230, 560]


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


var fails := 0
var main: Node
var net: FakeNet


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func wait(ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		await process_frame


func world(knock: Variant) -> void:
	var data := {"tick": 1, "minute": 600, "slot": 1, "ready": {}, "actors": {}, "needs": {}, "money": {}, "event": null}
	if knock != null:
		data["knock"] = knock
	main.knocks.on_world(data)


func knocks_sent() -> Array:
	return net.sent.filter(func(x): return x[0] == Op.KNOCK and x[1].has("i"))


func three(strike: Callable) -> void:
	for i in 3:
		if i > 0:
			await wait(RHYTHM[i - 1])
		strike.call()


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	net = FakeNet.new()
	main.net = net
	main.offline_preview = false
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main.life = {"phase": "life", "turn": 4, "log": [], "memories": [], "persons": {"qing": {"alive": true, "flags": []}, "mei": {"alive": true, "flags": []}}}
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	while main.fx.is_busy():
		await process_frame
	var ui: KnockUi = main.knocks
	ui.haptics = false

	# ---- 隔着什么敲，就是什么声 ----
	check(KnockUi.medium(true, false, 30, 2008) == "here", "在一块儿：敲手边的木头")
	check(KnockUi.medium(false, true, 6, 1986) == "wood" and KnockUi.medium(false, true, 15, 1995) == "pipe", "对门：小时候敲门板，大了敲暖气管")
	check(KnockUi.medium(false, false, 9, 1999) == "bell" and KnockUi.medium(false, false, 20, 1990) == "bell", "没有电话的时候：车铃")
	check(KnockUi.medium(false, false, 25, 1999) == "ring" and KnockUi.medium(false, false, 40, 2012) == "buzz" and KnockUi.medium(false, false, 25, 0) == "ring", "电话响三声，再后来手机震三下")
	for k in KnockUi.HEARD:
		check(KnockUi.SOUND.has(k) and ResourceLoader.exists("res://audio/sfx/%s.ogg" % KnockUi.SOUND[k]) and str(KnockUi.HEARD[k]).count("%s") == 1, "%s 有声音、有话" % k)
	check(Op.KNOCK == 37, "协议号")

	# ---- 产房：一下一下试着敲的也算三下，停住了说一声还差几下 ----
	main.life["knock"] = {}
	var page: String = main._page_id
	main._page_id = "roll"  # 产房搁在投胎页上头
	check(ui.open_ward(), "产房摆出来了")
	ui.ward.your_turn()
	for i in 3:
		ui.press()
		check(ui.ward.mine == i + 1, "隔了两秒才敲的那一下也算：第 %d 下" % (i + 1))
		if i < 2:
			await wait(2100)  # 比服务器认的 1.6 秒长
			for n in 40:
				if str(ui.ward.words()[0]) == "":
					await wait(100)  # 机器忙的时候画面上的钟走得慢
			check(str(ui.ward.words()[0]) == ["还差两下。", "还差一下。"][i], "停住了说还差几下")
	check(ui.ward.step == "light", "三下敲完，灯亮")
	var slow := knocks_sent().slice(-3)
	check(slow.map(func(x): return int(x[1].i)) == [0, 1, 2] and int(slow[1][1].o) == KnockUi.SLOW and int(slow[2][1].o) == KnockUi.SLOW * 2, "服务器收到的是一整回慢三下：%s" % [slow])
	ui._close_ward()
	main._page_id = page
	main.life.erase("knock")
	net.sent.clear()
	await wait(KnockUi.REST + 100)

	# ---- 旧服务器：没有 knock 那一栏，什么都不摆 ----
	world(null)
	await wait(900)
	check(not ui.handle.visible and not ui.busy(), "旧服务器不摆按钮")

	# ---- 头一回碰上：台子自己摆出来，我起头，对门照着敲 ----
	world({"ask": "door", "lead": null, "code": null, "last": null})
	await wait(1100)
	check(ui.busy() and ui.stage.headline().contains("阿蘅"), "定暗号的那一场自己摆出来")
	for r in ["qing", "mei"]:
		var street: String = main.world.stage3d.clothes_season(r)
		for kid in ui.stage.view._kids[r]:
			check(str(kid.look.get("season", "")) == street, "%s 在门板跟前穿的和街上不是同一身" % r)
	check(net.sent.any(func(x): return x[0] == Op.KNOCK and x[1].get("ready") == true), "告诉对门台子摆好了")
	ui._strike()
	await wait(2100)
	ui._strike()
	check(ui.stage._marks.qing.map(func(x): return int(x)) == [0, KnockUi.SLOW], "说了快慢随你：隔两秒才敲第二下，不从头数：%s" % [ui.stage._marks.qing])
	ui._mine = []
	ui.stage.clear("qing")
	net.sent.clear()
	await three(ui._strike)
	var sent := knocks_sent()
	check(sent.size() == 3 and int(sent[0][1].o) == 0 and absi(int(sent[1][1].o) - 230) < 60 and absi(int(sent[2][1].o) - 790) < 90, "三下带着离头一下多少毫秒：%s" % [sent])
	check(ui.tap("knock_wood") == -1, "敲完歇一口气，连点不算")
	ui.on_knock({"role": "qing", "done": true, "what": "lead", "gaps": RHYTHM})
	await wait(400)
	check(ui.stage.step == "mine", "等 TA")
	# 三条消息挤在一起到，也照着毫秒数一下一下响
	var heard := []
	for i in 3:
		ui.on_knock({"role": "mei", "i": i, "o": [0, 230, 790][i]})
	ui.on_knock({"role": "mei", "done": true, "what": "code", "gaps": RHYTHM, "same": true, "code": {"by": "qing", "gaps": RHYTHM, "turn": 4, "age": 4}})
	check(ui.stage.step == "mine", "没响完不翻篇")
	for n in 90:
		await process_frame
		if ui.stage._marks.mei.size() > heard.size():
			heard.append(Time.get_ticks_msec())
		if heard.size() == 3:
			break
		await wait(8)
	check(heard.size() == 3 and absi(int(heard[1]) - int(heard[0]) - 230) < 70 and absi(int(heard[2]) - int(heard[1]) - 560) < 70, "挤着到的三下，照节奏响：%s" % [heard])
	await wait(500)
	check(ui.stage.step == "code" and ui.stage.headline() == "三下暗号", "定下来了")
	ui._leave_stage()
	await process_frame

	# ---- 平时：按钮、Q ----
	world({"ask": null, "lead": null, "code": {"by": "qing", "gaps": RHYTHM}, "last": null})
	await wait(800)
	check(ui.handle.visible and not ui.busy(), "有了暗号就只剩一颗按钮")
	net.sent.clear()
	await three(ui.press)
	check(knocks_sent().size() == 3, "按钮敲三下就发三下")

	# ---- 写着「敲三下」的那一项：选了要自己敲完 ----
	var ids: Array = main.events_by_id.keys().filter(func(id): return ui.by_hand(id, "knock") and main.events_by_id[id].options.any(func(o): return o.id == "knock"))
	check(ids.size() >= 6, "内容里总有几处「敲三下」：%d" % ids.size())
	await wait(800)
	net.sent.clear()
	main._open_modal(main.MODAL_WIDE)
	main.modal.set_meta("waiting_event", ids[0])
	main.cards.pick("knock", "敲三下", true)
	check(not net.sent.any(func(x): return x[0] == Op.CHOOSE), "没敲完不算选")
	var pad = main.modal_body.find_children("*", "Control", true, false).filter(func(c): return c is KnockUi.Pad)[0]
	check(pad.n == 1, "按选项的那一下算头一下")
	for i in 2:
		await wait(300)
		pad.struck.emit()
	check(pad.n == 3, "三下齐了")
	await wait(800)
	check(net.sent.any(func(x): return x[0] == Op.CHOOSE and x[1].values().has("knock")), "敲完才送出去：%s" % [net.sent])
	main._close_modal()

	# ---- 最后一个傍晚，关灯以后 ----
	await process_frame
	check(ui.beats() == [0.0, float(RHYTHM[0]) / 1000.0, float(RHYTHM[0] + RHYTHM[1]) / 1000.0], "重场戏里敲的也是自己的节奏：%s" % [ui.beats()])
	ui.on_drama("m_wed", "after")
	ui.on_drama("ls_evening", "before")
	await wait(200)
	check(ui.night == null, "别的戏、还没选的时候不关灯")
	ui.on_drama("ls_evening_wed", "after")
	await wait(200)
	check(ui.night == null, "还没去睡，灯先不关")
	var slept := [0]
	check(ui.before_sleep(func(): slept[0] += 1) and ui.night != null and ui.busy() and slept[0] == 0, "按了睡觉：先关灯")
	net.sent.clear()
	await wait(800)
	await three(ui.press)
	check(knocks_sent().size() == 3 and ui.night.words() == "", "关着灯敲三下，那边收得到")
	for i in 3:
		ui.on_knock({"role": "mei", "i": i, "o": [0, RHYTHM[0], RHYTHM[0] + RHYTHM[1]][i]})
	await wait(1400)
	check(ui.night.words().ends_with("回了三下。"), "那边也敲了：%s" % ui.night.words())
	await wait(4200)
	check(ui.night == null and slept[0] == 1, "收了就真去睡")
	check(not ui.before_sleep(func(): pass), "一晚上只有一回")
	ui.on_drama("ls_evening", "after")
	main.life["turn"] = int(main.life.get("turn", 0)) + 1
	await wait(100)
	check(not ui.before_sleep(func(): pass) and ui.night == null, "天亮了就不补")
	main.life["log"] = [{"turn": main.life.turn, "kind": "mirror", "events": {"qing": "ls_evening", "mei": "ls_evening"}}]
	check(ui.before_sleep(func(): pass) and ui.night != null, "断线重连回来，照长卷上记着的补上")
	ui._close_night()
	main.life["log"] = []

	# ---- 最后一回 ----
	await process_frame
	ui.on_knock({"role": "mei", "done": true, "what": "last", "gaps": RHYTHM, "same": true})
	check(ui.hushed() and ui.last == "mei", "四下里静下来")
	await process_frame
	await process_frame
	check(not main.sysmenu.button.visible and not ui.handle.visible, "别的都让开")

	# ---- 长卷上印着 ----
	var model: Dictionary = LifeScroll.build({"turn": 40, "log": [
		{"turn": 1, "kind": "knock", "text": "", "knock": {"what": "code", "by": "mei", "gaps": RHYTHM}},
		{"turn": 38, "kind": "knock", "text": "", "knock": {"what": "last", "by": "qing", "gaps": RHYTHM}}]}, main.content)
	check(model.knocks.size() == 2 and model.knocks[1].last and not model.knocks[0].last, "定下来那天、最后一回那天各印一处")
	var xs := Mark.places([90.0, 1600.0])
	check(xs[1] >= 0.2 and Mark.places([]) == [0.0, 0.5, 1.0], "三个点不叠在一起")

	print("✓ unit_knock" if fails == 0 else "✗ unit_knock：%d 处" % fails)
	quit(1 if fails > 0 else 0)
