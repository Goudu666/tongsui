extends SceneTree
## 剧情镜头（world3d/director3d.gd、cine_plan.gd，ui/cine_ui.gd，不需要服务器）：godot --headless --path client -s res://tests/unit_cine.gd
## 每件重场戏的每一句都派得出镜头；埋盒子和挖盒子一格不差；最后一个傍晚不切、不推；切镜头落在小节头上；
## 用真的主场景走一遍：大事过后拍几个、人一动当场还、重场戏换景演完换回来，别的线要用的东西一样不留。

const Plan := preload("res://scripts/world3d/cine_plan.gd")
const Shots := preload("res://scripts/world3d/shots3d.gd")
const Director := preload("res://scripts/world3d/director3d.gd")
const Drama := preload("res://scripts/world3d/drama3d.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _run() -> void:
	_tables()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._start_preview()
	for i in 3:
		await process_frame
	var w: Node = main.world
	var d: Node = main.cinema.cine
	if w.stage3d == null or not w.stage3d.active():
		print("✗ 3D 没起来，镜头没法试")
		quit(1)
		return
	Director.on = true
	Director._read = true
	var me: Node2D = w.me()
	var ta: Node2D = w.actors.mei
	for a: Node2D in [me, ta]:
		a.walking = false
		a.visible = true
	ta.position = me.position + Vector2(90, 0)
	ta.net_target = ta.position
	me.walk_target = me.position
	await process_frame

	# 大事过后：一套镜头走完，自己还回去
	var st: Node = w.stage3d
	st._duet_wait = 0.0            # 手上正演着别的一出，点了名的当场换上
	for i in 20:
		st._sync_actors(0.05)
	st.ask_duet("pinky")
	check(d.note("pinky"), "拉上钩：该拍")
	for i in 240:
		st._sync_actors(0.05)
	check(st._duet_name == "pinky" and st._duet_t < 4.2, "镜头还对着，小指头不松开：%s %.1f" % [st._duet_name, st._duet_t])
	check(d.hard and main.cinema.hiding() and w.stage3d.lens == d and w.modulate.a == 0.0, "拍着的时候界面和 2D 的牌子都收了")
	check(not d.note("warm"), "拍着一套，不叠第二套")
	var seen := {}
	for i in 400:
		seen[d.shot] = true
		d._process(0.05)
		if not d.rolling():
			break
	check(seen.has("low") and seen.has("hands") and seen.has("tight"), "三个镜头都切到了：%s" % [seen.keys()])
	check(not d.rolling() and w.stage3d.lens == null and w.modulate.a == 1.0 and main.hud.modulate.a == 1.0, "拍完都还回去")
	check(not d.note("warm"), "刚拍过，平常的事先不拍")
	d._since = 999.0
	check(d.note("warm"), "隔够了再拍")
	me.walking = true
	d._process(0.05)
	check(not d.rolling() and w.stage3d.lens == null, "一迈步，当场还镜头")
	me.walking = false
	d._since = 999.0
	ta.position.x += 1200.0
	ta.net_target = ta.position
	for i in 3:
		await process_frame
	for i in 3:                    # 头一下先散了手上那出，再走开
		st._sync_actors(9.0)
	check(not d.together() and not d.note("warm") or d.shot == "close", "TA 不在跟前，不拍双人的")
	d.stop(true)
	Director.on = false
	check(not d.note("pinky") and not d.drama_open("s2_capsule", "before", true), "菜单里关了就都不拍")
	Director.on = true

	# 重场戏：换到河边第三棵柳树底下，演完换回来
	var here: String = w.stage3d.scene_id
	var clock: float = w.stage3d.minute
	check(d.drama_open("s2_capsule", "before", true), "埋盒子：能在台上演")
	check(w.stage3d.scene_id == "river" and w.stage3d.cast.size() == 2, "换到河边，两个人站好")
	d.drama_line(0, 3, {"t": "「老了是多老？」"}, "")
	var kid: Dictionary = d._now.duplicate()
	check(d.shot == "willow" and w.stage3d.figures.qing.loop == "dig", "柳树底下，两个人蹲着挖")
	var figs: Dictionary = w.stage3d.figures
	w.stage3d._duet_wait = 0.0
	for i in 12:
		w.stage3d._sync_actors(0.1)
	check(figs.qing.chat > 0.9 and figs.mei.chat > 0.9, "说着话，铲子停下，脸抬起来")
	check(figs.qing.duet == "" and figs.mei.duet == "", "演着重场戏，两个人不自己闹起来")
	d.drama_line(1, 3, {"t": "你背过身去写。"}, "")
	for i in 12:
		w.stage3d._sync_actors(0.1)
	check(figs.qing.chat < 0.1, "没人说话，接着挖")
	d.drama_close()
	check(w.stage3d.scene_id == here and w.stage3d.cast.is_empty() and not w.stage3d.hush and absf(w.stage3d.minute - clock) < 5.0 and w.stage3d.lens == null, "景、人、钟点、路人都还回去")
	check(not w.stage3d.figures.qing.calm and not w.stage3d.figures.qing.posed, "神气还回去，小动作照做")
	w.set_stage("old")
	d.drama_open("s7_dig", "after", true)
	d.drama_line(2, 9, {"t": "那只纸青蛙我叠了七回。", "v": "ta"}, "ta")
	check(d.shot == "read" and w.stage3d.figures[w.my_role].visible and not w.stage3d.figures["mei" if w.my_role == "qing" else "qing"].visible, "念信：听的人靠一边，空的那边留给信纸")
	check(absf(d.face_x()) > 0.35, "脸让开信纸")
	d.drama_line(3, 9, {"t": "翻过来，写着你的名字。"}, "")
	check(d.shot == "tight" and w.stage3d.figures.qing.visible and w.stage3d.figures.mei.visible, "念完，两个人都在")
	d.drama_close()
	d.drama_open("s7_dig", "before", true)
	d.drama_line(0, 2, {"t": "「还挖得动吗？」"}, "")
	check((d._now.eye as Vector3).is_equal_approx(kid.eye) and is_equal_approx(d._now.mm, kid.mm) and is_equal_approx(d._now.yaw, kid.yaw), "隔了五十年，同一个机位一格不差")
	d.drama_close()
	# 正拍着，一辈子走完了、回标题了：街撤了，黑边和收起来的牌子不能留在后面那几页上
	d.bars = 1.0
	d.hard = true
	main.cinema._hush(true)
	main.cinema._process(0.05)
	main._leave_world()
	main.cinema._process(0.05)
	check(main.cinema.cine == null and main.hud.modulate.a == 1.0 and main.sysmenu.visible, "街撤了，黑边跟着撤")
	print("✓ 剧情镜头：分镜、切换、还镜头、换景" if fails == 0 else "剧情镜头：%d 处不对" % fails)
	quit(1 if fails > 0 else 0)


## 表里写的都认得，内容里的每一句都派得出
func _tables() -> void:
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var scenes := {}
	for s: Dictionary in c.map.scenes:
		scenes[str(s.id)] = float(s.width) / 100.0
	for k: String in Director.PLANS:
		for cut: Array in Director.PLANS[k].cuts:
			check(Shots.has(str(cut[0])), "PLANS.%s 的镜头 %s 没有" % [k, cut[0]])
	for k: String in Plan.PLAYS:
		if k in ["tell", "tell_far"]:
			continue  # 亲口告诉 TA：谁来演由那一道关定（client/tests/unit_tell.gd）
		check((c.drama.list as Dictionary).keys().any(func(id: String) -> bool: return id.begins_with(k)), "PLAYS.%s 对不上哪件重场戏" % k)
		var p := Plan.play_of(k)
		var at := str(p.set.get("scene", ""))
		check(at in ["", Plan.HOME] or scenes.has(at) and float(p.set.x) > 1.3 and float(p.set.x) < scenes[at] - 1.3, "PLAYS.%s 的景 %s 不对" % [k, at])
		for part: String in ["before", "after"]:
			var rows: Variant = p.get(part, [])
			for row: Array in (Plan.PLAYS[rows][part] if rows is String else rows):
				check(row[1] == "" or Shots.has(str(row[1])), "%s 的镜头 %s 没有" % [k, row[1]])
				for f: String in (row[4] if row.size() > 4 else {}).values():
					check(f == "" or Drama.has(f), "%s 的神气 %s 没有" % [k, f])
	# 每件事头一句一定有镜头（不能是「接着上一个」）
	for id: String in c.drama.list:
		var p := Plan.play_of(id)
		for part: String in ["before", "after"]:
			for who: String in ["", "me", "ta"]:
				for t: String in ["随便一句", "翻过来，写着你的名字。", "你敲了三下。"]:
					var got := Plan.pick(p, part, 0, 4, {"t": t}, who)
					if str(got[0]) == "" and part == "after" and t.begins_with("翻"):
						continue       # 「翻过来」从来不是头一句
					check(str(got[0]) != "", "%s %s 头一句没有镜头（%s）" % [id, part, t])
	# 最后一个傍晚：从头到尾一个全景，不推
	for id: String in ["ls_evening", "ls_evening_wed", "ls_evening_shut"]:
		for part: String in ["before", "after"]:
			for i in 3:
				var got := Plan.pick(Plan.play_of(id), part, i, 3, {"t": "「回见。」你说。"}, ["", "me", "ta"][i])
				check(str(got[0]) in ["plain", ""] and (got[3] as Dictionary).is_empty(), "%s 不该切到 %s" % [id, got[0]])
	check(not Shots.TABLE.plain.has("push") and not Shots.TABLE.plain.has("turn"), "平常的全景不推、不绕")
	# 念信停在听的人脸上
	var dig := Plan.play_of("s7_dig")
	check(Plan.pick(dig, "after", 3, 9, {"t": "信", "v": "mei"}, "ta").slice(0, 2) == ["read", "me"], "TA 写的信，看着我的脸")
	# 切在小节的头一拍：不管这会儿走到哪儿，留的秒数加上去都落在小节头上
	for bar: float in [1.82, 2.4, 3.64]:
		for k in 10:
			var left := bar * (k + 0.5) / 10.0
			for n: float in [1.0, 1.5, 2.0]:
				var hold := Director.on_bar(n, bar, left)
				check(absf(fmod(hold - left + bar * 8.0 + 0.001, bar)) < 0.01, "没切在小节头上")
				check(hold > bar * (n - 0.56) and hold < bar * (n + 0.56), "留得太长太短：%.2f 小节要 %.1f" % [hold / bar, n])
