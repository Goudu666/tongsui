extends "res://tests/unit_moves.gd"
## 一直做一件事的声音（audio/work_sound.gd）：真小人演一遍，数它响了几下、响的是什么；素材都在；读的属性都还有。
##   godot --headless --path client -s res://tests/unit_work_sound.gd
const Work := preload("res://scripts/audio/work_sound.gd")
const Obs := preload("res://scripts/audio/main_observer.gd")
const Director := preload("res://scripts/audio/audio_director.gd")
const Pursuit := preload("res://scripts/world3d/pursuit3d.gd")


const LOOP := {"pore": "read", "strum": "sing", "keys": "piano", "draw": "brush", "laps": "exercise", "juggle": "kick", "dribble": "kick", "rally": "kick", "birdie": "kick", "swim": "exercise", "sing": "sing", "lead": "sing", "score": "write", "huqin": "sing",
	"recite": "read", "chalk": "chalk", "tell": "talk", "lab": "write", "pen": "write", "mural": "brush",
	"wok": "cook", "dough": "cook", "soup": "cook", "garden": "busy", "prune": "busy", "repot": "busy",
	"mason": "fix", "filing": "fix", "till": "type", "books": "write", "ward": "write",
	"board": "chess", "lens": "camera", "tray": "wash", "ink": "brush", "water": "brush", "waltz": "dance", "sway": "dance", "dance": "dance", "pad": "dance", "show": "exercise"}


class Ears extends Node:
	var heard := {}
	var steps := 0
	func cue(id: String, _db := 0.0, _pitch := 1.0, _bus := "Sfx") -> void:
		if not ResourceLoader.exists("res://audio/sfx/%s.ogg" % id):
			push_error("没有这个素材：" + id)
			heard["!" + id] = 1
		var k := id.trim_suffix("_a").trim_suffix("_b").trim_suffix("_c").trim_suffix("_d")
		heard[k] = int(heard.get(k, 0)) + 1
	func act_cue(id: String, stage: String) -> String:
		return Director.act_cue(id, stage)
	func footfall(_r: String, _p: Vector2, _m: bool, _g := 1.0, _run := false, _soft := false) -> void:
		steps += 1
	func _load(id: String) -> AudioStream:
		var path := "res://audio/sfx/%s.ogg" % id
		return load(path) if ResourceLoader.exists(path) else null


func _initialize() -> void:
	await process_frame
	Figure.humans = true
	for what: String in Work.OWN:
		_need(what in Pursuit.ALL or what in ["swim", "dance"], "pursuit3d.gd 里没有 %s 了" % what)
	var motion := FileAccess.get_file_as_string("res://scripts/world3d/motion3d.gd")
	for prop: String in Obs.WORK_READS:
		_need(motion.contains("\nvar %s" % prop), "motion3d.gd 里没有属性 %s 了（见 main_observer.gd 的 WORK_READS）" % prop)
	var pursuit := FileAccess.get_file_as_string("res://scripts/world3d/pursuit3d.gd")
	for prop: String in Obs.PURSUIT_READS:
		_need(pursuit.contains("\nvar %s" % prop), "pursuit3d.gd 里没有属性 %s 了（见 main_observer.gd 的 PURSUIT_READS）" % prop)
	for row: Array in [["birdie3d", Obs.BIRDIE_READS], ["swim3d", Obs.POOL_READS], ["study3d", Obs.STUDY_READS], ["chores3d", Obs.CHORE_READS]]:
		var text := FileAccess.get_file_as_string("res://scripts/world3d/%s.gd" % row[0])
		for prop: String in row[1]:
			_need(text.contains("\nvar %s" % prop), "%s.gd 里没有属性 %s 了（见 main_observer.gd）" % [row[0], prop])
	for kind: String in ["guitar", "piano", "huqin", "sing_f", "sing_m", "choir"]:
		for q: Array in Work.LEVELS:
			_need(ResourceLoader.exists("res://audio/sfx/play_%s_%s.ogg" % [kind, q[0]]), "缺 play_%s_%s" % [kind, q[0]])
	_need(Work.level_of(0.1) == "raw" and Work.level_of(0.4) == "mid" and Work.level_of(0.9) == "good" and Work.level_of(0.64, "good") == "good", "几级弹哪一段不对")
	var f := _build("qing", "young")
	f._seed = 4.2              # 不钉住的话，中间插哪些小动作看它是第几个造出来的，隔天就多一下少一下
	# 一样做 40 秒：[响的是什么, 最少, 最多]
	var want := {"pore": ["work_page", 3, 9], "dribble": ["work_ball", 25, 70], "juggle": ["work_kick", 15, 75], "laps": ["steps", 40, 120], "rally": ["work_paddle", 20, 50], "birdie": ["work_tap", 12, 45], "swim": ["none", 0, 0],
		"recite": ["steps", 14, 30], "chalk": ["work_chalk", 35, 110], "lab": ["work_drip", 10, 60], "mural": ["work_bristle", 18, 46],
		"wok": ["work_chop", 14, 60], "dough": ["work_knead", 6, 16], "soup": ["work_lid", 1, 5], "garden": ["work_pour", 2, 14], "prune": ["work_snip", 5, 16], "repot": ["work_soil", 14, 50],
		"mason": ["work_brick", 9, 20], "filing": ["work_file", 7, 16], "till": ["work_bead", 12, 60], "books": ["work_bead", 25, 90], "ward": ["work_film", 1, 4],
		"board": ["work_stone", 3, 16], "lens": ["work_shutter", 2, 5], "tray": ["work_slosh", 5, 20], "ink": ["work_ink", 6, 40], "water": ["work_mop", 3, 30], "waltz": ["none", 0, 0], "sway": ["none", 0, 0], "dance": ["none", 0, 0], "pad": ["steps", 55, 90], "show": ["work_stage_cheer", 2, 2]}
	for what: String in Work.OWN:
		var ears := Ears.new()
		root.add_child(ears)
		var w := Work.new()
		w.audio = ears
		root.add_child(w)
		f.loop = LOOP[what]
		f.live = what
		f.skill = 0.5
		f.loop_t = 0.0
		var loud := 0.0
		if what == "score":                    # 哼一遍不是回回抽得到，点名要它
			f._everyday().pursuit.only("score", "hum")
		for i in int(40.0 / DT):
			f.animate(DT)
			w.watch({"qing": f}, "qing", {"qing": Vector2.ZERO, "mei": Vector2.ZERO}, {"qing": 1.0, "mei": 1.0}, DT)
			loud = maxf(loud, w.playing)
		if want.has(what):
			var row: Array = want[what]
			var n: int = ears.steps if row[0] == "steps" else int(ears.heard.get(row[0], 0))
			_need(n >= row[1] and n <= row[2], "%s 四十秒响了 %d 下，该在 %d 到 %d：%s" % [what, n, row[1], row[2], ears.heard])
		if what in Work.PLAYS:
			_need(loud > 0.8 and (what == "score" or w._tune_id.begins_with("play_")), "%s 没弹出声" % what)
		if what == "pad":
			_need(w._tune_id.begins_with("pad_") and loud > 0.8, "跳舞毯没放曲子：" + w._tune_id)
		if what == "sing":
			_need(w._tune_id.begins_with("play_sing_m"), "青长大了该是男声：" + w._tune_id)
		if what in ["draw", "score", "pen", "books", "ward"]:
			_need(w._loops.has("qing") and w._loops["qing"].stream != null, "%s 没有笔声" % what)
		w.stop()
		_need(w.playing == 0.0, "停了还在响")
		w.free()
		ears.free()
		await process_frame      # 一直不过帧，攒下的事到末了一起办，收尾要多花三十秒
	_shoot(f)
	_radio(f)
	_show()
	_hands(f, motion)
	_study_clock()
	_chore_clock()
	_trade_clock()
	_leisure_clock()
	_together()
	_own_songs(f)
	_wet(f)
	_match(f)
	f.free()
	if bad == 0:
		print("✓ unit_work_sound：翻书、弹琴、画画、跑步、颠球、拍球、乒乓球、羽毛球、游泳、唱歌、二胡、写歌、炒菜修车写字这些手上的活都跟着手脚响")
	quit(1 if bad else 0)


## 跟着收音机扭：年轻的放老摇滚，中年往后放快四；台上跳的有台上的曲子，不放
func _radio(f: Node3D) -> void:
	for row: Array in [["young", "dn_radio", "radio_jive"], ["middle", "dn_radio", "radio_fox"], ["young", "dn_stage", ""]]:
		var g := _build("qing", row[0])
		var ears := Ears.new()
		root.add_child(ears)
		var w := Work.new()
		w.audio = ears
		w.ways = {"qing": row[1]}
		root.add_child(w)
		g.loop = LOOP["dance"]
		g.live = "dance"
		g.loop_t = 0.0
		for i in int(3.0 / DT):
			g.animate(DT)
			w.watch({"qing": g}, "qing", {"qing": Vector2.ZERO}, {"qing": 1.0}, DT)
		_need(w._tune_id == row[2], "%s 跳 %s 放的是「%s」，该是「%s」" % [row[0], row[1], w._tune_id, row[2]])
		w.free()
		ears.free()
		g.free()


## 上台跳：曲子跟着跳到第几秒，跳完停；谢幕底下才鼓掌，手生的有人笑，手熟的没有；又跳起来掌声就没了、曲子从头放
func _show() -> void:
	const Curtain := preload("res://scripts/world3d/curtain3d.gd")
	_need(is_equal_approx(Work.Leisure.SHOW_LONG, Curtain.DANCE), "台上跳 %.1f 秒，曲子算的是 %.1f 秒" % [Curtain.DANCE, Work.Leisure.SHOW_LONG])
	for skill: float in [0.1, 0.9]:
		var g := _build("mei", "young")
		var ears := Ears.new()
		root.add_child(ears)
		var w := Work.new()
		w.audio = ears
		root.add_child(w)
		g.loop = LOOP["show"]
		g.live = "show"
		g.skill = skill
		var from := Curtain.DANCE - 8.0          # 从后半段跳起
		g.loop_t = from
		var seen := {}
		for i in int((8.0 + Curtain.SOLO + 3.0) / DT):
			g.animate(DT)
			w.watch({"mei": g}, "mei", {"mei": Vector2.ZERO}, {"mei": 1.0}, DT)
			var claps: AudioStreamPlayer = w._loops.get("mei")
			for row: Array in [[2.0, "跳着"], [8.0 + 4.5, "谢着"], [8.0 + Curtain.SOLO + 2.0, "又跳"]]:
				if i == int(float(row[0]) / DT):
					var hand: bool = claps != null and claps.get_meta("id", "") == "work_stage_clap" and claps.playing
					seen[row[1]] = [w._tune_id if w._tune.playing and w._tune.volume_db > -45.0 else "", claps.volume_db if hand else -60.0]
		_need(seen["跳着"][0] == "stage_show" and seen["又跳"][0] == "stage_show" and not w._tune.stream.loop, "上台跳的曲子不对：%s" % seen)
		_need(seen["谢着"][1] > -20.0 and seen["跳着"][1] < -50.0 and seen["又跳"][1] < -40.0, "谢幕才有掌声：%s" % seen)
		_need(ears.heard.get("work_stage_laugh", 0) == (1 if skill < 0.35 else 0) and ears.heard.get("work_stage_cheer", 0) >= 2 and ears.heard.get("work_stage_shout", 0) == 1, "台下的声音不对（%.1f 分功夫）：%s" % [skill, ears.heard])
		w.free()
		ears.free()
		g.free()


## 连投两个：拨出去两下、接回来两下，投的时候不拍
func _shoot(f: Node3D) -> void:
	var ears := Ears.new()
	root.add_child(ears)
	var w := Work.new()
	w.audio = ears
	root.add_child(w)
	f.loop = LOOP["dribble"]
	f.live = "dribble"
	f.loop_t = 0.0
	f._everyday().pursuit.only("dribble", "shoot")
	for i in int(5.6 / DT):
		f.animate(DT)
		w.watch({"qing": f}, "qing", {"qing": Vector2.ZERO}, {"qing": 1.0}, DT)
	var flick := int(ears.heard.get("work_whoosh", 0))
	var got := int(ears.heard.get("work_slap", 0))
	_need(flick == 2 and got == 2, "连投两个，拨了 %d 下、接了 %d 下，都该是两下" % [flick, got])
	w.free()
	ears.free()


## 手上的活：动作是哪套、干的是哪件事 → 四十秒里响几下；有循环的看铺没铺。手到的那一秒在 motion3d.gd 里，那边改了这边要跟着改
func _hands(f: Node3D, motion: String) -> void:
	for line: String in ["_beat(fmod(t, 5.0), 4.0, 4.2, 4.3, 4.6)", "var q := t * 4.6", "var u := fmod(t, 1.5) / 1.5", "var q := t * 5.2", "var line := fmod(t, 3.2) / 3.2", "_beat(fmod(t + 2.0, 11.0), 8.2, 8.7, 10.2, 10.8)",
		"sin(t * 0.8) > -0.6", "var see := _beat(u, 5.3, 5.8, 6.4, 6.9)", "var u := fmod(t, 2.6) / 2.6", "var press := _beat(u, 2.35, 2.48, 2.62, 2.8)", "_beat(fmod(t, 4.2), 3.4, 3.6, 3.7, 4.0)", "_beat(fmod(t, 8.0), 6.2, 6.45, 6.9, 7.6)",
		"var snap := _beat(u, 2.5, 2.58, 2.68, 2.85)"]:
		_need(motion.contains(line), "motion3d.gd 里手到的时候改了，work_sound.gd 的 _hands 要跟着改：" + line)
	var rows := [["cook", "", "cook", "work_scrape", 8, 28], ["cook", "", "cook", "work_toss", 6, 9], ["fix", "", "work", "work_wrench", 22, 29], ["wash", "", "wash", "work_rub", 50, 72], ["chalk", "", "blackboard", "work_chalk", 24, 44],
		["brush", "", "learn_brush", "work_ink", 13, 17], ["chess", "", "chess", "work_stone", 4, 6], ["carry", "", "haul_crate", "work_box", 8, 11], ["fish", "", "fish", "work_reel", 4, 6], ["camera", "", "photo_take", "work_shutter", 5, 8],
		["busy", "", "flowers", "work_pour", 5, 9], ["brush", "dig", "sand_castle", "work_soil", 17, 24], ["write", "", "study", "@work_pencil", 0, 0], ["type", "", "overtime", "@work_type", 0, 0], ["cook", "", "cook", "@work_sizzle", 0, 0],
		["carry", "", "buy_pc", "", 0, 0], ["chess", "", "cards", "", 0, 0], ["type", "", "night_cab", "", 0, 0]]
	for row: Array in rows:
		var ears := Ears.new()
		root.add_child(ears)
		var w := Work.new()
		w.audio = ears
		root.add_child(w)
		f.loop = row[0]
		f.live = row[1]
		f.loop_t = 0.0
		_need(w.owns(f, row[2]) == (row[3] != ""), "%s 归不归这儿出声，弄反了" % row[2])
		for i in int(40.0 / DT):
			f.animate(DT)
			w.watch({"qing": f}, "qing", {"qing": Vector2.ZERO}, {"qing": 1.0}, DT, {"qing": row[2]})
		if row[3] == "":
			_need(ears.heard.is_empty(), "%s 不该响手上的活：%s" % [row[2], ears.heard])
		elif row[3].begins_with("@"):
			_need(w._loops.has("qing") and w._loops["qing"].get_meta("id", "") == row[3].substr(1), "%s 没铺 %s" % [row[2], row[3]])
		else:
			var n := int(ears.heard.get(row[3], 0))
			_need(n >= row[4] and n <= row[5], "%s 四十秒响了 %d 下 %s，该在 %d 到 %d：%s" % [row[2], n, row[3], row[4], row[5], ears.heard])
		w.free()
		ears.free()
	f.live = ""


## 踱步、讲题、滴定、画大画几秒一圈，两边写的是同一个数
func _study_clock() -> void:
	var Study: GDScript = load("res://scripts/world3d/study3d.gd")
	var on: Dictionary = Study.get_script_constant_map()
	var here: Dictionary = (Work as GDScript).get_script_constant_map()
	for k: String in ["PACE", "LESSON", "RUN", "MURAL"]:
		_need(is_equal_approx(float(on[k]), float(here[k])), "study3d.gd 的 %s 改了，work_sound.gd 要跟着改" % k)
	_need(on.TRAIL.map(func(q: Array) -> float: return float(q[0])) == Array(Work.TREAD), "踱步的步子改了，work_sound.gd 的 TREAD 要跟着改")
	var text := FileAccess.get_file_as_string("res://scripts/world3d/study3d.gd")
	for line: String in ["var a := 0.24 * T", "var b := 0.47 * T", "var c := 0.76 * T", "var d := 0.90 * T", "(q - d - 1.2) / (T - d - 1.6)", "maxf(_beat(u, 0.9, 1.0, 1.02, 1.12), _beat(u, 1.25, 1.35, 1.37, 1.47))", "smoothstep(0.95, 1.05, u)",
		"_beat(q, 0.02, 0.05, 0.42, 0.45)", "_beat(q, 0.45, 0.49, 0.56, 0.60)", "_beat(q, 0.73, 0.77, 0.93, 0.97)", "lerpf(3.0, 1.2, smoothstep(0.2, 0.42, q))", "var part := T * 0.27", "var beat := 1.7 * lerpf(1.2, 0.9, f.skill)"]:
		_need(text.contains(line), "study3d.gd 里手到的时候改了，work_sound.gd 的 _study 要跟着改：" + line)


## 做饭养花的钟：几秒一轮、第几成干什么，两边是同一份数
func _chore_clock() -> void:
	var on: Dictionary = (load("res://scripts/world3d/chores3d.gd") as GDScript).get_script_constant_map()
	var here: Dictionary = (load("res://scripts/audio/chore_sound.gd") as GDScript).get_script_constant_map()
	for k: String in ["FEAST", "NOODLE", "SIMMER", "DAY"]:
		_need(is_equal_approx(float(on[k]), float(here[k])), "chores3d.gd 的 %s 改了，chore_sound.gd 要跟着改" % k)
	_need(on.TEND == here.TEND and on.ALL == here.KINDS, "养花各占几成、有哪几样活改了，chore_sound.gd 要跟着改")
	var text := FileAccess.get_file_as_string("res://scripts/world3d/chores3d.gd")
	for line: String in ["FEAST * lerpf(1.18, 0.88, f.skill)", "T * 0.40", "lerpf(1.5, 3.6, f.skill)", "smoothstep(0.392, 0.41, q)", "fmod(s, 5.6)", "_beat(q, 0.66, 0.68, 0.745, 0.765)", "NOODLE * lerpf(1.15, 0.90, f.skill)", "T * 0.45", "lerpf(1.9, 1.35, f.skill)",
		"lerpf(0.65, 1.0, f.skill)", "s - 0.79 * T", "lerpf(1.6, 3.2, f.skill)", "SIMMER * 0.5", "smoothstep(0.525, 0.565, q)", "smoothstep(0.865, 0.905, q)", "DAY * lerpf(1.1, 0.92, f.skill)", "lerpf(1.0, 1.5, f.skill)", "roundf(each / 2.4)",
		"var T := 3.4", "var go := 2.6", "_beat(u, 0.3, 0.9, 1.15, 1.32)"]:
		_need(text.contains(line), "chores3d.gd 里手到的时候改了，chore_sound.gd 要跟着改：" + line)


## 干活的钟：砌墙锉活打算盘查房，两边是同一份数；算盘上一笔几位数也得对得上
func _trade_clock() -> void:
	var on: Dictionary = (load("res://scripts/world3d/trades3d.gd") as GDScript).get_script_constant_map()
	var Here: GDScript = load("res://scripts/audio/trade_sound.gd")
	var here: Dictionary = Here.get_script_constant_map()
	for k: String in ["FITTER", "SELL", "ROUNDS"]:
		_need(is_equal_approx(float(on[k]), float(here[k])), "trades3d.gd 的 %s 改了，trade_sound.gd 要跟着改" % k)
	_need(on.ALL == here.KINDS, "干活的有哪几样改了，trade_sound.gd 要跟着改")
	_need(int(on.Works.ROWS * on.Works.ACROSS) == int(here.BRICKS), "一面墙几块砖改了，trade_sound.gd 要跟着改")
	var text := FileAccess.get_file_as_string("res://scripts/world3d/trades3d.gd")
	for line: String in ["lerpf(10.6, 7.0, f.skill)", "var rest := 5.0", "T * 0.43", "smoothstep(0.05, 0.085, v)", "smoothstep(0.17, 0.265, v)", "(v - 0.41) / 0.105", "smoothstep(0.60, 0.645, v)", "sin((v - 0.69) * one * TAU * hz)", "smoothstep(0.825, 0.915, v)", "(u - 1.30) / 0.62",
		"FITTER * lerpf(1.18, 0.92, f.skill)", "T * 0.46", "lerpf(24.0, 40.0, f.skill) / 60.0", "smoothstep(0.50, 0.53, q)", "_beat(q, 0.515, 0.54, 0.585, 0.605)", "lerpf(1.4, 2.1, f.skill)", "fposmod(m, 4.0)",
		"lerpf(1.18, 0.90, f.skill)", "T * 0.47", "lerpf(3.3, 1.9, f.skill)", "(q - 0.060) * T", "(v - 0.30) / 0.62", "hash(\"%s%d,%d\" % [f.role, n, i])", "(q - 0.50) / 0.47", "smoothstep(0.20, 0.31, v)", "smoothstep(0.33, 0.44, v)", "_beat(v, 0.67, 0.71, 0.79, 0.82)", "sin(u * 21.0)", "lerpf(2.2, 4.6, f.skill)",
		"ROUNDS * lerpf(1.12, 0.94, f.skill)", "T * 0.5", "_beat(q, 0.415, 0.455, 0.655, 0.690)", "sin((v - 0.17) * T * 0.24 * TAU * 2.1)"]:
		_need(text.contains(line), "trades3d.gd 里手到的时候改了，trade_sound.gd 要跟着改：" + line)


## 消遣：几秒一轮、第几成干什么，两边是同一份数
func _leisure_clock() -> void:
	var Here: GDScript = load("res://scripts/audio/leisure_sound.gd")
	var on: Dictionary = (load("res://scripts/world3d/leisure3d.gd") as GDScript).get_script_constant_map()
	var ballroom: Dictionary = (load("res://scripts/world3d/ballroom3d.gd") as GDScript).get_script_constant_map()
	_need(is_equal_approx(on.SHOT, Here.SHOT) and is_equal_approx(on.WASH, Here.WASH), "照一张、洗一张几秒改了，leisure_sound.gd 要跟着改")
	_need(is_equal_approx(ballroom.LEAD_IN, Here.LEAD_IN) and int(ballroom.BARS) * 3 + int(ballroom.REST) == int(Here.BEATS), "一轮几拍改了，leisure_sound.gd 和 songs/waltz.py 要跟着改")
	_need(ballroom.ALL == Here.DUO, "搂着跳的有哪几样改了，leisure_sound.gd 要跟着改")
	for row: Array in [["leisure3d", ["const TAP := 1.75", "[[0.045, 0.430, 0], [0.500, 0.590, 1], [0.660, 0.760, 2]]", "smoothstep(TAP + 0.25, TAP + 0.95, a)", "_beat(q, 0.600, 0.608, 0.622, 0.640)", "_beat(q, 0.84, 0.875, 0.895, 0.930)", "lerpf(1.15, 0.85, f.skill)",
			"lerpf(1.10, 0.92, f.skill)", "T * 0.45", "lerpf(0.55, 0.42, f.skill)", "q >= 0.955"]],
			["ink3d", ["lerpf(1.35, 0.95, f.skill)", "(0.0 if dir > 0 else 17.0)", "DIP * 2.0 + PULL + spans[0] + spans[1] + ADMIRE", "lerpf(1.45, 1.05, f.skill)", "(0.0 if dir > 0 else 21.0)", "- STEP + 0.15", "- STEP + 0.75", "long - RETURN + 0.3 + k * 0.72"]],
			["ballroom3d", ["LEAD_IN + (BARS * 3 + REST) * B", "lerpf(0.84, 0.70, skill)", "0.98 if slow"]]]:
		var text := FileAccess.get_file_as_string("res://scripts/world3d/%s.gd" % row[0])
		for line: String in row[1]:
			_need(text.contains(line), "%s.gd 里手到的时候改了，leisure_sound.gd 要跟着改：%s" % [row[0], line])


	var daily := FileAccess.get_file_as_string("res://scripts/world3d/daily3d.gd")
	_need(daily.contains("2.1 if young else 1.55") and daily.contains("clock * bps"), "跟着收音机扭一秒几步改了，leisure_sound.gd 和 songs/waltz.py 要跟着改")
	var fox := load("res://audio/sfx/%s.ogg" % Here.FOX) as AudioStream
	_need(fox != null and absf(fox.get_length() - float(Here.FOX_LONG)) < 0.02, "快四那支不是正好六十四拍，接不上")
	_need(is_equal_approx(Here.radio(Here.FOX_LONG + 2.0, true)[1], 2.0), "快四没踩着步子走")
	var Steps: GDScript = load("res://scripts/world3d/steps3d.gd")
	var jive := load("res://audio/sfx/%s.ogg" % Here.JIVE) as AudioStream
	_need(is_equal_approx(Here.JIVE_LONG, 64.0 * Steps.BEAT) and jive != null and absf(jive.get_length() - float(Here.JIVE_LONG)) < 0.02, "老摇滚那支不是正好六十四拍，或者 steps3d.gd 的快慢改了")
	var pad: Dictionary = (load("res://scripts/world3d/pad3d.gd") as GDScript).get_script_constant_map()
	_need(str(pad.PHRASES[0]).length() * 8 == int(Here.PAD_BEATS), "跳舞毯一句几拍改了，曲子要跟着改")
	for one: float in [0.48, 0.54, 0.60, 0.66, 0.825]:
		var at: Array = Here.pad(65.0, one)
		var s := load("res://audio/sfx/%s.ogg" % at[0]) as AudioStream
		_need(s != null and absf(s.get_length() - Here.PAD_BEATS * Here.PAD[at[0]]) < 0.02, "%s 不是正好六十四拍" % at[0])
		_need(is_equal_approx(at[1], Here.PAD[at[0]]) and absf(12.0 * log(at[2]) / log(2.0)) < 3.0, "跳舞毯一拍 %.2f 秒，曲子没踩上：%s" % [one, at])
	var shot := FileAccess.get_file_as_string("res://scripts/world3d/pursuit3d.gd")
	for line: String in ["const SHOT := 2.35", "const LET := 0.92", "maxf(u - 0.45, 0.0)"]:
		_need(shot.contains(line), "投篮的时候改了，work_sound.gd 要跟着改：" + line)
	for way: String in Here.FOX_WAYS:
		_need(FileAccess.get_file_as_string("res://../content/pursuits/live.yaml").contains("id: " + way) or not DirAccess.dir_exists_absolute("res://../content"), "没有这种跳法了：" + way)


## 搂着跳：曲子从起步那一拍放起，一轮三十二拍正好走完；跳得慢放得慢，调门不跑出两个半音；踩着地的步子一人一轮二十来下
func _together() -> void:
	var Here: GDScript = load("res://scripts/audio/leisure_sound.gd")
	for row: Array in [["waltz", 0.70], ["waltz", 0.84], ["waltz", 0.966], ["sway", 0.98], ["sway", 1.127]]:
		var long: float = Here.LEAD_IN + Here.BEATS * float(row[1])
		_need(Here.tune(row[0], 0.5, long, "a").is_empty(), "还没起步就响了")
		var at: Array = Here.tune(row[0], long, long, "a")
		var s := load("res://audio/sfx/%s.ogg" % at[0]) as AudioStream
		var beats: float = float(at[1]) / float(Here.TEMPO[at[0].trim_suffix("_a")])
		_need(s != null and absf(beats - Here.BEATS) < 0.01 and s.get_length() >= at[1], "%s 一拍 %.2f 秒的时候曲子和步子对不上：%s" % [row[0], row[1], at])
		_need(absf(12.0 * log(at[2]) / log(2.0)) < 2.5, "%s 一拍 %.2f 秒，调门跑太远：%.2f" % [row[0], row[1], at[2]])
	var a := _build("qing", "young")
	var b := _build("mei", "young")
	b.position = a.position + Vector3(0.4, 0, 0)
	for f: Node3D in [a, b]:
		f.loop = "dance"
		f.live = "waltz"
		f.skill = 0.8
		f.loop_t = 0.0
	a.vs = b
	b.vs = a
	var ears := Ears.new()
	root.add_child(ears)
	var w := Work.new()
	w.audio = ears
	root.add_child(w)
	var ids := {}
	for i in int(30.0 / DT):
		for f: Node3D in [a, b]:
			f.vs_t += DT if f.vs_t < i * DT else 0.0
			f.animate(DT)
		w.watch({"qing": a, "mei": b}, "qing", {"qing": Vector2.ZERO, "mei": Vector2.ZERO}, {"qing": 1.0, "mei": 1.0}, DT)
		ids[w._tune_id] = 1
	_need(ids.has("waltz_a") and ids.has("waltz_b"), "搂着跳没放那支曲子，或者第二遍没换人拉：%s" % [ids.keys()])
	_need(ears.steps >= 40 and ears.steps <= 90, "两个人三十秒踩了 %d 步" % ears.steps)
	w.free()
	ears.free()
	a.free()
	b.free()


## 写过的歌：写成那一下从头响一遍；练一阵弹一首；头上冒出歌名就换成那一首；台上不练，专弹自己的
func _own_songs(f: Node3D) -> void:
	var text := FileAccess.get_file_as_string("res://data/content.json")
	var content: Dictionary = JSON.parse_string(text)
	var kinds := {}
	for p: Dictionary in content.pursuits.list:
		for way: Dictionary in p.ways:
			for m: Dictionary in way.get("makes", []):
				if str(m.get("tag", "")) == "song" and str(m.id).begins_with("v_"):
					_need(Work.LEND.has(p.id), "%s 的歌名当场起，LEND 里得有它能借的曲子" % p.id)
				elif str(m.get("tag", "")) == "song":
					kinds[m.id] = p.id
					_need(ResourceLoader.exists("res://audio/sfx/made_%s.ogg" % m.id) or ResourceLoader.exists("res://audio/sfx/made_%s_f.ogg" % m.id) and ResourceLoader.exists("res://audio/sfx/made_%s_m.ogg" % m.id),
						"《%s》没有曲子：在 tools/audio/songs/made.py 里给 %s 谱一段" % [m.title, m.id])
	_need(kinds.size() >= 40, "内容里的歌怎么只有 %d 首了" % kinds.size())
	for p: String in Work.LEND:
		for id: String in Work.LEND[p]:
			_need(kinds.get(id, "") == p and ResourceLoader.exists("res://audio/sfx/made_%s.ogg" % id), "借的曲子 %s 不是 %s 的" % [id, p])
	var ears := Ears.new()
	root.add_child(ears)
	var w := Work.new()
	w.audio = ears
	root.add_child(w)
	var go := func(what: String, act: String, secs: float) -> Dictionary:
		var seen := {}
		f.loop = LOOP[what]
		f.live = what
		for i in int(secs / DT):
			f.animate(DT)
			w.watch({"qing": f}, "qing", {"qing": Vector2.ZERO}, {"qing": 1.0}, DT, {"qing": act})
			seen[w._tune_id] = true
		return seen
	f.skill = 0.7
	var works: Array = [{"id": 1, "p": "guitar", "m": "knock", "by": "qing", "title": "敲三下", "tag": "song"}, {"id": 2, "p": "piano", "m": "tide", "by": "mei", "title": "退潮", "tag": "song"}]
	w.written(works)
	var got: Dictionary = go.call("strum", "learn_music", 10.0)
	_need(got.has("play_guitar_good") and not got.has("made_knock"), "刚坐下先练琴：%s" % [got])
	got = go.call("strum", "learn_music", 25.0)
	_need(got.has("made_knock") and not got.has("made_tide"), "练一阵该弹一首自己写的吉他曲：%s" % [got])
	w.stop()
	works.append({"id": 3, "p": "guitar", "m": "platform", "by": "qing", "title": "站台", "tag": "song"})
	w.written(works)
	got = go.call("score", "letter", 7.0)
	_need(w._tune_id == "made_platform" and w.playing > 0.5, "写成了该从头响一遍：%s" % [got])
	w.stop()
	go.call("strum", "learn_music", 3.0)
	w.named("qing", "把《敲三下》又过了一遍")
	go.call("strum", "learn_music", 3.0)
	_need(w._tune_id == "made_knock", "冒出歌名就弹那一首：" + w._tune_id)
	w.stop()
	got = go.call("strum", "perform", 3.0)
	_need(w._tune_id.begins_with("made_"), "台上弹自己的：%s" % [got])
	w.free()
	ears.free()


## 真下了水：蹦进去响一声，自由泳手入水一下一下响，蛙泳蹬水响，歇着有踩水声，呛了会咳
func _wet(f: Node3D) -> void:
	for row: Array in [["sp_sw_free", 0.9, "work_stroke", 30, 400], ["sp_sw_frog", 0.6, "work_pull", 8, 60], ["sp_sw_wade", 0.5, "work_pull", 8, 90], ["sp_sw_dip", 0.5, "work_dunk", 4, 40]]:
		var ears := Ears.new()
		root.add_child(ears)
		var w := Work.new()
		w.audio = ears
		root.add_child(w)
		f.loop = "exercise"
		f.live = "pore"
		f.animate(DT)
		w.watch({"qing": f}, "qing", {"qing": Vector2.ZERO}, {"qing": 1.0}, DT)
		f.live = "swim"
		f.way = row[0]
		f.skill = row[1]
		var pool: RefCounted = f._everyday().pool()
		pool.wet = 0.0
		pool.rest = 1.0
		var tread := false
		for i in int(40.0 / DT):                     # 和 pool3d.gd 的 _swim 一个次序：先走一步，再收水花，再摆姿势
			pool.spot = {"st": "in", "pal": null, "two": false}
			pool.step(DT, 2.6)
			pool.splashes.clear()
			f.animate(DT)
			w.watch({"qing": f}, "qing", {"qing": Vector2.ZERO}, {"qing": 1.0}, DT)
			tread = tread or w._loops.has("qing") and w._loops["qing"].playing
		var n := int(ears.heard.get(row[2], 0))
		_need(int(ears.heard.get("work_dive", 0)) == 1, "%s 蹦进水里该响一声：%s" % [row[0], ears.heard])
		_need(n >= row[3] and n <= row[4], "%s 四十秒 %s 响了 %d 下：%s" % [row[0], row[2], n, ears.heard])
		_need(tread, "%s 歇着没有踩水声" % row[0])
		pool.spot = {}
		f.way = ""
		w.free()
		ears.free()


## 两个人对打羽毛球：一人一下轮着响，不会两边都响、也不会都不响
func _match(f: Node3D) -> void:
	var o := _build("mei", "young")
	for one: Node3D in [f, o]:
		one.loop = "kick"
		one.live = "birdie"
		one.skill = 0.9
	f.dir = 1.0
	o.dir = -1.0
	f.vs = o
	o.vs = f
	var ears := Ears.new()
	root.add_child(ears)
	var w := Work.new()
	w.audio = ears
	root.add_child(w)
	for i in int(60.0 / DT):
		f.vs_t = i * DT
		o.vs_t = i * DT
		f.animate(DT)
		o.animate(DT)
		w.watch({"qing": f, "mei": o}, "qing", {"qing": Vector2.ZERO, "mei": Vector2.ZERO}, {"qing": 1.0, "mei": 1.0}, DT)
	var n := int(ears.heard.get("work_smash", 0)) + int(ears.heard.get("work_clear", 0)) + int(ears.heard.get("work_tap", 0))
	_need(n >= 25 and n <= 75, "对打六十秒碰拍 %d 下：%s" % [n, ears.heard])
	_need(int(ears.heard.get("work_whoosh", 0)) > 3, "头顶球没有挥拍声：%s" % ears.heard)
	f.vs = null
	w.free()
	ears.free()
	o.free()
