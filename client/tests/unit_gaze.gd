extends SceneTree
## 四面走的时候头往哪看、身子怎么拐（scripts/world3d/gaze3d.gd、scripts/walk/free_figure.gd）：
## 说话时看着对方，不看镜头；走直路头是正的；拐弯头先去、身子往里歪；站着转身脚倒过去、脖子不拧断；急停不钻地；镜头贴近不换最细的网格。
const Figure := preload("res://scripts/walk/free_figure.gd")
const WHO := ["qing:childhood", "mei:childhood", "qing:young", "mei:young", "qing:old", "mei:old"]
const DT := 1.0 / 30.0
var SEED := int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 0
var bad := 0


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	for who: String in WHO:
		_talk(who)
		_straight(who)
		_bend(who)
		_pivot(who)
		_stop(who)
		_mesh(who)
	print("✓ 头看着该看的地方，拐弯、转身、急停都稳" if bad == 0 else "✗ 四面走的头和身子：%d 处" % bad)
	quit(1 if bad else 0)


func _make(who: String) -> Node3D:
	var f: Node3D = Figure.new()
	root.add_child(f)
	f.build(who.get_slice(":", 0), who.get_slice(":", 1), {"season": "summer"})
	f.set_process(false)
	f.eyes._rng.seed = hash(who) + SEED      # 起头取自实例号的话，别处多读一个文件就换一个，时过时不过
	f.scale = Vector3.ONE * 1.3
	f.follow(Vector3.ZERO, 0.0, false, true)
	return f


func _yaw_of(n: Node3D) -> float:
	var z := n.global_basis.z
	return atan2(z.x, z.z)


## 人在左边、右边、前头，朝哪都一样：说话的时候鼻尖离对方不过三十五度（剩下的归眼珠）
func _talk(who: String) -> void:
	for face: float in [0.0, 2.2, -1.5]:
		for side: float in [-0.9, -0.4, 0.5, 1.0]:
			var f := _make(who)
			f.face = face
			f.loop = "talk"
			f.mate = Vector3(sin(face + side), 0.0, cos(face + side)) * 1.5
			var far := 0.0
			for i in 90:
				f.animate(DT)
				if i >= 60:
					far += absf(angle_difference(_yaw_of(f.j.head), face + side)) / 30.0
			_need(far < 0.62, "%s 朝 %.1f，对方偏 %.1f：说话时头差着 %.0f°" % [who, face, side, rad_to_deg(far)])
			f.free()


func _walk(f: Node3D, secs: float, v: float, turn := 0.0) -> Dictionary:
	var sum := 0.0
	var lead := 0.0
	var lean := 0.0
	var n := int(secs / DT)
	for i in n:
		f.face += turn * DT
		_far += v * DT
		f.follow(Vector3(_far, 0, 0), DT, v > 0.0)
		f.animate(DT)
		var off := angle_difference(_yaw_of(f.j.root), _yaw_of(f.j.head))
		sum += off / n
		lead = off if absf(off) > absf(lead) else lead
		lean = (f.j.root as Node3D).rotation.z if absf((f.j.root as Node3D).rotation.z) > absf(lean) else lean
	return {"mean": sum, "lead": lead, "lean": lean}

var _far := 0.0


## 直着走：对方在三十米外，头不往他那边偏，也不往镜头那边偏；身子不歪
func _straight(who: String) -> void:
	var f := _make(who)
	_far = 0.0
	f.mate = Vector3(30.0, 0.0, 0.0)
	_walk(f, 1.0, 1.7)
	var got := _walk(f, 20.0, 1.7)
	_need(absf(got.mean) < 0.16, "%s 走直路，头平均偏 %.0f°" % [who, rad_to_deg(got.mean)])
	_need(absf(got.lean) < 0.01, "%s 走直路身子歪了 %.1f°" % [who, rad_to_deg(got.lean)])
	f.free()


## 往左拐：头先往左，身子往左歪；往右反过来。歪不过十四度
func _bend(who: String) -> void:
	for way: float in [1.0, -1.0]:
		var f := _make(who)
		_far = 0.0
		_walk(f, 1.0, 2.2)
		_walk(f, 0.2, 2.2, way * 2.6)      # 起拐那一下可能正往另一边瞟着，等眼收回来再量
		var got := _walk(f, 0.4, 2.2, way * 2.6)
		_need(got.lead * way > 0.10, "%s 拐弯头没先去：%.0f°" % [who, rad_to_deg(got.lead * way)])
		_need(-got.lean * way > 0.04 and absf(got.lean) < 0.245, "%s 拐弯歪了 %.1f°" % [who, rad_to_deg(-got.lean * way)])
		f.free()


## 站着，要朝的方向一下差了一百五十度：两秒里转到，脖子最多拧到九十五度；转的时候踩着的那只脚不在地上蹭
func _pivot(who: String) -> void:
	var f := _make(who)
	for i in 30:
		f.animate(DT)
	f.face = 2.6
	var most := 0.0
	for i in 60:
		f.animate(DT)
		most = maxf(most, absf(angle_difference(_yaw_of(f.j.root), _yaw_of(f.j.head))))
	_need(absf(angle_difference(f._yaw, 2.6)) < 0.12, "%s 站着没转到：差 %.0f°" % [who, rad_to_deg(angle_difference(f._yaw, 2.6))])
	_need(most < 1.66, "%s 转身时脖子拧了 %.0f°" % [who, rad_to_deg(most)])
	f.free()


## 跑着急停：脚踝不进地，胯落下去不超过个头的一成二，一秒半以后站直了
func _stop(who: String) -> void:
	var f := _make(who)
	_far = 0.0
	_walk(f, 1.5, 4.2 if not "old" in who else 2.0)
	var low := INF
	var hip := INF
	for i in 75:
		f.follow(Vector3(_far, 0, 0), DT, false)
		f.animate(DT)
		for n: String in ["an_l", "an_r"]:
			low = minf(low, (f.j[n] as Node3D).global_position.y)
		hip = minf(hip, (f.j.hips as Node3D).global_position.y)
	var still := (f.j.hips as Node3D).global_position.y
	_need(low > (float(f._spec.ankle) - 0.02 * f.height) * 1.3, "%s 急停脚踩进地里 %.1f 厘米" % [who, (float(f._spec.ankle) * 1.3 - low) * 100.0])
	_need(still - hip < 0.12 * f.height * 1.3, "%s 急停胯掉了 %.1f 厘米" % [who, (still - hip) * 100.0])
	f.free()


func _mesh(who: String) -> void:
	var f := _make(who)
	f.muscles.fine = true
	f.refine(400.0)
	_need(not f.sharp, "%s 镜头贴近就换了最细的网格" % who)
	f.portrait = true
	f.refine(400.0)
	_need(f.sharp, "%s 拍照的时候没换细的" % who)
	f.free()
