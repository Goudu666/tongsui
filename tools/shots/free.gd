extends SceneTree
## 爱好的界面快照（docs/PURSUITS.md）：入口、挑的那页、做着的样子、过一轮飘的字、升级、做成东西、TA 想走。
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 60 \
##     --script res://../tools/shots/free.gd -- --out=<目录> [--flat] [--notch=96] [--only=entry,first,pick,doing,round,level,made,paint,ask,wall,ring,knock,home,pingpong,badminton,sing,huqin,idle,together,work,ahead,fork,shop,cook,grow,chess,photo,ink,dance]
## 数据是假的，形状和服务器发来的一样；爱好和做法是真内容。

var out_dir := "user://shots"
var only: Array = []
var main: Node
var pursuit := {"guitar": [3, 42, 0], "paint": [4, 71, 0], "read": [1, 20, 0]}


func _initialize() -> void:
	load("res://scripts/world3d/stage3d.gd").mode = "on"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
		if a == "--flat":
			load("res://scripts/world3d/stage3d.gd").mode = "off"
		if a.begins_with("--notch="):
			var n := float(a.trim_prefix("--notch="))
			load("res://scripts/ui/kit.gd").safe_override = Vector2(n, n)
	DirAccess.make_dir_recursive_absolute(out_dir)
	load("res://scripts/pursuit/free_first.gd").seen_all = true  # 全摆着；头一回什么样拍 first
	_run()


func _wants(id: String) -> bool:
	return only.is_empty() or only.has(id)


## 等着的时候不画（没有显卡的机器上画一帧要一秒多），出图前头五帧再画。
## 得带 --fixed-fps 60：不画的帧极短，不带的话一眨眼就过完了。哪天游戏里用了 GPU 粒子就得把这个开关去掉
func _wait(sec: float) -> void:
	RenderingServer.render_loop_enabled = false
	await create_timer(sec).timeout
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await process_frame


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _spot(id: String) -> Array:
	for sp in main.content.map.spots:
		if str(sp.id) == id:
			return sp.at
	return [1610, 720]


## 盼头：和服务器 part_aims.ts 的 view、reply 一个样子
const AIMS := {
	"qing": {"now": ["lv:guitar:4", "再练一级：边弹边唱", 62, 6, "", ["guitar", "mu_gt_chord"], 0], "years": ["mk:guitar:request", "吉他：点来点去那一首", 38, 21, "", ["guitar", "mu_gt_busk"], 0], "life": ["al_songs", "写够二十首自己的歌", 58, 130, "7/20", ["guitar", "mu_gt_chord"], 1]},
	"mei": {"now": ["wip:read:car", "八号车厢", 70, 3, "", ["read", "rd_novel"], 0], "years": ["mk:read:board", "读书：黑板报一角", 20, 40, "", ["read", "rd_novel"], 0], "life": ["al_tongsui", "写完一本《同岁》", 12, 300, "", ["read", "rd_novel"], 0]}}
const AIM_POOL := {
	"now": [["wip:paint:postman", "传达室的大爷", 66, 2, "", ["paint", "pt_face"], 0], ["wip:guitar:callus", "左手的茧", 60, 2, "", ["guitar", "mu_gt_chord"], 0], ["lv:paint:5", "再练一级：画歌的封面", 71, 5, "", ["paint", "pt_face"], 0], ["lv:read:2", "再练一级：看小说", 20, 6, "", ["read", "rd_know"], 0]],
	"years": [["mk:paint:opening", "画画：头一天出摊", 30, 38, "", ["paint", "pt_face"], 0], ["lv:guitar:5", "吉他 5 级：弹给 TA 听", 22, 24, "", ["guitar", "mu_gt_busk"], 0], ["mk:read:night", "读书：夜班", 12, 21, "", ["read", "rd_know"], 0]],
	"life": [["al_shed", "带一支自己的乐队", 11, 170, "", ["guitar", "mu_gt_busk"], 0], ["al_wall", "十二个岁数都画过", 25, -1, "3/12", ["paint", "pt_face"], 0], ["al_everyone", "给二十个人画过像", 19, 120, "3/20", ["paint", "pt_face"], 0], ["al_both", "两个人做成二十四样", 8, 176, "2/24", null, 0], ["al_five", "六样都拿得起来", 34, 160, "", ["read", "rd_know"], 0], ["al_tongsui", "写完一本《同岁》", 3, 250, "", ["read", "rd_know"], 0]]}
var aims := {}
var part_master := {}
var part_work := {}
var home_part := {}
var pair_part := {}
var ta_off := 150   ## TA 站在我旁边多远

func _world(free: Dictionary, act: Variant = null, spot := "", ta: Variant = null) -> void:
	var at := _spot(spot) if spot != "" else [1610, 720]
	var w := {"tick": int(main.last_world.get("tick", 0)) + 2, "minute": 1000.0, "slot": 3, "ready": {"qing": false, "mei": false}, "playing": false, "rest": true, "event": null,
		"actors": {"qing": {"x": at[0], "y": at[1], "act": act, "spot": spot if spot != "" else null, "sleep": false}, "mei": {"x": at[0] + ta_off, "y": at[1], "act": ta, "spot": null, "sleep": false}},
		"needs": {"qing": {"hunger": 72, "energy": 58, "mood": 81}}, "money": {"qing": 46}, "bond": {"sync": 30, "close": 58},
		"goals": {"qing": null, "mei": null}, "stats": {"qing": {"body": 4.1, "mind": 5.6, "charm": 6.3, "luck": 5.0}, "mei": {"body": 4.4, "mind": 6.6, "charm": 6.9, "luck": 3.0}},
		"fine": {"qing": {"body": 41.2, "mind": 56.4, "charm": 63.7}}, "eff": {"qing": 1.1, "mei": 0.9}, "story": {"chapter": 3, "title": "长个子", "next": {"qing": null, "mei": null}},
		"tracks": {"qing": {"id": "high", "label": "上高中"}, "mei": {"id": "high", "label": "上高中"}},
		"free": free, "pursuit": {"qing": pursuit, "mei": {"guitar": [5, 10, 0], "read": [2, 0, 0]}}, "part_work": part_work}
	if not free.is_empty():
		w["part_aims"] = AIMS.merged(aims, true)
	if not part_master.is_empty():
		w["part_master"] = part_master
	if not home_part.is_empty():
		w["part_home"] = home_part
	if not pair_part.is_empty():
		w["part_pair"] = pair_part
	main._on_world_state(w)


## 工作那页（docs/WORK.md）：手上的活、换一行、开店、点第二下、自己有店
func _work() -> void:
	main.world.age = 29
	main.life.persons.qing.merge({"flags": ["uni", "job_desk", "rank1", "pl_music_5", "pu_study_5", "sk_cook", "pu_read_5"], "money": 34.0}, true)
	pursuit = {"office": [6, 45, 0], "guitar": [6, 20, 0], "read": [5, 10, 0], "study": [5, 2, 0], "shop": [5, 30, 0], "chef": [6, 40, 0]}
	var office := {"id": "office", "lv": 6, "title": "拿得了主意", "r": [6, 8, 3], "foe": 7, "rev": 12, "perf": 74, "stars": 2, "grade": "good", "hot": true, "seat": "open", "task": ["wk_of_draft", 1, 3], "great": ["不收票的公园", 3, 9, 14, "树苗到了，来领树的排到了桥上。"], "done": ["office0", "chef1"]}
	var ta := {"id": "chef", "lv": 4, "title": "能炒员工饭了", "r": [3, 5, 4], "foe": 4, "rev": 20, "perf": 40}
	part_work = {"qing": office, "mei": ta}
	var f := _doing(null, 7)
	f.who.qing.merge({"id": "office", "way": "wk_of_books", "make": ["平了的一本账", 40, 8]}, true)
	f["knock"] = {"role": "qing", "id": "wk_b3", "part": "work", "who": "孙姐", "text": "孙姐又端来红烧肉，说家里孩子要考中学了。", "options": ["晚上去给讲题", "把自己的笔记带来"]}
	_world(f, "study", "office_desk")
	await _wait(6.0)
	await _snap("work_doing")
	f.erase("knock")
	for x in [["review", {"head": "季度考评", "rate": 5, "title": "优", "text": "处长念到你名字，停了一下，说往这个标准看齐。", "q": 60}], ["seat", {"head": "先坐上了", "title": "靠窗那间屋", "text": "钥匙是处长给的。小宋帮你把文件搬进去，搬了四趟。", "q": 60}]]:
		f.who.qing.merge({"k": int(f.who.qing.k) + 1, "last": {"xp": 14.0, "s": {"mind": 0.02}, "money": 2.0, "say": "", "made": x[1]}}, true)
		_world(f, "study", "office_desk")
		await _wait(1.4)
		await _snap("work_" + x[0])
		await _wait(7.0)
	var h: Control = main.hobby
	h._line = "work"
	h.open()
	h._line = "work"
	h._fill()
	await _wait(0.8)
	await _snap("work_page")
	var w: RefCounted = h.part("work")
	part_work.qing["known"] = [["office", 0, 5], ["office", 1, 3], ["build", 0, 2]]
	for x in [["jobs", []], ["shops", []], ["past", []], ["jobs", ["hire", "chef"]]]:
		w.tab_at = x[0]
		w.sure = x[1]
		h._fill()
		await _wait(0.6)
		await _snap("work_" + (x[0] if x[1].is_empty() else "sure"))
	w.tab_at = ""
	w.sure = []
	part_work = {"qing": {"id": "med", "lv": 10, "title": "院长", "path": "lead", "r": [10, 10, 7], "foe": 9, "rev": 20, "perf": 88, "stars": 5, "seat": "me", "pupil": ["小秋", 2], "taught": 1}}
	pursuit["med"] = [10, 0, 0]
	main.life.persons.qing.flags = ["job_med", "rank1"]
	_world(_doing(null, 7), "study", "office_desk")
	await _wait(0.4)
	h._fill()
	await _wait(0.6)
	await _snap("work_top")
	main._close_modal()


## 前头的人（docs/WORK.md 第 3e 节）：刚听说、赶上三位、都赶上了
func _ahead() -> void:
	main.world.age = 44
	main.life.persons.qing.merge({"flags": ["job_med", "rank1"], "money": 34.0}, true)
	var h: Control = main.hobby
	for x in [["first", 8, [0, 60, 2, 0, 0]], ["mid", 10, [3, 35, 1, 0, 0]], ["all", 10, [5, 40, 0, 7, 0]]]:
		part_work = {"qing": {"id": "med", "lv": x[1], "path": "lead", "r": [10, 9, 7], "foe": 8, "rev": 20, "perf": 88, "stars": 5, "seat": "me", "ahead": x[2]}}
		pursuit = {"med": [x[1], 40, 0]}
		_world(_doing(null, 7), "study", "office_desk")
		await _wait(0.4)
		h._line = "work"
		h.open()
		h._line = "work"
		h._fill()
		await _wait(0.6)
		await _snap("ahead_" + x[0])
		main._close_modal()


## 六级那天挑的两条路（docs/WORK.md 第 3b 节）：带人的手底下三个人，磨手艺的送上门的难题
func _fork() -> void:
	main.world.age = 36
	pursuit = {"build": [8, 40, 0], "craft": [8, 20, 0]}
	var h: Control = main.hobby
	for x in [["crew", "build", "job_labor", {"title": "拉一班人的", "path": "lead", "crew": {"at": [2, 1, 0], "pts": [100, 60, 30], "go": 4, "pick": 1, "say": "大牛砌了一堵墙，线一量，直的。自己绕着看了三圈。"}}],
			["hard", "craft", "job_craft", {"title": "有名号的", "path": "hand", "hard": {"i": 2, "tries": 1, "pct": 55, "odds": 7, "say": "一只箱子锁着，钥匙三十年前就丢了。"}}],
			["hard_both", "craft", "job_craft", {"title": "有名号的", "path": "hand", "hard": {"i": 2, "tries": 1, "pct": 55, "odds": 9, "both": true, "say": "一只箱子锁着，钥匙三十年前就丢了。"}}],
			["hard_wait", "craft", "job_craft", {"title": "有名号的", "path": "hand", "hard": {"i": 2, "tries": 1, "wait": 9, "say": "锁眼里断了你一根铁丝。"}}]]:
		main.life.persons.qing.merge({"flags": [x[2], "rank1"], "money": 34.0}, true)
		part_work = {"qing": {"id": x[1], "lv": 8, "r": [7, 8, 5], "foe": 7, "rev": 12, "perf": 74, "stars": 3, "seat": "me"}.merged(x[3])}
		var f := _doing(null, 7)
		f.who.qing.merge({"id": x[1], "way": {"build": "wk_bd_carry", "craft": "wk_cr_file"}[x[1]]}, true)
		_world(f, "study", "office_desk")
		await _wait(0.4)
		h._line = "work"
		h.open()
		h._line = "work"
		h._fill()
		await _wait(0.6)
		await _snap("work_" + x[0])
		main._close_modal()


	# 六十岁退下来：头一个是接班的
	main.world.age = 63
	main.life.persons.qing.merge({"flags": ["job_craft"], "money": 34.0}, true)
	pursuit = {"craft": [9, 45, 0]}
	part_work = {"qing": {"id": "craft", "lv": 9, "title": "一条街的老师傅", "path": "lead", "r": [8, 8, 5], "stars": 4, "off": ["小墩", 2], "crew": {"at": [4, 3, 3], "pts": [100, 80, 70], "go": 0, "pick": 0, "say": "小墩把你那把锉刀还回来了，刃磨过了。"}}}
	var g := _doing(null, 7)
	g.who.qing.merge({"id": "craft", "way": "wk_cr_file"}, true)
	_world(g, "study", "office_desk")
	await _wait(0.4)
	h._line = "work"
	h.open()
	h._line = "work"
	h._fill()
	await _wait(0.6)
	await _snap("work_off")
	main._close_modal()


## 自己的店：刚开张、做大一步、做到头
func _shop() -> void:
	main.world.age = 33
	main.life.persons.qing.merge({"flags": ["own_shop", "sk_cook"], "money": 34.0}, true)
	pursuit = {"shop": [5, 30, 0], "chef": [6, 40, 0]}
	var f := _doing(null, 7)
	var h: Control = main.hobby
	part_work = {"qing": {"id": "shop", "lv": 5, "title": "有了门脸", "r": [4, 9, 6], "foe": 4, "rev": 5, "perf": 100, "stars": 4, "path": "", "shop": {"k": "noodle", "sign": "满蘅记面馆", "goods": 2, "guests": 1184, "ta": false, "grow": 1, "today": 87, "best": 154, "met": [1, 2], "hung": ["一碗红烧肉", "西红柿炒鸡蛋"], "cant": "钱还差一点"}}, "mei": {"id": "shop", "lv": 3, "title": "有了熟客", "shop": {"k": "noodle", "sign": "满蘅记面馆", "goods": 2, "guests": 1184, "ta": true}}}
	f.who.qing.merge({"id": "shop", "way": "wk_sh_mind"}, true)
	_world(f, "study", "breakfast_stall")
	await _wait(1.0)
	h._line = "work"
	h.open()
	h._line = "work"
	h._fill()
	await _wait(0.6)
	await _snap("work_shop")
	for x in [["work_shop_new", {"goods": 0, "guests": 23, "grow": 0, "today": 23, "best": 0, "met": [0, 0], "cant": "先添一样招牌货"}], ["work_shop_big", {"goods": 5, "guests": 12184, "grow": 3, "today": 412, "best": 533, "met": [3, 2], "cant": ""}]]:
		part_work.qing.shop.merge(x[1], true)
		_world(f, "study", "breakfast_stall")
		h._fill()
		await _wait(0.6)
		await _snap(x[0])
	main._close_modal()


func _doing(last: Variant = null, k := 4, over := {}) -> Dictionary:
	var f := {"day": 3, "min": 1015, "night": false, "spd": 3, "who": {
		"qing": {"id": "guitar", "way": "mu_gt_chord", "st": "do", "m": 34, "n": 4, "k": k, "spark": 0, "last": last, "make": ["头一首会弹的歌", 60, 5]},
		"mei": {"id": "read", "way": "rd_page", "st": "go", "m": 0, "n": 0, "k": 0, "spark": 0, "last": null}}}
	f.merge(over, true)
	return f


## 进到河畔，头一回见面那张卡收掉（with_ta.gd 也从这儿进）
func _enter_river() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.4)
	main = current_scene
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.real_names = main.names
	for r in ["qing", "mei"]:
		main.world.actors[r].display_name = main.names[r]
	main.toast.visible = false
	await _wait(1.0)
	main.net = load((get_script() as Script).resource_path.get_base_dir().path_join("fake_net.gd")).new()
	main.add_child(main.net)
	main.offline_preview = false
	main.life = {"turn": 60, "persons": {"qing": {"flags": [], "needs": {}}, "mei": {"flags": [], "needs": {}}}}
	main._stage_shown = "young"
	main.world.set_stage("young")
	main._partner_online = true
	main._met = true
	_world({})
	await _wait(1.2)
	while main.fx.is_busy():  # 头一回见面那张整屏的卡
		main.fx._era_tap_at = 0.0
		main.fx.dismiss()
		await _wait(0.4)


func _run() -> void:
	await _enter_river()
	if _wants("entry"):
		await _snap("entry")
	if _wants("first"):  # 一样都没碰过、一样都还没露：挑的那页，和刚坐下的头一轮
		var First: GDScript = load("res://scripts/pursuit/free_first.gd")
		var had := pursuit
		pursuit = {}
		First.seen_all = false
		main.hobby.first.n = 0
		_world({})
		main.hobby.open()
		await _wait(0.9)
		await _snap("first_pick")
		main.hobby._all = true
		main.hobby._fill()
		await _wait(0.6)
		await _snap("first_all")
		main._close_modal()
		_world(_doing(), "huqin", "corner_qing")
		await _wait(1.2)
		await _snap("first_doing")
		First.seen_all = true
		pursuit = had
		_world({})
	if _wants("pick"):
		main.hobby.open()
		await _wait(0.9)
		await _snap("pick")
		main.hobby._all = true
		main.hobby._fill()
		await _wait(0.6)
		await _snap("pick_all")
		main.hobby._line = "paint"
		main.hobby._pick = "paint"
		main.hobby._fill()
		await _wait(0.6)
		await _snap("pick_paint")
		main.hobby._line = "sport"
		main.hobby._pick = "badminton"
		main.hobby._fill()
		await _wait(0.6)
		await _snap("pick_sport")
		var works: Array = []
		for i in 9:
			works.append({"id": i + 1, "p": "guitar" if i % 3 else "paint", "m": "x", "by": "mei" if i % 4 == 0 else "qing", "with": i == 5, "age": 20 + i, "turn": 50, "title": ["头一首会弹的歌", "窗台上的影子", "又一首曲子", "又一首曲子", "一张水彩", "桥上吹的那支", "写给楼下那只猫", "旧歌翻新", "河面上的光"][i], "q": 40 + i * 6})
		main.life["works"] = works
		main.life["legacy"] = {"works": [{"life": 1, "p": "guitar", "by": "qing", "with": true, "name": "小满", "age": 61, "title": "敲三下", "q": 92}]}
		main.hobby._shelf()
		await _wait(0.6)
		await _snap("shelf")
		main._close_modal()
	if only.has("master"):  # 十级往上：叫法、跟着学的、点名来要的、来问的、出师了
		pursuit = {"guitar": [10, 40, 0, 6]}
		var g := _doing({"xp": 14.0, "s": {}, "money": 0}, 5)
		for x in [["kid", {"kid": ["小椿", 64]}, "小椿拿来头一件自己弄的，藏在背后，先问你能不能不笑。", ["先夸一句", "挑一处毛病"]], ["order", {"kid": ["小椿", 71], "order": ["卖豆浆的家的喜事", 50]}, "", []]]:
			part_master = {"qing": {"style": "桥头那一派", "out": 2}.merged(x[1]), "mei": {}}
			g.erase("knock")
			if x[2] != "":
				g["knock"] = {"role": "qing", "id": "ms_show", "part": "master", "text": x[2], "options": x[3]}
			_world(g, "huqin", "corner_qing")
			await _wait(3.0)
			await _snap("master_" + str(x[0]))
		g.who.qing.merge({"k": int(g.who.qing.k) + 1, "last": {"xp": 14.0, "s": {}, "money": 0.0, "say": "", "made": {"title": "小椿出师了", "text": "小椿出师了。走到门口又回来，把那把凳子留下，说给下一个坐。", "q": 100, "with": false, "head": "带出来的第 3 个", "rate": 5}}}, true)
		_world(g, "huqin", "corner_qing")
		await _wait(1.6)
		await _snap("master_out")
	if only.has("home"):  # 家那一页（parts/home.gd）。数据是 node tools/shots/nest_dump.mjs > /tmp/nest_state.json 倒出来的
		await _home()
	var at := "corner_qing"
	for i in 4:
		_world(_doing(), "huqin", at)
		await _wait(0.5)
	main.toast.modulate.a = 0.0
	main.toast.visible = false
	await _wait(1.6)
	if _wants("together"):
		await _together()
	if _wants("doing"):
		await _snap("doing")
	if _wants("aims"):  # 盼头那一页；这辈子的一样成了
		main.hobby.open("aims")
		main.hobby.part("aims").on_reply(AIM_POOL)
		await _wait(0.8)
		await _snap("aims")
		main._close_modal()
		await _wait(0.4)
		aims = {"qing": AIMS.qing.merged({"hit": [1, "life", "写够二十首自己的歌", "第二十首写完了，正好录满两盘磁带，A 面 B 面都没空着。", "带一支自己的乐队"]})}
		_world(_doing(), "huqin", at)
		await _wait(1.0)
		await _snap("aim_hit")
		aims = {}
		await _wait(7.0)
		main.hobby.on_msg({"done": {"days": 4, "rows": [["guitar", 61, 9, 0, 5], ["paint", 14, 2, 4, 4], ["read", 6, 0, 1, 2]]}})
		_world({}, null, at)
		main.last_world["part_aims"] = AIMS
		main.hobby.part("aims").now = AIMS
		await _wait(1.0)
		await _snap("bye")
		for i in 3:
			_world(_doing(), "huqin", at)
			await _wait(0.4)
	if _wants("away"):  # 关了游戏又回来
		main.hobby.on_msg({"away": {"id": "guitar", "n": 48, "lv0": 3, "lv": 5, "hours": 9, "made": ["半夜那一场", "《搪瓷缸》", "修车的大爷哼的那段"], "more": 2}})
		await _wait(1.2)
		await _snap("away")
		await _wait(1.0)
	if only.has("roam"):  # 换个地方：两个人带着手上的活，一处一张
		for p in main.content.pursuits.roam.places:
			if only.size() > 1 and not only.has(p.sp):
				continue
			var g := _doing({"xp": 14.0, "s": {}, "money": 0}, 5)
			g["roam"] = p.sp
			g.who.mei = {"id": "paint", "way": "pt_water", "st": "do", "m": 20, "n": 3, "k": 3, "spark": 0, "last": null}
			ta_off = 150
			for i in 4:
				_world(g, "huqin", p.sp, "sketch")
				await _wait(0.6)
			await _wait(2.0)
			await _snap("roam_" + str(p.sp))
			if only.has("print"):  # 头一回来：自动留的那张
				g["first"] = true
				for i in 9:
					_world(g, "huqin", p.sp, "sketch")
					await _wait(0.6)
				await _snap("print_" + str(p.sp))
		ta_off = 150
	if _wants("hear"):  # 弹给 TA 听：TA 坐过来了；换 TA 弹，问我去不去
		var f := _doing({"xp": 14.0, "s": {}, "money": 0, "say": "这句是故意弹错的"}, 5)
		f.who.qing.way = "mu_gt_ask"
		f.who.mei = {"id": "guitar", "way": "mu_gt_ask", "st": "hear", "m": 0, "n": 0, "k": 0, "spark": 0, "last": null}
		ta_off = -130
		for i in 4:
			_world(f, "huqin", at, "listen")
			await _wait(0.5)
		await _snap("hear")
		main.hobby.on_msg({"ask": "near", "by": "mei", "id": "guitar", "way": "mu_gt_ask"})
		await _wait(0.4)
		await _snap("hear_ask")
		main.hobby._call = {}
		ta_off = 150
	if _wants("round"):
		pursuit.guitar = [3, 49, 0]
		_world(_doing({"xp": 14.0, "s": {"charm": 0.04, "mind": 0.03}, "money": 0, "say": "换和弦不用看手了", "step": "前奏顺下来了"}, 5), "huqin", at)
		await _wait(0.55)
		await _snap("round")
		await _wait(0.7)
		await _snap("round_land")
	if _wants("level"):
		pursuit.guitar = [4, 2, 0]
		var f := _doing({"xp": 14.0, "s": {}, "money": 0, "lv": 4, "rank": "会弹几首了", "open": ["边弹边唱"]}, 6)
		f.who.qing.spark = 3
		_world(f, "huqin", at)
		await _wait(1.1)
		await _snap("level")
		await _wait(6.5)
		pursuit.guitar = [5, 2, 0]  # 轮着来的：升了自己去试，头上想起自己做过的那样
		f = _doing({"xp": 14.0, "s": {}, "money": 0, "lv": 5, "rank": "巷子里有名", "open": ["边弹边唱"], "say": "把「头一首会弹的歌」又在心里过了一遍。"}, 7)
		f.who.qing.merge({"mix": true, "way": "mu_gt_sing"}, true)
		_world(f, "huqin", at)
		await _wait(1.4)
		await _snap("level_mix")
		await _wait(6.5)
	if _wants("made"):
		_world(_doing({"xp": 14.0, "s": {}, "money": 0, "made": {"title": "头一首会弹的歌", "text": "从头到尾没断。弹完抬头，窗外天都黑了。", "q": 78, "with": false, "next": ["修车的大爷哼的那段", 16]}}, 7), "huqin", at)
		await _wait(1.0)
		await _snap("made")
		await _wait(6.0)
	if _wants("paint"):
		var pd := _doing({"xp": 14.0, "s": {}, "money": 0, "made": {"title": "窗台上的影子", "text": "画完才看见，影子里有两个人。", "q": 82, "with": false,
			"work": {"id": 3, "p": "paint", "m": "water", "by": "qing", "with": false, "age": 30, "turn": 60, "title": "窗台上的影子", "q": 82, "tag": "water", "at": "%s|1610|autumn|1010|1" % str(main.world.scene.id)}}}, 9)
		pd.who.qing.merge({"id": "paint", "way": "pt_doodle", "make": null}, true)
		_world(_doing(null, 8), "sketch", at)
		await _wait(0.4)
		pd.who.qing.k = 9
		_world(pd, "sketch", at)
		await _wait(1.0)
		for i in 12:  # 画要真画几帧才成，再等它一笔笔露完
			await process_frame
		await _wait(1.6)
		await _snap("paint")
	if _wants("ask"):
		_world(_doing(null, 7, {"ask": {"by": "mei", "left": 3, "more": 2}}), "huqin", at)
		await _wait(0.6)
		await _snap("ask")
	if _wants("wall"):
		var q := _doing(null, 7)
		q.who.qing["wall"] = {"lv": 4, "left": 6, "text": "老是断在同一个地方", "fee": 8}
		q.who.qing["hurt"] = ["手腕", 6]
		q.who.qing["vs"] = [3, 5]
		pursuit.guitar = [3, 91, 0]
		_world(q, "huqin", at)
		await _wait(0.6)
		await _snap("wall")
	if _wants("ring"):
		pursuit.guitar = [10, 34, 0, 3]
		_world(_doing({"xp": 14.0, "s": {"charm": 0.04}, "money": 0, "ring": 3}, 11), "huqin", at)
		await _wait(1.4)
		await _snap("ring")
		await _wait(6.0)
	if _wants("knock"):
		pursuit.guitar = [3, 40, 0]
		_world(_doing(null, 7, {"knock": {"role": "qing", "id": "ak_mu_hum", "text": "楼下有人在哼你昨天弹的那段，哼错了一个音。", "options": ["照错的弹一遍", "探头教一句"]}}), "huqin", at)
		await _wait(0.6)
		await _snap("knock")
		# 两个真人时：最长的那种三样挑、换到 TA 屏幕上、问的这边等着、TA 没顾上还回来
		var iron := "锉过的那块方铁，曹师傅拿来压图纸了。新机器的图，一块儿看？"
		for k in [["let", {"role": "qing", "options": ["把图带回家看", "趴在桌上一起看", "听夜猫子的"]}], ["told", {"role": "qing", "from": "mei", "text": "夜猫子问你的主意：\n" + iron}],
				["wait", {"role": "mei", "from": "qing"}], ["back", {"role": "qing", "text": "夜猫子没顾上，你自己定。\n" + iron}]]:
			var one: Dictionary = {"id": "wk_%s" % k[0], "part": "work", "who": "曹师傅", "text": iron, "options": ["把图带回家看", "趴在桌上一起看"]}.merged(k[1], true)
			_world(_doing(null, 7, {"knock": one}), "huqin", at)
			await _wait(0.6)
			await _snap("knock_" + k[0])
	for d in [["pingpong", "sp_pp_yard", "club_sport"], ["badminton", "sp_bd_yard", "club_sport"], ["sing", "mu_sg_hall", "choir"], ["huqin", "mu_hq_bridge", "huqin"]]:
		if not _wants(d[0]):
			continue
		# 两个人一起做同一样：手上的动作对不对得上
		pursuit[d[0]] = [6, 40, 0]
		var both := _doing(null, 7)
		for r in ["qing", "mei"]:
			both.who[r].merge({"id": d[0], "way": d[1], "st": "do", "make": null}, true)
		_world(both, d[2], at, d[2])

		await _wait(3.0)
		await _snap(d[0])
	for d in [["hear_piano", "piano", "mu_pn_four", "piano", "palace_piano"], ["hear_sing", "sing", "mu_sg_for", "choir", "corner_qing"]]:
		if not _wants(d[0]):
			continue
		pursuit[d[1]] = [6, 40, 0]
		var on := _doing({"xp": 14.0, "s": {}, "money": 0}, 12)
		on.who.qing.merge({"id": d[1], "way": d[2], "make": null}, true)
		on.who.mei.merge({"id": d[1], "way": d[2], "st": "hear"}, true)
		ta_off = -130
		for i in 4:
			_world(on, d[3], d[4], "listen")
			await _wait(0.5)
		await _snap(d[0])
	if _wants("work"):
		await _work()
	if _wants("ahead"):
		await _ahead()
	if _wants("fork"):
		await _fork()
	if _wants("shop"):
		await _shop()
	# 书法、跳舞：字现写出来摆在卡上；两个人一块儿跳同一样
	if _wants("ink"):
		await _ink()
	if _wants("dance"):
		pursuit["dance"] = [5, 40, 0]
		var both := _doing({"xp": 14.0, "s": {"body": 0.04}, "money": 0, "made": {"title": "一脚没踩着的一支", "text": "从头到尾，一脚没踩着。末了 TA 轻轻踩了你一下，说，欠的还了。", "q": 84, "with": true}}, 9)
		for r in ["qing", "mei"]:
			both.who[r].merge({"id": "dance", "way": "dn_two", "st": "do", "make": null}, true)
		var before := both.duplicate(true)
		for r in ["qing", "mei"]:
			before.who[r].last = null
			before.who[r].k = 8
		_world(before, "square_dance", "river_rail", "square_dance")
		await _wait(6.0)
		_world(both, "square_dance", "river_rail", "square_dance")
		await _wait(2.4)
		await _snap("dance")
		for n in 3:   # 看步子动没动
			await _wait(0.55)
			await _snap("dance_%d" % n)
		await _wait(6.0)
	# 过日子那四样：手上在做的、旁边等着日子的，照片那样连成品一起
	for d: Array in [
		["cook", "ck_fry", "cook", "table_qing", {"xp": 14.0, "s": {"charm": 0.04}, "money": 0, "say": "锅气上来了"}, ["酸辣土豆丝", 60, 5], ["十年的那坛酒", 7]],
		["grow", "gr_pot", "flowers", "corner_qing", {"xp": 14.0, "s": {}, "money": 0, "say": "昨天还没有这片叶子"}, ["垂到地上的吊兰", 40, 5], ["头一朵茉莉", 1]],
		["chess", "ch_table", "chess", "chess_table", {"xp": 14.0, "s": {"mind": 0.05}, "money": 0, "made": {"title": "2 比 1 赢楼下葛大爷", "text": "葛大爷把让你的那个车捡起来，擦了擦，放回棋盘上了。", "q": 60, "with": false, "won": true}}, null, []],
		["photo", "ph_ta", "chat", "river_rail", {"xp": 14.0, "s": {}, "money": 0, "made": {"title": "隔了五年的那张", "text": "栏杆换了漆。那棵柳树还是歪的。", "q": 84, "with": false,
			"work": {"id": 14, "p": "photo", "m": "placefive", "by": "qing", "with": false, "age": 30, "turn": 60, "title": "隔了五年的那张", "q": 84, "tag": "photo", "at": ""}}}, null, ["隔了十年的那张", 5]]]:
		if not _wants(d[0]):
			continue
		pursuit[d[0]] = [6, 40, 0]
		var on := _doing(null, 8)
		on.who.qing.merge({"id": d[0], "way": d[1], "make": d[5]}, true)
		if not d[6].is_empty():
			on.who.qing["wait"] = d[6]
		if d[0] == "photo":  # TA 站好了让我照
			on.who.mei = {"id": "photo", "way": "ph_ta", "st": "hear", "m": 0, "n": 0, "k": 0, "spark": 0, "last": null}
		ta_off = -170
		for i in 3:
			_world(on, d[2], d[3], "listen" if d[0] == "photo" else null)
			await _wait(0.6)
		on.who.qing.k = 9
		if d[0] == "photo":  # 五年前在这儿照过一张：春天、早上，存在这台设备上，和今天的并排
			load("res://scripts/ui/day_album.gd").line = "shots"
			var first := {"id": 5, "p": "photo", "m": "place", "by": "qing", "with": false, "age": 25, "turn": 50, "title": "河边栏杆那张", "q": 44, "tag": "photo", "at": "%s|%d|spring|480|0" % [main.world.scene.id, _spot(d[3])[0]]}
			main.life["works"] = [first]
			main.world.set_season("winter")
			await _wait(1.5)
			await load("res://scripts/pursuit/paint_art.gd").of(main, first)
			main.world.set_season("autumn")
			await _wait(1.5)
		if d[4].get("made", {}).has("work"):
			d[4].made.work.at = "%s|%d|autumn|1010|1" % [main.world.scene.id, _spot(d[3])[0]]
		on.who.qing.last = d[4]
		_world(on, d[2], d[3], "listen" if d[0] == "photo" else null)
		await _wait(1.0)
		for i in 12:
			await process_frame
		await _wait(1.6)
		await _snap(d[0])
		await _wait(6.0)
	if _wants("idle"):
		var g := _doing(null, 7)
		g.who.erase("qing")
		_world(g, null, at)
		await _wait(0.6)
		await _snap("idle")
	quit()


## 两个人合着做成一样（docs/PAIR.md）：名字揭开，镜头退开几秒看它夹上绳子，再回来
func _together() -> void:
	var ids := ["kite", "song", "tape", "recipe"]
	var at := {"qing": ["building", 5.0], "mei": ["building", 27.0]}
	var act := "huqin"
	pair_part = {"n": 1, "news": [], "line": {"ids": ids, "at": at}}
	_world(_doing(), act, "corner_qing", "read")
	await _wait(3.0)
	await _snap("together_before")
	pair_part = {"n": 2, "news": [{"n": 2, "k": "named", "t": "没放盐的第二碗|一顿两个人掌勺的饭|qing"}], "line": {"ids": ids + ["kitchen"], "at": at}}
	for i in 5:
		_world(_doing(), act, "corner_qing", "read")
		await _wait(1.8)
		await _snap("together_%d" % i)
	# 搭伙：那一页顶上几级、升一级那张、做成一样时两个人的动作
	var six := {"n": 3, "news": [], "bond": [5, 330], "serve": {"qing": 9, "mei": 7}, "win": {"qing": 4, "mei": 2}, "made": 5, "menu": ["kitchen", "gardensong", "tape"], "line": {"ids": ids + ["kitchen"], "at": at}}
	pair_part = six
	_world(_doing(), act, "corner_qing", "read")
	main.hobby._page = "pair"
	main.hobby.open()
	main.hobby._page = "pair"
	main.hobby.refill()
	await _wait(0.8)
	await _snap("together_page")
	var past: Array = []
	var joints: Array = main.content.pursuits.pair.joints
	for i in 5:
		past.append({"id": joints[i].id, "title": str(joints[i].heads[i]) + str(joints[i].tails[1]), "age": 24 + i, "who": {"qing": 20 + i * 4, "mei": 38 - i * 3}})
	main.hobby.part("pair").on_sight({"done": past})
	main.hobby.part("pair")._tab = "past"
	main.names["mei"] = "夜猫子"
	main.hobby.refill()
	await _wait(0.6)
	await _snap("together_past")
	main.names["mei"] = "阿蘅"
	main._close_modal()
	pair_part = six.merged({"n": 4, "news": [{"n": 4, "k": "grow", "t": "6|挨得近了|做成一样，凑在一块儿看半天"}], "bond": [6, 421]}, true)
	_world(_doing(), act, "corner_qing", "read")
	await _wait(1.4)
	await _snap("together_grow")
	ta_off = 84
	await _wait(5.0)
	pair_part = six.merged({"order": {"qing": [["read", 0], ["read", 2], ["paint", 0]]}, "want": {"mei": {"line": "music", "i": 2, "day": 3}}})
	_world(_doing(), act, "corner_qing", "read")
	await _wait(0.6)
	await _snap("together_wish_tag")
	main.hobby.part("pair")._tab = "serve"
	main.hobby.open("pair")
	await _wait(0.8)
	await _snap("together_wish")
	main._close_modal()
	await _wait(0.4)
	# 点的那样做成了，送过来；绳子上的灯多一档，镜头退开看
	pair_part = six.merged({"want": {"qing": {"line": "read", "i": 3, "day": 3}}}, true)
	_world(_doing(), act, "corner_qing", "read")
	await _wait(0.2)
	pair_part = six.merged({"n": 5, "news": [{"n": 5, "k": "give", "t": "阿蘅把《玻璃球历险记》从头讲了一遍，小满问了三回后来呢", "by": "mei"}]}, true)
	_world(_doing(), act, "corner_qing", "read")
	await _wait(1.6)
	await _snap("together_give")
	await _wait(7.0)
	pair_part = six.merged({"n": 6, "line": {"ids": ids + ["kitchen"], "at": at, "lv": 10}}, true)
	for i in 2:
		_world(_doing(), act, "corner_qing", "read")
		await _wait(2.4)
		await _snap("together_lit_%d" % i)
	await _wait(4.0)
	var dark := _doing()
	dark["night"] = true
	pair_part = six.merged({"today": [31.5, 9, 1, 12, 2, "两个人做成了《没带伞的站台》", "再添 4 笔，一顿两个人掌勺的饭就做成了"]})
	_world(dark, act, "corner_qing", "read")
	await _wait(1.6)
	await _snap("together_today")
	pair_part = six
	_world(_doing(), act, "corner_qing", "read")
	await _wait(4.0)
	for kin: String in ["collar", "arm", "hug"]:
		var both := _doing()
		for r in both.who:
			both.who[r]["st"] = "err"
		for i in 4:
			_world(both, "kin_" + kin, "corner_qing", "kin_" + kin)
			await _wait(1.5)
			if i in [1, 2]:
				await _snap("together_%s_%d" % [kin, i])
		_world(_doing(), act, "corner_qing", "read")
		await _wait(1.0)


func _home() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/tmp/nest_state.json"))
	main.life.works = data.works
	main.life.persons.qing.flags = ["p_known"]
	home_part = data.a
	_world({}, null, "corner_qing")
	await _wait(1.0)
	await _snap("home_room")
	main.hobby._page = "home"
	main.hobby.open()
	main.hobby._page = "home"
	main.hobby.refill()
	await _wait(0.8)
	await _snap("home_page")
	var part: RefCounted = main.hobby.part("home")
	part.open_thing("easel")
	await _wait(0.4)
	await _snap("home_pick")
	for x: Array in [["cozy", false, "home_cozy"], ["wall", false, "home_wall"], ["house", false, "home_house"], ["", true, "home_ta"]]:
		part._shop = x[0]
		part._hers = x[1]
		part._pick = "oils" if x[1] else ""
		main.hobby.refill()
		await _wait(0.4)
		await _snap(x[2])
	part._hers = false
	part._shop = ""
	main._close_modal()
	home_part = data.b
	_world({}, null, "corner_qing")
	await _wait(1.4)
	await _snap("home_card")
	home_part = data.c
	_world({}, null, "corner_qing")
	await _wait(8.0)
	await _snap("home_gift")
	home_part = data.d
	_world({}, null, "corner_qing")
	await _wait(2.6)
	await _snap("home_move")


## 写成了一张：春联、行草各一回；末一张是楼道里，两家门上贴着自己写的那副
func _ink() -> void:
	pursuit["ink"] = [8, 40, 0]
	for d: Array in [["ik_two", "half", "couplet", "一人半副的春联", "左边一种字，右边一种字。贴在两家门当间，谁家的都算。", 78], ["ik_run", "rain", "scroll", "下雨天的一张字", "外头的雨多急，字就多急。雨停了，正好写到末一个字。", 90]]:
		var on := _doing(null, 8)
		on.who.qing.merge({"id": "ink", "way": d[0], "make": null}, true)
		_world(on, "learn_brush", "desk_qing")
		await _wait(0.6)
		on.who.qing.k = 9
		on.who.qing.last = {"xp": 14.0, "s": {}, "money": 0, "made": {"title": d[3], "text": d[4], "q": d[5], "with": d[1] == "half",
			"work": {"id": 24, "p": "ink", "m": d[1], "by": "qing", "with": d[1] == "half", "age": 30, "turn": 60, "title": d[3], "q": d[5], "tag": d[2], "at": ""}}}
		_world(on, "learn_brush", "desk_qing")
		await _wait(1.0)
		for i in 12:
			await process_frame
		await _wait(1.8)
		await _snap("ink_" + str(d[1]))
		await _wait(9.0)
	main.life["works"] = [{"id": 24, "p": "ink", "m": "half", "by": "qing", "with": true, "age": 30, "title": "一人半副的春联", "tag": "couplet"}]
	var up := _doing(null, 8)
	up.who.qing.merge({"id": "ink", "way": "ik_give", "make": null}, true)
	ta_off = 260
	_world(up, "side_couplets", "hall_stool")
	await _wait(6.0)
	main.world.stage3d.nest({})
	await _wait(0.4)
	await _snap("ink_door")
