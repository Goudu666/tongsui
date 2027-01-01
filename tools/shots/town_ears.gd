extends SceneTree
## 录四面走的街上的声音：人沿着几个地名走一趟（或者站着不动），把耳朵里听见的录成 wav。不画画面。
##   godot --headless --path client -s ../tools/shots/town_ears.gd -- --way=院心,院门,胡同口,胡同东口,早点铺 --out=/tmp/a.wav
##   --minute=930  --weather=rain|snow  --season=summer  --stage=childhood  --solo（不放歌）  --songs（只放歌）  --stand=20（每处站几秒）  --pace=2.2  --steps（带脚步）
##   --block=hepan,zhongxin（走完以后换到下一块，再录十秒）  --metro=zhongxin（录地铁：进站、上车、到站）  --era=old|mil|now（哪一套街景）
const TownSound := preload("res://scripts/audio/town_sound.gd")

var opt := {"way": "早点铺,小卖部", "out": "/tmp/town.wav", "minute": "930", "weather": "", "season": "summer", "stage": "childhood", "pace": "2.2", "stand": "0", "block": "hepan", "metro": "", "era": "old"}

var at := Vector2.ZERO
var dir := Vector2(1, 0)
var walked := 0.0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run()


func _run() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/walk/plan.json"))
	var ears: Node = TownSound.new()
	root.add_child(ears)
	ears.setup(world, plan)
	ears.era = opt.era
	var blocks: PackedStringArray = str(opt.block).split(",")
	ears.enter(blocks[0])
	if opt.has("solo"):
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	if opt.has("songs"):
		for n: String in ["Ambience", "Sfx"]:
			AudioServer.set_bus_mute(AudioServer.get_bus_index(n), true)
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	rec.set_recording_active(true)
	var pts: Array = []
	for n in str(opt.way).split(","):
		if ":" in n:
			pts.append(Vector2(float(n.split(":")[0]), float(n.split(":")[1])))
		else:
			pts.append(Vector2(plan["点"][n][0], plan["点"][n][1]))
	var now := {"minute": float(opt.minute), "weather": opt.weather, "season": opt.season, "stage": opt.stage, "role": "qing", "cam": cam, "ta": null}
	at = pts[0]
	if pts.size() > 1:
		dir = ((pts[1] as Vector2) - at).normalized()
	var high := float(opt.get("high", "0"))
	var go := func(seconds: float, to: Variant) -> void:
		var t := 0.0
		while (to is Vector2 and at.distance_to(to) > 0.1) or (to == null and t < seconds):
			var d := minf(root.get_process_delta_time(), 0.1)
			t += d
			if to is Vector2:
				dir = dir.lerp((to - at).normalized(), 1.0 - exp(-d * 5.0)).normalized()
				var s := minf(float(opt.pace) * d, at.distance_to(to))
				at += (to - at).normalized() * s
				if opt.has("steps") and floorf((walked + s) / 0.75) > floorf(walked / 0.75):
					ears.step(Vector3(at.x, high, -at.y), float(opt.pace) > 3.0, true)
				walked += s
			var me := Vector3(at.x, high, -at.y)
			cam.position = me + Vector3(-dir.x * 3.4, 2.3, dir.y * 3.4)
			cam.look_at(me + Vector3.UP * 1.6)
			now.me = me
			ears.tick(d, now)
			await process_frame
	if str(opt.metro) != "":
		var m: Node = load("res://scripts/audio/metro_sound.gd").new()
		root.add_child(m)
		m.setup(ears, {"track": [Vector3(at.x - 40, 0, -at.y - 5), Vector3(at.x + 40, 0, -at.y - 5)], "horns": [Vector3(at.x - 8, 3.4, -at.y), Vector3(at.x + 8, 3.4, -at.y)]}, blocks[0])
		m.step.connect(func(s: String) -> void: print("[metro] %.1f %s" % [Time.get_ticks_msec() / 1000.0, s]))
		m.come("gongyuan")
		for i in 2:
			await go.call(43.0 if i == 0 else 5.0, null)
			if i == 0:
				m.ride(str(opt.metro), 22.0)
				await go.call(26.0, null)
	else:
		await go.call(float(opt.stand), null)
		for i in range(1, pts.size()):
			await go.call(0.0, pts[i])
			await go.call(float(opt.stand), null)
		for i in range(1, blocks.size()):
			ears.enter(blocks[i])
			await go.call(10.0, null)
	rec.set_recording_active(false)
	var w := rec.get_recording()
	w.save_to_wav(str(opt.out))
	print("[ears] %.1f 秒 → %s  歌 %s" % [w.get_length(), opt.out, ears.music.id])
	quit()
