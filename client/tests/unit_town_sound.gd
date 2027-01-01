extends SceneTree
## 四面走的街上的声音（audio/town_sound.gd、town_music.gd、metro_sound.gd）：表里的东西都真有、站得对地方；远近、隔墙、钟点、天气；
## 走到边界歌怎么接；地铁一趟车的钟；试走包该带的都带了。
##   godot --headless --path client -s res://tests/unit_town_sound.gd
const Town := preload("res://scripts/audio/town_sound.gd")
const Metro := preload("res://scripts/audio/metro_sound.gd")
const Music := preload("res://scripts/audio/town_music.gd")
const SongBook := preload("res://scripts/ui/song_book.gd")
const DT := 0.05

var fails := 0
var ears: Node
var cam: Camera3D
var plan: Dictionary


func _ok(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("✗ ", what)


func _initialize() -> void:
	await process_frame
	seed(7)
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://data/walk/plan.json"))
	var world := Node3D.new()
	root.add_child(world)
	cam = Camera3D.new()
	world.add_child(cam)
	ears = Town.new()
	root.add_child(ears)
	ears.setup(world, plan)
	_table()
	_where()
	_walls()
	_hours()
	_near()
	_songs()
	_cross()
	_years()
	_metro()
	_pack()
	print("✓ 街上的声音" if fails == 0 else "✗ %d 处不对" % fails)
	quit(1 if fails > 0 else 0)


func _at(x: float, y: float, high := 0.0) -> Vector3:
	return Vector3(x, high, -y)


func _run(seconds: float, me: Vector3, more := {}) -> void:
	cam.look_at_from_position(me + Vector3(-3.4, 2.3, 0), me + Vector3.UP * 1.6)
	var now := {"me": me, "cam": cam, "minute": 930.0, "season": "summer", "stage": "childhood", "role": "qing"}
	now.merge(more, true)
	for i in int(seconds / DT):
		ears.tick(DT, now)


func _table() -> void:
	var t: Dictionary = ears.table
	for id: String in t.blocks:
		var seen := {}
		var box: Array = plan["场景"].filter(func(q: Dictionary) -> bool: return q.id == id).map(func(q: Dictionary) -> Array: return q["框"]).reduce(func(a: Array, b: Array) -> Array: return b, [])
		for s: Dictionary in t.blocks[id].spots:
			if s.has("at") and not box.is_empty():
				_ok(Rect2(box[0], box[1], box[2] - box[0], box[3] - box[1]).grow(12.0).has_point(Vector2(s.at[0], s.at[1])), "%s 的 %s 摆到外头去了" % [id, s.id])
			_ok(not seen.has(s.id), "%s 里有两个 %s" % [id, s.id])
			seen[s.id] = true
			for f: String in s.get("shots", []) + ([s.loop] if s.has("loop") else []):
				_ok(ResourceLoader.exists(Town._path(f) + ".ogg"), "%s 的声音没有：%s" % [s.id, f])
			_ok(float(s.near) < float(s.far), s.id + " 远近写反了")
			_ok(s.has("at") or s.has("line") or s.has("around"), s.id + " 没写在哪儿")
			for e: String in s.get("era", []):
				_ok(t.eras.has(e), "%s 写了没有的年代：%s" % [s.id, e])
			for h: Array in s.get("hours", []):
				_ok(float(h[0]) < float(h[1]), s.id + " 的钟点写反了")
		for list: Dictionary in _lists(t.blocks[id]):
			for s: String in list.day + list.night:
				_ok(s == "age" or Music.there(s), "%s 的歌没有：%s" % [id, s])
	for n: String in t.beds:
		_ok(ResourceLoader.exists("res://audio/amb/%s.ogg" % n), "底子声没有：" + n)
	for group: String in ["spaces", "insides"]:
		for k: String in t[group]:
			for n: String in t[group][k].beds:
				_ok(t.beds.has(n), "%s 的底子声没写进 beds：%s" % [k, n])
	var kinds: Array = t.floors.values() + ["concrete", "snow", "wet"] + t.insides.values().map(func(q: Dictionary) -> String: return q.floor)
	for k: String in kinds:
		for i in Town.TAKES:
			_ok(ResourceLoader.exists("res://audio/sfx/step_%s_%d.ogg" % [k, i]), "脚步声没有：%s %d" % [k, i])
	for n: String in t.floors:
		_ok(n == "" or plan["路"].any(func(q: Dictionary) -> bool: return q["名"] == n), "图上没有这条路：" + n)


func _where() -> void:
	var p: Dictionary = plan["点"]
	var v := func(n: String) -> Vector3: return _at(p[n][0], p[n][1])
	for q: Array in [["院心", "yard", "brick"], ["院门", "gate", "brick"], ["胡同中", "lane", "brick"], ["小卖部", "street", "asphalt"], ["桥心", "bridge", "metal"], ["梧桐路", "street", "asphalt"],
			["校园夹道", "school_lane", "brick"], ["中学校门里", "playground_b", "concrete"], ["影院前", "street", "asphalt"], ["钟楼空地", "clock_square", "brick"], ["老厂院里", "works", "concrete"],
			["大院院子", "compound", "concrete"], ["亭子", "park", "brick"], ["河湾", "dike", "brick"]]:
		var at: Vector3 = v.call(q[0])
		_ok(ears.where(Vector2(at.x, -at.z), 0.0) == q[1], "%s 该是 %s，认成了 %s" % [q[0], q[1], ears.where(Vector2(at.x, -at.z), 0.0)])
		_ok(ears.floor_at(at) == q[2], "%s 脚底下该是 %s，认成了 %s" % [q[0], q[2], ears.floor_at(at)])
	_ok(ears.floor_at(_at(-118, -30)) == "grass" and ears.floor_at(_at(90, 41.5)) == "gravel" and ears.floor_at(_at(51.5, 44.5)) == "sand", "公园的草、煤渣道、沙坑")
	_ok(ears.where(Vector2(-3, 34), 9.3) == "roof" and ears.floor_at(_at(-3, 34, 9.3)) == "concrete", "三号楼顶上")


func _walls() -> void:
	ears._gather(Vector2(-26, 24))
	_ok(ears._between(_at(-28, 23, 2), _at(-24.2, 25, 1.2))[0] == 0.0, "早点铺跟前当中没东西")
	_ok(ears._between(_at(-3, 22, 2), _at(-3, 50, 1.2)) == Town.HOUSE, "隔着三号楼该闷")
	_ok(ears._between(_at(-3, 22, 2), _at(-3, 50, 60))[0] > Town.HOUSE[0], "从楼顶上头过来的不闷")
	ears._gather(Vector2(-57, 58))
	_ok(float(ears._between(_at(-57, 58, 2), _at(-50, 40, 1.2))[0]) < 0.0, "院里听胡同隔着墙")


func _hours() -> void:
	var s := {"hours": [[300, 600]], "wet": 0.25, "seasons": ["summer"]}
	var v := func(now: Dictionary) -> float:
		ears._now = now
		return ears.share(s)
	_ok(v.call({"minute": 450.0}) == 1.0 and v.call({"minute": 300.0}) > 0.4 and v.call({"minute": 300.0}) < 0.6 and v.call({"minute": 700.0}) == 0.0, "钟点：到点慢慢起，过点没有")
	_ok(is_equal_approx(v.call({"minute": 450.0, "weather": "rain"}), 0.25) and v.call({"minute": 450.0, "season": "winter"}) == 0.0, "下雨轻，换季没有")
	s.clear()
	s.hours = [[1140, 1440], [0, 330]]
	_ok(v.call({"minute": 1439.0}) == 1.0 and v.call({"minute": 1.0}) == 1.0, "跨半夜不断")
	s.clear()
	s.only = "rain"
	_ok(v.call({"minute": 1.0}) == 0.0 and v.call({"minute": 1.0, "weather": "rain"}) == 1.0, "只在下雨响的")


func _spot(id: String) -> Dictionary:
	for q: Dictionary in ears._spots:
		if q.s.id == id:
			return q
	return {}


func _until(ready: Callable, me: Vector3, more := {}) -> bool:
	for i in 200:
		_run(DT, me, more)
		if ready.call():
			return true
		OS.delay_msec(5)
	return false


func _near() -> void:
	ears.enter("hepan")
	var stall := _at(-26, 23.5)
	_ok(_until(func() -> bool: return _spot("griddle").p != null, stall), "走到早点铺该听见油锅")
	_run(2.0, stall)
	_ok((_spot("griddle").p as AudioStreamPlayer3D).playing and (_spot("griddle").p as AudioStreamPlayer3D).volume_db > -4.0, "油锅的响度")
	_ok(_spot("bath").p == null, "澡堂子离得远，不该装着")
	_run(4.0, _at(17, 21))
	_ok(_spot("griddle").p == null, "走远了油锅该收掉")
	_ok(_spot("griddle").hz > 0.0 and ears._beds.has("traffic") and not ears._beds.has("rain_light"), "街上有车声，没下雨没雨声")
	_ok(_until(func() -> bool: return ears._beds.has("rain_light"), _at(17, 21), {"weather": "rain"}), "下雨该有雨声")
	_run(6.0, _at(-57, 58))
	_ok(ears.space == "yard" and float(ears._beds.traffic.v) < 0.35, "进了院子车声该远")
	ears.step(_at(-57, 58), false, true)
	_ok(ears._feet.any(func(p: AudioStreamPlayer3D) -> bool: return p.playing and "step_brick" in p.stream.resource_path), "院里是砖地")
	_run(DT, _at(-57, 58), {"weather": "snow"})
	ears.step(_at(-57, 58))
	_ok(ears._feet.any(func(p: AudioStreamPlayer3D) -> bool: return p.playing and "step_snow" in p.stream.resource_path), "下雪踩雪")
	ears.enter("zaoshi")                                  # 戏台底下：人家在唱，咱们的歌让开；走到早市口又回来
	ears.fade(1.0, 0.1)
	_ok(_until(func() -> bool: return ears.music.yields > 0.9, _at(-111, 58)), "戏台跟前歌该让开")
	_ok(_until(func() -> bool: return ears.music.yields < 0.05, _at(-58, 12)), "走远了歌该回来")
	_ok(not (load("res://audio/sfx/waltz_a.ogg") as AudioStreamOggVorbis).loop, "洋房里循环的舞曲不该改到别处放的那一份")


func _songs() -> void:
	var m: Music = Music.new()
	root.add_child(m)
	m._lists = {"day": ["age"], "night": ["age"]}
	_ok(m.pick("childhood", 0, false) == "child" and m.pick("young", 1, false) == "young2" and m.pick("old", 2, false) == "old3", "河畔里跟着岁数走")
	_ok(m.pick("childhood", 1, true) == "night2", "入夜换夜里的歌")
	var now := {"stage": "young", "minute": 930.0, "role": "qing", "mix": {}}
	m.go("a", {"day": ["age"]}, 0.0, 0.5, 45.0)
	for i in 40:
		m.tick(DT, now)
	_ok(m.id == "young", "头一首该起了")
	_ok(m.levels(now).mei <= -11.0 and m.levels(now).he < -20.0, "一个人走：对门那件乐器退后，没有和声")
	now.merge({"near": 1.0, "held": true}, true)
	_ok(m.levels(now).mei == 0.0 and m.levels(now).he == 0.0, "牵着手：都进来")
	m.edge = 1.0
	_ok(m.levels(now).drums < -15.0, "走到边上鼓先收")
	m.edge = 0.0
	# 换一块：先收完，再等，再起；马上回来接着放
	var was := m._t
	m.go("b", {"day": ["old3"]}, 1.2, 0.9, 45.0)
	for i in int(0.8 / DT):
		m.tick(DT, now)
	_ok(m.id == "young" and m._v < 0.3, "旧的在收")
	for i in int(1.6 / DT):
		m.tick(DT, now)
	_ok(m.id == "old3", "新的起了")
	m.go("a", {"day": ["age"]}, 1.2, 0.9, 45.0)
	for i in int(2.0 / DT):
		m.tick(DT, now)
	_ok(m.id == "young" and m._t > was, "刚出去又回来：原来那首接着放")
	m._t = float(m._song.seconds) - DT
	m.tick(DT, now)
	m.tick(DT, now)
	_ok(m.half == "soft" and m.levels(now).drums == Music.OFF_DB, "第二遍撤了鼓")
	m._t = float(m._song.seconds) - DT
	m.tick(DT, now)
	m.tick(DT, now)
	_ok(m.id == "" and m.half == "rest" and m._gap > 10.0, "放完歇一阵")
	m.queue_free()


func _cross() -> void:
	for q: Dictionary in plan["场景"]:
		_ok(ears.table.blocks.has(q.id), "这一块没写歌单：%s" % q["名"])
	ears.mouths = [Vector2(60, 22)]
	_run(0.2, _at(54, 22))
	_ok(is_equal_approx(ears.music.edge, 0.5), "离口子六米，收一半")
	_run(0.2, _at(10, 22))
	_ok(ears.music.edge == 0.0, "离得远不收")
	ears.fade(0.0, 0.25)
	_run(0.5, _at(10, 22))
	_ok(ears.hushed == 0.0, "黑下去街上没声")
	ears.enter("hepan")
	_run(1.5, _at(10, 22))
	_ok(ears.hushed == 1.0, "没换成块也得亮回来")
	ears.enter("xuexiao")
	_ok(ears.hushed == 0.0 and ears._spots.all(func(q: Dictionary) -> bool: return q.s in ears.table.blocks.xuexiao.spots), "换了一块，原来的东西都收走")
	_run(1.5, _at(40, 22))
	_ok(ears.hushed == 1.0 and ears.block == "xuexiao", "落地以后慢慢回来")


## 一块街换了年代：只在别的年代有的东西收走，歌单跟着换；同一套再进一回不重摆
func _years() -> void:
	var t: Dictionary = ears.table
	for e: Dictionary in plan.get("街景", []):
		_ok(t.eras.has(e.id), "图上有这一套街景，声音没写：" + str(e.id))
	for e: String in t.eras:
		for n: String in t.eras[e].get("beds", {}):
			_ok(t.beds.has(n), "%s 那套的底子声没写进 beds：%s" % [e, n])
		for n: String in t.eras[e].lines:
			_ok(plan["地铁线"].any(func(q: Dictionary) -> bool: return q["名"] == n), "图上没有这条线：" + n)
	for id: String in t.blocks:
		for key: String in t.blocks[id]:
			_ok(not key.begins_with("songs_") or t.eras.has(key.trim_prefix("songs_")), "%s 的歌单写了没有的年代：%s" % [id, key])
	ears.enter("zhongxin")
	var old: Array = ears._spots.map(func(q: Dictionary) -> String: return q.s.id)
	ears.enter("zhongxin")
	_ok(ears._spots.map(func(q: Dictionary) -> String: return q.s.id) == old and ears.hushed == 0.0, "同一套再进一回不重摆")
	ears.era = "now"
	ears.enter("zhongxin")
	_ok(ears._spots.all(func(q: Dictionary) -> bool: return not q.s.has("era") or "now" in q.s.era) and ears._spots.any(func(q: Dictionary) -> bool: return q.s.get("era", []) == ["now"]), "换成现在：照新的摆")
	_ok(ears.music._lists == t.blocks.zhongxin.songs_now, "换成现在：歌单也换")
	ears.era = "old"


func _lists(b: Dictionary) -> Array:
	return b.keys().filter(func(k: String) -> bool: return k.begins_with("songs")).map(func(k: String) -> Dictionary: return b[k])


func _metro() -> void:
	var c: Dictionary = ears.table.metro
	var order := ["chime", "say", "train", "seen", "stop", "open", "swap", "warn", "beep", "shut", "go", "gone"]
	for i in order.size() - 1:
		_ok(float(c[order[i]]) < float(c[order[i + 1]]), "地铁的钟：%s 该在 %s 前头" % [order[i], order[i + 1]])
	var m: Metro = Metro.new()
	root.add_child(m)
	m.set_process(false)
	m.setup(ears, {"track": [_at(-50, 5), _at(50, 5)], "horns": [_at(-8, 0, 3.4), _at(8, 0, 3.4)]}, "zhongxin")
	var s: Dictionary = m.words.seconds
	for k: String in m.words.words:
		_ok(ResourceLoader.exists("res://audio/metro/say_%s.ogg" % k), "没念这一句：" + k)
	for q: Dictionary in plan["地铁线"]:
		_ok(m.words.lines[q["名"]] == q["站"].map(func(id: String) -> String: return id.trim_prefix("m_")), "和图上的站对不上：" + q["名"])
	for q: Dictionary in plan["车站"]:
		if q["方式"] == "地铁":
			_ok(m.words.stops.get(q["块"], "") == q["名"], "站名和图上不一样：" + q["名"])
	for line: Array in m.words.lines.values():
		for stop: String in line:
			_ok(ears.table.blocks.has(stop), "没有这一站：" + stop)
			_ok(m.words.words.has("next_" + stop) and m.words.words.has("at_" + stop), "没报这一站：" + stop)
		_ok(m.words.words.has("to_" + line[0]) and m.words.words.has("to_" + line[-1]), "没报终点")
	_ok(float(c.swap) + float(s.swap) <= float(c.warn) + 0.1 and float(c.warn) + float(s.shut) <= float(c.beep) + 0.1, "两句话叠在一起了")
	for k: String in s:
		_ok(not k.begins_with("at_") or float(s[k]) <= float(c.ride.at) + 0.5, "还没报完到了哪站，门就开了：" + k)
	_ok(ears.inside == "metro_hall" and ears.block == "metro" and ears.floor_at(_at(-57, 58)) == "tile", "进了站不看平面图")
	_ok(not m._swaps("zhongxin"), "二号线没通，不报换乘")
	ears.era = "now"
	_ok(m._swaps("zhongxin") and not m._swaps("gongyuan"), "二号线通了，只有市中心能换乘")
	ears.era = "old"
	var got: Array = []
	m.step.connect(func(what: String) -> void: got.append(what))
	m.come("gongyuan")
	var last := -1.0
	var smooth := true
	while m.t >= 0.0:
		m._process(DT)
		if m.t >= 0.0:
			smooth = smooth and m.along() >= last and m.along() - last < 0.06
			last = m.along()
	_ok(got == ["train", "seen", "stop", "open", "shut", "go", "gone"], "一趟车的步子：%s" % [got])
	_ok(smooth and last > 0.9, "车走得不顺")
	got.clear()
	m.ride("gongyuan", 5.0)
	_ok(m.riding >= float(c.ride.least) and ears.inside == "metro_car", "一站最少坐这么久")
	m.t = m.riding * 0.5
	_ok(m.speed() == 1.0, "当中跑得最快")
	m.t = 0.0
	while m.t < m.riding + 1.0:
		m._process(DT)
	_ok(got == ["off", "next", "arrived", "open"] and m.speed() == 0.0, "车厢里的步子：%s" % [got])
	got.clear()
	m.ride("gongyuan")
	while not "arrived" in got:
		m._process(DT)
	m.halt("laochang")
	_ok(m.along() == 0.0 and m.riding == 0.0 and ears.inside == "metro_hall", "到站：车停在站台上")
	while m.t >= 0.0:
		m._process(DT)
	_ok(got == ["off", "next", "arrived", "open", "shut", "go", "gone"], "到站以后的步子：%s" % [got])
	m.leave()
	_ok(ears.inside == "", "出站")


## 试走包：素材全带，除了 exclude 里写的；json 不算素材，要在 include 里写着。这儿漏一个，包里就少一样声音
func _pack() -> void:
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	var has := PackedStringArray()
	var no := PackedStringArray()
	for sec in cfg.get_sections():
		if str(cfg.get_value(sec, "name", "")) == "AndroidWalk":
			has = str(cfg.get_value(sec, "include_filter")).split(",")
			no = str(cfg.get_value(sec, "exclude_filter")).split(",")
			_ok(str(cfg.get_value(sec, "export_filter")) == "all_resources", "试走包不再是全带了，这一条要重写")
	var need := ["audio/town.json", "audio/songs/songs.json", "audio/metro/say.json", "audio/metro/chime.ogg", "scripts/audio/metro_sound.gd", "audio/songs/metro_base.ogg"]
	for b: Dictionary in ears.table.blocks.values():
		for s: Dictionary in b.spots:
			for f: String in s.get("shots", []) + ([s.loop] if s.has("loop") else []):
				need.append(Town._path(f).trim_prefix("res://") + ".ogg")
		if not (b.spots as Array).is_empty():
			for list: Dictionary in _lists(b):
				for s: String in list.day + list.night:
					if s != "age":
						need.append("audio/songs/%s_base.ogg" % s)
	for n: String in ears.table.beds:
		need.append("audio/amb/%s.ogg" % n)
	for n: String in ["metro_in", "metro_out", "metro_ride", "metro_door_open", "metro_door_shut", "metro_gate"]:
		need.append("audio/amb/%s.ogg" % n)
	var boxed: Array = (ears.table.floor_boxes + ears.table.floor_rest).map(func(b: Array) -> String: return b[4])
	for k: String in ears.table.floors.values() + boxed + ["snow", "wet", "tile"]:
		need.append("audio/sfx/step_%s_0.ogg" % k)
	for f: String in need:
		var hit := func(p: String) -> bool: return f.match(p.strip_edges())
		_ok((not f.ends_with(".json") or Array(has).any(hit)) and not Array(no).any(hit) and FileAccess.file_exists("res://" + f), "试走包里没带 " + f)
