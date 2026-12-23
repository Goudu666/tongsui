extends SceneTree
## 一生回放的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_replay.gd
## 查三样：时间表（笔尖第几秒在哪儿，和结局曲的五段、拍子对不对得上）、纸（笔尖没到的不印）、放映（钟跟不跟曲子、点掉以后停在哪儿）。
## 好不好看靠 tools/shots/replay.gd 出图、tools/shots/replay_reel.sh 出片。

const LifeScroll := preload("res://scripts/ui/life_scroll.gd")
const LifeReplay := preload("res://scripts/ui/life_replay.gd")
const Timeline := preload("res://scripts/ui/life_replay_timeline.gd")
const SongBook := preload("res://scripts/audio/song_book.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _gate(turn: int, age: int, id: String, q: Variant, m: Variant) -> Dictionary:
	var results := {}
	if q != null:
		results["qing"] = {"score": 72, "unit": "分", "grade": null, "option": q, "track": ""}
	if m != null:
		results["mei"] = {"score": 60, "unit": "分", "grade": null, "option": m, "track": ""}
	return {"turn": turn, "age": age, "kind": "milestone", "minute": 630, "events": {"qing": id if q != null else null, "mei": id if m != null else null},
		"choices": {"qing": q, "mei": m}, "shadow": [], "resonance": q != null and q == m, "text": "", "results": results}


## 一条人生：gates 是 [[第几个日子, 几岁, 关口 id, 青选的, 梅选的], …]，一共过了 days 个日子
func _life(content: Dictionary, gates: Array, days: int) -> Dictionary:
	var log: Array = []
	for t in days:
		log.append({"turn": t, "age": 3, "kind": "day", "minute": null, "text": ""})
	for g in gates:
		log.append(_gate(int(g[0]), int(g[1]), str(g[2]), g[3], g[4]))
	log.append({"turn": 20, "age": 8, "kind": "era", "minute": 930, "text": "", "era": {"id": "era_x", "title": "电脑", "text": "", "hits": {}}})
	return {
		"log": log, "bond": {"close": 50.0, "sync": 20.0}, "cohort": {"id": "c92", "name": "九十年代初生", "note": ""},
		"memories": [
			{"title": "一个收一个发", "eventId": "m_school", "turn": 12, "age": 6, "vivid": 0},
			{"title": "第四十七颗星", "eventId": "c_summer_roof", "turn": 5, "age": 4, "vivid": 2},
		],
		"persons": {"qing": {"name": "小满", "alive": true}, "mei": {"name": "阿蘅", "alive": true}},
		"ending": {"pair": str(content.endings.pair[0].id), "lives": {"qing": str(content.endings.lives[0].id), "mei": str(content.endings.lives[1].id)}},
	}


func _scroll(life: Dictionary, content: Dictionary) -> Control:
	var scroll: Control = LifeScroll.new()
	scroll.setup(life, content, {"qing": "小满", "mei": "阿蘅"})
	return scroll


func _on_grid(t: float) -> bool:
	return absf(t - Timeline.snap(t)) < 0.0005


func _initialize() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/manifest.json"))

	# ---- 时间表上的数和曲子对得上（曲子重新合成、改了长度，这里要红）
	SongBook.load_list()
	if SongBook.list.has("ending"):
		Timeline.follow(SongBook.list.ending)
		check(Timeline.parts.min() >= 0.0 and Timeline.body < Timeline.hits[0] and Timeline.pull.y < Timeline.length - 1.0, "新的结局曲：六段都写了，最后一下以后留够了镜头拉远")
		Timeline.follow({})
	SongBook.list = {}  # 下面量的是老的那首
	check(absf(float(manifest.files["music/ending.ogg"].seconds) - Timeline.length) < 0.05, "回放的长度就是结局曲的长度（audio/manifest.json）")
	check(Timeline.body < Timeline.hits[0] and Timeline.pull.y < Timeline.length - 1.0, "两条线画完 → 八音盒 → 拉远 → 片尾停一会儿，都在曲子里面")
	check(Timeline.stage_starts() == [0, 36, 48, 60, 70], "五个阶段各从第几个日子起（和 life_time.gd 一个口径）")

	# ---- 换一首结局曲（新歌），时间表跟着它的速度和段落换
	Timeline.follow({"seconds": 72.0, "bpm": 96.0, "beats": 4, "sections": [{"name": "child", "bar": 0}, {"name": "teen", "bar": 6}, {"name": "young", "bar": 12},
		{"name": "middle", "bar": 18}, {"name": "old", "bar": 22}, {"name": "close", "bar": 25}], "hits": [63.5, 64.5, 66.0]})
	check(is_equal_approx(Timeline.body, 62.5) and is_equal_approx(Timeline.length, 72.0) and is_equal_approx(Timeline.parts[1], 15.0), "新的结局曲：第 25 小节收住、少年从第 6 小节起")
	check(Timeline.hits[2] == 66.0 and Timeline.pull.x > 66.0 and Timeline.pull.y < 71.0, "收住以后的三下照歌单写的来，镜头等最后一下以后才拉远")
	Timeline.follow({})

	# ---- 活到老年的一生：照着曲子的五段走
	var full := _life(content, [[12, 6, "m_school", "study", "study"], [36, 12, "m_junior", "key", "normal"], [48, 18, "m_gaokao", "away", "away"],
		[60, 30, "m_home", "own", "own"], [70, 60, "m_retire", "mentor", "mentor"], [72, 70, "m_evening", "walk", "walk"]], 74)
	var scroll := _scroll(full, content)
	var total: float = scroll.custom_minimum_size.x
	var tl: RefCounted = Timeline.make(scroll.anchors(), total)
	check(bool(tl.strict), "活到了老年：照着曲子的五段走")
	var rising := true
	var gridded := true
	for i in range(1, tl.knots.size()):
		rising = rising and tl.knots[i].x > tl.knots[i - 1].x and tl.knots[i].y > tl.knots[i - 1].y
	for i in range(1, tl.knots.size() - 2):
		gridded = gridded and _on_grid(tl.knots[i].x)
	check(rising, "结点的时间和位置都往前走")
	check(gridded, "每一站都落在半拍上")
	check(absf(tl.knots[2].x - 4.0 * Timeline.bar) < 0.001, "小升初（少年的头一天）落在第 5 小节的头上：" + str(tl.knots[2].x))
	check(absf(tl.knots[3].x - 8.0 * Timeline.bar) < 0.001 and absf(tl.knots[4].x - 12.0 * Timeline.bar) < 0.001 and absf(tl.knots[5].x - 14.0 * Timeline.bar) < 0.001,
		"青年、中年、老年的头一天各落在曲子那一段的头上")
	check(absf(tl.knots[tl.knots.size() - 2].x - Timeline.body) < 0.001 and is_equal_approx(tl.knots[tl.knots.size() - 2].y, float(scroll.anchors()[-1].x)), "两条线在最后一个合音上画完")
	check(is_equal_approx(tl.x_at(0.0), LifeScroll.LEFT) and is_equal_approx(tl.x_at(Timeline.length), total), "从卷首走到纸的最右边")
	var prev := -1.0
	var forward := true
	var t := 0.0
	while t <= Timeline.length:
		var x: float = tl.x_at(t)
		forward = forward and x >= prev - 0.01
		prev = x
		t += 0.05
	check(forward, "笔尖不回头")
	var round_trip := true
	for x in [LifeScroll.LEFT + 5.0, 900.0, 1700.0, total - 300.0]:
		round_trip = round_trip and absf(tl.x_at(tl.time_at(x)) - x) < 0.5
	check(round_trip, "第几秒到哪儿、哪儿是第几秒，两头对得上")
	check(tl.time_at(100.0) == 0.0, "卷首（笔尖还没动的那一段）算第 0 秒")
	check(float(tl.tail.pair) == Timeline.body and float(tl.tail.counts) < Timeline.pull.x, "卷尾的字在拉远之前印完")
	check(Timeline.pull_at(Timeline.body) == 0.0 and Timeline.pull_at(Timeline.length) == 1.0, "拉远只在最后")
	check(Timeline.pulse_at(Timeline.beat * 3.0 + 0.002) > 0.98 and Timeline.pulse_at(Timeline.beat * 3.5) < 0.3, "笔尖那一圈在拍子上最亮")

	# ---- 没活到老年：对不上五段，按纸上的距离匀着走
	var short := _life(content, [[12, 6, "m_school", "study", "study"], [36, 12, "m_junior", "key", "normal"]], 40)
	var short_scroll := _scroll(short, content)
	var short_tl: RefCounted = Timeline.make(short_scroll.anchors(), short_scroll.custom_minimum_size.x)
	check(not bool(short_tl.strict), "没活到老年：不照五段走")
	check(_on_grid(short_tl.knots[1].x) and absf(short_tl.knots[2].x - short_tl.knots[1].x - (Timeline.body - Timeline.start) / 3.0) < Timeline.half, "站匀着排，还是落在半拍上")
	check(absf(short_tl.knots[short_tl.knots.size() - 2].x - Timeline.body) < 0.001, "短的人生也是在最后一个合音上画完")
	short_scroll.free()

	# ---- 挤在一起的站：一站至少隔半拍
	var crowd: Array = [{"turn": 0.0, "x": 420.0}]
	for i in 8:
		crowd.append({"turn": 60.0 + i * 0.1, "x": 760.0 + i * 340.0})
	crowd.append({"turn": 75.0, "x": 760.0 + 8 * 340.0})
	var crowd_tl: RefCounted = Timeline.make(crowd, 5000.0)
	var apart := true
	for i in range(1, crowd_tl.knots.size()):
		apart = apart and crowd_tl.knots[i].x - crowd_tl.knots[i - 1].x >= Timeline.half - 0.0005
	check(apart, "挤在一起的站，一站至少隔半拍")
	# 空的（没有关口）也不报错
	var bare: RefCounted = Timeline.make([], 900.0)
	check(bare.x_at(Timeline.length) == 900.0, "没有站也走得完")

	# ---- 纸：笔尖没到的不印
	var gate_x := float(scroll.anchors()[1].x)
	check(scroll.since(gate_x) > 1000.0, "平时（不在回放）整张都印好了")
	scroll.clock = tl.time_at
	scroll.pen = gate_x - 10.0
	scroll.now = 3.0
	check(scroll.since(gate_x) < 0.0, "笔尖还没到的站不印")
	scroll.pen = gate_x + 10.0
	scroll.now = float(tl.time_at(gate_x)) + 0.25
	check(absf(scroll.since(gate_x) - 0.25) < 0.001, "笔尖过了：印上去多久，从到站那一刻算")
	var cut: PackedVector2Array = scroll._cut(scroll._traced().qing, 123.0)
	check(cut.size() > 2 and is_equal_approx(cut[-1].x, scroll.pen) and is_equal_approx(cut[-1].y, 123.0), "线画到笔尖为止，线头就是笔尖")
	scroll.window = Vector2(gate_x - 100.0, gate_x + 100.0)
	check(not scroll._seen(gate_x + 2000.0) and scroll._seen(gate_x), "屏幕外面的不画")
	check(absf(scroll.turn_of(scroll.x_of(40.0)) - 40.0) < 0.001, "x_of 和 turn_of 互为反函数")
	check(LifeScroll.pop(0.0) == 0.0 and is_equal_approx(LifeScroll.pop(5.0), 1.0) and LifeScroll.pop(0.2) > 1.0, "印上去那一下：从无到有，冲过头再回来")
	check(LifeScroll.fade(0.1, 0.3, 0.2) == 0.0 and LifeScroll.fade(9.0) == 1.0, "字慢慢印实")
	scroll.free()

	# ---- 放映
	check(LifeReplay.born_year(full, content) == 1992 and LifeReplay.born_year({}, content) == 0, "出生那一年照内容表查，老存档没有就不写年份")
	check(LifeReplay.age_at(36.0) == 12 and LifeReplay.age_at(70.0) == 60 and LifeReplay.age_at(70.5) == 62 and LifeReplay.age_at(0.0) == 3, "两个日子之间岁数匀着长")
	var rp: Control = LifeReplay.new()
	rp.setup(full, content, {"qing": "小满", "mei": "阿蘅"})
	var kinds := {}
	var ordered := true
	for i in rp._events.size():
		kinds[str(rp._events[i].kind)] = int(kinds.get(str(rp._events[i].kind), 0)) + 1
		ordered = ordered and (i == 0 or float(rp._events[i].t) >= float(rp._events[i - 1].t))
	check(ordered and int(kinds.get("memory", 0)) == 2 and int(kinds.get("era", 0)) == 1, "黑边上要写的事：两段回忆、一件年代大事，按时间排")
	root.add_child(rp)
	await process_frame
	check(rp.music_serial == 1 and rp.state == rp.WAIT, "进场：请声音那边把结局曲从头放，自己先等着")
	rp.music_pos = 0.05
	await process_frame
	check(rp.state == rp.PLAY and rp.t < 0.5, "结局曲一起头就跟上")
	rp.music_pos = 20.0
	await process_frame
	check(absf(rp.t - 20.0) < 0.2, "和曲子差远了直接对上")
	rp.music_pos = -1.0
	rp.set_process(false)
	rp.show_at(10.0)
	check(is_equal_approx(rp.scroll.pen, rp.timeline.x_at(10.0)) and rp.scroll.scale == Vector2.ONE, "放到第 10 秒：笔尖在时间表说的地方，纸是原大")
	check(rp.scroll.window.y - rp.scroll.window.x == rp.size.x, "只画屏幕上露着的那一段")
	rp.show_at(Timeline.length)
	check(rp.scroll.scale.x < 0.5 and rp.scroll.position.x >= 0.0 and rp.scroll.position.x + rp.scroll.custom_minimum_size.x * rp.scroll.scale.x <= rp.size.x + 0.5, "片尾：整张长卷都在屏幕里")
	var got := [-1.0]
	rp.closed.connect(func(at: float): got[0] = at)
	rp.show_at(10.0)
	rp.close()
	rp.close()
	check(got[0] >= 0.0 and got[0] <= rp.scroll.custom_minimum_size.x - rp.size.x + 0.5, "中途点掉：告诉外面长卷停在镜头这儿")
	rp.queue_free()

	# 没有结局、没有年代的半截 life 也放得起来
	var holes: Control = LifeReplay.new()
	holes.setup({"log": null, "memories": null, "persons": null, "bond": null, "ending": null}, {"events": null, "endings": null}, {})
	root.add_child(holes)
	await process_frame
	holes.show_at(Timeline.length)
	check(holes._born == 0 and holes._events.is_empty(), "半截的 life 也不报错")
	holes.queue_free()

	if fails == 0:
		print("✓ 一生回放：时间表对着结局曲的五段和半拍 / 笔尖不回头 / 短的人生匀着走 / 笔尖没到的不印 / 钟跟着曲子 / 片尾整卷入画 / 半截快照")
	quit(1 if fails > 0 else 0)
