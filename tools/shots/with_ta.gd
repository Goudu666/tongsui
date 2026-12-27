extends "free.gd"
## 两个人之间的事的界面快照（docs/PAIR.md）：「两个人」那一页的四个签、顶上小签、名字揭开、头上顶牌子。用法和 free.gd 一样：
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 60 \
##     --script res://../tools/shots/with_ta.gd -- --out=<目录> [--only=menu,joint,bet,betting,serve,gift,secret,note,named,meet,sign,offer]

const NONE := {"news": [], "serve": {"qing": 3, "mei": 5}, "win": {"qing": 1, "mei": 2}, "made": 2, "last": "只有两句的自行车", "hush": {}, "box": {}, "rest": {}, "need": {}, "menu": ["song", "kite", "far"]}
var n := 1


func _pair(over: Dictionary, k := 4, free := {}, news: Array = []) -> void:
	var p := NONE.duplicate(true)
	p.merge(over, true)
	for one in news:
		n += 1
		p.news.append({"n": n, "k": one[0], "t": one[1]})
		if one.size() > 2:
			p.news[-1]["by"] = one[2]
	var f := _doing(null, k, free)
	f.who.mei.st = "do"
	main.last_world["part_pair"] = p
	var at := _spot("corner_qing")
	main._on_world_state({"tick": int(main.last_world.get("tick", 0)) + 2, "free": f, "part_pair": p, "pursuit": {"qing": pursuit, "mei": {"read": [2, 0, 0]}},
		"actors": {"qing": {"x": at[0], "y": at[1], "act": "huqin", "spot": "corner_qing", "sleep": false}, "mei": {"x": at[0] + ta_off, "y": at[1], "act": "read", "spot": null, "sleep": false}}})


func _page(tab: String, name: String, over: Dictionary) -> void:
	if not _wants(name):
		return
	_pair(over)
	var q: RefCounted = main.hobby.part("pair")
	q._tab = tab
	main.hobby._page = "pair"
	main.hobby.open()
	await _wait(0.9)
	await _snap(name)
	main._close_modal()
	await _wait(0.4)


func _run() -> void:
	await _enter_river()
	for i in 4:
		_world(_doing(), "huqin", "corner_qing")
		await _wait(0.4)
	_pair({})
	await _wait(3.6)
	main.toast.visible = true
	var joint := {"id": "song", "parts": [5, 2], "need": [7, 7], "who": {"qing": 5, "mei": 2}}
	await _page("joint", "menu", {})
	await _page("joint", "joint", {"joint": joint, "menu": []})
	await _page("bet", "bet", {})
	await _page("bet", "betting", {"bet": {"kind": "xp", "stake": "sign", "have": {"qing": 48.2, "mei": 63}, "left": 2}})
	await _page("serve", "serve", {"need": {"mei": "hungry"}})
	await _page("gift", "gift", {})
	main.hobby.part("pair").mine = {"secret": "tune", "kept": [], "done": []}
	await _page("gift", "secret", {"hush": {"qing": 43, "mei": 60}})
	if _wants("note"):
		_pair({"joint": joint}, 5, {}, [["step", "阿蘅写到第二段，把小满写进去了"], ["cheer", "行啊你", "mei"], ["bet", "赌上了：谁先攒够 120 点。输的端茶倒水一天"]])
		await _wait(1.6)
		await _snap("note")
	if _wants("offer"):
		_pair({}, 6, {"knock": {"role": "qing", "id": "pr_offer9", "text": "阿蘅想和你合着做一首歌（词、曲）", "options": ["一起做", "换一件", "先不了"]}})
		await _wait(0.8)
		await _snap("offer")
	if _wants("named"):
		_pair({}, 7, {}, [["named", "只有两句的自行车|一首歌|mei"]])
		await _wait(0.45)
		await _snap("named_slide")
		await _wait(1.0)
		await _snap("named")
		await _wait(7.0)
	if _wants("meet"):  # 做成了，走到一块儿看
		ta_off = 84
		for i in 4:
			_pair({"naming": {"id": "song"}}, 9)
			for r in ["qing", "mei"]:
				main.last_world.free.who[r].merge({"st": "err", "err": "一块儿看成品"}, true)
				main.last_world.actors[r].act = "photo_take"
			main.last_world.tick += 2
			main._on_world_state(main.last_world.duplicate(true))
			await _wait(0.6)
		await _snap("meet")
		ta_off = 150
	if _wants("sign"):
		_pair({"owe": {"who": "mei", "stake": "sign", "left": 200, "way": ""}, "sign": "手下败将"}, 8)
		await _wait(1.0)
		await _snap("sign")
	quit()
