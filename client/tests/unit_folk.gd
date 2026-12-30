extends SceneTree
## 街坊（不需要服务器）：godot --headless --path client -s res://tests/unit_folk.gd
## 拿真内容查：谁这会儿站在哪、收不收你、那一页点得动、来敲门的人站到跟前、平常日子里一岁只飘一句。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const Book := preload("res://scripts/ui/folk_book.gd")
const T := preload("res://scripts/pursuit/free_text.gd")

## 四十二岁那年：田壮开着馆子、常走动；秦燕冷着；方小雨在外地；丁大爷走了
const NOW := {"age": 42, "who": {
		"tian": [",cook,dream,shop,busy,", ";7,meet;26,open;31,busy"], "fang": [",med,away,doc,", ";7,meet;18,med"], "qin": [",mill,", ";8,meet"],
		"ding": [",son,", ";5,meet;16,son;29,gone", "died", 29], "he": ["", ";3,meet"], "miao": ["", ";32,meet"]},
	"qing": {"tian": [60, 3, 1, 0, ";10,taught;24,_2;33,!sides"], "fang": [20, 1, 0, 0, ""], "qin": [33, 2, 0, 1, ""], "ding": [15, 1, 0, 0, ""], "he": [4, 0, 0, 0, ""], "miao": [1, 0, 0, 0, ""]},
	"mei": {"tian": [2, 0, 0, 0, ""]}}

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	load("res://scripts/world3d/stage3d.gd").mode = "off"
	_run()


var at := Vector2(1500, 720)

func _world(folk: Dictionary, free: Variant = {}) -> void:
	main._on_world_state({"tick": int(main.last_world.get("tick", 0)) + 2, "minute": 800.0, "slot": 2, "ready": {}, "playing": false, "rest": true, "event": null,
		"actors": {"qing": {"x": at.x, "y": at.y, "act": null, "spot": null, "sleep": false}, "mei": {"x": at.x - 400.0, "y": at.y, "act": null, "spot": null, "sleep": false}},
		"needs": {"qing": {"hunger": 72, "energy": 58, "mood": 81}}, "free": free, "pursuit": {"qing": {"visit": [3, 40, 0]}, "mei": {}}, "part_folk": folk})


func _find(n: Node, test: Callable) -> Node:
	for c in n.get_children():
		if test.call(c):
			return c
		var got := _find(c, test)
		if got != null:
			return got
	return null


func _run() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var street: Dictionary
	for sc in content.map.scenes:
		if str(sc.id) == "street":
			street = sc
			at = Vector2(1300, float(sc.floors[-1]))
	# ---- 只算的那几样 ----
	check(ResourceLoader.exists(Book.FACES), "画像在")
	var sheet: Texture2D = load(Book.FACES)
	check(sheet.get_height() == Book.CELL * Book.defs(content).size(), "一位一行，加了人要重拍（tools/shots/folk_faces.gd）")
	for d in Book.defs(content):
		for age in [int(d.since), 40, 80]:
			check(Book.face(content, d, age) != null and Book.kind(d, age) in load("res://scripts/world3d/stage3d.gd").FOLK_LOOK, "%s %d 岁有像有身段" % [d.id, age])
		for x in d.get("days", []):
			if not x.has("map"):
				continue
			for sc in content.map.scenes:
				if str(sc.id) == str(x.map):
					check(float(x.at) > 40.0 and float(x.at) < float(sc.width) - 40.0, "%s 站在 %s 里头" % [d.id, x.map])
	var rows: Array = Book.rows(content.folk, NOW, "qing", street, "pm", {})
	var who := rows.map(func(k): return str(k.owner))
	check("folk_tian" in who and "folk_he" in who, "下午田壮在灶台、贺师傅在铺子里（%s）" % [who])
	check(not "folk_ding" in who and not "folk_fang" in who, "走了的、在外地的不在街上")
	check(Book.known(content.folk, NOW) == ["barber"], "认得贺师傅了，画里那个剃头的收起来")
	check(Book.rows(content.folk, NOW, "qing", street, "pm", {"qin": Vector2(900, 720)}).any(func(k): return k.owner == "folk_qin" and k.at.x == 900.0 and k.lines == ["……"]), "来敲门的站到跟前；冷着的不说话")
	var near_: Array = Book.rows(content.folk, NOW, "qing", street, "pm", {"qin": Vector2(float(rows[0].at.x) + 8.0, float(street.floors[-1]))})
	var gap := INF
	for i in near_.size():
		for j in i:
			gap = minf(gap, absf(near_[i].at.x - near_[j].at.x))
	check(gap >= 90.0, "来敲门的和本来在那儿的不叠在一起（最近隔 %d）" % int(gap))
	for x in [["fk_tian_hall", ""], ["fk_tian_dish", ""], ["fk_all_sit", ""], ["fk_fang_walk", "人在外地"], ["fk_ding_fish", "人不在了"], ["fk_qin_sing", "正跟你闹别扭"], ["fk_yuan_book", "还不认得"], ["fk_he_blade", "先处成说得上话"]]:
		check(Book.call_lock(content, NOW, "qing", x[0]) == x[1], "%s 收不收：%s" % [x[0], Book.call_lock(content, NOW, "qing", x[0])])
	# ---- 他们家的事跟我什么关系 ----
	var loose: Array = []
	for d in Book.defs(content):
		for t in d.turns:
			if str(Book.touch(content, d, str(t.id), "")[0]) == "" and not t.has("end"):
				loose.append("%s.%s" % [d.id, t.id])
	check(loose.is_empty(), "样样写得出跟我什么关系（说不出的 %d 件：%s）" % [loose.size(), loose])
	var tian := Book.find(content, "tian")
	check(Book.turn_text(tian, "soup", ";8,egg;9,=soup.0").contains("鸡蛋") and not Book.turn_text(tian, "soup", ";8,egg").contains("鸡蛋"), "给过鸡蛋的，那件事换个样；没换过的照旧")
	check(Book.touch(content, tian, "soup", ";9,=soup.0") == ["给过田壮一个鸡蛋", true] and Book.touch(content, tian, "soup", ";9,~soup.0", "阿蘅") == ["阿蘅给过田壮一个鸡蛋", false], "因为我的写有我的缘故，因为对门的写 TA 的名字")
	check(Book.between(content, tian, "=soup.0") == "", "换了样的那件只说一回")
	check(Book.touch(content, tian, "open", ";24,lent") == ["开馆子的钱，有你一份", true] and Book.touch(content, tian, "open", "")[0] == "往后能去：给田壮跑堂、和田壮试新菜", "借过钱的，写里头有你一份；没借过的，写往后能去跑堂")
	check(Book.theirs("阿蘅", "给过田壮一个鸡蛋") == "阿蘅给过田壮一个鸡蛋" and Book.theirs("阿蘅", "开馆子的钱，有你一份") == "开馆子的钱，有阿蘅一份", "对门做过的事，读得顺")
	# ---- 一辈子走完：来送的人 ----
	var Farewell := load("res://scripts/ui/folk_farewell.gd")
	var over := {"persons": {"qing": {"diedAtAge": 70}}, "part_folk": {"age": 80, "who": {"tian": ["", ";7,meet"], "ding": ["", ";5,meet", "died", 30], "wei": ["", ";9,meet", "died", 77], "qin": ["", ";8,meet"]},
		"qing": {"tian": [90, 4, 1, 0, ";14,_2;29,_4"], "ding": [18, 1, 0, 0, ";20,eyes"], "wei": [12, 1, 0, 0, ""], "qin": [2, 0, 0, 0, ""]}, "mei": {}}}
	var came: Array = Farewell.rows(over, content, "qing")
	check(came.map(func(x): return str(x.d.id)) == ["tian", "wei", "ding"], "处过的来送，先走的排后头，只认得的不来（%s）" % [came.map(func(x): return x.d.id)])
	check(came.size() == 3 and not came[1].gone and came[2].gone and int(came[2].age) == 30, "我走的时候 TA 还在，就算来送的")
	check(came.size() == 3 and came[0].mem == "29 岁，处成了自己人" and came[2].mem.begins_with("20 岁，"), "底下写两个人之间末一件事")
	check(Farewell.rows({}, content, "qing") == [] and Farewell.rows({"part_folk": null}, content, "mei") == [], "老存档没有就不摆")
	# ---- 真的主场景 ----
	load("res://scripts/pursuit/free_first.gd").seen_all = true  # 不是来看怎么露面的：全摆着
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	main = current_scene
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main._start_preview()
	var net := FakeNet.new()
	main.add_child(net)
	main.net = net
	main.offline_preview = false
	main.life = {"turn": 90, "persons": {"qing": {"flags": []}, "mei": {"flags": []}}}
	main.world.age = 42
	main._partner_online = true
	_world(NOW)
	await process_frame
	var folk: RefCounted = main.hobby.part("folk")
	check(main.world.street._people.any(func(f): return f.display_name == "贺师傅") and not main.world.street._people.any(func(f): return f.id == "barber"), "街上站着的是贺师傅（%s）" % [main.world.street._people.map(func(f): return f.id)])
	# 那一页
	main.hobby._line = "folk"
	main._open_modal(main.MODAL_WIDE, true)
	main.hobby._fill()
	await process_frame
	var box: Node = main.modal_body.get_node(main.hobby.BOX)
	var card := func(name_: String) -> Node: return _find(main.modal_body.get_node(main.hobby.BOX), func(c): return c is BaseButton and c.accessibility_name.begins_with(name_))
	check(card.call("田壮") != null and card.call("丁大爷") != null and card.call("袁老师") == null, "认得的都在，不认得的不摆")
	card.call("田壮").pressed.emit()
	await process_frame
	await process_frame
	box = main.modal_body.get_node(main.hobby.BOX)
	check(folk._pick == "tian" and card.call("给田壮跑堂") != null and not card.call("给田壮跑堂").disabled, "点开田壮，能去跑堂")
	card.call("常走动").pressed.emit()
	check(not net.sent.is_empty() and net.sent[-1][1] == {"keep": "tian", "part": "folk"}, "常走动点一下就发（%s）" % [net.sent])
	card.call("给田壮跑堂").pressed.emit()
	check(net.sent[-1][1] == {"do": "visit", "way": "fk_tian_hall"} and not main.modal.visible, "点一下就过去，页子收起来")
	folk._pick = "qin"
	main._open_modal(main.MODAL_WIDE, true)
	main.hobby._fill()
	await process_frame
	box = main.modal_body.get_node(main.hobby.BOX)
	card.call("去敲个门").pressed.emit()
	check(net.sent[-1][1] == {"peace": "qin", "part": "folk"}, "冷着的那位，点的是去敲门")
	main._close_modal()
	# 来敲门的站到跟前，答完回去
	var free := {"day": 2, "min": 800, "night": false, "spd": 3, "who": {}, "knock": {"role": "qing", "part": "folk", "who": "tian", "id": "fa_tian_x", "text": "尝尝", "options": ["尝", "不尝"]}}
	for i in 4:
		_world(NOW, free)
		await process_frame
	var near: Array = main.world.street.kin.filter(func(k): return k.owner == "folk_tian")
	check(near.size() == 1 and absf(near[0].at.x - main.world.actors.qing.position.x) < 200.0, "田壮站到跟前来问")
	free.knock.merge({"role": "mei", "from": "qing"}, true)
	_world(NOW, free)
	await process_frame
	near = main.world.street.kin.filter(func(k): return k.owner == "folk_tian")
	check(near.size() == 1 and absf(near[0].at.x - main.world.actors.qing.position.x) < 200.0, "问了 TA 的主意，人还站在来问的这个跟前")
	_world(NOW, {})
	await process_frame
	check(main.world.folk_guest.is_empty(), "问完就回去")
	# 平常日子里：出了两件，只飘走得近的那件
	var next: Dictionary = NOW.duplicate(true)
	next.age = 43
	next.who.tian[1] += ";43,fat"
	next.who.he[1] += ";43,heir"
	folk._news.clear()
	_world(next)
	check(folk._news.size() == 1 and str(folk._news[0][1]).contains("田壮"), "只说跟你走得近的（%s）" % [folk._news])
	print("✓ 街坊：谁在哪、收不收、那一页、敲门、一岁一句" if fails == 0 else "✗ %d 处" % fails)
	quit(1 if fails > 0 else 0)
