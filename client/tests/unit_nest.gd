extends SceneTree
## 攒家（不需要服务器）：godot --headless --path client -s res://tests/unit_nest.gd
## 每样东西都画得出来、八处家都有位子、小图对得上；「家」那一页摆得开、点一样能做什么；到货递卡、不重说。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


## 楼道：只记门上贴了什么
class FakeHall extends Node3D:
	var door := {}
	func paste(role: String, bits: PackedStringArray, _brush: Array) -> void:
		door[role] = bits


class FakeMain extends Node:
	var content := {}
	var life := {}


const Nest := preload("res://scripts/world3d/nest3d.gd")
const Page := preload("res://scripts/pursuit/parts/home.gd")
const P := preload("res://scripts/ui/palette.gd")

var fails := 0
var main: Node
var part: RefCounted


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _items(items: Array) -> void:
	var one := Nest.new()
	var seen := {}
	for d: Dictionary in items:
		check(one.has_method("_" + str(d.id)), "3D 里没有 _%s" % d.id)
		seen[str(d.shop)] = true
		if d.has("house"):   # 房子不往屋里摆，搬过去就是
			check(ResourceLoader.exists("res://art/keyart/home_%s.jpg" % d.house) and Page.HOMES.has(str(d.house)), "%s 搬家那张卡没有照片" % d.name)
			continue
		for id: String in Nest.AT:
			var at: Dictionary = Nest.AT[id]
			var slot := Nest.PLACE.get(str(d.id), str(d.slot)) as String
			check(not Nest.spot(at, slot).is_empty() or bool(d.get("big", false)), "%s 在 %s 没地方摆" % [d.name, id])
	for id: String in Nest.AT:
		check((Nest.AT[id].hang as Array).size() == 5, "%s 墙上要有五处" % id)
	for s: Array in Page.SHOPS:
		check(s[0] in ["", "wall"] or seen.has(s[0]), "%s 那一格是空的" % s[1])
	for s: String in seen:
		check(Page.SHOPS.any(func(x: Array) -> bool: return x[0] == s), "%s 没有哪一格收" % s)
	for id: String in Nest.AT:   # 街坊给的那块架子，八处家都有，至少摆得下四样
		check(Nest.AT[id].has("folk") and int(Nest.AT[id].folk[3]) >= 4, "%s 没有街坊给的那块架子" % id)
	var tex: Texture2D = load(Page.SHEET)
	check(tex.get_width() == Page.CELL * Page.COLS and tex.get_height() == Page.CELL * ceili(items.size() / float(Page.COLS)), "小图的格数和 nest.yaml 对不上，重跑 tools/shots/nest_sheet.gd")


func side(over := {}) -> Dictionary:
	var d := {"at": "building", "side": "qing", "put": [], "base": [], "own": [], "hang": [], "score": 4, "rank": 0, "next": 10, "no": {}}
	d.merge(over, true)
	return d


func world(home: Variant, money := 10.0) -> void:
	var w: Dictionary = main.last_world.duplicate(true)
	w.merge({"actors": {"qing": {"x": 600, "y": main.world.me().position.y}, "mei": {"x": 900, "y": main.world.me().position.y}}, "tick": int(w.get("tick", 0)) + 2, "event": null,
		"minute": 500, "slot": 0, "playing": false, "pursuit": {"qing": {}, "mei": {}}, "money": {"qing": money, "mei": 0.0}, "part_home": home,
		"needs": {"qing": {"hunger": 80, "energy": 80, "mood": 80}}, "stats": {"qing": {"mind": 5.0, "body": 4.0, "charm": 3.0}},
		"fine": {"qing": {"mind": 50.4, "body": 40.0, "charm": 30.6}}, "free": {}}, true)
	main._on_world_state(w)
	main.hobby._process(0.05)


func acts(id: String, role := "qing") -> Array:
	return part.acts(part.thing(id), role).map(func(a: Array) -> String: return a[0])


func _run() -> void:
	load("res://scripts/pursuit/free_first.gd").seen_all = true  # 不是来看怎么露面的：全摆着
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	await process_frame
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.offline_preview = false
	main.life = {"turn": 60, "persons": {"qing": {"flags": ["p_known"]}, "mei": {"flags": ["p_known"]}},
		"works": [{"id": 3, "p": "paint", "m": "x", "by": "qing", "age": 9, "title": "窗台", "q": 70}, {"id": 4, "p": "run", "m": "x", "by": "mei", "age": 9, "title": "第一", "q": 70}]}
	main._stage_shown = str(load("res://scripts/ui/life_time.gd").at(60).stage)
	main.world.age = 20
	main.modal.visible = false
	part = main.hobby.part("home")
	var items: Array = main.content.nest.items
	_items(items)

	check(part.tab().is_empty(), "服务器没说家，就没有这个签")
	world({"shared": false, "qing": side({"no": {"piano": "这屋子小，放不下"}}), "mei": side({"side": "mei", "want": ["oils", 2, 0]}), "news": [{"n": 1, "kind": "buy", "role": "qing", "id": "pots", "text": "旧的"}]})
	check(part.tab().get("name") == "家", "有了就摆上")
	check(part._cards.is_empty(), "刚进门，以前的不再说一遍")
	check(acts("guitarold") == ["搬回来", "送阿蘅"], "钱够：搬回来，也能送")
	check(acts("sofa") == ["攒着它"], "钱不够：攒着")
	check(acts("piano").is_empty() == false or part.why("qing", "piano") != "", "放不下的写明白")
	check(not "搬回来" in acts("piano") and not "攒着它" in acts("piano"), "放不下的不让买")
	check(acts("oils", "mei").size() == 1 and str(acts("oils", "mei")[0]).begins_with("添"), "TA 攒着的，添一把")
	check(part.note().is_empty(), "没攒着就没有小签")

	# 那一页：每一格、两边都摆得下
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2520, 1080)]:
		root.size = size
		main.hobby._page = "home"
		main.hobby.open()
		main.hobby._page = "home"
		for hers: bool in [false, true]:
			for s: Array in Page.SHOPS:
				part._shop = s[0]
				part._hers = hers
				part._pick = "guitarold"
				main.hobby.refill()
				await process_frame
				await process_frame
				var view := Rect2(Vector2.ZERO, main.hobby.size).intersection(main.modal.get_global_rect())
				var pads := {}
				for b: BaseButton in main.modal_body.find_children("*", "BaseButton", true, false):
					var r := b.get_global_rect()
					check(r.position.x >= view.position.x - 1.0 and r.end.x <= view.end.x + 1.0, "%s 那一格横着出去了：%s %s %s" % [s[1], b.accessibility_name, r, view])
					if b is Page._Act:
						pads[b] = r
				for a: BaseButton in pads:
					check(pads[a].size.y >= 56.0 and pads[a].size.x >= 88.0, "按键太小：%s" % a.title)
				for l: BaseButton in main.modal_body.find_children("*", "BaseButton", true, false).filter(func(b: Node) -> bool: return b is Page._Thing):
					check(l.size.x >= 300.0, "票太窄了")
		main._close_modal()
	part._hers = false
	part._shop = ""
	# 头一回翻到「家」：只有谁的屋里和挑好的那几样，添过一样才分门别类
	var First: GDScript = load("res://scripts/pursuit/free_first.gd")
	First.seen_all = false
	main.hobby.first.n = 15
	part._hers = false
	for bought: bool in [false, true]:
		world({"shared": false, "qing": side({"own": ["pots"] if bought else []}), "mei": side({"side": "mei"})})
		var page := VBoxContainer.new()
		part.fill(page)
		check((page.get_child(0).get_child_count() > 3) == bought, "那一排%s：%d" % ["露面了" if bought else "先收着", page.get_child(0).get_child_count()])
		page.free()
	First.seen_all = true
	part._pick = ""

	# 买、攒、送：发出去的样子
	part.act({"buy": "guitarold"})
	check(main.net.sent.any(func(x: Array) -> bool: return x[1] == {"part": "home", "buy": "guitarold"}), "搬回来发出去了")

	# 到货：递一张卡；同一份再来不重说；到了那一等写在卡上
	world({"shared": false, "qing": side({"put": ["guitarold"], "own": ["guitarold"], "rank": 1, "want": ["sofa", 20, 4]}), "mei": side({"side": "mei"}),
		"news": [{"n": 2, "kind": "buy", "role": "qing", "by": "qing", "id": "guitarold", "text": "到了。", "rank": 1, "up": "有点样子了。"}, {"n": 3, "kind": "gift", "role": "mei", "by": "qing", "id": "bear", "text": "熊。"}]})
	check(part._cards.size() + int(is_instance_valid(main.hobby._shown)) == 2, "两样各递一张")
	if not part._cards.is_empty():
		check(str(part._cards[-1][0]) == "给阿蘅送到了", "送出去的说送到了：%s" % str(part._cards[-1][0]))
	check(acts("guitarold").size() == 1 and str(acts("guitarold")[0]).begins_with("卖了"), "有了的只能卖")
	var n: Dictionary = part.note()
	check(n.get("title") == "攒大沙发" and int(n.pct) == int(100.0 * 34.0 / 64.0), "攒着的写在小签上：%s" % [n])
	# 房子：旧的抵一部分，搬家是整屏一张；换了世界屋里重摆
	part._cards.clear()
	var money := 400.0
	world({"shared": false, "qing": side({"put": ["guitarold"], "own": ["guitarold"], "price": {"houseflat": 90, "housevilla": 580}}), "mei": side({"side": "mei"}), "news": []}, money)
	check(part.price("qing", part.thing("houseflat")) == 90.0 and part.price("qing", part.thing("bear")) == float(part.thing("bear").price), "房子照服务器算好的价")
	world({"shared": false, "qing": side({"own": ["guitarold"], "put": ["guitarold"], "past": "guitarold"}), "mei": side({"side": "mei"})}, 300.0)
	check(acts("guitarold").is_empty(), "上辈子留下的不卖")
	world({"shared": false, "qing": side({"own": ["tinbox"], "put": ["tinbox"], "no": {"tinbox": "已经有了", "rosin": "跟贺师傅处成老交情才有"}}), "mei": side({"side": "mei"})}, 300.0)
	check(acts("tinbox").is_empty() and acts("rosin").is_empty(), "街坊给的买不来也卖不掉")
	check(not part.picks("qing").any(func(d: Dictionary) -> bool: return d.has("folk") and str(d.id) in ["tinbox", "rosin"]), "不往挑给我的里摆")
	part._cards.clear()
	world({"shared": false, "qing": side({"own": ["tinbox"], "put": ["tinbox"]}), "mei": side({"side": "mei"}), "news": [{"n": 5, "kind": "folk", "role": "qing", "by": "qing", "id": "tinbox", "text": "饭盒。"}]}, 300.0)
	check(not part._cards.is_empty() and str(part._cards[-1][0]) == "街坊送来的", "街坊送来的，递一张卡：%s" % [part._cards])
	part._cards.clear()
	check(acts("houseflat") == ["搬过去"] and acts("housevilla") == ["攒着它"], "房子不能送：%s %s" % [acts("houseflat"), acts("housevilla")])
	check(part.picks("qing").back().has("house"), "挑给我的末一个是房子")
	world({"shared": false, "qing": side({"at": "newhome"}), "mei": side({"side": "mei"}), "news": [{"n": 9, "kind": "move", "role": "qing", "by": "qing", "id": "houseflat", "text": "钥匙是一串。头一晚睡在纸箱子上。"}]}, 11.0)
	check(part._cards.is_empty() and main.fx.is_busy(), "搬家是整屏一张")
	part._cards.clear()
	world({"shared": true, "qing": side({"put": ["guitarold"], "own": ["guitarold"]}), "mei": side({"put": ["guitarold"], "own": ["guitarold"]}), "news": [{"n": 3, "kind": "gift", "role": "mei", "by": "qing", "id": "bear", "text": "熊。"}]}, 11.0)
	check(part._cards.is_empty(), "说过的不再说")
	check(not acts("bear").has("送阿蘅"), "住一块儿了，不用送来送去")

	couplets()
	print("✓ unit_nest" if fails == 0 else "✗ %d 处不对" % fails)
	quit(0 if fails == 0 else 1)


## 自己写的春联贴在自家门上：最近的那一副；一人半副的两家都贴；送街坊的不算
func couplets() -> void:
	var hall := FakeHall.new()
	var one := FakeMain.new()
	one.content = main.content
	var by := func(id: int, m: String, who: String) -> Dictionary: return {"id": id, "p": "ink", "m": m, "by": who, "tag": "couplet"}
	Nest.couplets(hall, one)
	check(hall.door.is_empty(), "没写过春联，门上还是原来那副")
	one.life["works"] = [by.call(1, "door", "qing"), by.call(2, "floor", "mei")]
	Nest.couplets(hall, one)
	check(hall.door.size() == 1 and hall.door.qing[2] == "喜迎新春" and hall.door.qing[0].begins_with("梅花"), "头一副贴反了，送街坊的没贴自家门上：%s" % hall.door)
	one.life.works.append(by.call(3, "half", "mei"))
	Nest.couplets(hall, one)
	check(hall.door.qing == hall.door.mei and hall.door.mei[2] == "岁岁同岁", "一人半副的，两家门上都是")
	check(load("res://scripts/world3d/building3d.gd").new().has_method("paste"), "楼道的门换得了春联")
	hall.free()
	one.free()
