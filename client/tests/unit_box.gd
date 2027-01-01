extends SceneTree
## 安装包里自带的规则（scripts/net/rules_box.gd）：godot --headless --path client -s res://tests/unit_box.gd
## 先 bash native/build.sh linux && node web/build.mjs --box；没有这两样就跳过（平常的单测机上没有）。
## 看住的是：不连网开得了一条线、投得了胎、日子往前走、走着玩的位置传得回来；两个人进同一间房都收得到；存了重开接得上。
const Box := preload("res://scripts/net/rules_box.gd")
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
	# 存了重开
	b.save_now()
	b.queue_free()
	await b.tree_exited
	b = _open()
	var list := await _rpc(b.seat(), "lifeline_list", {})
	_no((list.get("lifelines", []) as Array).size() == 2, "重开以后该有两条线，有 %s" % [list])
	b.queue_free()
	await b.tree_exited
	DirAccess.remove_absolute(SAVE)
	print("✓ 自带的规则：不连网投得了胎、走得动，两个人进得了一间房，重开接得上" if fails == 0 else "✗ %d 处不对" % fails)
	quit(1 if fails > 0 else 0)
