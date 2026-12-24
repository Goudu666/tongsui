extends SceneTree
## 剪接的日子（docs/FOCUS.md 第 7 节），照录下来的真房间放一遍：
##   node tools/shots/skim_dump.mjs /tmp/skim.json
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 20 \
##     --script res://../tools/shots/skim.gd -- --in=/tmp/skim.json --out=<目录> [--from=0] [--to=24] [--every=0] [--at=3.1,5.8] [--flat]
## 时间照画面走（--fixed-fps），机器再慢，录出来的快慢也和真的一样。--every=1 是每一帧都存（拼短片用），--at 只存这几秒的。

class SlowClock extends "res://scripts/net/server_clock.gd":
	var t := 0.0
	func observe(_tick: int, _now := -1.0) -> void: _has = true
	func server_now(_now := -1.0) -> float: return t

var arg := {"in": "", "out": "user://shots", "to": "24", "every": "0", "at": "", "from": "0"}
var main: Node
var log: Array = []
var t := -3.0
var n := 0
var at: Array = []
var frame := 0
var started := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		arg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if arg.has("flat"):
		load("res://scripts/world3d/stage3d.gd").mode = "off"
	DirAccess.make_dir_recursive_absolute(arg.out)
	for s in str(arg.at).split(",", false):
		at.append(float(s))
	var cfg := ConfigFile.new()
	for k in ["walk", "story", "slot", "wait", "together", "gate", "need", "night", "day", "goal"]:
		cfg.set_value("tips", k, true)
	cfg.save("user://guide.cfg")
	_run()


func _run() -> void:
	var got: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg.in))
	change_scene_to_file("res://scenes/main.tscn")
	for i in 20:
		await process_frame
	main = current_scene
	if main.guide != null:
		main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	var net: Node = load("res://../tools/shots/fake_net.gd").new()
	net.clock = SlowClock.new()
	main.add_child(net)
	main.net = net
	main._on_snapshot(got.snapshot)
	if main.world != null:
		main.world.net = net
	log = got.log
	t = float(arg.from) - 3.0
	started = true


func _process(delta: float) -> bool:
	if not started:
		return false
	t += delta
	main.net.clock.t = float(log[0].data.get("tick", 0)) / 10.0 + t
	while n < log.size() and float(log[n].at) <= t:
		var x: Dictionary = log[n]
		n += 1
		match int(x.op):
			1:
				main._on_snapshot(x.data)
				main.world.net = main.net
			7:
				main.net.clock.observe(0)
				var whole: Dictionary = main.net._world_whole(x.data)
				if not whole.is_empty():
					main._on_world_state(whole)
			8: main.cards.on_event_started(x.data)
			10: main._on_log_entries(x.data)
	frame += 1
	var want: bool = int(arg.every) > 0 and t >= float(arg.from) and frame % int(arg.every) == 0
	if not at.is_empty() and t >= at[0]:
		at.pop_front()
		want = true
	if want:
		root.get_texture().get_image().save_jpg("%s/%06.2f.jpg" % [arg.out, t], 0.9)
	return t > float(arg.to)
