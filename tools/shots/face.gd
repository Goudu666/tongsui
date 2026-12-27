extends SceneTree
## 界面快照（12-22 重做界面时写的）：只开要看的那几页，比 ui.gd、run.sh 快。
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 \
##     --script res://../tools/shots/face.gd -- --out=<目录> [--only=title,lobby,intro,birth,roll,legacy,hud,event,piece,gate,reveal,after,day,goal,growth,skills,letter,promise,habit,focus,wish,gone,photo,book,menu,stage,era] [--flat] [--notch=96]
## --flat：河畔里用平面图（软件渲染的机器上快得多）。数据是假的，形状和服务器发来的一样。

var out_dir := "user://shots"
var only: Array = []
var main: Node
const JUNIOR := {"id": "m_junior", "title": "小升初", "age": 12, "turns": 14, "lines": [
	{"id": "key", "text": "去重点班", "by": "心智", "unit": "分", "have": 58, "need": 64, "ok": false}]}


func _initialize() -> void:
	load("res://scripts/world3d/stage3d.gd").mode = "on"  # 软件渲染慢，别让「自动」把 3D 关了
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
		if a == "--flat":
			load("res://scripts/world3d/stage3d.gd").mode = "off"
		if a.begins_with("--notch=") and float(a.trim_prefix("--notch=")) > 0.0:
			var n := float(a.trim_prefix("--notch="))
			load("res://scripts/ui/kit.gd").safe_override = Vector2(n, n)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wants(id: String) -> bool:
	return only.is_empty() or only.has(id)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout
	for i in 3:
		await process_frame


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _run() -> void:
	var cfg := ConfigFile.new()
	for k in ["walk", "story", "slot", "wait", "together", "gate", "need", "night", "day", "goal"]:
		cfg.set_value("tips", k, true)
	cfg.save("user://guide.cfg")
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.4)
	main = current_scene
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	if _wants("title"):
		await _wait(2.6)
		await _snap("title")
	if _wants("lobby"):
		_fake_album("a")
		main.lobby.show_solo()
		await _wait(1.0)
		await _snap("solo")
		var fake: Node = load((get_script() as Script).resource_path.get_base_dir().path_join("fake_net.gd")).new()
		main.add_child(fake)
		fake.lifelines.connect(main.lobby.on_lifelines)
		main.net = fake
		main.lobby.show_online()
		await _wait(1.0)
		await _snap("lobby")
		main.lobby.on_net_created("482913", "demo")
		await _wait(1.0)
		await _snap("code")
		main.net = null
		fake.queue_free()
	if _wants("intro"):
		main.fx.era_cards(main.guide.intro_pages())
		await _wait(1.6)
		await _snap("intro")
		for i in 3:
			main.fx._close_era()
			await _wait(1.6)
			await _snap("intro_%d" % (i + 2))
		main.fx.dismiss()
		await _wait(0.9)
		main.fx.era_cards([load("res://scripts/ui/era.gd").specs([{"kicker": "七十年代", "title": "知青下乡", "text": "红榜贴在街道办门口，念到名字的，第二天就去领棉大衣。", "hit": "你抬头找了三遍，没有你。", "color": main.P.QING}])])
		await _wait(1.6)
		await _snap("era")
		main.fx.dismiss()
		await _wait(0.9)
	if _wants("birth"):
		await _roll(true)
	if _wants("roll"):
		await _roll()
	if _wants("legacy"):
		await _legacy()
	if _wants("book"):
		main._show_portraits()
		await _wait(1.6)
		await _snap("book")
		main.screen.get_child(0).closed.emit()
		await _wait(0.3)
	if _wants("menu"):
		main.sysmenu.open()
		await _wait(0.9)
		await _snap("menu")
		main.sysmenu.close()
	if _wants("stage"):
		main.fx.stage_card("12 岁", "少年", main.P.INK)
		while not main.fx._back.visible:
			await process_frame
		await _wait(0.9)
		await _snap("stage")
		while main.fx.is_busy():
			await process_frame
		main.fx.chapter_card("第三章", "放学以后", "天黑得早了，楼道里的灯总有一盏是坏的。", "● ● ● ○ ○ ○ ○", "12 岁", 0.8, "", 3)
		while not main.fx._back.visible:
			await process_frame
		await _wait(0.9)
		await _snap("chapter")
		while main.fx.is_busy():
			await process_frame
		main.fx.chapter_card("第一章", "同一年", "城里两处人家，同一年添了孩子。", "● ○ ○ ○ ○ ○ ○", "", 2.4, "新去处 大杂院、楼下", 0, ["yard", "villa"])
		while not main.fx._back.visible:
			await process_frame
		await _wait(0.9)
		await _snap("chapter_1")
		await _wait(3.4)
	for id in ["album", "pause", "hud", "event", "piece", "mirror", "gate", "reveal", "after", "day", "goal", "growth", "skills", "letter", "promise", "habit", "focus", "wish", "gone", "photo"]:
		if _wants(id):
			await _world()
			break
	quit()


## 第二世的投胎页（页头、家业、老物件），和结局页底下的「留给河畔里」「再来一世」
func _legacy() -> void:
	var fams: Array = main.content.families
	var tals: Array = main.content.talents
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.life = {"phase": "roll", "turn": 0, "life": 2,
		"legacy": {"lives": 1, "families": {}, "heirlooms": [], "past": [{"life": 1, "pair": "e_neighbors", "close": 71, "memories": [],
			"persons": {"qing": {"name": "小满", "diedAtAge": 79}, "mei": {"name": "阿蘅", "diedAtAge": 81}}}]},
		"rolls": {
			"qing": {"familyId": fams[0].id, "talentId": tals[0].id, "stats": {"body": 6, "mind": 5, "charm": 4, "luck": 3}, "confirmed": false, "rerollsLeft": 3,
				"house": 1, "offer": ["h_whistle", "h_books", "h_tiger_shoes"], "heirloomId": "h_whistle"},
			"mei": {"familyId": fams[1].id, "talentId": tals[1].id, "stats": {"body": 4, "mind": 5, "charm": 6, "luck": 3}, "confirmed": false, "rerollsLeft": 2,
				"house": 0, "offer": ["h_erhu", "h_candy_box", "h_mug"], "heirloomId": "h_erhu"}}}
	main.roll.show_roll()
	await _wait(0.5)
	while main.fx.is_busy():
		main.fx._era_tap_at = 0.0
		main.fx.dismiss()
		await _wait(0.4)
	await _wait(1.0)
	await _snap("legacy_roll")
	_bottom()
	await _wait(0.4)
	await _snap("legacy_roll2")
	var fake: Node = load((get_script() as Script).resource_path.get_base_dir().path_join("fake_net.gd")).new()
	main.add_child(fake)
	fake.server_protocol = 3
	main.net = fake
	main.life = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir().path_join("ending_sample.json")))
	main.life["abode"] = {"qing": "yard", "mei": "villa"}
	main.life.persons.qing["familyId"] = "niu"
	main.life.ending["later"] = {"qing": 3, "mei": 3}
	main.life["left"] = {"qing": "h_whistle", "mei": "h_erhu"}
	main.life["again"] = {"qing": false, "mei": true}
	main.legacy.on_protocols({"qing": 3, "mei": 3})
	_fake_album()
	main.ending.show_ending()
	await _wait(1.4)
	await _snap("ending")
	_bottom()
	await _wait(0.4)
	await _snap("legacy_end")
	main.ending.show_ending_page()
	await _wait(1.0)
	await _snap("summary")
	_bottom()
	await _wait(0.4)
	await _snap("summary2")
	main.net = null
	fake.queue_free()


func _bottom() -> void:
	if main.body == null:  # 长卷那页自己横着拖，没有竖着滚的一栏
		return
	var sc := main.body.get_parent().get_parent() as ScrollContainer
	if sc != null:
		sc.scroll_vertical = 100000


func _roll(birth := false) -> void:
	main.life = {"phase": "roll", "turn": 0}
	var fams: Array = main.content.families
	var tals: Array = main.content.talents
	var poor: Dictionary = fams.filter(func(f: Dictionary) -> bool: return int(f.tier) == 0)[0]
	var rich: Dictionary = fams.filter(func(f: Dictionary) -> bool: return int(f.tier) == 4)[0]
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.life = {"phase": "roll", "turn": 0, "cohort": {"id": "c60", "name": "六十年代", "note": "粮本和户口本夹在一块儿，全楼就一台电视。"}, "rolls": {
		"qing": {"familyId": poor.id, "talentId": tals[0].id, "stats": {"body": 6, "mind": 8, "charm": 4, "luck": 7}, "confirmed": false, "rerollsLeft": 2},
		"mei": {"familyId": rich.id, "talentId": tals[1].id, "stats": {"body": 5, "mind": 5, "charm": 9, "luck": 3}, "confirmed": true, "rerollsLeft": 0}}}
	main.life.rolls.qing["home"] = {"tier": 0, "rank": "末等", "name": "赤贫", "place": "大杂院", "map": "yard", "line": "一间小房住一家人，下雨天拿盆接水。"}
	main.life.rolls.mei["home"] = {"tier": 4, "rank": "头等", "name": "富贵", "place": "小洋楼", "map": "villa", "line": "三层小楼带花园，做饭的阿姨先叫你吃。"}
	main.roll.show_roll()
	await _wait(0.5)
	while main.fx.is_busy():
		main.fx._era_tap_at = 0.0
		main.fx.dismiss()
		await _wait(0.4)
	var page: Variant = main.roll.birth  # 上一回那张已经放掉了，不能写死类型
	if birth:
		# 按住往里推，一段一段出：两扇门、金光从门缝里炸出来、门开了、「富贵」、两家并排
		page.set_process(false)
		var want := {"door": 1.2, "gold": 11.2, "open": 12.2, "rich": 15.6, "both": 20.5}
		for id in want:
			while page._t < want[id]:
				page._me(page._t > 0.8)
				page.advance(1.0 / 30.0)
			await _wait(0.2)
			await _snap("birth_" + id)
	if is_instance_valid(page):
		page.queue_free()
	await _wait(1.0)
	if not birth:
		await _snap("roll")


func _world() -> void:
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	for r in ["qing", "mei"]:
		main.world.actors[r].display_name = main.names[r]
	main.toast.visible = false
	await _wait(1.0)
	main.offline_preview = false
	main.life = {"turn": 17}
	var theirs: Dictionary = JUNIOR.duplicate(true)
	theirs.lines[0].have = 66
	theirs.lines[0].ok = true
	var duty := {"label": "上学", "spot": "school_gate", "arrive": [420, 540], "until": 930, "done": false, "open": true}
	main.last_world = {"minute": 390.0, "slot": 0, "ready": {"qing": false, "mei": true}, "playing": false, "rest": false,
		"needs": {"qing": {"hunger": 22, "energy": 81, "mood": 64, "clean": 47}}, "money": {"qing": 12}, "bond": {"sync": 14, "close": 46},
		"goals": {"qing": JUNIOR.duplicate(true), "mei": theirs},
		"stats": {"qing": {"body": 6.2, "mind": 5.8, "charm": 4.1, "luck": 5.0}, "mei": {"body": 4.4, "mind": 6.6, "charm": 6.9, "luck": 3.0}},
		"eff": {"qing": 1.1, "mei": 0.9}, "story": {"chapter": 2, "title": "同桌", "next": "下午，校门口"},
		"tracks": {"qing": {"id": "primary", "label": "上小学", "duty": duty}, "mei": {"id": "primary", "label": "上小学", "duty": duty}}}
	main.world.duties = {"qing": duty, "mei": duty}
	main._stage_shown = "childhood"
	main.world.set_stage("childhood")
	main.world.set_minute(462.0)
	main._refresh_hud()
	main._partner_online = true
	main.world.actors.mei.doing = "study"
	main.world.actors.mei.action_label = "写作业"
	var me: Node2D = main.world.me()
	me.position = Vector2(1610, 720)
	me.walk_target = me.position
	if _wants("album"):
		_fake_album()
		main.sysmenu.open()
		await _wait(1.4)
		await _snap("pause_album")
		main.sysmenu.open_album()
		await _wait(1.4)
		await _snap("album_last")
		for i in main.sysmenu.album.pages.size():
			main.sysmenu.album.show_page(i)
			await _wait(1.2)
			await _snap("album_%d" % (i + 1))
		main.sysmenu.album.close()
		main.sysmenu.close()
		await _wait(0.4)
	if _wants("pause"):
		main.sysmenu.open()
		await _wait(1.4)
		await _snap("pause")
		main.sysmenu.close()
		await _wait(0.4)
	if _wants("hud"):
		await _wait(1.6)
		await _snap("hud")
		main.hud.needs = {"hunger": 100.0, "energy": 60.0, "mood": 90.0}  # 吃了顿饭：补上的那一截亮一下
		await _wait(0.45)
		await _snap("hud_refill")
		main._toast("同框 · 「俩鸡蛋，多放葱花。」你们说的是同一句。")
		main.toast.visible = true
		await _wait(0.6)
		await _snap("toast")
		main._toast("今天是六一。学校门口卖气球的比家长还多，阿蘅说她在最前头那一排，让你早点去占地方。")
		main.banner.visible = true
		await _wait(0.6)
		await _snap("toast_long")
		main.banner.visible = false
	var ev: Dictionary = {}
	for e in main.content.events:
		if e.get("options", []).size() == 3 and str(e.get("text", "")).length() > 40:
			ev = e
			break
	if _wants("event"):
		main.cards.on_event_started({"event": {"roles": ["qing"], "eventId": ev.id, "kind": "solo"}})
		await _wait(1.0)
		await _snap("event")
	if only.has("piece"):  # 几十年后又碰上的那一件：画、书、诗、歌各一张（pursuit/keepsake.gd）
		main.snaps.DayAlbum.line = "shots"
		for it: Array in [
			["pb_m_price", 45, {"id": 901, "p": "paint", "m": "building", "tag": "crayon", "title": "咱们楼", "age": 8, "q": 34, "by": "qing", "at": "x|0|autumn|1010|1"}],
			["pb_y_crack", 24, {"id": 902, "p": "paint", "m": "ta", "tag": "portrait", "title": "不像", "age": 15, "q": 62, "by": "qing", "at": "x|0|autumn|1010|1"}],
			["rb_o_dark", 70, {"id": 903, "p": "read", "m": "lamp", "tag": "book", "title": "灯塔上的猫", "age": 9, "q": 40, "by": "qing"}],
			["rb_m_homework", 41, {"id": 904, "p": "read", "m": "cabbage", "tag": "poem", "title": "白菜", "age": 17, "q": 70, "by": "qing"}],
			["mu_y_rope", 23, {"id": 905, "p": "guitar", "m": "knock", "tag": "song", "title": "敲三下", "age": 19, "q": 70, "by": "qing"}],
			["sp_pp_owe_m", 48, {"id": 0, "p": "pingpong", "m": "", "tag": "foe", "title": "小葵", "age": 9, "won": [17, 21], "by": "qing"}],
			["sp_b_ward", 65, {"id": 0, "p": "badminton", "m": "", "tag": "foe", "title": "图书馆宁宁", "age": 12, "won": [4, 33], "by": "qing"}],
			["sp_b_paper", 45, {"id": 911, "p": "pingpong", "m": "", "tag": "beat", "title": "2 比 1 赢贺满", "age": 16, "q": 70, "by": "qing"}],
			["sd_sheet", 66, {"id": 906, "p": "study", "m": "stack", "tag": "sheets", "title": "半人高的卷子", "age": 10, "q": 88, "by": "qing"}],
			["sd_award", 42, {"id": 907, "p": "study", "m": "city", "tag": "award", "title": "市里竞赛的奖状", "age": 13, "q": 92, "by": "qing"}],
			["sd_stall", 36, {"id": 908, "p": "study", "m": "wrong", "tag": "notebook", "title": "一本错题本", "age": 8, "q": 60, "by": "qing"}],
			["wl_r_stall", 10, {"id": 909, "p": "read", "m": "across", "tag": "mybook", "title": "河对岸", "age": 44, "q": 88, "by": "qing", "life": 1}],
			["wl_p_left", 9, {"id": 910, "p": "paint", "m": "dusk", "tag": "oil", "title": "天擦黑", "age": 38, "q": 82, "by": "qing", "at": "x|0|autumn|1010|1", "life": 1}]]:
			var was: int = main.world.age
			main.world.age = it[1]
			main.cards.on_event_started({"event": {"roles": ["qing"], "eventId": it[0], "kind": "solo", "work": it[2].title, "piece": it[2]}})
			await _wait(4.0 if it[2].p == "paint" else 1.4)
			await _snap("piece_" + str(it[0]))
			main._close_modal()
			main.world.age = was
	if _wants("mirror"):
		main.cards.on_event_started({"event": {"roles": ["qing", "mei"], "eventId": ev.id, "kind": "mirror"}})
		await _wait(1.0)
		await _snap("mirror")
		for same in [true, false]:
			main.cards.show_mirror_result({"label": "7 岁 · 立夏", "events": {"qing": ev.id, "mei": ev.id},
				"choices": {"qing": ev.options[0].id, "mei": ev.options[0 if same else 1].id}, "shadow": [], "resonance": same,
				"text": "两个人谁也没看谁，手却伸向了同一边。" if same else "一个人在楼顶等了很久，另一个人已经在楼下了。"})
			await _wait(1.9)
			await _snap("mirror_same" if same else "mirror_apart")
	main._close_modal()
	if _wants("after"):
		main._on_log_entries({"entries": [{"kind": "solo", "label": "7 岁 · 立夏", "events": {"qing": ev.id, "mei": null}, "choices": {"qing": ev.options[0].id, "mei": null},
			"text": "你把那只鞋盒抱回了家，在阳台上给它留了一条缝。", "changes": {"qing": {"mood": 6}}}]})
		await _wait(1.0)
		await _snap("after")
		main._close_modal()
	if _wants("gate"):
		main.cards.on_event_started({"event": {"roles": ["qing", "mei"], "eventId": "m_junior", "kind": "milestone", "choices": {}, "swing": {"qing": 0.2, "mei": -0.1}},
			"locks": {"qing": {"key": "心智 60 分，线是 64 分"}, "mei": {}}})
		await _wait(1.0)
		await _snap("gate")
		main._close_modal()
		await _many()
	if _wants("reveal"):
		for same in [true, false]:
			main._on_log_entries({"entries": [{"kind": "milestone", "label": "12 岁 · 上学期", "events": {"qing": "m_junior", "mei": "m_junior"},
				"choices": {"qing": "normal", "mei": "normal" if same else "key"}, "shadow": [], "resonance": same, "text": "三点半，校门口，还是你们俩。" if same else "一个三点半放学，一个要上到五点。先出来的那个，在校门口的台阶上多坐了一会儿。",
				"results": {"qing": {"score": 60, "unit": "分", "grade": "过线", "line": 40, "option": "normal", "track": "junior"}, "mei": {"score": 65, "unit": "分", "grade": null, "option": "normal" if same else "key", "track": "junior" if same else "junior_key"}}}]})
			await _wait(4.0)
			await _snap("reveal_same" if same else "reveal_apart")
			main._close_modal()
	if _wants("day"):
		# 有相片的那天：两个人在一起写作业，等快门自己按
		var ta: Node2D = main.world.actors.mei
		ta.visible = true
		ta.position = main.world.me().position + Vector2(150, 0)
		ta.net_target = ta.position
		for a: Node2D in [main.world.me(), ta]:
			a.doing = "study"
			a.action_label = "写作业"
			a.together = true
		await _wait(2.0)
		print("相片 ", main.snaps.score, " ", main.snaps.frame())
		main._on_log_entries({"entries": [{"kind": "day", "label": "11 岁 · 立秋", "text": "这一天，你们在一张桌上写完了作业。",
			"gains": {"qing": {"mind": 0.21, "body": 0.04}, "mei": {"mind": 0.16}},
			"spent": {"qing": [{"f": 420, "t": 470, "l": "早饭"}, {"f": 480, "t": 705, "l": "上学"}, {"f": 735, "t": 925, "l": "上学"}, {"f": 940, "t": 1080, "l": "写作业", "tg": true}, {"f": 1120, "t": 1200, "l": "踢球"}],
				"mei": [{"f": 480, "t": 705, "l": "上学"}, {"f": 940, "t": 1080, "l": "写作业", "tg": true}]},
			"goal": {"qing": {"title": "小升初", "turns": 4, "line": "去重点班", "have0": 56, "have": 58, "need": 64, "unit": "分", "pace": 3, "ok": false},
				"mei": {"title": "小升初", "turns": 4, "line": "去重点班", "have0": 65, "have": 66, "need": 64, "unit": "分", "ok": true}}}]})
		main.snaps.DayAlbum.line = "shots"
		main.snaps.keep({"turn": 34, "label": "11 岁 · 立秋"}, 2)
		await _wait(1.4)
		await _snap("day")
		print("相册 ", main.snaps.DayAlbum.list(main.life))
		main._close_modal()
	if _wants("goal"):
		main.info.show_goal_detail()
		await _wait(1.0)
		await _snap("goal")
		main._close_modal()
	if _wants("growth"):
		var pts := []
		for i in 30:
			var st := "childhood" if i < 14 else "teen"
			pts.append([i, 3 + i * 0.5, st, 12.0 + i * 1.6, 10.0 + i * 1.9 + sin(i) * 2.0, 14.0 + i, 14.0 + i * 1.1, 16.0 + i * 1.7, 12.0 + i * 1.8])
		main.juice.journal.pts = pts
		main.juice.journal.stages = {"childhood": {"tg": 14, "res": 5, "ms": 2, "list": [{"a": 4, "t": "六一", "o": "站在最前头领唱", "ok": true}, {"a": 6, "t": "上小学", "o": "就近上", "ok": false, "gap": 3, "mt": "进重点小学"}]}, "teen": {"tg": 6, "res": 2, "ms": 1}}
		main.info.show_growth()
		await _wait(1.0)
		await _snap("growth")
		main._close_modal()
		main.fx.stage_card("12 岁", "少年", main.P.INK)
		while not main.fx._back.visible:
			await process_frame
		await _wait(3.0)
		await _snap("stage_report")
		while main.fx.is_busy():
			await process_frame
	if _wants("skills"):
		main.last_world.skills = {"qing": {"got": ["swim", "bike"], "open": {}, "use": {}}}
		main.info.show_skills()
		await _wait(1.0)
		await _snap("skills")
		main._close_modal()
		main.last_world.skills = {"qing": {"got": ["swim", "brush"], "open": {"learn_abacus": [2, 5, 0], "learn_run": [0, 6, 0], "learn_music_tea": [0, 8, 30], "learn_music": [0, 8, 120]}, "use": {"abacus": ["小升初", -4, "分"]}}}
		main.info.show_skills()
		await _wait(1.0)
		await _snap("skills_open")
		main._close_modal()
	if _wants("letter"):
		main._on_log_entries({"entries": [{"kind": "day", "label": "19 岁 · 春", "text": "这一天过去了。", "gains": {"qing": {"mind": 0.2}, "mei": {}},
			"spent": {"qing": [{"f": 480, "t": 705, "l": "上课"}], "mei": []},
			"post": [{"from": "mei", "to": "qing", "side": "away", "label": "19 岁 · 春", "lines": ["这边的风比河边的还大，晾出去的衣裳得拿两个夹子。", "食堂的馒头是方的。你要是来，我请你吃一个。"]}]}]})
		await _wait(1.2)
		await _snap("letter")
		main._close_modal()
	if _wants("promise"):
		main.promises.on_world({"promise": {"offer": {"stage": "childhood", "left": 3, "pick": {"qing": "sea", "mei": "door"}, "list": [
			{"id": "sea", "title": "去看一回海", "text": "长大了，一块儿去看一回海。", "how": "三十岁以前，两个人都到过海边", "due": 30, "by": true},
			{"id": "door", "title": "一直住对门", "text": "长大了谁也不搬走，还住对门。", "how": "三十岁那年，两个人都还住在楼里", "due": 30, "by": false}]}}})
		main.promises.open()
		await _wait(1.0)
		await _snap("promise")
		main._close_modal()
		for st in ["made", "kept", "missed"]:
			main.promises.show_entry({"label": "30 岁", "kind": "promise", "text": "长大了，一块儿去看一回海。", "promise": {"id": "sea", "title": "去看一回海", "state": st, "due": 30, "by": true, "made": 8}})
			await _wait(1.0)
			await _snap("promise_" + st)
			main._close_modal()
	if _wants("gone"):
		# 离世那一页：上头站着走的那个人
		var AfterMe: GDScript = load("res://scripts/ui/after_me.gd")
		var last: Dictionary = main.life.duplicate(true)
		last["memories"] = [{"title": "柳树底下", "turn": 72, "age": 70, "vivid": 3}]
		for who in ["qing", "mei"]:
			main.fx.era_cards([AfterMe.page(who, "qing", 75, last, main.names, main.content)])
			await _wait(1.6)
			await _snap("gone_" + who)
			main.fx._era_tap_at = 0.0
			main.fx.dismiss()
			await _wait(0.8)
	if _wants("habit"):
		main.last_world.habits = {"qing": {"got": [["legs", 1, 8], ["sweet", 0, 14]], "offer": {"stat": "mind", "tier": 1}}, "mei": {"got": [["fresh", 0, 7], ["laugh", 0, 9]], "offer": null}}
		main.last_world.fine = {"qing": {"body": 78.4, "mind": 61.2, "charm": 63.0}, "mei": {"body": 50.0, "mind": 70.0, "charm": 60.0}}
		main.world.age = 19
		main._refresh_hud()
		main.habits._shown = {"mind1": true}
		main.habits.on_world(main.last_world)
		await _wait(0.6)
		await _snap("habit_hud")
		main.habits.open()
		await _wait(1.0)
		await _snap("habit_pick")
		main._close_modal()
		main.habits.show_page()
		await _wait(1.0)
		await _snap("habit_page")
		main._close_modal()
		main.habits.show_entry({"label": "19 岁 · 春", "kind": "habit", "text": "不懂就问，一道题能追到楼下。", "habit": {"role": "qing", "id": "ask", "name": "爱问人", "lv": 0, "does": "搭伴做事，再多长 15%"}})
		await _wait(1.2)
		await _snap("habit_got")
		main._close_modal()
		main._on_log_entries({"entries": [{"kind": "day", "label": "38 岁 · 立夏", "age": 38, "turn": 60, "text": "这一天过去了。", "gains": {"qing": {}, "mei": {}}, "money": {"qing": 1.2, "mei": 0},
			"spent": {"qing": [{"f": 480, "t": 1080, "l": "上班"}], "mei": []}},
			{"kind": "habit", "label": "38 岁", "text": "同行的人总在后头喊，慢点儿走。", "habit": {"role": "qing", "id": "legs", "name": "腿脚快", "lv": 1, "does": "走路快 30%"}}]})
		await _wait(1.2)
		await _snap("habit_day")
		main._close_modal()
		main.juice._pop_circle("qing", [["起得早", "+50%", "hb"], ["爱问人", "+15%", "hb"]], 0.0)
		main.juice._pop_circle("mei", [["心智过了 60 ·", "开窍了", "tie"]], 0.0)
		await _wait(0.6)
		await _snap("habit_tags")
	if _wants("focus"):
		await _focus()
	if _wants("wish"):
		main.cards.show_wish({"label": "60 岁", "age": 60, "kind": "wish", "events": {}, "choices": {}, "text": "", "wish": {"role": "qing", "new": [
			{"title": "再去一回海边", "from": "八岁那年拉的钩，一直没去成。"}, {"title": "把老楼的门牌找回来", "from": "拆楼那天你没赶上。"}]}})
		await _wait(1.0)
		await _snap("wish")
		main.cards.show_wish({"label": "80 岁", "age": 80, "kind": "wish", "events": {}, "choices": {}, "text": "", "wish": {"role": "qing", "of": "mei", "new": [
			{"id": "chess", "title": "把那盘棋下完", "from": "棋摊上那盘棋，摆了半辈子。"}]}})
		await _snap("wish_took")
		main.cards.show_wish({"label": "80 岁", "age": 80, "kind": "wish", "events": {}, "choices": {}, "text": "最后一个子落下去，对面那把椅子空着。", "wish": {"role": "qing", "of": "mei", "id": "chess", "title": "把那盘棋下完", "alone": true, "count": [2, 4]}})
		await _snap("wish_paid")
		main._close_modal()
	if _wants("photo"):
		main.sysmenu._open_studio()
		await _wait(1.2)
		await _snap("finder")
		await main.sysmenu.studio._take()
		await _wait(1.2)
		await _snap("photo")


## 心思：定的那张卡（小时候五样、大了七样）、照着过的街面、岔口、要回来的那一段、自己翻的收工页
func _focus() -> void:
	var ui: Control = main.focus
	main.net = load((get_script() as Script).resource_path.get_base_dir().path_join("fake_net.gd")).new()
	main.add_child(main.net)
	var v := {"id": "body", "due": true, "on": true, "auto": false, "x": 0, "ask": null, "can": ["study", "body", "people", "you", "free"],
		"aim": {"study": {"gate": "小升初", "line": "去重点班", "have": 58, "to": 76, "need": 74}, "people": {"gate": "小升初", "line": "文艺特长", "have": 41, "to": 55, "need": 60}},
		"last": {"id": "body", "from": 6, "to": 9, "n": 9, "d": {"mind": 0.3, "body": 2.1, "charm": 0.4}, "close": 5, "top": "踢球", "tg": 900}}
	main.last_world.focus = {"qing": v, "mei": {"id": "people", "due": false}}
	main.world.age = 9
	ui.on_world(main.last_world)
	ui.open()
	await _wait(1.0)
	await _snap("focus_pick")
	main._close_modal()
	v.merge({"id": "earn", "can": ["study", "body", "people", "you", "earn", "craft", "home", "free"], "last": {"id": "study", "from": 22, "to": 26, "n": 4, "d": {"mind": 0.6, "body": -0.2, "charm": 0.1}, "close": 3, "top": "看书", "tg": 200},
		"aim": {"study": {"gate": "挑大梁", "line": "熬了这些年，升了一级", "have": 78, "to": 88, "need": 86}, "earn": {"gate": "安个家", "line": "买下一间小的", "have": 42, "to": 77, "need": 90}}}, true)
	main.last_world.focus.mei.id = "home"
	main.world.age = 31
	ui.on_world(main.last_world)
	ui.open()
	await _wait(1.0)
	await _snap("focus_pick_grown")
	main._close_modal()
	main.world.age = 9
	v.merge({"id": "study", "due": false, "auto": true, "x": 12}, true)
	ui.on_world(main.last_world)
	await _wait(0.8)
	await _snap("focus_auto")
	v.ask = {"n": 1, "act": "踢球"}
	ui.on_world(main.last_world)
	await _wait(0.4)
	await _snap("focus_ask")
	v.merge({"auto": false, "ask": null}, true)
	ui.on_world(main.last_world)
	await _wait(0.6)
	await _snap("focus_mine")
	v.auto = true
	ui.on_world(main.last_world)
	main._on_log_entries({"entries": [{"kind": "day", "label": "9 岁 · 立夏", "age": 9, "turn": 24, "text": "这一天过去了。", "gains": {"qing": {"mind": 0.4, "body": 0.1}, "mei": {"charm": 0.3}}, "money": {"qing": 1.2, "mei": 0},
		"spent": {"qing": [{"f": 480, "t": 930, "l": "上学"}, {"f": 960, "t": 1080, "l": "写作业"}], "mei": [{"f": 480, "t": 930, "l": "上学"}]},
		"goal": {"qing": {"title": "小升初", "turns": 4, "line": "去重点班", "unit": "分", "have0": 62, "have": 65, "need": 74, "ok": false, "pace": 3, "crossed": []}}}]})
	main.modal_body.add_child(Label.new())
	main.modal_body.get_child(-1).custom_minimum_size.y = 420  # 撑长：看按钮钉在底下的时候那条线跟不跟
	await _wait(2.4)
	await _snap("focus_day")
	main._close_modal()


## 假装这一世留下了几张相片：拿章首的画裁几块
func _fake_album(on := "shots") -> void:
	var Album: GDScript = main.snaps.DayAlbum
	Album.line = on
	for it in [[1, 2, "3 岁 · 立夏", 0.17], [2, 20, "7 岁 · 立秋", 0.1], [2, 34, "11 岁 · 立冬", 0.3], [3, 40, "13 岁 · 上半年", 0.15], [3, 43, "15 岁 · 上半年", 0.3], [3, 46, "16 岁 · 下半年", 0.05]]:
		var img: Image = (load("res://art/keyart/ch%d.jpg" % it[0]) as Texture2D).get_image()
		img.decompress()
		Album.keep(main.life, img.get_region(Rect2i(int(it[3] * 1200.0), 0, 640, 360)), it[0], it[1], 2, it[2])


func _many() -> void:
	var ev: Dictionary = main.events_by_id.get("m_job", {})
	var locks := {}
	var hooks := {}  # 走了会破掉拉过的钩
	var lines := []
	var k := 0
	for o in ev.get("options", []):
		if o.has("min") and float(o.min) > 0.0:
			var need := int(round(float(o.min) * 10.0))
			var have: int = need + [-6, 3, 4, 8, -11, 1][k % 6]
			lines.append({"id": o.id, "text": o.text, "by": "心智", "unit": "分", "have": have, "need": need, "ok": false})
			if have - 2 < need:
				locks[o.id] = "心智 %d 分，线是 %d 分" % [have - 2, need]
			k += 1
		if hooks.is_empty() and o.has("min") and not locks.has(o.id):
			hooks[o.id] = "住得近一点"
	var g := {"id": "m_job", "title": ev.get("title", ""), "turns": 0, "lines": lines}
	main.last_world.goals = {"qing": g, "mei": g}
	main.cards.on_event_started({"event": {"roles": ["qing", "mei"], "eventId": "m_job", "kind": "milestone", "choices": {}, "swing": {"qing": -0.2, "mei": 0.1}}, "locks": {"qing": locks, "mei": {}}, "hooks": {"qing": hooks, "mei": {}}})
	await _wait(1.0)
	await _snap("gate_many")
	main._toast("纸带上的事先放一放：对面楼的灯亮到半夜，你俩隔着窗户比了个手势，谁也没看懂谁的。")
	main.toast.visible = true
	await _wait(0.5)
	await _snap("gate_many_toast")
	main._close_modal()
