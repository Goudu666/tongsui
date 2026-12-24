extends SceneTree
## 对手戏里手真碰着的那几下（duo3d.gd）：拉钩的两只手挨上、挽胳膊的手搭在他前臂上、咬耳朵的手拢在嘴边不盖眼睛，两颗头不叠在一起：
##     godot --headless --path client -s res://tests/unit_touch.gd [-- --say]
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Duo := preload("res://scripts/world3d/duo3d.gd")
const DT := 1.0 / 30.0

var bad := 0
var say := false


func _initialize() -> void:
	say = "--say" in OS.get_cmdline_user_args()
	await process_frame
	for stage: String in ["childhood", "teen", "young", "middle", "old"]:
		var pair: Array = []
		for role: String in ["qing", "mei"]:
			var f: Node3D = Figure.new()
			root.add_child(f)
			f.build(role, stage)
			f.set_process(false)
			pair.append(f)
		_pinky(pair, stage)
		if stage in Duo.SHOW.whisper.at:
			for turn in 2:
				_whisper(pair, stage, turn)
		if stage in Duo.SHOW.arm.at:
			_arm(pair, stage)
		for f: Node3D in pair:
			f.free()
	print("✓ 两个人碰着的地方" if bad == 0 else "✗ 两个人碰着的地方：%d 处不对" % bad)
	quit(1 if bad > 0 else 0)


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)
	elif say:
		print("  ", what)


## 演到第 secs 秒停住
func _play(pair: Array, name: String, turn: int, secs: float) -> void:
	var gap: float = Duo.gap(name, pair[0].stage) * (pair[0].height + pair[1].height) * 0.5
	for i in 2:
		var f: Node3D = pair[i]
		f.position = Vector3((i - 0.5) * gap, 0, 0)
		f.partner = pair[1 - i]
		f.dir = 1 if i == 0 else -1
	for f: Node3D in pair:
		f.mate = f.partner.position
		f.duet = name
		f.duet_n = turn
	for i in int(secs / DT):
		for f: Node3D in pair:
			f.duet_t = i * DT
			f.animate(DT)


## 手上的一点在世界里哪儿
func _hand(f: Node3D, n: String, point: String) -> Vector3:
	var of: Vector3 = f.hand_at(point)
	return (f.j["hand_" + n] as Node3D).global_transform * (Vector3(of.x * (-1.0 if n == "l" else 1.0), of.y, of.z) * float(f._spec.hand))


func _apart(pair: Array, what: String) -> void:
	var r: float = (float(pair[0]._spec.hr) + float(pair[1]._spec.hr))
	var d := _head(pair[0], Vector3.ZERO).distance_to(_head(pair[1], Vector3.ZERO))
	_need(d > r * 0.88, "%s：两颗头隔 %.2f 个头宽" % [what, d / r])


## 头上的一点在世界里哪儿（写法和 _on_head 一样）
func _head(f: Node3D, v: Vector3) -> Vector3:
	return (f.j.root as Node3D).global_transform * f._on_head(v)


func _pinky(pair: Array, stage: String) -> void:
	for secs: float in [1.8, 2.6, 3.8]:
		_play(pair, "pinky", 0, secs)
		# 小指头当中那一节碰着当中那一节，才是勾着；光手挨着是碰拳头
		var d := (pair[0].j.pinky2_r as Node3D).global_position.distance_to((pair[1].j.pinky2_l as Node3D).global_position)
		_need(d < 0.020, "%s 拉钩第 %.1f 秒：两根小指头隔 %.0f 毫米" % [stage, secs, d * 1000.0])


func _whisper(pair: Array, stage: String, turn: int) -> void:
	_play(pair, "whisper", turn, 2.6)
	var teller: Node3D = pair[1] if turn % 2 == 0 else pair[0]
	var n := "l" if teller == pair[1] else "r"
	var who := "%s %s 咬耳朵" % [stage, teller.role]
	var eye := _head(teller, Vector3(0, -0.2, 0.9)).y
	var tip := _hand(teller, n, "tips").y
	_need(tip < eye - 0.012, "%s：手指尖比眼睛低 %.0f 毫米" % [who, (eye - tip) * 1000.0])
	var mouth := _head(teller, Vector3(0, -0.66, 1.0))
	var d := _hand(teller, n, "palm").distance_to(mouth)
	_need(d < 0.16, "%s：手心离嘴 %.0f 毫米" % [who, d * 1000.0])
	_apart(pair, who)


func _arm(pair: Array, stage: String) -> void:
	_play(pair, "arm", 0, 3.4)
	var q: Node3D = pair[0]
	var el: Vector3 = (q.j.el_l as Node3D).global_position
	var wr: Vector3 = (q.j.hand_l as Node3D).global_position
	var at := _hand(pair[1], "r", "palm")
	var d := at.distance_to(Geometry3D.get_closest_point_to_segment(at, el, wr))
	_need(d < 0.075, "%s 挽胳膊：她的手离他前臂 %.0f 毫米" % [stage, d * 1000.0])
	_apart(pair, stage + " 挽胳膊")
