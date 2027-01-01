extends SceneTree
## 城里能做的事，在真街景里、真规则上走一遍再拍下来（docs/TOWN_DEEDS.md）：
##   bash native/build.sh linux && npm run server:build && node web/build.mjs --box && node tools/shots/deeds-save.mjs /tmp/a.json 20
##   xvfb-run -a godot --path client -s ../tools/shots/deeds.gd --resolution 1280x720 -- --save=/tmp/a.json --out=某目录 --plan=某.json
## plan 是一串步子：{"block": "zaoshi", "to": [x, y]} 换块；{"at": [x, y], "yaw": 度} 跳过去；{"tap": "tw_tree", "k": "deed", "id": "…"} 点那一样（id 不写就点头一样）；
## {"sheet": "tw_tree"} 摊开单子；{"push": 1} 推一下摇杆；{"wait": 秒}；{"clock": 几点几分，按分钟算}；{"stage": 0 到 2} 换岁数的身子；{"shot": "名字"}

const Box := preload("res://scripts/net/rules_box.gd")
const Rules := preload("res://scripts/walk/rules.gd")
const Op := preload("res://scripts/net/protocol.gd")
const Walk := preload("res://scripts/walk/walk.gd")

class Net extends Node:
	signal pursuit_heard(d: Dictionary)
	var seat: RefCounted
	var rules: RefCounted
	var whole := {}
	var w: Node3D
	var t := 0.0
	var minute := 990.0
	func _send(op: int, body: Dictionary) -> void:
		seat.sendMsg(op, JSON.stringify(body))
	func _process(delta: float) -> void:
		t += delta
		if w != null and t > 0.2:               # 报位置的活平常归 walk/city_view.gd
			t = 0.0
			w.clock(minute)                     # 天光平常也归它拨
			seat.sendMsg(Op.MOVE, JSON.stringify({"c": [w.me.position.x, -w.me.position.z, w.me.position.y, w.me.face]}))
		var got: String = seat.drain()
		if got == "":
			return
		for m: Dictionary in JSON.parse_string(got):
			var d: Dictionary = JSON.parse_string(m.data)
			match int(m.op):
				Op.WORLD:
					if d.has("dl"):
						d.erase("dl")
						whole.merge(d, true)
					else:
						whole = d
					rules.take_world(whole.duplicate(true))
				Op.SNAPSHOT:
					rules.take_snapshot(d)
				Op.PURSUIT:
					pursuit_heard.emit(d)
				Op.ERROR:
					print("规则说不行：", d)

var out := "/tmp/deeds"
var w: Node3D
var net: Net


func _initialize() -> void:
	_run()


func _run() -> void:
	var save := ""
	var plan := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save="):
			save = a.trim_prefix("--save=")
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--plan="):
			plan = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--plan=")))
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	RenderingServer.render_loop_enabled = false      # 云端没显卡：只在要拍的那几帧画；规则按真时间走，别加 --fixed-fps
	DirAccess.copy_absolute(save, out + "/run.json")
	var box: Node = Box.new()
	box.save_path = out + "/run.json"
	root.add_child(box)
	net = Net.new()
	net.seat = box.seat()
	net.rules = Rules.new()
	net.rules.net = net
	net.rules.content = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	root.add_child(net)
	var mine: Dictionary = JSON.parse_string(await net.seat.rpcCall("lifeline_list", JSON.stringify({"protocol": Op.VERSION})))
	var got: Dictionary = JSON.parse_string(await net.seat.rpcCall("lifeline_open", JSON.stringify({"lifelineId": mine.items[0].lifelineId if mine.has("items") else mine.lifelines[0].lifelineId, "protocol": Op.VERSION})))
	await net.seat.joinMatch(got.matchId, JSON.stringify({"protocol": str(Op.VERSION)}))
	w = Walk.new()
	w.quiet = true
	w.rules = net.rules
	root.add_child(w)
	while not w.on or net.rules.world.is_empty():
		await process_frame
	w.me.jump(w.Map.to3(Vector2(-57, 58)))
	net.w = w
	for s: Dictionary in plan:
		await _step(s)
	print("街坊 ", w.deeds.folk.at, "  搭出来的 ", w.deeds.folk.people.keys())
	print("完，%d 毫秒" % Time.get_ticks_msec())
	net.queue_free()
	box.queue_free()
	quit()


func _step(s: Dictionary) -> void:
	if s.has("block"):                     # 换到那一块
		await w.travel(s.block, Vector2(s.to[0], s.to[1]), 0.0)
	if s.has("at"):
		w.me.jump(w.Map.to3(Vector2(s.at[0], s.at[1]), float(s.get("h", 0.0))))
		w.me.face = deg_to_rad(float(s.get("yaw", 0.0)))
		w.cam.snap(w.me)
	if s.has("near"):                      # 站到 TA 旁边、站到某样东西跟前
		var to: Vector3 = w.ta.position if s.near == "ta" else w.Map.to3(Vector2(w.deeds.by[s.near].at[0], w.deeds.by[s.near].at[1]))
		var on := Vector2.INF                    # 墙根底下的东西：往墙外偏会站到墙那头去，挑一个挪得最少的
		var off := INF
		for d: Vector2 in [Vector2(1.6, -2.0), Vector2(-1.6, -2.0), Vector2(1.6, 2.0), Vector2(-1.6, 2.0)]:
			var p: Vector2 = w.Map.flat(to) + d
			var q: Vector2 = w.city.near(p)
			if p.distance_to(q) < off - 0.2:
				off = p.distance_to(q)
				on = q
		w.me.jump(w.Map.to3(on))
		w.me.face = atan2(to.x - w.me.position.x, to.z - w.me.position.z)
		w.cam.snap(w.me)
	if s.has("clock"):
		net.minute = float(s.clock)
	if s.has("stage"):
		w._pick("stage", int(s.stage))
	if s.has("wait"):
		await _wait(float(s.wait))
	if s.has("sheet"):
		w.deeds.ui.open(str(s.sheet))
	if s.has("push"):
		w.auto = Vector2(0, -1)
		await _wait(0.3)
		w.auto = Vector2.INF
	if s.has("tap"):
		var t: Dictionary = w.deeds.by[s.tap]
		var pick := {}
		for o: Dictionary in w.deeds.list(t):
			if pick.is_empty() and (not s.has("id") or o.id == s.id) and (not s.has("k") or o.k == s.k):
				pick = o
		print("  %s：%s" % [s.tap, w.deeds.list(t).map(func(o: Dictionary) -> String: return str(o.label) + ("（%s）" % o.lack if o.has("lack") else ""))])
		if pick.is_empty():
			print("✗ 没有这一样：", s)
			return
		w.deeds.choose(t, pick)
	if s.has("shot"):
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s.shot])
		RenderingServer.render_loop_enabled = false
		print("%s  人在 %s 镜头离 %.1f%s  手上 %s  TA %s  跟前 %s  说 %s" % [s.shot, w.Map.flat(w.me.position).snappedf(0.1), w.cam.position.distance_to(w.me.position), "（太近，人不画）" if w.cam.close else "", w.deeds.now.get("o", {}).get("label", "—"), w.deeds.doing(w.ta.role).get("label", "—"), w.deeds.near.map(func(q: Dictionary) -> String: return q.t.id + ("" if q.seen else "×")), w.deeds.said])


func _wait(secs: float) -> void:
	await create_timer(secs).timeout
