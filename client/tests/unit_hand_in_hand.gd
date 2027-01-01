extends SceneTree
## 两台手机牵着手过口子：另开一个程序当第二台，位置走本机网络报。领着的点地面往口子外头走，牵着的要一回就跟到、不来回弹。
## 每块的每个口子都走：godot --headless --path client -s res://tests/unit_hand_in_hand.gd -- --all   （平时只走几个，省时间）
const Map := preload("res://scripts/walk/map.gd")
const Rules := preload("res://scripts/walk/rules.gd")
const SOME := [["hepan", "hepan_yangfang"], ["yangfang", "hepan_yangfang"], ["hepan", "hepan_xuexiao_2"]]
var w: Node3D
var udp := PacketPeerUDP.new()
var peer := {}
var second := false
var hops := 0              ## 第二台换了几回块
var n := 0
var bad := 0


func _no(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	second = "--second" in args
	var port := 47000 + (OS.get_process_id() % 900) * 2
	for s: String in args:
		if s.begins_with("--port="):
			port = int(s.trim_prefix("--port="))
	udp.bind(port + int(second), "127.0.0.1")
	udp.set_dest_address("127.0.0.1", port + int(not second))
	var pid := -1
	if not second:
		pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/unit_hand_in_hand.gd", "--", "--second", "--port=%d" % port])
	w = load("res://scenes/walk.tscn").instantiate()
	var r := Rules.new()
	r.role = "mei" if second else "qing"
	r.life = {"turn": 60, "persons": {"qing": {"alive": true}, "mei": {"alive": true}}}
	r.world = {"walk": {"lead": "qing"}}
	w.rules = r
	w.quiet = true
	root.add_child(w)
	w.arrived.connect(func(_to: String) -> void: hops += 1)
	while not w.on:
		await process_frame
	var t := Time.get_ticks_msec()
	while peer.is_empty() and Time.get_ticks_msec() - t < 60000:
		await _tick()
	if second:
		t = Time.get_ticks_msec()
		while not peer.get("bye", peer.is_empty()) and Time.get_ticks_msec() - t < 600000:
			await _tick()
		quit()
		return
	_no(not peer.is_empty(), "第二台没起来")
	var ways: Array = SOME
	if "--all" in args:
		ways = []
		for x: String in Map.LAID:
			for q: Dictionary in Map.plan["出口"]:
				if q["两头"].has(x) and q["两头"].keys().all(func(k: String) -> bool: return k in Map.LAID):
					ways.append([x, q.id])
	for q: Array in ways if bad == 0 else []:
		await _cross(q[0], q[1])
	for i in 5:
		udp.put_var({"bye": true})
	await create_timer(0.5).timeout
	if OS.is_process_running(pid):
		OS.kill(pid)
	print("✓ 牵着手过口子：%d 回，牵着的都一回就跟到" % ways.size() if bad == 0 else "✗ %d 处不对" % bad)
	quit(1 if bad else 0)


func _cross(x: String, id: String) -> void:
	if Map.area != x:
		await w.travel(x, Map.P[Map.AREAS[x]["点"][0]], 0.0)
	var m: Dictionary = Map.MOUTHS.filter(func(q: Dictionary) -> bool: return q.id == id)[0]
	w.me.jump(Map.to3(w.city.near(m.back)))
	await _until(func() -> bool: return _beside(), 12.0)
	await _secs(0.8)
	var was: int = peer.get("hops", 0)
	_no(w.walk_to(m.mid + m.out), "%s 去 %s：点了走不过去" % [x, m.to])
	await _until(func() -> bool: return Map.area != x and not w._travel, 12.0)
	_no(Map.area == m.to, "%s 去 %s（%s）：领着的没过去，停在 %s" % [x, m.to, id, Map.flat(w.me.position)])
	await _until(func() -> bool: return _beside(), 12.0)
	await _secs(1.0)
	_no(_beside(), "%s 去 %s：牵着的没跟来，TA 在 %s" % [x, m.to, peer.get("b")])
	_no(int(peer.get("hops", 0)) - was == 1, "%s 去 %s：牵着的换了 %d 回块" % [x, m.to, int(peer.get("hops", 0)) - was])


func _beside() -> bool:
	return peer.get("b") == Map.area and w.ta_here() and Map.flat(w.me.position).distance_to(peer.at) < 3.5


func _until(done: Callable, limit: float) -> void:
	var t := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await _tick()


func _secs(s: float) -> void:
	await _until(func() -> bool: return false, s)


func _tick() -> void:
	n += 1
	if n % 6 == 0:
		udp.put_var({"at": Map.flat(w.me.position), "b": Map.area, "hops": hops, "high": maxf(w.me.position.y, 0.0), "face": w.me.face})
	while udp.get_available_packet_count() > 0:
		var q: Dictionary = udp.get_var()
		if q.has("at"):
			peer = q
			w.ta_net = {"at": q.at, "high": q.high, "face": q.face, "t": 0.0}
		else:
			peer["bye"] = true
	await process_frame
