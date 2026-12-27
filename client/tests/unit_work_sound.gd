extends "res://tests/unit_moves.gd"
## 一直做一件事的声音（audio/work_sound.gd）：真小人演一遍，数它响了几下、响的是什么；素材都在；读的属性都还有。
##   godot --headless --path client -s res://tests/unit_work_sound.gd
const Work := preload("res://scripts/audio/work_sound.gd")
const Obs := preload("res://scripts/audio/main_observer.gd")
const Pursuit := preload("res://scripts/world3d/pursuit3d.gd")


const LOOP := {"pore": "read", "strum": "sing", "keys": "piano", "draw": "brush", "laps": "exercise", "juggle": "kick", "dribble": "kick", "rally": "kick", "sing": "sing", "lead": "sing", "score": "write", "huqin": "sing"}


class Ears extends Node:
	var heard := {}
	var steps := 0
	func cue(id: String, _db := 0.0, _pitch := 1.0, _bus := "Sfx") -> void:
		if not ResourceLoader.exists("res://audio/sfx/%s.ogg" % id):
			push_error("没有这个素材：" + id)
			heard["!" + id] = 1
		var k := id.trim_suffix("_a").trim_suffix("_b").trim_suffix("_c")
		heard[k] = int(heard.get(k, 0)) + 1
	func footfall(_r: String, _p: Vector2, _m: bool, _g := 1.0, _run := false, _soft := false) -> void:
		steps += 1
	func _load(id: String) -> AudioStream:
		var path := "res://audio/sfx/%s.ogg" % id
		return load(path) if ResourceLoader.exists(path) else null


func _initialize() -> void:
	await process_frame
	Figure.humans = true
	for what: String in Work.OWN:
		_need(what in Pursuit.ALL, "pursuit3d.gd 里没有 %s 了" % what)
	var motion := FileAccess.get_file_as_string("res://scripts/world3d/motion3d.gd")
	for prop: String in Obs.WORK_READS:
		_need(motion.contains("\nvar %s" % prop), "motion3d.gd 里没有属性 %s 了（见 main_observer.gd 的 WORK_READS）" % prop)
	var pursuit := FileAccess.get_file_as_string("res://scripts/world3d/pursuit3d.gd")
	for prop: String in Obs.PURSUIT_READS:
		_need(pursuit.contains("\nvar %s" % prop), "pursuit3d.gd 里没有属性 %s 了（见 main_observer.gd 的 PURSUIT_READS）" % prop)
	for kind: String in ["guitar", "piano", "huqin", "sing_f", "sing_m", "choir"]:
		for q: Array in Work.LEVELS:
			_need(ResourceLoader.exists("res://audio/sfx/play_%s_%s.ogg" % [kind, q[0]]), "缺 play_%s_%s" % [kind, q[0]])
	_need(Work.level_of(0.1) == "raw" and Work.level_of(0.4) == "mid" and Work.level_of(0.9) == "good" and Work.level_of(0.64, "good") == "good", "几级弹哪一段不对")
	var f := _build("qing", "young")
	# 一样做 40 秒：[响的是什么, 最少, 最多]
	var want := {"pore": ["work_page", 3, 9], "dribble": ["work_ball", 25, 70], "juggle": ["work_kick", 15, 75], "laps": ["steps", 40, 120], "rally": ["work_paddle", 20, 50]}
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
		if what == "sing":
			_need(w._tune_id.begins_with("play_sing_m"), "青长大了该是男声：" + w._tune_id)
		if what in ["draw", "score"]:
			_need(w._loops.has("qing") and w._loops["qing"].stream != null, "%s 没有笔声" % what)
		w.stop()
		_need(w.playing == 0.0, "停了还在响")
		w.free()
		ears.free()
	f.free()
	if bad == 0:
		print("✓ unit_work_sound：翻书、弹琴、画画、跑步、颠球、拍球、乒乓球、唱歌、二胡、写歌都跟着手脚响")
	quit(1 if bad else 0)
