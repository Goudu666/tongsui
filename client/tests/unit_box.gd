extends SceneTree
## 安装包里自带的规则（scripts/net/rules_box.gd）：godot --headless --path client -s res://tests/unit_box.gd
## 先 bash native/build.sh linux && node web/build.mjs --box；没有这两样就跳过（平常的单测机上没有）。
## 看住的是：不连网开得了一条线、投得了胎、日子往前走、走着玩的位置传得回来；两个人进同一间房都收得到；存了重开接得上。
const Box := preload("res://scripts/net/rules_box.gd")
const Lan := preload("res://scripts/net/rules_lan.gd")
const Op := preload("res://scripts/net/protocol.gd")
const SAVE := "user://unit_box.json"
var fails := 0


func _no(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _open(save := SAVE) -> Node:
	var b: Node = Box.new()
	b.save_path = save
	b.failed.connect(func(w: String) -> void: _no(false, "规则机说：" + w))
	root.add_child(b)
	return b


func _rpc(s: RefCounted, id: String, body: Dictionary) -> Dictionary:
	var r: Variant = JSON.parse_string(await s.rpcCall(id, JSON.stringify(body)))
	_no(r is Dictionary and not r.has("__error"), "%s 没成：%s" % [id, r])
	return r if r is Dictionary else {}


## 收信，直到每个人都收到 want 这一号（最多 secs 秒）：号 → 最后一封
func _mail(seats: Array, want: int, secs := 20.0) -> Array:
	var out: Array = seats.map(func(_s: Variant) -> Dictionary: return {})
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until and not out.all(func(d: Dictionary) -> bool: return d.has(want)):
		await process_frame
		for i in seats.size():
			var t: String = seats[i].drain()
			if t != "":
				for m: Dictionary in JSON.parse_string(t):
					out[i][int(m.op)] = JSON.parse_string(m.data)
	return out


## 第二台手机从 Wi‑Fi 进来（scripts/net/rules_lan.gd）：这儿在一个进程里开两头，走 127.0.0.1
func _lan(b: Node, me: RefCounted) -> void:
	b.name = Box.NODE
	var city: Node = Lan.new()
	var away: Node = Lan.new()
	away.id = "lan-" + "b".repeat(32)
	for n: Node in [city, away]:
		n.port = Lan.PORT + 7
		root.add_child(n)
	_no(city.host("小满"), "开不了门")
	var made := await _rpc(me, "lifeline_create", {"name": "小满"})
	city.waiting_code = made.code
	var seen: Array = []
	away.found.connect(func(c: Dictionary) -> void: seen.append(c))
	away.look()
	for i in 120:
		if seen.is_empty():
			await process_frame
	away.stop_look()
	_no(not seen.is_empty() and seen[0].code == made.code and seen[0].name == "小满", "没找着那座城：%s" % [seen])
	var ta: RefCounted = await away.knock("127.0.0.1", "" if seen.is_empty() else seen[0].id)
	_no(ta != null, "敲不开门")
	if ta == null:
		return
	_no(JSON.parse_string(await ta.rpcCall("lifeline_create", "{}")).has("__error"), "客人不该在别人手机里开线")
	await _rpc(ta, "lifeline_join", {"code": made.code, "name": "阿蘅"})
	for s: RefCounted in [me, ta]:
		var got := await _rpc(s, "lifeline_open", {"lifelineId": made.lifelineId, "protocol": Op.VERSION})
		_no(await s.joinMatch(got.matchId, JSON.stringify({"protocol": str(Op.VERSION)})), "从 Wi‑Fi 进不了房")
		s.sendMsg(Op.ROLL, JSON.stringify({"confirm": true}))
	var m: Array = await _mail([me, ta], Op.WORLD)
	_no(str(m[1].get(Op.SNAPSHOT, {}).get("you", "")) == "mei" and m[1].has(Op.WORLD), "从 Wi‑Fi 来的该是阿蘅，也收得到 WORLD")
	# 断了再连：还是 TA
	ta.close()
	_no(not ta.alive() and await ta.reopen(), "断了连不回来")
	_no((await _rpc(ta, "lifeline_list", {})).get("lifelines", []).size() == 1, "连回来认不出是 TA")
	# 乱说话的、话太长的：挂断，城照开着
	var bad := StreamPeerTCP.new()
	bad.connect_to_host("127.0.0.1", city.port)
	for i in 30:
		bad.poll()
		await process_frame
	bad.put_u32(0x7fffffff)
	for i in 30:
		bad.poll()
		await process_frame
	_no(bad.get_status() != StreamPeerTCP.STATUS_CONNECTED, "话太长的该挂断")
	_no(ta.alive(), "挂别人的时候把 TA 也挂了")
	ta.leaveMatch()
	me.leaveMatch()
	await process_frame
	city.unhost()
	for n: Node in [city, away]:
		n.queue_free()


func _run() -> void:
	await process_frame
	if not Box.available():
		print("— 没编规则机，跳过（native/build.sh、web/build.mjs --box）")
		quit(0)
		return
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	var b := _open()
	var me: RefCounted = b.seat()
	# 一个人过
	var made := await _rpc(me, "lifeline_create", {"name": "小满", "solo": true})
	var got := await _rpc(me, "lifeline_open", {"lifelineId": made.lifelineId, "protocol": Op.VERSION})
	_no(await me.joinMatch(got.matchId, JSON.stringify({"protocol": str(Op.VERSION)})), "进不了房")
	me.sendMsg(Op.ROLL, JSON.stringify({"confirm": true}))
	var m: Array = await _mail([me], Op.WORLD)
	_no(m[0].has(Op.SNAPSHOT) and m[0].has(Op.WORLD) and not m[0].has(Op.ERROR), "投完胎该有快照和 WORLD，收到的是 %s" % [m[0].keys()])
	me.sendMsg(Op.MOVE, JSON.stringify({"c": [-57.0, 58.0, 0.0, 1.5], "seq": 1}))
	var a := {}
	for i in 5:          # WORLD 只带变了的那几栏，位置在哪一封里说不准
		m = await _mail([me], Op.WORLD)
		var who: Variant = (m[0].get(Op.WORLD, {}) as Dictionary).get("actors")
		a = who.qing if who is Dictionary and who.qing.has("c") else a
	_no(a.get("c") == [-57.0, 58.0, 0.0, 1.5], "城图上的位置没传回来：%s" % [a.get("c")])
	me.leaveMatch()
	# 两个人：第二台手机坐另一个座位
	var ta: RefCounted = b.seat("u-ta-0000000001")
	made = await _rpc(me, "lifeline_create", {"name": "小满"})
	_no(str(made.get("code", "")).length() == 6, "两个人过的线该有配对码")
	await _rpc(ta, "lifeline_join", {"code": made.code, "name": "阿蘅"})
	for s: RefCounted in [me, ta]:
		got = await _rpc(s, "lifeline_open", {"lifelineId": made.lifelineId, "protocol": Op.VERSION})
		_no(await s.joinMatch(got.matchId, JSON.stringify({"protocol": str(Op.VERSION)})), "两个人的房进不去")
		s.sendMsg(Op.ROLL, JSON.stringify({"confirm": true}))
	m = await _mail([me, ta], Op.WORLD)
	_no(m[0].has(Op.WORLD) and m[1].has(Op.WORLD), "两个人都该收得到 WORLD")
	_no(str(m[1].get(Op.SNAPSHOT, {}).get("you", "")) == "mei", "第二个人该是阿蘅")
	ta.leaveMatch()
	await _lan(b, me)
	# 存了重开
	b.save_now()
	b.queue_free()
	await b.tree_exited
	b = _open()
	var list := await _rpc(b.seat(), "lifeline_list", {})
	_no((list.get("lifelines", []) as Array).size() == 3, "重开以后该有三条线，有 %s" % [list])
	b.queue_free()
	await b.tree_exited
	DirAccess.remove_absolute(SAVE)
	print("✓ 自带的规则：不连网投得了胎、走得动，两个人进得了一间房，第二台手机从 Wi‑Fi 进得来，重开接得上" if fails == 0 else "✗ %d 处不对" % fails)
	quit(1 if fails > 0 else 0)
