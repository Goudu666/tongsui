extends SceneTree
## 城里点一下就做（scripts/walk/deeds/，docs/TOWN_DEEDS.md）：godot --headless --path client -s res://tests/unit_deeds.gd
## 规则那边用假的顶着。看住的是：每样东西都站得过去、不站进墙里；跟前有什么就问什么；点一下走过去开始做；做完自己停、说一句；
## 推摇杆就停、跟规则说一声；规则不认就收手；爱好做着做着换做法；回家人进屋；单子上差着的也点得动。
const Walk := preload("res://scripts/walk/walk.gd")
const Map := preload("res://scripts/walk/map.gd")
const Rules := preload("res://scripts/walk/rules.gd")
const DT := 1.0 / 30.0
var fails := 0
var w: Node3D
var net: Net


class Net extends Node:
	signal pursuit_heard(d: Dictionary)
	var sent := []
	func _send(_op: int, body: Dictionary) -> void:
		sent.append(body)


class Block extends Node3D:             # 只装了学校街这一块的城
	var block := "xuexiao"


func _no(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	net = Net.new()
	root.add_child(net)
	var rules := Rules.new()
	rules.net = net
	rules.content = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	rules.life = {"age": 20}
	w = Walk.new()
	w.quiet = true
	w.rules = rules
	root.add_child(w)
	while not w.on:
		await process_frame
	w.set_process(false)             # 这里自己一帧一帧推
	var d: Node = w.deeds
	_no(d != null and d.things.size() > 60, "清单没接上")
	w.me.jump(Map.to3(Vector2(-57, 58)))
	for i in 3:
		await physics_frame
	await _spots(d)
	_blocks(d)
	# 问跟前
	net.sent.clear()
	await _go(10)
	var ask: Array = net.sent.filter(func(b: Dictionary) -> bool: return b.has("look"))
	_no(ask.size() == 1 and "tw_tree" in ask[0].look and (ask[0].look as Array).size() <= 8, "站在院里该问一回大槐树，问的是 %s" % [ask])
	_hear({"tw_tree": [{"k": "deed", "id": "tn_tree_climb", "label": "爬树"}, {"k": "do", "id": "guitar", "way": "mu_gt_chords", "label": "吉他：练和弦", "lv": 2}, {"k": "deed", "id": "x", "label": "灰的", "lack": "体魄要到 4"}]})
	# 点一下，走过去，开始做
	var tree: Dictionary = d.by.tw_tree
	var o: Dictionary = d.list(tree)[0]
	net.sent.clear()
	d.choose(tree, o)
	_no(net.sent.is_empty() and not d.going.is_empty(), "还没走到就动手了")
	await _till(func() -> bool: return not d.now.is_empty())
	_no(net.sent.any(func(b: Dictionary) -> bool: return b.get("at") == "tw_tree" and b.get("k") == "deed"), "走到了没开始做：%s" % [net.sent])
	_no(not w.me.working.is_empty() and w.me.position.distance_to(Map.to3(Vector2(tree.at[0], tree.at[1]))) < 3.2, "该站在树跟前做着")
	_no(not d.ui.hit(Vector2(-99, -99)).has("what"), "屏幕外头也点得着")
	# 规则说做着，再说做完
	_world({"qing": {"th": "tw_tree", "k": "deed", "id": o.id, "label": "爬树", "like": "climb", "sec": 5}}, {})
	await _go(5)
	_no(d.now.get("sure", false), "规则认了还当没认")
	net.sent.clear()
	_world({}, {"qing": {"n": 1, "th": "tw_tree", "id": o.id, "text": "爬到顶了。", "s": {"body": 0.05}, "xp": {"guitar": 3}}})
	_no(d.now.is_empty() and w.me.working.is_empty(), "做完了还站着做")
	_no(str(d.said.qing.text) == "爬到顶了。" and "体魄 +0.5" in d.said.qing.bits, "做完那一句不对：%s" % [d.said])
	_no(not net.sent.any(func(b: Dictionary) -> bool: return b.has("stop")), "自己做完的不该再喊停")
	_world({}, {"qing": {"n": 1, "th": "tw_tree", "id": o.id, "text": "爬到顶了。"}})
	await _go(150)
	_no(d.said.is_empty(), "那一句该自己收起来")
	# 爱好：一直做，换做法，推摇杆停
	net.sent.clear()
	d.choose(tree, d.list(tree)[1])
	await _till(func() -> bool: return not d.now.is_empty())
	_no(net.sent.any(func(b: Dictionary) -> bool: return b.get("do") == "guitar" and b.get("way") == "mix"), "爱好没发出去：%s" % [net.sent])
	_free("do", "mu_gt_chords")
	await _go(60)
	_no(not w.me.working.is_empty(), "爱好做着做着自己停了")
	_free("rest", "mu_gt_chords")
	await _go(2)
	_no(w.me.fig.loop == "sit", "歇着该坐下，现在是 " + str(w.me.fig.loop))
	net.sent.clear()
	w.auto = Vector2(0, -1)
	await _go(6)
	w.auto = Vector2.INF
	_no(net.sent.any(func(b: Dictionary) -> bool: return b.has("stop")) and d.now.is_empty(), "推了摇杆没停")
	rules.world.erase("free")
	# 规则不认：过一会儿自己收手
	w.me.jump(Map.to3(Vector2(-57, 58)))
	d.choose(tree, o)
	await _go(240)
	_no(d.now.is_empty() and w.me.working.is_empty(), "规则没认，人还在那儿比划")
	# 差着的：问一声，人不动
	net.sent.clear()
	d.choose(tree, d.list(tree)[2])
	_no(net.sent.size() == 1 and d.going.is_empty() and d.now.is_empty(), "差着的那样不该动手")
	# 回家：人进屋，出来还在门口
	var home: Dictionary = d.by.tw_yard_home
	d.choose(home, {"k": "sleep", "id": "sleep", "label": "回屋睡觉"})
	await _till(func() -> bool: return not d.now.is_empty())
	_no(not w.me.visible and d.now.get("t", {}) == home, "回屋了门口还站着人")
	w.me.rest()
	_no(w.me.visible, "出来了看不见人")
	# 街坊：走近了才搭出来，走了就拆
	w.me.jump(Map.to3(Vector2(-21, 53)))
	_world({}, {}, {"he": "tw_barber", "ding": "tw_fish"})
	await _go(20)
	_no(d.folk.people.has("he") and not d.folk.people.has("ding"), "理发馆跟前该有老何，没有钓鱼的")
	_world({}, {}, {})
	await _go(3)
	_no(d.folk.people.is_empty(), "人走了还站着")
	print("✓ 城里点一下就做：%d 样东西处处站得过去，做完、停手、不认、回家都对" % d.things.size() if fails == 0 else "✗ %d 处不对" % fails)
	w.queue_free()
	net.queue_free()
	quit(1 if fails > 0 else 0)


## 一次只装一块：别的块里的东西不认
func _blocks(d: Node) -> void:
	_no(d.things.filter(d.here).any(func(t: Dictionary) -> bool: return t.id == "tw_tree"), "站在河畔里，该认得大槐树")
	d.walk = Block.new()
	var got: Array = d.things.filter(d.here).map(func(t: Dictionary) -> String: return t.id)
	_no("tw_arcade" in got and "tw_flag" in got and not "tw_tree" in got and not "tw_clock" in got, "装着学校街，认的是 %s" % [got])
	d.walk.free()
	d.walk = w


## 每样东西站得过去：站的地方离它不远，地上的都走得到。城分了块的，一块一块装上看，没铺的也看
func _spots(d: Node) -> void:
	var laid := {}                 # 没分块的时候，街还没铺到的先不看
	var mid := {}                  # 每块从哪儿出发
	for p: Dictionary in w.rules.content.town.places:
		laid[p.id] = p.laid
		if p.at == "out" and not mid.has(p.b):
			mid[p.b] = Vector2(p.x, p.y)
	if not w.has_method("travel"):
		_reach(d, d.things.filter(func(q: Dictionary) -> bool: return laid[q.place]), Map.P["院心"])
		return
	for b: String in mid:
		var mine: Array = d.things.filter(func(q: Dictionary) -> bool: return d._in[q.place] == b)
		if mine.is_empty():
			continue
		await w.travel(b, mid[b], 0.0)
		for i in 3:
			await physics_frame
		_reach(d, mine, Map.flat(w.me.position))
	await w.travel("hepan", Vector2(-57, 58), 0.0)
	for i in 3:
		await physics_frame


func _reach(d: Node, list: Array, from: Vector2) -> void:
	for t: Dictionary in list:
		var s: Dictionary = d.stand(t, w.me)
		var gap := Map.flat(s.at).distance_to(Vector2(t.at[0], t.at[1]))
		_no(gap < 3.0, "%s：站到 %.1f 米外头去了" % [t.id, gap])
		for e: Dictionary in t.deeds:
			if e.has("seat"):
				var sat: Dictionary = d.stand(t, w.me, e.id)
				_no(e.seat is Array or (sat.place as Dictionary).is_empty(), "%s：写着站着做，却坐下了" % e.id)
				_no(Map.flat(sat.at).distance_to(Vector2(t.at[0], t.at[1])) < 3.0 and not w.city.route(from, Map.flat(sat.near)).is_empty(), "%s：那个座走不到" % e.id)
		if float(t.h) < 1.0:
			_no(not w.city.route(from, Map.flat(s.near)).is_empty(), "%s：走不到跟前" % t.id)


func _go(n: int) -> void:
	for i in n:
		w._process(DT)
		if i % 10 == 0:
			await physics_frame


func _till(done: Callable) -> void:
	for i in 60:
		if done.call():
			return
		await _go(5)


func _hear(look: Dictionary) -> void:
	net.pursuit_heard.emit({"part": "town", "reply": {"look": look}})


func _world(who: Dictionary, last: Dictionary, folk := {}) -> void:
	w.rules.take_world({"part_town": {"who": who, "last": last, "folk": folk, "work": {}, "marks": {}}})


func _free(st: String, way: String) -> void:
	w.rules.take_world({"free": {"min": 600, "night": false, "who": {"qing": {"id": "guitar", "way": way, "st": st, "m": 10, "n": 1, "k": 1, "town": "tw_tree"}}}, "part_town": {"who": {}, "last": {}}})
